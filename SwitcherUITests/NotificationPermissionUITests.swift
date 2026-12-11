import XCTest

/// «Сповіщення вимкнено» (етап 3, гілка «Дозвіл і підказки», BACKLOG.md — «Погоджено 2026-12-11», варіант Б):
/// - головний: картка першим рядком списку, лише якщо хоч в одного перемикача є правило: «Нагадування не прийдуть» /
///   «Сповіщення для Switcher вимкнено в Параметрах.» / «Відкрити Параметри» · «Не зараз». «Не зараз» ховає її лише
///   на головному, доки не збережуть нове правило;
/// - екран перемикача з правилами: та сама картка над правилами без «Не зараз»; під кожним правилом «Не прийде»
///   (і для VoiceOver — у мітці рядка); старого напису під карткою правил немає;
/// - вікно правила: смужка над реченням-підсумком і «Відкрити Параметри»; правило зберігається й без дозволу.
/// Дозвіл задається аргументом запуску (`-UITestingNotificationsDenied`), центр сповіщень — у пам'яті.
/// Які умови показу й «Не зараз» між запусками — у модульних `NotificationHintsTests`.
final class NotificationPermissionUITests: XCTestCase {
    /// Скільки чекати, щоб переконатися, що чогось НЕ сталося.
    private let quietPeriod: TimeInterval = 3
    private let switchName = "Газ горить"
    private let defaultRowOn = "Через 30 хв, коли увімкнено · 2 рази кожні 10 хв"
    private let defaultRowOff = "Через 30 хв, коли вимкнено · 2 рази кожні 10 хв"
    private let cardTitle = "Нагадування не прийдуть"
    private let cardMessage = "Сповіщення для Switcher вимкнено в Параметрах."
    private let editorNotice = "Нагадування збережеться, але не прийде, доки сповіщення для Switcher вимкнено."
    private let notDelivered = "Не прийде"

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    // MARK: - Головний

    /// Без дозволу: перемикач без правил — картки на головному немає → правило на екрані перемикача → назад:
    /// картка першим рядком (над рядком перемикача) з текстами й кнопками «Відкрити Параметри» і «Не зараз» →
    /// «Не зараз» → картка зникла, рядок перемикача на місці → на екрані перемикача картка лишилася (без «Не зараз»)
    /// → нове правило → назад → картка знову на головному.
    @MainActor
    func testMainScreenCardNotNowHidesItUntilNewRule() throws {
        let app = XCUIApplication.launchedForTesting(arguments: [LaunchArgument.notificationsDenied])
        app.addSwitch(named: switchName)
        XCTAssertTrue(stays(app.notificationsDisabledCard, withoutBecoming: "exists == true", for: quietPeriod),
                      "Картка «Сповіщення вимкнено» на головному, хоча правил немає")

        app.openSwitch(named: switchName)
        app.addReminderFromSwitchScreen()
        app.goBackToList()

        let card = app.notificationsDisabledCard
        XCTAssertTrue(card.waitForExistence(timeout: uiTimeout), "Немає картки «Сповіщення вимкнено» на головному")
        expectCardTexts(in: app)
        let settings = app.buttons[AccessibilityID.notificationsDisabledCardSettingsButton]
        XCTAssertTrue(settings.exists, "На картці немає «Відкрити Параметри»")
        XCTAssertEqual(plainText(settings.label), "Відкрити Параметри")
        let notNow = app.buttons[AccessibilityID.notificationsDisabledCardNotNowButton]
        XCTAssertTrue(notNow.exists, "На картці головного немає «Не зараз»")
        XCTAssertEqual(plainText(notNow.label), "Не зараз")
        let row = app.row(named: switchName)
        XCTAssertTrue(row.exists, "Немає рядка перемикача")
        XCTAssertLessThan(card.frame.minY, row.frame.minY, "Картка не першим рядком — нижче за рядок перемикача")

        XCTAssertTrue(waitUntilHittable(notNow), "«Не зараз» не можна натиснути")
        notNow.tap()
        XCTAssertTrue(card.waitForNonExistence(timeout: uiTimeout), "Після «Не зараз» картка лишилася на головному")
        XCTAssertTrue(row.exists, "Після «Не зараз» зник рядок перемикача")

        app.openSwitch(named: switchName)
        XCTAssertTrue(app.notificationsDisabledCard.waitForExistence(timeout: uiTimeout),
                      "Після «Не зараз» на головному картка зникла й з екрана перемикача")
        XCTAssertFalse(app.buttons[AccessibilityID.notificationsDisabledCardNotNowButton].exists,
                       "На екрані перемикача є «Не зараз»")

        app.addReminderFromSwitchScreen(condition: "off")
        app.goBackToList()
        XCTAssertTrue(app.notificationsDisabledCard.waitForExistence(timeout: uiTimeout),
                      "Після нового правила картка не повернулася на головний")
    }

