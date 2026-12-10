import XCTest

/// Натискання на сповіщення нагадування відкриває екран перемикача (BACKLOG.md, «План етапу 3», пункт 1):
/// - відкрито список чи екран іншого перемикача — відкривається екран перемикача зі сповіщення;
/// - відкрите вікно без змін (щойно відкритий порожній новий перемикач, нове чи наявне правило без змін,
///   «Усі значки») — закривається, і відкривається екран перемикача;
/// - незбережені зміни (у новому перемикачі щось введено, правило змінено, назва чи примітка на екрані перемикача
///   редагується) — застосунок лишається, де був;
/// - перемикач уже видалено — відкривається список.
///
/// Справжнє сповіщення в симуляторі не натиснути, тому застосунок запускається з тестовим хуком
/// `LaunchArgument.notificationTapOnActivate` і назвою перемикача: повернення з фону — це «натискання
/// сповіщення» цього перемикача (як і насправді: натискання сповіщення виводить застосунок з фону).
final class NotificationTapUITests: XCTestCase {
    /// Перемикач, сповіщення якого «натискають».
    private let target = "Газ горить"
    /// Інший перемикач, на екрані якого стоїть застосунок.
    private let other = "Праска"
    /// Скільки чекати, щоб переконатися, що чогось НЕ сталося.
    private let quietPeriod: TimeInterval = 3

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    // MARK: - Відкриття екрана перемикача

    /// Список → «натискання» сповіщення → екран «Газ горить». Назад до списку → «натискання» того самого
    /// сповіщення ще раз → знову екран «Газ горить».
    @MainActor
    func testTapFromListOpensSwitchScreenEveryTime() throws {
        let app = launch()
        app.addSwitch(named: target)

        tapNotification(in: app)
        expectSwitchScreen(named: target, in: app)

        app.goBackToList()
        tapNotification(in: app)
        expectSwitchScreen(named: target, in: app, "після другого натискання")
    }

    /// Відкрито екран «Праска» → «натискання» сповіщення «Газ горить» → екран «Газ горить».
    @MainActor
    func testTapOnOtherSwitchScreenOpensTargetSwitch() throws {
        let app = launch()
        app.addSwitch(named: target)
        app.addSwitch(named: other)
        app.openSwitch(named: other)

        tapNotification(in: app)

        expectSwitchScreen(named: target, in: app)
    }

    // MARK: - Вікна без змін закриваються

    /// На екрані «Праска» відкрито наявне правило й нічого не змінено → «натискання» → вікно правила
    /// закрилося, відкрито екран «Газ горить».
    @MainActor
    func testTapWithUnchangedRuleEditorClosesItAndOpensSwitch() throws {
        let app = launch()
        app.addSwitch(named: target)
        app.addSwitch(named: other)
        app.openSwitch(named: other)
        addDefaultReminder(in: app)
        openReminderRow(in: app)

        tapNotification(in: app)

        XCTAssertTrue(
            app.buttons[AccessibilityID.reminderEditorSaveButton].waitForNonExistence(timeout: uiTimeout),
            "Вікно правила без змін не закрилося"
        )
        expectSwitchScreen(named: target, in: app)
    }

    /// На екрані «Праска» відкрито «Усі значки» → «натискання» → «Усі значки» закрилися, відкрито екран
    /// «Газ горить».
    @MainActor
    func testTapWithAllIconsOpenClosesItAndOpensSwitch() throws {
        let app = launch()
        app.addSwitch(named: target)
        app.addSwitch(named: other)
        app.openSwitch(named: other)
        let more = app.buttons[AccessibilityID.iconOptionMore]
        XCTAssertTrue(more.waitForExistence(timeout: uiTimeout), "Немає комірки «…»")
        more.tap()
        let anyIcon = app.buttons[AccessibilityID.allIconsOption("washer")]
        XCTAssertTrue(anyIcon.waitForExistence(timeout: uiTimeout), "«…» не відкрило «Усі значки»")

        tapNotification(in: app)

        XCTAssertTrue(anyIcon.waitForNonExistence(timeout: uiTimeout), "«Усі значки» не закрилися")
        expectSwitchScreen(named: target, in: app)
    }

