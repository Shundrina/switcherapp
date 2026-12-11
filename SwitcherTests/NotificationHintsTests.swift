import Foundation
import SwiftData
import Testing
import UserNotifications
@testable import Switcher

// Етап 3, гілка «Дозвіл і підказки» (BACKLOG.md, «План етапу 3», пункт 2, «Погоджено 2026-12-11»).
//
// `NotificationHints` — рішення, де показувати картку «Сповіщення вимкнено» й разову підказку про кнопки
// сповіщення, і два прапорці в UserDefaults (у застосунку — `LaunchOptions.userDefaults`):
//
//     final class NotificationHints {
//         init(defaults: UserDefaults)
//         /// «Не зараз» на головному: картка зникає лише з головного.
//         func dismissDisabledCard()
//         /// Збережено НОВЕ правило (не зміну наявного): «Не зараз» більше не діє.
//         func didSaveNewRule()
//         /// «Зрозуміло» на підказці або перше натискання «Перемкнути» / «Нагадати» в сповіщенні — назавжди.
//         func dismissActionsHint()
//         func showsDisabledCardOnMainScreen(permission: NotificationPermission, items: [SwitchItem]) -> Bool
//         func showsDisabledCardOnSwitchScreen(for item: SwitchItem, permission: NotificationPermission) -> Bool
//         func showsActionsHint(for item: SwitchItem, permission: NotificationPermission) -> Bool
//     }
//
// - Картка «Сповіщення вимкнено» — лише коли дозвіл `.denied` (`showsDisabledNotice`). На головному — якщо хоч
//   в одного перемикача є правило і її не відкладено «Не зараз»; на екрані перемикача — якщо правила є в цього
//   перемикача, «Не зараз» там не діє.
// - Підказка про кнопки — лише коли дозвіл є (`.allowed`) і в перемикача є правило; після `dismissActionsHint()`
//   не показується ніде й ніколи (нове правило її не повертає).
// - Обидва прапорці живуть у переданому `UserDefaults`: новий екземпляр на тих самих налаштуваннях їх бачить.
//
// `ReminderService` отримує підказки параметром `hints:` (останнім в `init`) і віддає їх властивістю `hints`;
// `handleNotificationResponse` для «Перемкнути» й «Нагадати через N» викликає `dismissActionsHint()` — навіть
// якщо сповіщення застаріле й саму дію проігноровано: людина вже знає, де кнопки. Натискання на саме сповіщення
// й закриття сповіщення підказку не ховають.
//
// `AppServices` має властивість `hints` (ті самі, що в `reminders.hints`) на `launchOptions.userDefaults`.
// У тестовому режимі (`-UITesting`) обидва прапорці на старті скидаються: набір «UITesting» живе між запусками,
// а кожен екранний тест має починати з чистого стану.

/// Окремий набір UserDefaults на кожен тест: тести не бачать прапорців один одного й налаштувань хоста.
final class TestDefaults {
    let suiteName = "NotificationHintsTests.\(UUID().uuidString)"
    let defaults: UserDefaults

    init() {
        defaults = UserDefaults(suiteName: suiteName)!
    }

    deinit {
        defaults.removePersistentDomain(forName: suiteName)
    }
}

@MainActor
struct NotificationHintsTests {
    let container: ModelContainer
    var context: ModelContext { container.mainContext }
    let storage = TestDefaults()
    let hints: NotificationHints

    init() throws {
        let configuration = ModelConfiguration(isStoredInMemoryOnly: true)
        container = try ModelContainer(for: SwitchItem.self, configurations: configuration)
        hints = NotificationHints(defaults: storage.defaults)
    }

    private func makeItem(_ name: String) -> SwitchItem {
        let item = SwitchItem(name: name, createdAt: TestClock.date(day: 1, hour: 9, minute: 0))
        context.insert(item)
        return item
    }

    @discardableResult
    private func addRule(to item: SwitchItem) -> ReminderRule {
        let rule = ReminderRule(condition: .on, amount: 30, unit: .minutes, repeats: true,
                                editedAt: TestClock.date(day: 1, hour: 9, minute: 0))
        context.insert(rule)
        rule.item = item
        return rule
    }

    /// «Газ горить» з правилом і «Двері зачинені» без правил.
    private func gasWithRuleAndDoorWithout() throws -> (gas: SwitchItem, door: SwitchItem) {
        let gas = makeItem("Газ горить")
        addRule(to: gas)
        let door = makeItem("Двері зачинені")
        try context.save()
        return (gas, door)
    }

    // MARK: - «Сповіщення вимкнено» на головному

