import XCTest

/// Змах униз по вікну правила (рішення 2026-12-14). Коли у вікні правила є незбережені зміни (чернетка відрізняється
/// від тієї, з якої вікно почало, — `draft != initialDraft`, те саме, що для «Скасувати» й натискання сповіщення),
/// швидкий змах униз аркуш не закриває, а показує ту саму панель «Не зберігати», що й «Скасувати»: «Нове нагадування не
/// збережеться.» для нового правила, «Зміни в нагадуванні не збережуться.» для наявного. «Продовжити редагування»
/// лишає введене, «Не зберігати» закриває вікно без збереження. Так — і на головному вікні правила, і на екрані
/// «Повтори», і у вікні правила поверх «Новий перемикач». Без змін (зокрема, коли зміну повернули назад) змах униз
/// закриває вікно, як і раніше, без панелі.
///
/// Змах — швидкий (`.fast`) від верху аркуша на 60 % висоти екрана: без захисту він закриває аркуш правила щоразу
/// (перевірка 2026-12-14, 5 з 5; `ReminderRepeatSwipeUITests.testVerticalScrollKeepsRepeatScreen`).
final class ReminderEditorSwipeDownUITests: XCTestCase {
    /// Скільки чекати, щоб переконатися, що чогось НЕ сталося.
    private let quietPeriod: TimeInterval = 3
    private let switchName = "Газ горить"
    private let defaultRowOn = "Через 30 хв, коли увімкнено · 2 рази кожні 10 хв"
    /// Де «Зберегти» на щойно відкритому (не прокрученому) головному вікні правила.
    private var editorTopY: CGFloat?

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    // MARK: - Зі змінами змах показує панель

    /// Екран перемикача → «Додати нагадування» → «Коли вимкнено» → змах униз → вікно правила не закрилося, поверх —
    /// панель «Нове нагадування не збережеться.» → «Продовжити редагування» → панель зникла, «Коли вимкнено» вибрано,
    /// речення-підсумок те саме, що до змаху.
    @MainActor
    func testSwipeDownWithChangesShowsPanelAndKeepEditingKeepsChanges() throws {
        let app = XCUIApplication.launchedOnSwitchScreen(named: switchName)
        app.openNewReminderFromSwitchScreen()
        rememberEditorTop(in: app)
        app.selectReminderCondition("off")
        let summary = app.anyElement(AccessibilityID.reminderSummary)
        let sentence = plainText(summary.label)

        swipeDownReminderSheet(in: app)

        expectPanelAfterSwipe(DiscardPanelText.newRule, in: app)
        app.keepEditingButton(.reminder).tap()
        XCTAssertTrue(app.discardPanel(.reminder).waitForNonExistence(timeout: uiTimeout),
                      "Панель не зникла після «Продовжити редагування»")
        expectReminderEditorOpen(in: app, after: "«Продовжити редагування»")
        XCTAssertTrue(waitForSelected(app.buttons[AccessibilityID.reminderConditionOption("off")]),
                      "Після «Продовжити редагування» «Коли вимкнено» більше не вибрано")
        XCTAssertTrue(waitForPlainLabel(sentence, of: summary), "Речення: «\(elementLabel(summary))» замість «\(sentence)»")
    }

    /// Екран перемикача → «Додати нагадування» → «Коли вимкнено» → змах униз → панель → «Не зберігати» → вікно
    /// правила закрилося, видно екран перемикача, правила не з'явилося.
    @MainActor
    func testSwipeDownWithChangesDiscardClosesWithoutRule() throws {
        let app = XCUIApplication.launchedOnSwitchScreen(named: switchName)
        app.openNewReminderFromSwitchScreen()
        rememberEditorTop(in: app)
        app.selectReminderCondition("off")

        swipeDownReminderSheet(in: app)

        expectPanelAfterSwipe(DiscardPanelText.newRule, in: app)
        app.discardButton(.reminder).tap()
        expectReminderEditorClosedToSwitchScreen(in: app, after: "«Не зберігати»")
        XCTAssertEqual(app.reminderRowLabels, [], "Після «Не зберігати» з'явилося правило")
    }