    /// Щойно відкрите вікно нового перемикача, нічого не змінено (назва й примітка порожні, колір і значок за
    /// замовчуванням) → «натискання» → вікно закрилося, відкрито екран «Газ горить».
    @MainActor
    func testTapWithEmptyNewSwitchClosesItAndOpensSwitch() throws {
        let app = launch()
        app.addSwitch(named: target)
        app.addSwitchButton.tapAfterSystemBanner()
        let field = app.addSwitchNameField
        XCTAssertTrue(field.waitForExistence(timeout: uiTimeout), "Немає поля назви на екрані додавання")
        XCTAssertTrue(waitUntilHittable(app.buttons[AccessibilityID.addSwitchSaveButton]), "Екран додавання не показано повністю")

        tapNotification(in: app)

        XCTAssertTrue(field.waitForNonExistence(timeout: uiTimeout), "Порожнє вікно нового перемикача не закрилося")
        expectSwitchScreen(named: target, in: app)
    }

    /// На екрані «Праска» відкрито нове правило й нічого не змінено → «натискання» → вікно правила закрилося,
    /// відкрито екран «Газ горить», правила в «Праска» не додалося.
    @MainActor
    func testTapWithUnchangedNewRuleClosesItAndOpensSwitch() throws {
        let app = launch()
        app.addSwitch(named: target)
        app.addSwitch(named: other)
        app.openSwitch(named: other)
        openNewReminderEditor(in: app)

        tapNotification(in: app)

        XCTAssertTrue(
            app.buttons[AccessibilityID.reminderEditorSaveButton].waitForNonExistence(timeout: uiTimeout),
            "Вікно нового правила без змін не закрилося"
        )
        expectSwitchScreen(named: target, in: app)
        XCTAssertFalse(app.buttons[AccessibilityID.reminderRow].exists, "На екрані «\(target)» з'явилося правило")
    }

    // MARK: - Незбережені зміни лишаються

    /// На екрані «Праска» редагується назва: поле у фокусі, введено «Праска нова», «Готово» не натиснуто →
    /// «натискання» → поле на місці з тим самим текстом, екран «Газ горить» не відкрився.
    @MainActor
    func testTapWhileRenamingSwitchKeepsEditing() throws {
        let app = launch()
        app.addSwitch(named: target)
        app.addSwitch(named: other)
        app.openSwitch(named: other)
        let nameButton = app.buttons[AccessibilityID.switchNameButton]
        XCTAssertTrue(nameButton.waitForExistence(timeout: uiTimeout), "Немає назви на екрані перемикача")
        nameButton.tap()
        let field = app.switchNameEditField
        XCTAssertTrue(field.waitForExistence(timeout: uiTimeout), "Натискання на назву не відкрило поле редагування")
        field.clearText()
        field.typeText("Праска нова")
        XCTAssertTrue(waitForValue("Праска нова", of: field), "Назву не введено: \(field.value ?? "nil")")

        tapNotification(in: app)

        XCTAssertTrue(
            stays(field, withoutBecoming: "exists == false", for: quietPeriod),
            "Поле редагування назви закрилося"
        )
        XCTAssertEqual(field.value as? String, "Праска нова", "Введений текст назви загубився")
        XCTAssertFalse(
            app.buttons.matching(identifier: AccessibilityID.switchNameButton)
                .matching(NSPredicate(format: "label == %@", target)).firstMatch.exists,
            "Відкрився екран «\(target)», хоча назва «\(other)» редагується"
        )
    }

    /// Відкрито вікно нового перемикача з уже введеною назвою «Чайник» → «натискання» → вікно на місці,
    /// назва не загубилася, екран «Газ горить» не відкрився.
    @MainActor
    func testTapWithUnsavedNewSwitchKeepsAddScreen() throws {
        let app = launch()
        app.addSwitch(named: target)
        app.addSwitchButton.tapAfterSystemBanner()
        let field = app.addSwitchNameField
        XCTAssertTrue(field.waitForExistence(timeout: uiTimeout), "Немає поля назви на екрані додавання")
        field.tap()
        field.typeText("Чайник")
        XCTAssertTrue(waitForValue("Чайник", of: field), "Назву не введено: \(field.value ?? "nil")")

        tapNotification(in: app)

        XCTAssertTrue(
            stays(app.buttons[AccessibilityID.switchNameButton], withoutBecoming: "exists == true", for: quietPeriod),
            "Відкрився екран перемикача, хоча у вікні нового перемикача незбережена назва"
        )
        XCTAssertTrue(field.exists, "Вікно нового перемикача закрилося")
        XCTAssertEqual(field.value as? String, "Чайник", "Введена назва загубилася")
        XCTAssertTrue(app.buttons[AccessibilityID.addSwitchSaveButton].exists, "Немає кнопки «Додати» — вікно не те")
    }