    /// Без дозволу: правило → назад → «Не зараз» → зміна наявного правила (не нове) і «Зберегти» → назад:
    /// картки на головному так і немає.
    @MainActor
    func testEditingExistingRuleKeepsMainCardHidden() throws {
        let app = XCUIApplication.launchedForTesting(arguments: [LaunchArgument.notificationsDenied])
        app.addSwitch(named: switchName)
        app.openSwitch(named: switchName)
        app.addReminderFromSwitchScreen()
        app.goBackToList()

        let notNow = app.buttons[AccessibilityID.notificationsDisabledCardNotNowButton]
        XCTAssertTrue(waitUntilHittable(notNow), "Немає «Не зараз» на головному")
        notNow.tap()
        XCTAssertTrue(app.notificationsDisabledCard.waitForNonExistence(timeout: uiTimeout), "Після «Не зараз» картка лишилася")

        app.openSwitch(named: switchName)
        app.openReminderRow()
        app.selectReminderCondition("off")
        app.saveOpenReminder()
        XCTAssertTrue(waitForCondition { app.reminderRowLabels.count == 1 && app.reminderRowLabels[0].hasPrefix(self.defaultRowOff) },
                      "Правило не змінилося: \(app.reminderRowLabels)")
        app.goBackToList()

        XCTAssertTrue(stays(app.notificationsDisabledCard, withoutBecoming: "exists == true", for: quietPeriod),
                      "Зміна наявного правила повернула картку, хоча «Не зараз» діє до нового правила")
    }

    // MARK: - Екран перемикача

    /// Без дозволу: на екрані перемикача без правил картки немає → два правила → картка над правилами з текстами
    /// й «Відкрити Параметри», без «Не зараз»; під кожним правилом «Не прийде» (у мітці рядка для VoiceOver — після
    /// тексту правила); старого напису «Сповіщення вимкнено» під карткою правил немає; підказки про кнопки
    /// сповіщення теж немає — без дозволу вона ні до чого.
    @MainActor
    func testSwitchScreenShowsCardAndNotDeliveredUnderEachRule() throws {
        let app = XCUIApplication.launchedForTesting(arguments: [LaunchArgument.notificationsDenied])
        app.addSwitch(named: switchName)
        app.openSwitch(named: switchName)
        XCTAssertTrue(stays(app.notificationsDisabledCard, withoutBecoming: "exists == true", for: quietPeriod),
                      "Картка «Сповіщення вимкнено» на екрані перемикача без правил")

        app.addReminderFromSwitchScreen()
        app.addReminderFromSwitchScreen(condition: "off")

        let card = app.notificationsDisabledCard
        XCTAssertTrue(card.waitForExistence(timeout: uiTimeout), "Немає картки «Сповіщення вимкнено» на екрані перемикача")
        expectCardTexts(in: app)
        let settings = app.buttons[AccessibilityID.notificationsDisabledCardSettingsButton]
        XCTAssertTrue(settings.exists, "На картці немає «Відкрити Параметри»")
        XCTAssertEqual(plainText(settings.label), "Відкрити Параметри")
        XCTAssertFalse(app.buttons[AccessibilityID.notificationsDisabledCardNotNowButton].exists, "На екрані перемикача є «Не зараз»")
        let firstRow = app.buttons.matching(identifier: AccessibilityID.reminderRow).element(boundBy: 0)
        XCTAssertLessThanOrEqual(card.frame.maxY, firstRow.frame.minY + layoutTolerance, "Картка не над правилами")

        let labels = app.reminderRowLabels
        XCTAssertEqual(labels.count, 2, "Рядки: \(labels)")
        for (label, summary) in zip(labels, [defaultRowOn, defaultRowOff]) {
            XCTAssertTrue(label.hasPrefix(summary), "Мітка рядка не починається з тексту правила: «\(label)»")
            XCTAssertTrue(label.dropFirst(summary.count).contains(notDelivered), "У мітці рядка немає «Не прийде»: «\(label)»")
        }

        XCTAssertFalse(app.anyElement(AccessibilityID.notificationsDisabledNotice).exists, "Лишився старий напис «Сповіщення вимкнено»")
        XCTAssertFalse(app.buttons[AccessibilityID.openNotificationSettingsButton].exists, "Лишилася стара кнопка «Відкрити Параметри»")
        XCTAssertFalse(app.notificationActionsHintCard.exists, "Без дозволу показано підказку про кнопки сповіщення")
    }

    // MARK: - Вікно правила