    /// Екран перемикача → «Додати нагадування» → «Налаштувати повтори» → «Поки не перемкну» → змах униз по екрану
    /// «Повтори» → панель «Нове нагадування не збережеться.» → «Продовжити редагування» → екран «Повтори» на місці,
    /// «Поки не перемкну» вибрано, речення те саме.
    @MainActor
    func testSwipeDownOnRepeatScreenWithChangesShowsPanel() throws {
        let app = XCUIApplication.launchedOnSwitchScreen(named: switchName)
        app.openNewReminderFromSwitchScreen()
        app.openReminderRepeatSettings()
        let untilToggled = app.buttons[AccessibilityID.reminderRepeatCountOption("untilToggled")]
        XCTAssertTrue(untilToggled.waitForExistence(timeout: uiTimeout), "На екрані «Повтори» немає «Поки не перемкну»")
        untilToggled.tap()
        XCTAssertTrue(waitForSelected(untilToggled), "Натискання не обрало «Поки не перемкну»")
        let summary = app.anyElement(AccessibilityID.reminderRepeatSummary)
        XCTAssertTrue(summary.waitForExistence(timeout: uiTimeout), "На екрані «Повтори» немає речення-підсумку")
        let sentence = plainText(summary.label)

        swipeDownReminderSheet(in: app)

        XCTAssertTrue(app.discardPanel(.reminder).waitForExistence(timeout: uiTimeout),
                      "Змах униз по екрану «Повтори» зі зміною не показав панель «Не зберігати»: \(closedWhat(in: app))")
        // Під панеллю — екран «Повтори»: «Зберегти» головного вікна там у дереві немає, ознака відкритого вікна — сам екран.
        expectDiscardPanel(.reminder, message: DiscardPanelText.newRule, in: app, window: app.reminderRepeatScreen)
        app.keepEditingButton(.reminder).tap()
        XCTAssertTrue(app.discardPanel(.reminder).waitForNonExistence(timeout: uiTimeout),
                      "Панель не зникла після «Продовжити редагування»")
        XCTAssertTrue(stays(app.reminderRepeatScreen, withoutBecoming: "exists == false", for: quietPeriod),
                      "Після «Продовжити редагування» закрився \(closedWhat(in: app))")
        XCTAssertTrue(waitUntilHittable(app.reminderRepeatBackButton),
                      "Після «Продовжити редагування» «‹ Нагадування» не можна натиснути — аркуш не на місці?")
        XCTAssertTrue(waitForSelected(untilToggled), "Після «Продовжити редагування» «Поки не перемкну» більше не вибрано")
        XCTAssertTrue(waitForPlainLabel(sentence, of: summary), "Речення: «\(elementLabel(summary))» замість «\(sentence)»")
    }