    /// На екрані «Праска» в новому правилі вибрано «Завжди» (не збережено) → «натискання» → вікно правила
    /// на місці з «Завжди», екран «Газ горить» не відкрився.
    @MainActor
    func testTapWithChangedRuleKeepsRuleEditor() throws {
        let app = launch()
        app.addSwitch(named: target)
        app.addSwitch(named: other)
        app.openSwitch(named: other)
        openNewReminderEditor(in: app)
        let always = app.buttons[AccessibilityID.reminderConditionOption("always")]
        XCTAssertTrue(always.waitForExistence(timeout: uiTimeout), "Немає варіанта «Завжди»")
        always.tap()
        XCTAssertTrue(waitForSelected(always), "Натискання не обрало «Завжди»")

        tapNotification(in: app)

        XCTAssertTrue(
            stays(app.buttons[AccessibilityID.reminderEditorSaveButton], withoutBecoming: "exists == false", for: quietPeriod),
            "Вікно правила з незбереженими змінами закрилося"
        )
        XCTAssertTrue(always.isSelected, "Зміна в правилі загубилася")
        XCTAssertFalse(
            app.buttons.matching(identifier: AccessibilityID.switchNameButton)
                .matching(NSPredicate(format: "label == %@", target)).firstMatch.exists,
            "Відкрився екран «\(target)», хоча у вікні правила незбережені зміни"
        )
    }

    /// На екрані «Праска» редагується примітка: поле у фокусі, введено «Ввечері», «Готово» не натиснуто →
    /// «натискання» → поле на місці з тим самим текстом, екран «Газ горить» не відкрився.
    @MainActor
    func testTapWhileEditingNoteKeepsEditing() throws {
        let app = launch()
        app.addSwitch(named: target)
        app.addSwitch(named: other)
        app.openSwitch(named: other)
        let noteButton = app.switchNoteButton
        XCTAssertTrue(noteButton.waitForExistence(timeout: uiTimeout), "Немає примітки на екрані перемикача")
        noteButton.tap()
        let field = app.switchNoteEditField
        XCTAssertTrue(field.waitForExistence(timeout: uiTimeout), "Натискання на примітку не відкрило поле редагування")
        field.typeText("Ввечері")
        XCTAssertTrue(waitForValue("Ввечері", of: field), "Примітку не введено: \(field.value ?? "nil")")

        tapNotification(in: app)

        XCTAssertTrue(
            stays(field, withoutBecoming: "exists == false", for: quietPeriod),
            "Поле редагування примітки закрилося"
        )
        XCTAssertEqual(field.value as? String, "Ввечері", "Введений текст примітки загубився")
        XCTAssertFalse(targetSwitchScreenIsOpen(in: app), "Відкрився екран «\(target)», хоча примітка редагується")
    }

    /// У вікні нового перемикача змінено лише значок («Замок» замість «Позначка») → «натискання» → вікно на місці,
    /// «Замок» обрано, екран «Газ горить» не відкрився.
    @MainActor
    func testTapWithOnlyIconChangedInNewSwitchKeepsAddScreen() throws {
        let app = launch()
        app.addSwitch(named: target)
        openAddScreen(in: app)
        let lock = app.buttons[AccessibilityID.iconOption("lock")]
        XCTAssertTrue(waitUntilHittable(lock), "Не видно значка «Замок»")
        XCTAssertFalse(lock.isSelected, "«Замок» уже обрано — тест не перевірить зміну значка")
        lock.tap()
        XCTAssertTrue(waitForSelected(lock), "Натискання не обрало «Замок»")

        tapNotification(in: app)

        XCTAssertTrue(
            stays(app.buttons[AccessibilityID.addSwitchSaveButton], withoutBecoming: "exists == false", for: quietPeriod),
            "Вікно нового перемикача зі зміненим значком закрилося"
        )
        XCTAssertTrue(lock.isSelected, "Вибір значка загубився")
        XCTAssertFalse(targetSwitchScreenIsOpen(in: app), "Відкрився екран «\(target)», хоча значок змінено")
    }

