import XCTest

/// «Скасувати» у вікні правила (рішення 2026-12-14): коли є незбережені зміни (чернетка відрізняється від тієї, з якої
/// вікно почало, — `draft != initialDraft`, те саме, що блокує змах униз), «Скасувати» показує ту саму свою панель, що й
/// «Новий перемикач»: текст, «Продовжити редагування» першою, «Не зберігати» червоним, без системного меню
/// (`expectDiscardPanel`). «Продовжити редагування» закриває лише панель, введене на місці; «Не зберігати» закриває
/// вікно правила без збереження. Без змін (зокрема, коли зміну повернули) «Скасувати» закриває вікно одразу.
/// Вікно правила поверх «Новий перемикач» показує панель правила (`reminderDiscardPanel`), а не панель «Новий
/// перемикач», і «Не зберігати» лишає людину у «Новий перемикач» з усім, що там введено.
///
/// Текст панелі (погоджено 2026-12-14): нове правило — «Нове нагадування не збережеться.», наявне (зокрема вже додана
/// чернетка в «Новий перемикач», відкрита знову) — «Зміни в нагадуванні не збережуться.». Проганяти на «iPhone 17e» з екранною клавіатурою (див. CLAUDE.md).
final class ReminderEditorDiscardPanelUITests: XCTestCase {
    /// Скільки чекати, щоб переконатися, що чогось НЕ сталося.
    private let quietPeriod: TimeInterval = 3
    private let switchName = "Газ горить"
    private let defaultRowOn = "Через 30 хв, коли увімкнено · 2 рази кожні 10 хв"

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    // MARK: - Зі змінами — панель

    /// Нове правило → «Коли вимкнено» → «Скасувати» → панель правила → «Продовжити редагування» → панель зникла, вікно
    /// правила на місці, «Коли вимкнено» вибрано, речення те саме.
    @MainActor
    func testCancelWithChangesShowsPanelAndKeepEditingKeepsChanges() throws {
        let app = XCUIApplication.launchedOnSwitchScreen(named: switchName)
        app.openNewReminderFromSwitchScreen()
        app.selectReminderCondition("off")
        let summary = app.anyElement(AccessibilityID.reminderSummary)
        let sentence = plainText(summary.label)

        app.tapReminderEditorCancel()
        expectReminderDiscardPanel(DiscardPanelText.newRule, in: app)
        app.keepEditingButton(.reminder).tap()

        XCTAssertTrue(app.discardPanel(.reminder).waitForNonExistence(timeout: uiTimeout),
                      "Панель не зникла після «Продовжити редагування»")
        expectReminderEditorOpen(in: app, after: "«Продовжити редагування»")
        XCTAssertTrue(waitForSelected(app.buttons[AccessibilityID.reminderConditionOption("off")]),
                      "Після «Продовжити редагування» «Коли вимкнено» більше не вибрано")
        XCTAssertTrue(waitForPlainLabel(sentence, of: summary),
                      "Речення після «Продовжити редагування»: «\(elementLabel(summary))» замість «\(sentence)»")
    }

    /// Нове правило → «Коли вимкнено» → «Скасувати» → панель → «Не зберігати» → вікно правила закрилося, видно екран
    /// перемикача, правила не з'явилося.
    @MainActor
    func testCancelWithChangesDiscardClosesWithoutRule() throws {
        let app = XCUIApplication.launchedOnSwitchScreen(named: switchName)
        app.openNewReminderFromSwitchScreen()
        app.selectReminderCondition("off")

        app.tapReminderEditorCancel()
        expectReminderDiscardPanel(DiscardPanelText.newRule, in: app)
        app.discardButton(.reminder).tap()

        expectReminderEditorClosedToSwitchScreen(in: app, after: "«Не зберігати»")
        XCTAssertEqual(app.reminderRowLabels, [], "Після «Не зберігати» з'явилося правило")
    }