    /// Збережене правило «Через 30 хв, коли увімкнено» → рядок → «У певний час», 22:30 на коліщатку → змах униз →
    /// панель «Зміни в нагадуванні не збережуться.» → «Продовжити редагування» → «У певний час» вибрано, на коліщатку
    /// 22:30, речення те саме, що до змаху.
    @MainActor
    func testSwipeDownEditedExistingRuleShowsEditedPanelAndKeepsChanges() throws {
        let app = XCUIApplication.launchedOnSwitchScreen(named: switchName)
        app.addReminderFromSwitchScreen()
        XCTAssertTrue(waitForCondition { app.reminderRowLabels == [self.defaultRowOn] }, "Рядки: \(app.reminderRowLabels)")
        app.openReminderRow()
        rememberEditorTop(in: app)
        let atTime = app.buttons[AccessibilityID.reminderKindOption("atTime")]
        XCTAssertTrue(atTime.waitForExistence(timeout: uiTimeout), "Немає варіанта «У певний час»")
        atTime.tap()
        XCTAssertTrue(waitForSelected(atTime), "Натискання не обрало «У певний час»")
        setTime(hour: "22", minute: "30", in: app)
        let summary = app.anyElement(AccessibilityID.reminderSummary)
        let sentence = plainText(summary.label)

        swipeDownReminderSheet(in: app)

        expectPanelAfterSwipe(DiscardPanelText.editedRule, in: app)
        app.keepEditingButton(.reminder).tap()
        XCTAssertTrue(app.discardPanel(.reminder).waitForNonExistence(timeout: uiTimeout),
                      "Панель не зникла після «Продовжити редагування»")
        XCTAssertTrue(waitForSelected(atTime), "Після «Продовжити редагування» «У певний час» більше не вибрано")
        let wheels = app.datePickers[AccessibilityID.reminderTimePicker].pickerWheels
        XCTAssertTrue(wheelValue(of: wheels.element(boundBy: 0)).contains("22"),
                      "Година після «Продовжити редагування»: «\(wheelValue(of: wheels.element(boundBy: 0)))»")
        XCTAssertTrue(wheelValue(of: wheels.element(boundBy: 1)).contains("30"),
                      "Хвилини після «Продовжити редагування»: «\(wheelValue(of: wheels.element(boundBy: 1)))»")
        XCTAssertTrue(waitForPlainLabel(sentence, of: summary), "Речення: «\(elementLabel(summary))» замість «\(sentence)»")
    }

    /// Вікно «Новий перемикач» (без чернеток) → «Додати нагадування» → «Коли вимкнено» → змах униз по вікну правила →
    /// панель правила «Нове нагадування не збережеться.», а не панель «Новий перемикач» → «Не зберігати» → вікно
    /// правила закрилося, вікно «Новий перемикач» на місці, без чернеток.
    @MainActor
    func testSwipeDownDraftEditorOverAddSwitchShowsPanelAndDiscardKeepsAddSwitch() throws {
        let app = XCUIApplication.launchedForTesting()
        app.openAddSwitchScreen()
        app.openNewReminderFromAddSwitchScreen()
        rememberEditorTop(in: app)
        app.selectReminderCondition("off")

        swipeDownReminderSheet(in: app)

        expectPanelAfterSwipe(DiscardPanelText.newRule, in: app)
        XCTAssertFalse(app.addSwitchDiscardPanel.exists, "Замість панелі правила (чи разом з нею) показано панель «Новий перемикач»")
        app.discardButton(.reminder).tap()
        XCTAssertTrue(app.buttons[AccessibilityID.reminderEditorSaveButton].waitForNonExistence(timeout: uiTimeout),
                      "«Не зберігати» не закрило вікно правила")
        XCTAssertTrue(stays(app.addSwitchNameField, withoutBecoming: "exists == false", for: quietPeriod),
                      "«Не зберігати» в панелі правила закрило й вікно «Новий перемикач»")
        XCTAssertTrue(waitUntilHittable(app.addSwitchSaveButton), "Вікно «Новий перемикач» не показано після «Не зберігати»")
        XCTAssertEqual(app.reminderRowLabels, [], "У «Новий перемикач» з'явилася чернетка після «Не зберігати»")
    }

    // MARK: - Без змін змах закриває

    /// Екран перемикача → «Додати нагадування» → нічого не змінено → змах униз → вікно правила закрилося без панелі,
    /// видно екран перемикача, правила не з'явилося.
    @MainActor
    func testSwipeDownClosesUnchangedNewRule() throws {
        let app = XCUIApplication.launchedOnSwitchScreen(named: switchName)
        app.openNewReminderFromSwitchScreen()
        rememberEditorTop(in: app)

        swipeDownReminderSheet(in: app)

        expectReminderEditorClosedToSwitchScreen(in: app, after: "Змах униз без змін")
        XCTAssertFalse(app.discardPanel(.reminder).exists, "Змах униз без змін показав панель")
        XCTAssertEqual(app.reminderRowLabels, [], "Після змаху з'явилося правило")
    }