    /// У вікні нового перемикача змінено лише колір («Корал» замість «Бурштин») → «натискання» → вікно на місці,
    /// «Корал» обрано, екран «Газ горить» не відкрився.
    @MainActor
    func testTapWithOnlyColorChangedInNewSwitchKeepsAddScreen() throws {
        let app = launch()
        app.addSwitch(named: target)
        openAddScreen(in: app)
        let coral = app.buttons[AccessibilityID.toneOption("coral")]
        XCTAssertTrue(waitUntilHittable(coral), "Не видно кольору «Корал»")
        XCTAssertFalse(coral.isSelected, "«Корал» уже обрано — тест не перевірить зміну кольору")
        coral.tap()
        XCTAssertTrue(waitForSelected(coral), "Натискання не обрало «Корал»")

        tapNotification(in: app)

        XCTAssertTrue(
            stays(app.buttons[AccessibilityID.addSwitchSaveButton], withoutBecoming: "exists == false", for: quietPeriod),
            "Вікно нового перемикача зі зміненим кольором закрилося"
        )
        XCTAssertTrue(coral.isSelected, "Вибір кольору загубився")
        XCTAssertFalse(targetSwitchScreenIsOpen(in: app), "Відкрився екран «\(target)», хоча колір змінено")
    }

    /// На екрані «Праска» відкрито наявне правило й вибрано «Завжди» (не збережено) → «натискання» → вікно правила
    /// на місці з «Завжди», екран «Газ горить» не відкрився.
    @MainActor
    func testTapWithChangedExistingRuleKeepsRuleEditor() throws {
        let app = launch()
        app.addSwitch(named: target)
        app.addSwitch(named: other)
        app.openSwitch(named: other)
        addDefaultReminder(in: app)
        openReminderRow(in: app)
        let always = app.buttons[AccessibilityID.reminderConditionOption("always")]
        XCTAssertTrue(always.waitForExistence(timeout: uiTimeout), "Немає варіанта «Завжди»")
        XCTAssertFalse(always.isSelected, "«Завжди» уже обрано — тест не перевірить зміну")
        always.tap()
        XCTAssertTrue(waitForSelected(always), "Натискання не обрало «Завжди»")

        tapNotification(in: app)

        XCTAssertTrue(
            stays(app.buttons[AccessibilityID.reminderEditorSaveButton], withoutBecoming: "exists == false", for: quietPeriod),
            "Вікно зміненого наявного правила закрилося"
        )
        XCTAssertTrue(always.isSelected, "Зміна в правилі загубилася")
        XCTAssertFalse(targetSwitchScreenIsOpen(in: app), "Відкрився екран «\(target)», хоча правило змінено")
    }

    // MARK: - Перемикача вже немає

    /// Сповіщення перемикача, якого вже немає (з такою назвою в сховищі нічого немає), а відкрито екран
    /// «Праска» → «натискання» → список.
    @MainActor
    func testTapForDeletedSwitchShowsList() throws {
        let app = launch()
        app.addSwitch(named: other)
        app.openSwitch(named: other)

        tapNotification(in: app)

        XCTAssertTrue(
            app.buttons[AccessibilityID.switchNameButton].waitForNonExistence(timeout: uiTimeout),
            "Екран перемикача не закрився"
        )
        XCTAssertTrue(waitUntilHittable(app.addSwitchButton), "Не відкрився список")
        XCTAssertTrue(app.row(named: other).exists, "У списку немає «\(other)»")
    }

    // MARK: - Допоміжне

    /// Порожнє сховище в пам'яті; повернення з фону — «натискання» сповіщення перемикача `target`.
    @MainActor
    private func launch() -> XCUIApplication {
        XCUIApplication.launchedForTesting(arguments: [LaunchArgument.notificationTapOnActivate, target])
    }

