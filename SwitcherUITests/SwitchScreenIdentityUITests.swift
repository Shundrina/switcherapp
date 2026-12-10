import XCTest

/// Екран перемикача не створюється наново, коли новий перемикач уперше записується в сховище.
///
/// Рецензія гілки `notification-actions`: `.id(item.persistentModelID)` на екрані перемикача. Вікно нового
/// перемикача лише вставляє його в контекст, без `save()`, тож `persistentModelID` спершу тимчасовий; перше
/// `save()` (наприклад, «Зберегти» у вікні правила) робить його постійним — і SwiftUI будує екран наново:
/// прокрутка повертається вгору, стан екрана скидається. Ззовні це видно за прокруткою: екран, прокручений
/// до «Додати нагадування», після «Зберегти» має лишитися прокрученим так само.
///
/// Станом на рецензію обидва сценарії в симуляторі (сховище в пам'яті) проходять: перебудови екрана відтворити
/// не вдалося. Тести лишаються захисними — щоб екран перемикача не почав перебудовуватися після збереження.
final class SwitchScreenIdentityUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    /// Новий перемикач → його екран → прокрутити вниз до «Додати нагадування» → «Зберегти» правило з типовими
    /// значеннями → назва перемикача стоїть там само, де стояла перед відкриттям вікна правила (прокрутка не
    /// скинулася), рядок правила з'явився.
    @MainActor
    func testSavingFirstRuleOfNewSwitchKeepsSwitchScreen() throws {
        let app = XCUIApplication.launchedForTesting()
        app.addSwitch(named: "Газ горить")
        app.openSwitch(named: "Газ горить")
        let nameButton = app.buttons[AccessibilityID.switchNameButton]
        let add = app.buttons[AccessibilityID.addReminderButton]
        XCTAssertTrue(add.waitForExistence(timeout: uiTimeout), "Немає кнопки «Додати нагадування»")
        settle(nameButton)
        let topY = nameButton.frame.minY

        // Прокрутити хоча б раз і далі — доки «Додати нагадування» не стане доступною.
        app.scrollSwitchScreenUpAboveKeyboard()
        for _ in 0..<4 where !add.isHittable {
            app.scrollSwitchScreenUpAboveKeyboard()
        }
        XCTAssertTrue(add.isHittable, "Не видно «Додати нагадування» навіть після прокрутки")
        settle(nameButton)
        let scrolledY = nameButton.frame.minY
        XCTAssertGreaterThan(topY - scrolledY, 40, "Екран перемикача не прокрутився — тест нічого не перевірить")

        add.tap()
        let save = app.buttons[AccessibilityID.reminderEditorSaveButton]
        XCTAssertTrue(save.waitForExistence(timeout: uiTimeout), "Вікно правила не відкрилося")
        if !save.isHittable {
            app.revealInReminderSheet(save)
        }
        save.tap()
        XCTAssertTrue(save.waitForNonExistence(timeout: uiTimeout), "Вікно правила не закрилося після «Зберегти»")
        XCTAssertTrue(app.buttons[AccessibilityID.reminderRow].waitForExistence(timeout: uiTimeout), "Рядок правила не з'явився")

        // Список перебудовує вміст екрана перемикача, коли сам перемальовується — наприклад, при поверненні
        // з фону (оновлюється `\.now`). Тоді й видно, що ідентичність екрана після збереження змінилася.
        XCUIDevice.shared.press(.home)
        XCTAssertTrue(waitForCondition { app.state != .runningForeground }, "Застосунок не пішов у фон")
        app.activate()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: uiTimeout), "Застосунок не повернувся з фону")

        settle(nameButton)
        XCTAssertEqual(
            nameButton.frame.minY, scrolledY, accuracy: 1,
            "Після першого збереження екран перемикача побудувався наново: прокрутка скинулася вгору "
                + "(назва на \(nameButton.frame.minY), а була на \(scrolledY); непрокручений екран — \(topY))"
        )
    }
    /// Новий перемикач → одразу його екран → почати редагувати примітку («Ввечері», без «Готово») → застосунок
    /// у фон і назад → поле примітки на місці з тим самим текстом. Якщо між відкриттям екрана й поверненням
    /// перемикач уперше записався в сховище (автозбереження), а екран прив'язано до `persistentModelID`,
    /// SwiftUI будує екран наново — і редагування пропадає.
    @MainActor
    func testEditingNoteOnNewSwitchSurvivesReturnFromBackground() throws {
        let app = XCUIApplication.launchedForTesting()
        app.addSwitch(named: "Газ горить")
        app.openSwitch(named: "Газ горить")
        let noteButton = app.switchNoteButton
        XCTAssertTrue(noteButton.waitForExistence(timeout: uiTimeout), "Немає примітки на екрані перемикача")
        noteButton.tap()
        let field = app.switchNoteEditField
        XCTAssertTrue(field.waitForExistence(timeout: uiTimeout), "Натискання на примітку не відкрило поле редагування")
        field.typeText("Ввечері")
        XCTAssertTrue(waitForValue("Ввечері", of: field), "Примітку не введено: \(field.value ?? "nil")")

        XCUIDevice.shared.press(.home)
        XCTAssertTrue(waitForCondition { app.state != .runningForeground }, "Застосунок не пішов у фон")
        app.activate()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: uiTimeout), "Застосунок не повернувся з фону")

        XCTAssertTrue(
            stays(field, withoutBecoming: "exists == false", for: 3),
            "Екран нового перемикача побудувався наново: редагування примітки пропало"
        )
        XCTAssertEqual(field.value as? String, "Ввечері", "Введений текст примітки загубився")
    }
}