    @Test func mainScreenShowsDisabledCardWhenDeniedAndSomeSwitchHasRule() throws {
        let (gas, door) = try gasWithRuleAndDoorWithout()

        #expect(hints.showsDisabledCardOnMainScreen(permission: .denied, items: [gas, door]))
        #expect(hints.showsDisabledCardOnMainScreen(permission: .denied, items: [door, gas]))
    }

    @Test func mainScreenHidesDisabledCardWithoutRules() throws {
        let door = makeItem("Двері зачинені")
        let water = makeItem("Випила воду")
        try context.save()

        #expect(!hints.showsDisabledCardOnMainScreen(permission: .denied, items: [door, water]))
        #expect(!hints.showsDisabledCardOnMainScreen(permission: .denied, items: []))
    }

    /// Дозволено або ще не питали — картки немає ніде.
    @Test(arguments: [NotificationPermission.allowed, .notDetermined])
    func disabledCardOnlyWhenDenied(permission: NotificationPermission) throws {
        let (gas, door) = try gasWithRuleAndDoorWithout()

        #expect(!hints.showsDisabledCardOnMainScreen(permission: permission, items: [gas, door]))
        #expect(!hints.showsDisabledCardOnSwitchScreen(for: gas, permission: permission))
    }

    /// Видалили єдине правило — на головному картки більше немає.
    @Test func mainScreenHidesDisabledCardAfterLastRuleDeleted() throws {
        let gas = makeItem("Газ горить")
        let rule = addRule(to: gas)
        try context.save()
        #expect(hints.showsDisabledCardOnMainScreen(permission: .denied, items: [gas]))

        context.delete(rule)
        try context.save()

        #expect(!hints.showsDisabledCardOnMainScreen(permission: .denied, items: [gas]))
    }

    // MARK: - «Не зараз»

    /// «Не зараз» ховає картку лише на головному; на екрані перемикача вона лишається.
    @Test func notNowHidesCardOnlyOnMainScreen() throws {
        let (gas, door) = try gasWithRuleAndDoorWithout()
        #expect(hints.showsDisabledCardOnMainScreen(permission: .denied, items: [gas, door]))

        hints.dismissDisabledCard()

        #expect(!hints.showsDisabledCardOnMainScreen(permission: .denied, items: [gas, door]))
        #expect(hints.showsDisabledCardOnSwitchScreen(for: gas, permission: .denied))
    }

    /// Нове правило повертає картку на головний.
    @Test func newRuleBringsCardBackAfterNotNow() throws {
        let (gas, door) = try gasWithRuleAndDoorWithout()
        hints.dismissDisabledCard()

        addRule(to: door)
        try context.save()
        hints.didSaveNewRule()

        #expect(hints.showsDisabledCardOnMainScreen(permission: .denied, items: [gas, door]))
    }

    /// «Не зараз» і його скидання — у UserDefaults: новий екземпляр (наступний запуск) бачить те саме.
    @Test func notNowAndItsResetPersistInDefaults() throws {
        let (gas, door) = try gasWithRuleAndDoorWithout()

        hints.dismissDisabledCard()
        #expect(!NotificationHints(defaults: storage.defaults)
            .showsDisabledCardOnMainScreen(permission: .denied, items: [gas, door]))