    /// Збережене правило «Через 30 хв, коли увімкнено» → рядок → «Коли вимкнено» → «Скасувати» → панель «Зміни в
    /// нагадуванні не збережуться.» → «Не зберігати» → вікно закрилося, рядок правила той самий.
    @MainActor
    func testCancelEditedExistingRuleDiscardKeepsRow() throws {
        let app = XCUIApplication.launchedOnSwitchScreen(named: switchName)
        app.addReminderFromSwitchScreen()
        XCTAssertTrue(waitForCondition { app.reminderRowLabels == [self.defaultRowOn] }, "Рядки: \(app.reminderRowLabels)")
        app.openReminderRow()
        app.selectReminderCondition("off")

        app.tapReminderEditorCancel()
        expectReminderDiscardPanel(DiscardPanelText.editedRule, in: app)
        app.discardButton(.reminder).tap()

        expectReminderEditorClosedToSwitchScreen(in: app, after: "«Не зберігати»")
        XCTAssertEqual(app.reminderRowLabels, [defaultRowOn], "Рядок правила змінився після «Не зберігати»")
    }

    /// Нове правило → «Налаштувати повтори» → «Поки не перемкну»: на екрані «Повтори» «Скасувати» немає (лише системна
    /// «‹ Нагадування») → назад → «Скасувати» → панель (зміна на «Повторах» — теж зміна) → «Продовжити редагування» →
    /// знову «Повтори»: «Поки не перемкну» вибрано.
    @MainActor
    func testChangeOnRepeatScreenAsksOnCancel() throws {
        let app = XCUIApplication.launchedOnSwitchScreen(named: switchName)
        app.openNewReminderFromSwitchScreen()
        app.openReminderRepeatSettings()
        let untilToggled = app.buttons[AccessibilityID.reminderRepeatCountOption("untilToggled")]
        XCTAssertTrue(untilToggled.waitForExistence(timeout: uiTimeout), "На екрані «Повтори» немає «Поки не перемкну»")
        untilToggled.tap()
        XCTAssertTrue(waitForSelected(untilToggled), "Натискання не обрало «Поки не перемкну»")
        let cancel = app.buttons[AccessibilityID.reminderEditorCancelButton]
        XCTAssertFalse(cancel.exists && cancel.isHittable, "На екрані «Повтори» видно «Скасувати» вікна правила")

        app.closeReminderRepeatSettings()
        app.tapReminderEditorCancel()
        expectReminderDiscardPanel(DiscardPanelText.newRule, in: app)
        app.keepEditingButton(.reminder).tap()
        XCTAssertTrue(app.discardPanel(.reminder).waitForNonExistence(timeout: uiTimeout),
                      "Панель не зникла після «Продовжити редагування»")
        expectReminderEditorOpen(in: app, after: "«Продовжити редагування»")

        app.openReminderRepeatSettings()
        XCTAssertTrue(waitForSelected(untilToggled), "Після «Продовжити редагування» «Поки не перемкну» більше не вибрано")
    }

