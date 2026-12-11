import XCTest

/// Підказка, що сповіщення треба затиснути, щоб побачити кнопки (етап 3, гілка «Дозвіл і підказки», BACKLOG.md —
/// «Погоджено 2026-12-11», Б + А; лише коли дозвіл є):
/// - А: постійний рядок у вікні правила під прикладом сповіщення: «Затисніть сповіщення, щоб побачити кнопки
///   «Перемкнути» і «Нагадати через 10 хв».» — N з правила (інтервал повторів або 15 хв);
/// - Б: разова картка на екрані перемикача під правилами: «Перемикайте просто зі сповіщення» / «Затисніть
///   сповіщення — з'являться кнопки «Перемкнути» і «Нагадати через N».» / «Зрозуміло». Зникає назавжди після
///   «Зрозуміло» (і після першого натискання кнопки в сповіщенні — це модульні `NotificationHintsServiceTests`).
/// Без дозволу підказок немає — перевіряє `NotificationPermissionUITests`.
final class NotificationActionsHintUITests: XCTestCase {
    /// Скільки чекати, щоб переконатися, що чогось НЕ сталося.
    private let quietPeriod: TimeInterval = 3
    private let switchName = "Газ горить"

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func cardMessage(_ snooze: String) -> String {
        "Затисніть сповіщення — з'являться кнопки «Перемкнути» і «Нагадати через \(snooze)»."
    }

    private func hintLine(_ snooze: String) -> String {
        "Затисніть сповіщення, щоб побачити кнопки «Перемкнути» і «Нагадати через \(snooze)»."
    }

    // MARK: - Разова картка

    /// З дозволом: без правил картки немає → перше правило (повтор кожні 10 хв) → під правилами картка
    /// «Перемикайте просто зі сповіщення» з «Нагадати через 10 хв» і «Зрозуміло» → «Зрозуміло» → картка зникла →
    /// ще одне правило → картка не повертається.
    @MainActor
    func testHintCardAfterFirstRuleAndGotItHidesItForGood() throws {
        let app = XCUIApplication.launchedForTesting(arguments: [LaunchArgument.notificationsAllowed])
        app.addSwitch(named: switchName)
        app.openSwitch(named: switchName)
        XCTAssertTrue(stays(app.notificationActionsHintCard, withoutBecoming: "exists == true", for: quietPeriod),
                      "Підказка про кнопки на екрані перемикача без правил")

        app.addReminderFromSwitchScreen()

        let card = app.notificationActionsHintCard
        XCTAssertTrue(card.waitForExistence(timeout: uiTimeout), "Після першого правила немає підказки про кнопки")
        let title = app.anyElement(AccessibilityID.notificationActionsHintTitle)
        XCTAssertTrue(title.exists, "На підказці немає заголовка")
        XCTAssertEqual(plainText(title.label), "Перемикайте просто зі сповіщення")
        let message = app.anyElement(AccessibilityID.notificationActionsHintMessage)
        XCTAssertTrue(message.exists, "На підказці немає тексту")
        XCTAssertEqual(plainText(message.label), cardMessage("10 хв"))
        let row = app.buttons.matching(identifier: AccessibilityID.reminderRow).element(boundBy: 0)
        XCTAssertGreaterThanOrEqual(card.frame.minY + layoutTolerance, row.frame.maxY, "Підказка не під правилами")

        let gotIt = app.buttons[AccessibilityID.notificationActionsHintDismissButton]
        XCTAssertTrue(gotIt.exists, "На підказці немає «Зрозуміло»")
        XCTAssertEqual(plainText(gotIt.label), "Зрозуміло")
        app.showOnSwitchScreen(gotIt)
        gotIt.tap()
        XCTAssertTrue(card.waitForNonExistence(timeout: uiTimeout), "Після «Зрозуміло» підказка лишилася")

        app.addReminderFromSwitchScreen(condition: "off")
        XCTAssertTrue(stays(app.notificationActionsHintCard, withoutBecoming: "exists == true", for: quietPeriod),
                      "Після «Зрозуміло» підказка повернулася з новим правилом")
    }