        hints.didSaveNewRule()
        #expect(NotificationHints(defaults: storage.defaults)
            .showsDisabledCardOnMainScreen(permission: .denied, items: [gas, door]))
    }

    /// Свіжі налаштування — нічого не відкладено.
    @Test func freshDefaultsShowCardAndHint() throws {
        let (gas, door) = try gasWithRuleAndDoorWithout()

        #expect(hints.showsDisabledCardOnMainScreen(permission: .denied, items: [gas, door]))
        #expect(hints.showsActionsHint(for: gas, permission: .allowed))
    }

    // MARK: - «Сповіщення вимкнено» на екрані перемикача

    /// Лише якщо правила є в цього перемикача: правило іншого не рахується.
    @Test func switchScreenShowsDisabledCardOnlyForSwitchWithRules() throws {
        let (gas, door) = try gasWithRuleAndDoorWithout()

        #expect(hints.showsDisabledCardOnSwitchScreen(for: gas, permission: .denied))
        #expect(!hints.showsDisabledCardOnSwitchScreen(for: door, permission: .denied))
    }

    // MARK: - Підказка про кнопки

    @Test func actionsHintShowsWhenAllowedAndSwitchHasRule() throws {
        let (gas, door) = try gasWithRuleAndDoorWithout()

        #expect(hints.showsActionsHint(for: gas, permission: .allowed))
        #expect(!hints.showsActionsHint(for: door, permission: .allowed))
    }

    /// Без дозволу (відмовлено чи ще не питали) підказка ні до чого.
    @Test(arguments: [NotificationPermission.denied, .notDetermined])
    func actionsHintOnlyWhenAllowed(permission: NotificationPermission) throws {
        let (gas, _) = try gasWithRuleAndDoorWithout()

        #expect(!hints.showsActionsHint(for: gas, permission: permission))
    }

    /// «Зрозуміло» — назавжди: ні для інших перемикачів, ні після нового правила, ні в наступному запуску.
    @Test func dismissedActionsHintNeverReturns() throws {
        let (gas, door) = try gasWithRuleAndDoorWithout()
        #expect(hints.showsActionsHint(for: gas, permission: .allowed))

        hints.dismissActionsHint()
        #expect(!hints.showsActionsHint(for: gas, permission: .allowed))

        addRule(to: door)
        try context.save()
        hints.didSaveNewRule()

        #expect(!hints.showsActionsHint(for: gas, permission: .allowed))
        #expect(!hints.showsActionsHint(for: door, permission: .allowed))
        #expect(!NotificationHints(defaults: storage.defaults).showsActionsHint(for: door, permission: .allowed))
    }

    /// Прапорці незалежні: «Не зараз» не ховає підказку про кнопки, «Зрозуміло» — картку.
    @Test func flagsAreIndependent() throws {
        let (gas, door) = try gasWithRuleAndDoorWithout()

        hints.dismissDisabledCard()
        #expect(hints.showsActionsHint(for: gas, permission: .allowed))

        let otherStorage = TestDefaults()
        let other = NotificationHints(defaults: otherStorage.defaults)
        other.dismissActionsHint()
        #expect(other.showsDisabledCardOnMainScreen(permission: .denied, items: [gas, door]))
    }
}

// MARK: - Підказки разом із сервісом нагадувань

@MainActor
struct NotificationHintsServiceTests {
    let container: ModelContainer
    var context: ModelContext { container.mainContext }
    let center = FakeNotificationCenter()
    let authorization = FakeNotificationAuthorization(status: .allowed)
    let clock = MutableClock(now: TestClock.date(day: 11, hour: 8, minute: 31))
    let storage = TestDefaults()
    let hints: NotificationHints
    let service: ReminderService
    let turnedOnAt = TestClock.date(day: 11, hour: 8, minute: 0)

    init() throws {
        let configuration = ModelConfiguration(isStoredInMemoryOnly: true)
        container = try ModelContainer(for: SwitchItem.self, configurations: configuration)
        hints = NotificationHints(defaults: storage.defaults)
        let testClock = clock
        service = ReminderService(
            container: container, center: center, authorization: authorization, systemEvents: NotificationCenter(),
            now: { testClock.now }, calendar: { testClock.calendar }, hints: hints
        )
    }

    /// Увімкнений «Газ горить» з правилом «через 30 хв, повтор кожні 10 хв», збережений.
    private func makeGas() throws -> (item: SwitchItem, rule: ReminderRule) {
        let item = SwitchItem(name: "Газ горить", createdAt: TestClock.date(day: 1, hour: 9, minute: 0))
        context.insert(item)
        item.setOn(true, at: turnedOnAt)
        let rule = ReminderRule(condition: .on, amount: 30, unit: .minutes, repeats: true,
                                editedAt: TestClock.date(day: 1, hour: 9, minute: 0))
        context.insert(rule)
        rule.item = item
        try context.save()
        return (item, rule)
    }

    @Test func serviceExposesTheSameHints() {
        #expect(service.hints === hints)
    }

    /// Натиснули «Перемкнути» в сповіщенні — підказка про кнопки більше не потрібна.
    @Test func toggleButtonInNotificationDismissesActionsHint() async throws {
        let (gas, rule) = try makeGas()
        await service.start()
        #expect(hints.showsActionsHint(for: gas, permission: .allowed))

        await service.handleNotificationResponse(
            actionIdentifier: ReminderNotifications.toggleActionID,
            userInfo: ReminderPayload(switchID: gas.uuid, ruleID: rule.uuid, wasOn: true).userInfo
        )

        #expect(gas.isOn == false)
        #expect(!hints.showsActionsHint(for: gas, permission: .allowed))
        #expect(!NotificationHints(defaults: storage.defaults).showsActionsHint(for: gas, permission: .allowed))
    }

    /// Натиснули «Нагадати через 10 хв» — те саме.
    @Test func snoozeButtonInNotificationDismissesActionsHint() async throws {
        let (gas, rule) = try makeGas()
        await service.start()
        #expect(hints.showsActionsHint(for: gas, permission: .allowed))

        await service.handleNotificationResponse(
            actionIdentifier: ReminderSnooze(amount: 10, unit: .minutes).actionID,
            userInfo: ReminderPayload(switchID: gas.uuid, ruleID: rule.uuid, wasOn: true).userInfo
        )

        #expect(!hints.showsActionsHint(for: gas, permission: .allowed))
        #expect(!NotificationHints(defaults: storage.defaults).showsActionsHint(for: gas, permission: .allowed))
    }