    /// Без дозволу: нове правило → над реченням-підсумком смужка «Нагадування збережеться, але не прийде…» з кнопкою
    /// «Відкрити Параметри»; рядка-підказки про кнопки сповіщення немає.
    @MainActor
    func testEditorShowsDisabledStripAboveSummary() throws {
        let app = XCUIApplication.launchedForTesting(arguments: [LaunchArgument.notificationsDenied])
        app.addSwitch(named: switchName)
        app.openSwitch(named: switchName)
        app.openNewReminderFromSwitchScreen()

        let notice = app.anyElement(AccessibilityID.reminderEditorDisabledNotice)
        XCTAssertTrue(notice.waitForExistence(timeout: uiTimeout), "У вікні правила немає смужки про вимкнені сповіщення")
        XCTAssertEqual(plainText(notice.label), editorNotice)
        let settings = app.buttons[AccessibilityID.reminderEditorSettingsButton]
        XCTAssertTrue(settings.exists, "У смужці немає «Відкрити Параметри»")
        XCTAssertEqual(plainText(settings.label), "Відкрити Параметри")
        XCTAssertTrue(settings.isHittable, "«Відкрити Параметри» у смужці не можна натиснути")
        let summary = app.anyElement(AccessibilityID.reminderSummary)
        XCTAssertTrue(summary.exists, "Немає речення-підсумку")
        XCTAssertLessThanOrEqual(notice.frame.maxY, summary.frame.minY + layoutTolerance, "Смужка не над реченням-підсумком")
        XCTAssertLessThanOrEqual(settings.frame.maxY, summary.frame.minY + layoutTolerance, "«Відкрити Параметри» не над реченням-підсумком")

        XCTAssertFalse(app.anyElement(AccessibilityID.reminderActionsHint).exists,
                       "Без дозволу у вікні правила показано підказку про кнопки сповіщення")
    }

    /// Без дозволу: нове правило зберігається (рядок з'являється, з «Не прийде») → у вікні збереженого правила смужка
    /// теж є.
    @MainActor
    func testRuleSavesWithoutPermission() throws {
        let app = XCUIApplication.launchedForTesting(arguments: [LaunchArgument.notificationsDenied])
        app.addSwitch(named: switchName)
        app.openSwitch(named: switchName)
        app.openNewReminderFromSwitchScreen()
        app.saveOpenReminder()

        XCTAssertTrue(waitForCondition { app.reminderRowLabels.count == 1 }, "Правило без дозволу не збереглося: \(app.reminderRowLabels)")
        let label = app.reminderRowLabels[0]
        XCTAssertTrue(label.hasPrefix(defaultRowOn) && label.contains(notDelivered), "Рядок збереженого правила: «\(label)»")

        app.openReminderRow()
        XCTAssertTrue(app.anyElement(AccessibilityID.reminderEditorDisabledNotice).waitForExistence(timeout: uiTimeout),
                      "У вікні збереженого правила немає смужки про вимкнені сповіщення")
    }

    // MARK: - З дозволом

    /// З дозволом: правило → на екрані перемикача немає картки, рядок без «Не прийде» → на головному картки немає →
    /// у вікні нового правила смужки немає.
    @MainActor
    func testAllowedPermissionShowsNothingAboutDisabledNotifications() throws {
        let app = XCUIApplication.launchedForTesting(arguments: [LaunchArgument.notificationsAllowed])
        app.addSwitch(named: switchName)
        app.openSwitch(named: switchName)
        app.addReminderFromSwitchScreen()

        XCTAssertTrue(waitForCondition { app.reminderRowLabels == [self.defaultRowOn] },
                      "З дозволом рядок правила має бути лише текстом правила: \(app.reminderRowLabels)")
        XCTAssertTrue(stays(app.notificationsDisabledCard, withoutBecoming: "exists == true", for: quietPeriod),
                      "З дозволом на екрані перемикача картка «Сповіщення вимкнено»")
        XCTAssertFalse(app.anyElement(AccessibilityID.notificationsDisabledNotice).exists, "З дозволом є старий напис «Сповіщення вимкнено»")

        app.openNewReminderFromSwitchScreen()
        XCTAssertTrue(stays(app.anyElement(AccessibilityID.reminderEditorDisabledNotice), withoutBecoming: "exists == true", for: quietPeriod),
                      "З дозволом у вікні правила смужка про вимкнені сповіщення")
        app.buttons[AccessibilityID.reminderEditorCancelButton].tap()
        XCTAssertTrue(app.buttons[AccessibilityID.reminderEditorSaveButton].waitForNonExistence(timeout: uiTimeout), "Вікно правила не закрилося")

        app.goBackToList()
        XCTAssertTrue(stays(app.notificationsDisabledCard, withoutBecoming: "exists == true", for: quietPeriod),
                      "З дозволом на головному картка «Сповіщення вимкнено»")
    }

    // MARK: - Кроки

    @MainActor
    private func expectCardTexts(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let title = app.anyElement(AccessibilityID.notificationsDisabledCardTitle)
        XCTAssertTrue(title.waitForExistence(timeout: uiTimeout), "На картці немає заголовка", file: file, line: line)
        XCTAssertEqual(plainText(title.label), cardTitle, file: file, line: line)
        let message = app.anyElement(AccessibilityID.notificationsDisabledCardMessage)
        XCTAssertTrue(message.exists, "На картці немає тексту", file: file, line: line)
        XCTAssertEqual(plainText(message.label), cardMessage, file: file, line: line)
    }
}