    /// З дозволом: перше правило без повтору → у підказці «Нагадати через 15 хв» (N — з правила, а не стале).
    @MainActor
    func testHintCardNamesSnoozeOfRuleWithoutRepeats() throws {
        let app = XCUIApplication.launchedForTesting(arguments: [LaunchArgument.notificationsAllowed])
        app.addSwitch(named: switchName)
        app.openSwitch(named: switchName)
        app.openNewReminderFromSwitchScreen()
        turnRepeatOff(in: app)
        app.saveOpenReminder()

        let message = app.anyElement(AccessibilityID.notificationActionsHintMessage)
        XCTAssertTrue(message.waitForExistence(timeout: uiTimeout), "Після першого правила немає підказки про кнопки")
        XCTAssertEqual(plainText(message.label), cardMessage("15 хв"))
    }

    /// З дозволом: перше правило без повтору («15 хв») → друге з повтором кожні 10 хв → у підказці й далі
    /// «Нагадати через 15 хв»: N — з правила, створеного першим, а не з останнього.
    @MainActor
    func testHintCardKeepsSnoozeOfFirstRuleAfterSecondRule() throws {
        let app = XCUIApplication.launchedForTesting(arguments: [LaunchArgument.notificationsAllowed])
        app.addSwitch(named: switchName)
        app.openSwitch(named: switchName)
        app.openNewReminderFromSwitchScreen()
        turnRepeatOff(in: app)
        app.saveOpenReminder()

        let message = app.anyElement(AccessibilityID.notificationActionsHintMessage)
        XCTAssertTrue(message.waitForExistence(timeout: uiTimeout), "Після першого правила немає підказки про кнопки")
        XCTAssertTrue(waitForPlainLabel(cardMessage("15 хв"), of: message), "Після першого правила: «\(plainText(message.label))»")

        app.addReminderFromSwitchScreen(condition: "off")
        XCTAssertTrue(app.reminderRowLabels.contains { $0.contains("кожні 10 хв") },
                      "Друге правило не з повтором кожні 10 хв: \(app.reminderRowLabels)")
        XCTAssertTrue(message.exists, "Після другого правила зникла підказка про кнопки")
        XCTAssertTrue(stays(message, withoutBecoming: "label CONTAINS 'через 10'", for: quietPeriod),
                      "Після другого правила підказка взяла N з нього: «\(plainText(message.label))»")
        XCTAssertEqual(plainText(message.label), cardMessage("15 хв"))
    }

    // MARK: - Рядок у вікні правила

    /// З дозволом: нове правило → під прикладом сповіщення рядок «Затисніть сповіщення, щоб побачити кнопки
    /// «Перемкнути» і «Нагадати через 10 хв».» → вимкнути «Повторювати» → «… через 15 хв».
    @MainActor
    func testEditorHintLineFollowsRuleSnooze() throws {
        let app = XCUIApplication.launchedForTesting(arguments: [LaunchArgument.notificationsAllowed])
        app.addSwitch(named: switchName)
        app.openSwitch(named: switchName)
        app.openNewReminderFromSwitchScreen()

        let line = app.anyElement(AccessibilityID.reminderActionsHint)
        XCTAssertTrue(line.waitForExistence(timeout: uiTimeout), "У вікні правила немає рядка-підказки про кнопки")
        XCTAssertTrue(waitForPlainLabel(hintLine("10 хв"), of: line), "Рядок-підказка: «\(plainText(line.label))»")
        let preview = app.anyElement(AccessibilityID.reminderNotificationPreview)
        XCTAssertTrue(preview.exists, "Немає прикладу сповіщення")
        XCTAssertGreaterThanOrEqual(line.frame.minY + layoutTolerance, preview.frame.maxY, "Рядок-підказка не під прикладом сповіщення")

        turnRepeatOff(in: app)
        XCTAssertTrue(waitForPlainLabel(hintLine("15 хв"), of: line), "Без повтору рядок-підказка: «\(plainText(line.label))»")
    }