    /// Застаріле сповіщення: «Перемкнути» проігноровано, але кнопку натиснули — отже, про кнопки вже знають.
    @Test func staleToggleStillDismissesActionsHint() async throws {
        let (gas, rule) = try makeGas()
        await service.start()
        #expect(hints.showsActionsHint(for: gas, permission: .allowed))

        await service.handleNotificationResponse(
            actionIdentifier: ReminderNotifications.toggleActionID,
            userInfo: ReminderPayload(switchID: gas.uuid, ruleID: rule.uuid, wasOn: false).userInfo
        )

        #expect(gas.isOn == true)
        #expect(!hints.showsActionsHint(for: gas, permission: .allowed))
    }

    /// Натискання на саме сповіщення й закриття сповіщення — не кнопки: підказка лишається.
    @Test(arguments: [UNNotificationDefaultActionIdentifier, UNNotificationDismissActionIdentifier])
    func tapOrDismissKeepsActionsHint(actionIdentifier: String) async throws {
        let (gas, rule) = try makeGas()
        await service.start()

        await service.handleNotificationResponse(
            actionIdentifier: actionIdentifier,
            userInfo: ReminderPayload(switchID: gas.uuid, ruleID: rule.uuid, wasOn: true).userInfo
        )

        #expect(hints.showsActionsHint(for: gas, permission: .allowed))
    }

    /// Повернулися з Параметрів із дозволом (`refresh()` при активації) — картки «Сповіщення вимкнено» немає ніде,
    /// зате з'являється підказка про кнопки.
    @Test func permissionGrantedInSettingsHidesDisabledCard() async throws {
        let (gas, _) = try makeGas()
        authorization.status = .denied
        await service.start()
        #expect(hints.showsDisabledCardOnMainScreen(permission: service.permission, items: [gas]))
        #expect(hints.showsDisabledCardOnSwitchScreen(for: gas, permission: service.permission))
        #expect(!hints.showsActionsHint(for: gas, permission: service.permission))

        authorization.status = .allowed
        await service.refresh()

        #expect(!hints.showsDisabledCardOnMainScreen(permission: service.permission, items: [gas]))
        #expect(!hints.showsDisabledCardOnSwitchScreen(for: gas, permission: service.permission))
        #expect(hints.showsActionsHint(for: gas, permission: service.permission))
    }
}

// MARK: - Підказки в AppServices

/// `AppServices` у тестовому режимі пише в набір «UITesting» — той самий, що й інші тести з `AppServices`, тож
/// перевірки тут синхронні: між створенням і `#expect` інший тест на головному акторі не вклиниться.
@MainActor
struct NotificationHintsAppServicesTests {
    private func uiTestingServices() -> AppServices {
        AppServices(launchOptions: LaunchOptions(arguments: ["Switcher", LaunchOptions.uiTestingArgument]))
    }

    /// Сервіс нагадувань ставить прапорець у ті самі підказки, які показують екрани.
    @Test func remindersShareServicesHints() {
        let services = uiTestingServices()

        #expect(services.reminders.hints === services.hints)
    }

    /// Екранний тест запускає застосунок із прапорцями, які лишилися від попереднього запуску в наборі
    /// «UITesting», — на старті тестового режиму вони скидаються.
    @Test func uiTestingLaunchStartsWithCleanHints() throws {
        let suite = try #require(UserDefaults(suiteName: LaunchOptions.uiTestingDefaultsSuiteName))
        let previousLaunch = NotificationHints(defaults: suite)
        previousLaunch.dismissDisabledCard()
        previousLaunch.dismissActionsHint()

        let services = uiTestingServices()
        let context = services.container.mainContext
        let gas = SwitchItem(name: "Газ горить", createdAt: TestClock.date(day: 1, hour: 9, minute: 0))
        context.insert(gas)
        let rule = ReminderRule(condition: .on, amount: 30, unit: .minutes, repeats: true,
                                editedAt: TestClock.date(day: 1, hour: 9, minute: 0))
        context.insert(rule)
        rule.item = gas
        try context.save()

        #expect(services.hints.showsDisabledCardOnMainScreen(permission: .denied, items: [gas]))
        #expect(services.hints.showsActionsHint(for: gas, permission: .allowed))
        #expect(NotificationHints(defaults: suite).showsActionsHint(for: gas, permission: .allowed))
    }
}