    /// Збережене правило → рядок → «Коли вимкнено» → знову «Коли увімкнено» (зміну повернули — змін немає) → змах
    /// униз → вікно правила закрилося без панелі, рядок правила як був.
    @MainActor
    func testSwipeDownClosesExistingRuleAfterChangeReverted() throws {
        let app = XCUIApplication.launchedOnSwitchScreen(named: switchName)
        app.addReminderFromSwitchScreen()
        XCTAssertTrue(waitForCondition { app.reminderRowLabels == [self.defaultRowOn] }, "Рядки: \(app.reminderRowLabels)")
        app.openReminderRow()
        rememberEditorTop(in: app)
        app.selectReminderCondition("off")
        app.selectReminderCondition("on")

        swipeDownReminderSheet(in: app)

        expectReminderEditorClosedToSwitchScreen(in: app, after: "Змах униз після поверненої зміни")
        XCTAssertFalse(app.discardPanel(.reminder).exists, "Змах униз після поверненої зміни показав панель")
        XCTAssertEqual(app.reminderRowLabels, [defaultRowOn], "Рядок правила змінився після змаху")
    }

    // MARK: - Жест

    /// Швидкий змах униз по аркушу правила на 60 % висоти екрана — так аркуш змахують пальцем. Починається посередині
    /// ширини на висоті рядка «Скасувати» / «Зберегти» (головне вікно) чи посередині панелі навігації «Повтори», а не
    /// біля верху аркуша: змах за 6 pt від верху (y ≈ 53 на «iPhone 17e») iOS іноді сприймала як системний жест від
    /// верхнього краю — відкривався Центр сповіщень (BACKLOG «Нестабільні екранні тести: змах аркуша відкриває Центр
    /// сповіщень»). На головному вікні аркуш спершу прокручується до верху: поки шапка була всередині прокрутки, змах по
    /// прокрученому вмісту лише прокрутив би його. Із закріпленою шапкою (рішення 2026-12-15) «Зберегти» не рухається,
    /// тож прокрутка до верху нічого не робить, а змах по шапці (поза прокруткою) тягне сам аркуш — працює й так.
    @MainActor
    private func swipeDownReminderSheet(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let window = app.windows.element(boundBy: 0)
        let startY: CGFloat
        if app.reminderRepeatScreen.exists {
            let bar = app.reminderRepeatNavigationBar
            XCTAssertTrue(bar.waitForExistence(timeout: uiTimeout),
                          "На екрані «Повтори» немає панелі навігації (панелі: \(app.navigationBarsDescription))", file: file, line: line)
            startY = bar.frame.midY
        } else {
            let save = app.buttons[AccessibilityID.reminderEditorSaveButton]
            scrollReminderEditorToTop(in: app, file: file, line: line)
            XCTAssertTrue(save.isHittable, "Перед змахом «Зберегти» не видно", file: file, line: line)
            startY = app.buttons[AccessibilityID.reminderEditorCancelButton].frame.midY
        }
        let start = window.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: window.frame.midX, dy: startY))
        let end = start.withOffset(CGVector(dx: 0, dy: window.frame.height * 0.6))
        start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .fast, thenHoldForDuration: 0)
    }

    /// Прокручує головне вікно правила до самого верху, якщо його гортали: «Зберегти» має стояти там само, де одразу
    /// після відкриття (`editorTopY`). Жест — повільний з паузою в кінці по лівому полю: такий аркуш не закриває.
    @MainActor
    private func scrollReminderEditorToTop(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let save = app.buttons[AccessibilityID.reminderEditorSaveButton]
        guard let editorTopY else {
            XCTFail("Тест не запам'ятав положення «Зберегти» після відкриття вікна правила (rememberEditorTop)", file: file, line: line)
            return
        }
        let window = app.windows.element(boundBy: 0)
        // По лівому полю: повільний палець з паузою біля правого краю хапає смугу прокрутки (див. `revealInReminderSheet`).
        let x = window.frame.minX + 8
        let upper = window.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: x, dy: window.frame.height * 0.35))
        let lower = window.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: x, dy: window.frame.height * 0.7))
        for _ in 0..<6 where save.frame.minY < editorTopY - 1 {
            upper.press(forDuration: 0.05, thenDragTo: lower, withVelocity: .slow, thenHoldForDuration: 0.3)
            settle(save, file: file, line: line)
        }
        XCTAssertEqual(save.frame.minY, editorTopY, accuracy: 1, "Головне вікно правила не прокрутилося до верху", file: file, line: line)
    }

    /// Запам'ятовує, де «Зберегти», коли щойно відкрите вікно правила зупинилося (вміст не прокручено).
    @MainActor
    private func rememberEditorTop(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let save = app.buttons[AccessibilityID.reminderEditorSaveButton]
        settle(save, file: file, line: line)
        editorTopY = save.frame.minY
    }

    // MARK: - Перевірки

    /// Після змаху вікно правила не закрилося (є «Зберегти»), а поверх — панель правила з текстом `message`
    /// (`expectDiscardPanel`).
    @MainActor
    private func expectPanelAfterSwipe(_ message: String, in app: XCUIApplication,
                                       file: StaticString = #filePath, line: UInt = #line) {
        let panel = app.discardPanel(.reminder)
        let appeared = panel.waitForExistence(timeout: uiTimeout)
        XCTAssertTrue(app.buttons[AccessibilityID.reminderEditorSaveButton].exists,
                      "Змах униз закрив вікно правила зі змінами — введене загубилося", file: file, line: line)
        XCTAssertTrue(appeared, "Змах униз зі змінами не показав панель «Не зберігати» (вікно лише повернулося на місце)",
                      file: file, line: line)
        expectDiscardPanel(.reminder, message: message, in: app, file: file, line: line)
    }

    /// Що сталося після змаху на екрані «Повтори»: закрився лише «Повтори» (перехід назад), весь аркуш правила чи
    /// аркуш лишився без панелі.
    @MainActor
    private func closedWhat(in app: XCUIApplication) -> String {
        if app.reminderRepeatScreen.exists { return "екран «Повтори» лишився, але без панелі" }
        return app.buttons[AccessibilityID.reminderEditorSaveButton].exists
            ? "закрився екран «Повтори» (перехід «назад» на головне вікно правила)"
            : "закрився весь аркуш правила (видно екран перемикача)"
    }

    // MARK: - Кроки

    /// Крутить барабани коліщатка часу: перший — години, другий — хвилини.
    @MainActor
    private func setTime(hour: String, minute: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let picker = app.datePickers[AccessibilityID.reminderTimePicker]
        XCTAssertTrue(picker.waitForExistence(timeout: uiTimeout), "Немає коліщатка часу", file: file, line: line)
        app.revealInReminderSheet(picker, file: file, line: line)
        let wheels = picker.pickerWheels
        XCTAssertEqual(wheels.count, 2, "Коліщатко часу не з двох барабанів", file: file, line: line)
        wheels.element(boundBy: 0).adjust(toPickerWheelValue: hour)
        wheels.element(boundBy: 1).adjust(toPickerWheelValue: minute)
        XCTAssertTrue(wheelValue(of: wheels.element(boundBy: 0)).contains(hour),
                      "Година: «\(wheelValue(of: wheels.element(boundBy: 0)))»", file: file, line: line)
        XCTAssertTrue(wheelValue(of: wheels.element(boundBy: 1)).contains(minute),
                      "Хвилини: «\(wheelValue(of: wheels.element(boundBy: 1)))»", file: file, line: line)
    }

    @MainActor
    private func wheelValue(of wheel: XCUIElement) -> String {
        (wheel.value as? String) ?? ""
    }
}