    /// «Натискання» сповіщення: застосунок іде у фон (кнопка «Додому») і повертається.
    @MainActor
    private func tapNotification(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        XCUIDevice.shared.press(.home)
        XCTAssertTrue(waitForCondition { app.state != .runningForeground }, "Застосунок не пішов у фон", file: file, line: line)
        app.activate()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: uiTimeout), "Застосунок не повернувся з фону", file: file, line: line)
    }

    /// Відкрито екран перемикача `name`: кнопка назви з його назвою видна.
    @MainActor
    private func expectSwitchScreen(named name: String, in app: XCUIApplication, _ context: String = "",
                                    file: StaticString = #filePath, line: UInt = #line) {
        let nameButton = app.buttons.matching(identifier: AccessibilityID.switchNameButton)
            .matching(NSPredicate(format: "label == %@", name)).firstMatch
        XCTAssertTrue(waitUntilHittable(nameButton), "Не відкрився екран «\(name)» \(context)", file: file, line: line)
    }

    /// Чи відкрито екран перемикача `target` (є кнопка назви з його назвою).
    @MainActor
    private func targetSwitchScreenIsOpen(in app: XCUIApplication) -> Bool {
        app.buttons.matching(identifier: AccessibilityID.switchNameButton)
            .matching(NSPredicate(format: "label == %@", target)).firstMatch.exists
    }

    /// Відкриває вікно нового перемикача «+» і чекає, поки воно покажеться повністю. Нічого не змінює.
    @MainActor
    private func openAddScreen(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(app.addSwitchButton.waitForExistence(timeout: uiTimeout), "Немає кнопки додавання", file: file, line: line)
        app.addSwitchButton.tapAfterSystemBanner(file: file, line: line)
        XCTAssertTrue(app.addSwitchNameField.waitForExistence(timeout: uiTimeout), "Немає поля назви на екрані додавання", file: file, line: line)
        XCTAssertTrue(
            waitUntilHittable(app.buttons[AccessibilityID.addSwitchSaveButton]),
            "Екран додавання не показано повністю", file: file, line: line
        )
    }

    /// Прокручує екран перемикача, доки елемент не стане доступним для натискання.
    @MainActor
    private func revealOnSwitchScreen(_ element: XCUIElement, in app: XCUIApplication,
                                      file: StaticString = #filePath, line: UInt = #line) {
        for _ in 0..<5 where !element.isHittable {
            app.scrollSwitchScreenUpAboveKeyboard(file: file, line: line)
        }
        XCTAssertTrue(element.isHittable, "Елемент «\(element.label)» не видно навіть після прокрутки", file: file, line: line)
    }

    @MainActor
    private func openNewReminderEditor(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let add = app.buttons[AccessibilityID.addReminderButton]
        XCTAssertTrue(add.waitForExistence(timeout: uiTimeout), "Немає кнопки «Додати нагадування»", file: file, line: line)
        revealOnSwitchScreen(add, in: app, file: file, line: line)
        add.tap()
        XCTAssertTrue(
            app.buttons[AccessibilityID.reminderEditorSaveButton].waitForExistence(timeout: uiTimeout),
            "Вікно правила не відкрилося", file: file, line: line
        )
    }

    /// Правило з типовими значеннями: «Додати нагадування» → «Зберегти» → рядок правила.
    @MainActor
    private func addDefaultReminder(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        openNewReminderEditor(in: app, file: file, line: line)
        let save = app.buttons[AccessibilityID.reminderEditorSaveButton]
        if !save.isHittable {
            app.revealInReminderSheet(save, file: file, line: line)
        }
        save.tap()
        XCTAssertTrue(save.waitForNonExistence(timeout: uiTimeout), "Вікно правила не закрилося після «Зберегти»", file: file, line: line)
        XCTAssertTrue(
            app.buttons[AccessibilityID.reminderRow].waitForExistence(timeout: uiTimeout),
            "Рядок нового правила не з'явився", file: file, line: line
        )
    }

    @MainActor
    private func openReminderRow(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let row = app.buttons[AccessibilityID.reminderRow].firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: uiTimeout), "Немає рядка правила", file: file, line: line)
        revealOnSwitchScreen(row, in: app, file: file, line: line)
        row.tap()
        XCTAssertTrue(
            app.buttons[AccessibilityID.reminderEditorSaveButton].waitForExistence(timeout: uiTimeout),
            "Натискання на рядок не відкрило вікно правила", file: file, line: line
        )
    }
}
