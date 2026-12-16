import XCTest

/// «Видалити перемикач» на екрані перемикача, поки редагується назва чи примітка й відкрита екранна клавіатура
/// (BACKLOG «Зняття фокуса разом із показом аркуша підвішує застосунок»). Кнопка в одній дії завершує редагування
/// (`finishEditing()` зберігає набране й скидає прапорці редагування й фокуса) і показує вікно підтвердження. Поле, що
/// віддає фокус у тому самому оновленні, де показується аркуш, підвішувало застосунок (вікно «Новий перемикач»,
/// 2026-12-12). Тут інакше: скинутий прапорець редагування прибирає поле з ієрархії в тому самому оновленні, де
/// з'являється `.alert`, тож відкладеного `resignFirstResponder` (як у вікні «Новий перемикач») ці тести не
/// перевіряють. Вони охороняють від регресії: якщо поле лишатиметься на екрані під вікном підтвердження чи кнопка
/// почне показувати аркуш, зависання чи загублене набране тест помітить. Що набране збережено, видно із заголовка
/// вікна: «Видалити «<назва>»?» — з дописаною назвою.
///
/// Людина пальцем до кнопки з відкритою клавіатурою не дійде (прокрутка жестом ховає клавіатуру), а з VoiceOver —
/// дійде: фокус VoiceOver прокручує екран без жесту. Так само прокручує й XCUITest: `tap()` кнопки, якої не видно,
/// спершу прокручує до неї дією доступності, і клавіатура лишається відкритою до самого натискання.
///
/// Проганяти на «iPhone 17e» з екранною клавіатурою (див. CLAUDE.md).
final class SwitchScreenDeletionKeyboardUITests: XCTestCase {
    private let switchName = "Газ горить"

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    /// Назва → поле, клавіатура відкрита, дописали текст → «Видалити перемикач» → вікно підтвердження → «Видалити» →
    /// список без перемикача.
    @MainActor
    func testDeleteWhileEditingNameWithKeyboardOpen() throws {
        let app = launchOnSwitchScreen()
        let nameButton = app.buttons[AccessibilityID.switchNameButton]
        nameButton.tap()
        let field = app.switchNameEditField
        XCTAssertTrue(field.waitForExistence(timeout: uiTimeout), "Натискання на назву не відкрило поле редагування")
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: uiTimeout), "Поле назви не відкрило клавіатуру")
        field.typeText(" на кухні")
        XCTAssertTrue(waitForValue("\(switchName) на кухні", of: field),
                      "У полі назви «\(field.value as? String ?? "nil")» замість «\(switchName) на кухні»")

        expectDeletionWorksWithKeyboardOpen(in: app, editField: field, what: "назва",
                                            alertTitle: "Видалити «\(switchName) на кухні»?")
    }

    /// «Додати примітку» → поле, клавіатура відкрита, набрали текст → «Видалити перемикач» → вікно підтвердження →
    /// «Видалити» → список без перемикача.
    @MainActor
    func testDeleteWhileEditingNoteWithKeyboardOpen() throws {
        let app = launchOnSwitchScreen()
        let noteButton = app.switchNoteButton
        XCTAssertTrue(noteButton.waitForExistence(timeout: uiTimeout), "Немає «Додати примітку» на екрані перемикача")
        noteButton.tap()
        let field = app.switchNoteEditField
        XCTAssertTrue(field.waitForExistence(timeout: uiTimeout), "Натискання на «Додати примітку» не відкрило поле")
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: uiTimeout), "Поле примітки не відкрило клавіатуру")
        field.typeText("Перевірити")
        XCTAssertTrue(waitForValue("Перевірити", of: field),
                      "У полі примітки «\(field.value as? String ?? "nil")» замість «Перевірити»")

        expectDeletionWorksWithKeyboardOpen(in: app, editField: field, what: "примітка",
                                            alertTitle: "Видалити «\(switchName)»?")
    }

    // MARK: - Кроки

    /// Запускає застосунок, додає два перемикачі (щоб після видалення лишився список, а не порожній стан) і відкриває
    /// екран «Газ горить».
    @MainActor
    private func launchOnSwitchScreen() -> XCUIApplication {
        let app = XCUIApplication.launchedForTesting()
        app.addSwitch(named: "Двері зачинені")
        app.addSwitch(named: switchName)
        app.openSwitch(named: switchName)
        return app
    }

    /// Клавіатура відкрита й поле `editField` на місці → «Видалити перемикач» (XCUITest прокручує до кнопки без жесту) →
    /// вікно підтвердження із заголовком `alertTitle` і «Видалити» → «Видалити» → екран закрився, у списку лише
    /// «Двері зачинені».
    /// Зависання головного потоку XCUITest показує як «Timed out while evaluating UI query» — тест падає.
    @MainActor
    private func expectDeletionWorksWithKeyboardOpen(in app: XCUIApplication, editField: XCUIElement, what: String,
                                                     alertTitle: String,
                                                     file: StaticString = #filePath, line: UInt = #line) {
        let delete = app.buttons[AccessibilityID.deleteSwitchButton]
        XCTAssertTrue(delete.waitForExistence(timeout: uiTimeout), "Немає кнопки «Видалити перемикач»", file: file, line: line)
        XCTAssertTrue(app.keyboards.firstMatch.exists, "\(what): клавіатура сховалася ще до «Видалити перемикач» — тест нічого не перевірить",
                      file: file, line: line)
        XCTAssertTrue(editField.exists, "\(what): поле редагування закрилося ще до «Видалити перемикач»", file: file, line: line)
        delete.tap()

        let alert = app.alerts.firstMatch
        XCTAssertTrue(alert.waitForExistence(timeout: uiTimeout),
                      "\(what): після «Видалити перемикач» з відкритою клавіатурою не з'явилося вікно підтвердження",
                      file: file, line: line)
        XCTAssertTrue(waitForCondition { alert.staticTexts.matching(NSPredicate(format: "label == %@", alertTitle)).count > 0 },
                      "\(what): заголовок вікна підтвердження не «\(alertTitle)» (написи: \(alert.staticTexts.allElementsBoundByIndex.map(\.label)))",
                      file: file, line: line)
        let confirm = alert.buttons["Видалити"]
        XCTAssertTrue(confirm.waitForExistence(timeout: uiTimeout), "\(what): у вікні підтвердження немає «Видалити»", file: file, line: line)
        XCTAssertFalse(editField.exists, "\(what): поле редагування лишилося відкритим під вікном підтвердження", file: file, line: line)
        confirm.tap()

        XCTAssertTrue(alert.waitForNonExistence(timeout: uiTimeout), "\(what): вікно підтвердження не зникло після «Видалити»",
                      file: file, line: line)
        XCTAssertTrue(app.buttons[AccessibilityID.switchNameButton].waitForNonExistence(timeout: uiTimeout),
                      "\(what): після «Видалити» екран перемикача не закрився", file: file, line: line)
        XCTAssertTrue(waitUntilHittable(app.addSwitchButton), "\(what): після «Видалити» не видно списку", file: file, line: line)
        XCTAssertTrue(app.row(named: "Двері зачинені").waitForExistence(timeout: uiTimeout),
                      "\(what): інший перемикач зник зі списку", file: file, line: line)
        XCTAssertEqual(app.cells.count, 1, "\(what): у списку має лишитися один перемикач", file: file, line: line)
    }
}