    /// Нове правило → «Через»: стерли й набрали 45, клавіатура відкрита → «Скасувати» (над клавіатурою) → панель: обидві
    /// кнопки видно й можна натиснути, клавіатура їх не закриває (застосунок не зависає) → «Продовжити редагування» →
    /// «Через» — досі 45, клавіатура знову відкрита, поле «Через» у фокусі.
    @MainActor
    func testCancelWithKeyboardOpenShowsPanelButtonsAboveKeyboard() throws {
        let app = XCUIApplication.launchedOnSwitchScreen(named: switchName)
        app.openNewReminderFromSwitchScreen()
        let amount = app.textFields[AccessibilityID.reminderAmountField]
        XCTAssertTrue(amount.waitForExistence(timeout: uiTimeout), "Немає поля «Через»")
        // Біля правого краю: курсор стає в кінець тексту, тож `clearText()` стирає все.
        amount.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
        let keyboard = app.keyboards.firstMatch
        XCTAssertTrue(keyboard.waitForExistence(timeout: uiTimeout), "Поле «Через» не відкрило клавіатуру")
        amount.clearText()
        amount.typeText("45")
        XCTAssertTrue(waitForValue("45", of: amount), "У полі «Через» «\(amount.value ?? "nil")» замість 45")

        let cancel = app.buttons[AccessibilityID.reminderEditorCancelButton]
        XCTAssertTrue(waitForKeyboardSettled(before: cancel, in: app),
                      "Клавіатура не виїхала чи «Скасувати» не зупинилася перед натисканням (клавіатура \(keyboard.exists ? "\(keyboard.frame)" : "немає"), «Скасувати» \(cancel.frame))")
        XCTAssertTrue(keyboard.exists, "Клавіатура сховалася ще до «Скасувати» — тест нічого не перевірить")
        XCTAssertTrue(cancel.isHittable, "«Скасувати» не видно з відкритою клавіатурою")
        cancel.tap()

        expectReminderDiscardPanel(DiscardPanelText.newRule, in: app)
        let discard = app.discardButton(.reminder)
        let keep = app.keepEditingButton(.reminder)
        XCTAssertTrue(waitForCondition { app.discardPanelButtonsClearOfKeyboard(.reminder) },
                      "Клавіатура закриває кнопки панелі — «Продовжити редагування» \(keep.frame), «Не зберігати» \(discard.frame), клавіатура \(keyboard.exists ? "\(keyboard.frame)" : "немає")")
        XCTAssertTrue(waitUntilHittable(keep), "«Продовжити редагування» не можна натиснути")
        XCTAssertTrue(waitUntilHittable(discard), "«Не зберігати» не можна натиснути")

        keep.tap()
        XCTAssertTrue(app.discardPanel(.reminder).waitForNonExistence(timeout: uiTimeout),
                      "Панель не зникла після «Продовжити редагування»")
        expectReminderEditorOpen(in: app, after: "«Продовжити редагування»")
        XCTAssertTrue(waitForValue("45", of: amount), "Після «Продовжити редагування» «Через»: «\(amount.value ?? "nil")» замість 45")
        // Рішення 2026-12-14: «Продовжити редагування» повертає людину туди, де вона була, — клавіатура знову відкрита.
        XCTAssertTrue(waitForKeyboardBack(focusedOn: amount, in: app),
                      "Після «Продовжити редагування» клавіатура не повернулася чи поле «Через» не у фокусі")
    }

    // MARK: - Поверх «Новий перемикач»

    /// «Новий перемикач»: назва «Газ горить», одна чернетка «коли увімкнено» → «Додати нагадування» → «Коли вимкнено» →
    /// «Скасувати» → панель правила, а не панель «Новий перемикач» → «Не зберігати» → вікно правила закрилося, вікно
    /// «Новий перемикач» на місці з назвою й тією самою єдиною чернеткою, без панелі.
    @MainActor
    func testCancelOverAddSwitchShowsReminderPanelAndDiscardKeepsAddSwitch() throws {
        let app = XCUIApplication.launchedForTesting()
        app.openAddSwitchScreen()
        app.typeAddSwitchName(switchName)
        app.addDraftReminderOnAddSwitchScreen()
        XCTAssertEqual(app.reminderRowLabels, [defaultRowOn], "Чернетка у «Новий перемикач» до тесту")
        app.openNewReminderFromAddSwitchScreen()
        app.selectReminderCondition("off")

        app.tapReminderEditorCancel()
        expectReminderDiscardPanel(DiscardPanelText.newRule, in: app)
        XCTAssertFalse(app.addSwitchDiscardPanel.exists, "Замість панелі правила (чи разом з нею) показано панель «Новий перемикач»")
        app.discardButton(.reminder).tap()

        XCTAssertTrue(app.buttons[AccessibilityID.reminderEditorSaveButton].waitForNonExistence(timeout: uiTimeout),
                      "«Не зберігати» не закрило вікно правила")
        XCTAssertTrue(stays(app.addSwitchNameField, withoutBecoming: "exists == false", for: quietPeriod),
                      "«Не зберігати» в панелі правила закрило й вікно «Новий перемикач»")
        XCTAssertTrue(waitUntilHittable(app.addSwitchSaveButton), "Вікно «Новий перемикач» не показано після «Не зберігати»")
        XCTAssertEqual(app.addSwitchNameField.value as? String, switchName, "Назва у «Новий перемикач» загубилася")
        XCTAssertEqual(app.reminderRowLabels, [defaultRowOn], "Чернетки у «Новий перемикач» змінилися після «Не зберігати»")
        XCTAssertFalse(app.addSwitchDiscardPanel.exists, "Після «Не зберігати» показано панель «Новий перемикач»")
        XCTAssertFalse(app.discardPanel(.reminder).exists, "Панель правила лишилася після «Не зберігати»")
    }