    /// З дозволом: нове правило → «Через» порожнє (некоректне) → зникає приклад сповіщення, а з ним і
    /// рядок-підказка → «Через» 45 → обидва повертаються, рядок знову «… через 10 хв».
    @MainActor
    func testEditorHintLineHidesWithPreviewWhenAmountInvalid() throws {
        let app = XCUIApplication.launchedForTesting(arguments: [LaunchArgument.notificationsAllowed])
        app.addSwitch(named: switchName)
        app.openSwitch(named: switchName)
        app.openNewReminderFromSwitchScreen()

        let line = app.anyElement(AccessibilityID.reminderActionsHint)
        let preview = app.anyElement(AccessibilityID.reminderNotificationPreview)
        XCTAssertTrue(line.waitForExistence(timeout: uiTimeout), "У вікні правила немає рядка-підказки про кнопки")
        XCTAssertTrue(preview.exists, "Немає прикладу сповіщення")

        replaceAmount(with: "", in: app)
        XCTAssertTrue(preview.waitForNonExistence(timeout: uiTimeout), "З порожнім «Через» лишився приклад сповіщення")
        XCTAssertTrue(line.waitForNonExistence(timeout: uiTimeout),
                      "З порожнім «Через» лишився рядок-підказка: «\(plainText(line.label))»")

        replaceAmount(with: "45", in: app)
        XCTAssertTrue(preview.waitForExistence(timeout: uiTimeout), "Після «Через» 45 немає прикладу сповіщення")
        XCTAssertTrue(line.waitForExistence(timeout: uiTimeout), "Після «Через» 45 немає рядка-підказки")
        XCTAssertTrue(waitForPlainLabel(hintLine("10 хв"), of: line), "Після «Через» 45 рядок-підказка: «\(plainText(line.label))»")
    }

    // MARK: - Кроки

    @MainActor
    private func turnRepeatOff(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let toggle = app.switches[AccessibilityID.reminderRepeatToggle]
        XCTAssertTrue(toggle.waitForExistence(timeout: uiTimeout), "Немає перемикача «Повторювати»", file: file, line: line)
        if !toggle.isHittable {
            app.revealInReminderSheet(toggle, file: file, line: line)
        }
        toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)).tap()
        XCTAssertTrue(waitForValue("0", of: toggle), "«Повторювати» не вимкнулося", file: file, line: line)
    }

    /// Стирає число в полі «Через» і вводить `text` з екранної числової клавіатури (порожнє — лише стирає), потім
    /// ховає клавіатуру кнопкою «Готово» над нею.
    @MainActor
    private func replaceAmount(with text: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let field = app.textFields[AccessibilityID.reminderAmountField]
        XCTAssertTrue(field.waitForExistence(timeout: uiTimeout), "Немає поля «Через»", file: file, line: line)
        app.revealInReminderSheet(field, file: file, line: line)
        // Біля правого краю: курсор стає в кінець тексту, тож `clearText()` стирає все.
        field.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: uiTimeout), "Клавіатура не відкрилася", file: file, line: line)
        field.clearText()
        if text.isEmpty {
            XCTAssertTrue(waitForEmptyValue(of: field), "Поле «Через» не спорожніло: «\(field.value ?? "nil")»", file: file, line: line)
        } else {
            field.typeText(text)
            XCTAssertTrue(waitForValue(text, of: field), "У полі «Через» «\(field.value ?? "nil")» замість «\(text)»", file: file, line: line)
        }
        let done = app.buttons[AccessibilityID.reminderAmountDoneButton]
        XCTAssertTrue(done.waitForExistence(timeout: uiTimeout), "Немає «Готово» над клавіатурою", file: file, line: line)
        done.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: uiTimeout), "Клавіатура не сховалася після «Готово»", file: file, line: line)
    }
}