    /// «Новий перемикач»: назва «Газ горить», одна чернетка «коли увімкнено» → рядок чернетки (вікно правила знову) →
    /// «Коли вимкнено» → «Скасувати» → панель правила «Зміни в нагадуванні не збережуться.», а не панель «Новий
    /// перемикач» → «Не зберігати» → вікно правила закрилося, у «Новий перемикач» назва й та сама чернетка «коли
    /// увімкнено».
    @MainActor
    func testCancelEditedDraftOverAddSwitchShowsEditedMessageAndDiscardKeepsDraft() throws {
        let app = XCUIApplication.launchedForTesting()
        app.openAddSwitchScreen()
        app.typeAddSwitchName(switchName)
        app.addDraftReminderOnAddSwitchScreen()
        XCTAssertEqual(app.reminderRowLabels, [defaultRowOn], "Чернетка у «Новий перемикач» до тесту")
        let row = app.buttons.matching(identifier: AccessibilityID.reminderRow).firstMatch
        app.revealInAddSwitchSheet(row)
        row.tap()
        XCTAssertTrue(app.buttons[AccessibilityID.reminderEditorSaveButton].waitForExistence(timeout: uiTimeout),
                      "Натискання на рядок чернетки не відкрило вікно правила")
        app.selectReminderCondition("off")

        app.tapReminderEditorCancel()
        expectReminderDiscardPanel(DiscardPanelText.editedRule, in: app)
        XCTAssertFalse(app.addSwitchDiscardPanel.exists, "Замість панелі правила (чи разом з нею) показано панель «Новий перемикач»")
        app.discardButton(.reminder).tap()

        XCTAssertTrue(app.buttons[AccessibilityID.reminderEditorSaveButton].waitForNonExistence(timeout: uiTimeout),
                      "«Не зберігати» не закрило вікно правила")
        XCTAssertTrue(stays(app.addSwitchNameField, withoutBecoming: "exists == false", for: quietPeriod),
                      "«Не зберігати» в панелі правила закрило й вікно «Новий перемикач»")
        XCTAssertTrue(waitUntilHittable(app.addSwitchSaveButton), "Вікно «Новий перемикач» не показано після «Не зберігати»")
        XCTAssertEqual(app.addSwitchNameField.value as? String, switchName, "Назва у «Новий перемикач» загубилася")
        XCTAssertEqual(app.reminderRowLabels, [defaultRowOn], "Чернетка змінилася після «Не зберігати»")
        XCTAssertFalse(app.addSwitchDiscardPanel.exists, "Після «Не зберігати» показано панель «Новий перемикач»")
    }

    /// Перемикач «Газ горить», нове правило, «Коли вимкнено» → «Скасувати» → панель → «натискання» сповіщення «Газ
    /// горить» → вікно правила й панель на місці (незбережені зміни, як у «Новий перемикач» — `tracksUnsavedChanges`)
    /// → «Продовжити редагування» → «Коли вимкнено» досі вибрано.
    @MainActor
    func testNotificationTapWithPanelOpenKeepsPanelAndEditor() throws {
        let app = XCUIApplication.launchedOnSwitchScreen(named: switchName,
                                                         arguments: [LaunchArgument.notificationTapOnActivate, switchName])
        app.openNewReminderFromSwitchScreen()
        app.selectReminderCondition("off")
        app.tapReminderEditorCancel()
        expectReminderDiscardPanel(DiscardPanelText.newRule, in: app)

        simulateNotificationTap(in: app)

        XCTAssertTrue(stays(app.discardPanel(.reminder), withoutBecoming: "exists == false", for: quietPeriod),
                      "Натискання сповіщення закрило панель «Не зберігати»")
        XCTAssertTrue(app.buttons[AccessibilityID.reminderEditorSaveButton].exists, "Натискання сповіщення закрило вікно правила")
        XCTAssertTrue(waitUntilHittable(app.keepEditingButton(.reminder)), "Після натискання сповіщення панель не можна натиснути")
        app.keepEditingButton(.reminder).tap()
        XCTAssertTrue(app.discardPanel(.reminder).waitForNonExistence(timeout: uiTimeout),
                      "Панель не зникла після «Продовжити редагування»")
        expectReminderEditorOpen(in: app, after: "«Продовжити редагування»")
        XCTAssertTrue(waitForSelected(app.buttons[AccessibilityID.reminderConditionOption("off")]),
                      "Після натискання сповіщення «Коли вимкнено» більше не вибрано")
    }

    // MARK: - Без змін — одразу закриває

    /// Нове правило, нічого не змінено → «Скасувати» → вікно закрилося одразу, панелі не було, правила не з'явилося.
    @MainActor
    func testCancelWithoutChangesClosesWithoutPanel() throws {
        let app = XCUIApplication.launchedOnSwitchScreen(named: switchName)
        app.openNewReminderFromSwitchScreen()

        app.tapReminderEditorCancel()

        expectReminderEditorClosedToSwitchScreen(in: app, after: "«Скасувати» без змін")
        XCTAssertFalse(app.discardPanel(.reminder).exists, "«Скасувати» без змін показало панель")
        XCTAssertEqual(app.reminderRowLabels, [], "Після «Скасувати» з'явилося правило")
    }

    /// Збережене правило → рядок → «Коли вимкнено» → знову «Коли увімкнено» (змін немає) → «Скасувати» → вікно
    /// закрилося одразу, без панелі, рядок той самий.
    @MainActor
    func testCancelAfterRevertedChangeClosesWithoutPanel() throws {
        let app = XCUIApplication.launchedOnSwitchScreen(named: switchName)
        app.addReminderFromSwitchScreen()
        XCTAssertTrue(waitForCondition { app.reminderRowLabels == [self.defaultRowOn] }, "Рядки: \(app.reminderRowLabels)")
        app.openReminderRow()
        app.selectReminderCondition("off")
        app.selectReminderCondition("on")

        app.tapReminderEditorCancel()

        expectReminderEditorClosedToSwitchScreen(in: app, after: "«Скасувати» після поверненої зміни")
        XCTAssertFalse(app.discardPanel(.reminder).exists, "«Скасувати» після поверненої зміни показало панель")
        XCTAssertEqual(app.reminderRowLabels, [defaultRowOn], "Рядок правила змінився")
    }

    // MARK: - Перевірки

    /// Панель правила (`DiscardPanelIDs.reminder`) — та сама, що в «Новий перемикач» (`expectDiscardPanel`), з текстом
    /// `message`: `DiscardPanelText.newRule` для нового правила, `DiscardPanelText.editedRule` для наявного.
    @MainActor
    private func expectReminderDiscardPanel(_ message: String, in app: XCUIApplication,
                                            file: StaticString = #filePath, line: UInt = #line) {
        expectDiscardPanel(.reminder, message: message, in: app, file: file, line: line)
    }
}
