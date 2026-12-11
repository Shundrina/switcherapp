import Foundation
import SwiftData
import Testing
import UserNotifications
@testable import Switcher

// Вада з iPhone: у сповіщенні немає жодної кнопки, навіть «Перемкнути». iOS тримає щонайбільше 100 категорій
// сповіщень: з 241 переданих лишається довільна сотня, і потрібна категорія може випасти (перевірено на
// симуляторі через справжній `UNUserNotificationCenter.notificationCategories()`).
//
// Рішення: реєструються не всі 240 категорій «Нагадати через N», а лише потрібні:
// - `categoryID(for:)` кожного N, яке планувальник дає запланованим запитам (`PlannedReminder.snooze`);
// - категорії запитів, що вже в черзі, і показаних сповіщень — щоб у вже показаного сповіщення не зникли
//   кнопки, коли правило змінилося;
// - стара `"reminder"` (лише «Перемкнути»).
// Разом — не більше 100; якщо потрібних більше — стара й перші за
// пріоритетом (тут перевіряється, що стара і категорії поточного плану лишаються).
// Набір оновлюється при кожному переплануванні, і запит додається лише тоді, коли його категорія вже
// зареєстрована.
//
// Центр — `FakeNotificationCenter` з `ReminderSchedulerTests.swift`: `categories` — набір з останнього виклику
// `setNotificationCategories`, `addedWithoutRegisteredCategory` — запити, додані до реєстрації їхньої категорії.

@MainActor
struct ReminderCategoryRegistrationTests {
    let container: ModelContainer
    var context: ModelContext { container.mainContext }
    let center = FakeNotificationCenter()
    let clock = MutableClock(now: TestClock.date(day: 11, hour: 8, minute: 5))
    /// Свій набір UserDefaults: кнопки сповіщення не пишуть прапорець підказки в налаштування хоста.
    let storage = TestDefaults()
    let service: ReminderService
    let ruleEditedAt = TestClock.date(day: 1, hour: 9, minute: 0)

    init() throws {
        let configuration = ModelConfiguration(isStoredInMemoryOnly: true)
        container = try ModelContainer(for: SwitchItem.self, configurations: configuration)
        let testClock = self.clock
        service = ReminderService(
            container: container, center: center, authorization: FakeNotificationAuthorization(status: .allowed),
            systemEvents: NotificationCenter(), now: { testClock.now }, calendar: { testClock.calendar },
            hints: NotificationHints(defaults: storage.defaults)
        )
    }

    /// Газ, увімкнений 11.11 о 08:00.
    private func makeGas() -> SwitchItem {
        let item = SwitchItem(name: "Газ горить", icon: SwitchIcon(rawValue: "flame")!,
                              createdAt: TestClock.date(day: 1, hour: 9, minute: 0))
        context.insert(item)
        item.setOn(true, at: TestClock.date(day: 11, hour: 8, minute: 0))
        return item
    }

    /// «Коли увімкнено, через 30 хв»; з повтором — 2 рази кожні `interval` `unit`.
    @discardableResult
    private func addRule(to item: SwitchItem, repeats: Bool = true, every interval: Int = 10,
                         _ unit: ReminderRepeatUnit = .minutes) -> ReminderRule {
        let rule = ReminderRule(condition: .on, amount: 30, unit: .minutes, repeats: repeats, editedAt: ruleEditedAt)
        rule.repeatIntervalAmount = interval
        rule.repeatIntervalUnit = unit
        context.insert(rule)
        rule.item = item
        return rule
    }

    private func id(_ amount: Int, _ unit: ReminderRepeatUnit = .minutes) -> String {
        ReminderNotifications.categoryID(for: ReminderSnooze(amount: amount, unit: unit))
    }

    private var registeredIDs: Set<String> {
        Set(center.categories.map(\.identifier))
    }

    /// Показане сповіщення газу з категорією `categoryID`.
    private func delivered(_ identifier: String, categoryID: String, switchID: UUID, ruleID: UUID) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = "Газ горить"
        content.body = "Увімкнено вже 30 хв"
        content.categoryIdentifier = categoryID
        content.userInfo = ReminderPayload(switchID: switchID, ruleID: ruleID, wasOn: true).userInfo
        return UNNotificationRequest(identifier: identifier, content: content, trigger: nil)
    }

    // MARK: - Лише потрібні категорії

    // Правило з повтором кожні 2 хв: зареєстровано лише «Нагадати через 2 хв» і стару — а не 241.
    @Test func startRegistersCategoryOfRepeatIntervalAndLegacy() async throws {
        let gas = makeGas()
        addRule(to: gas, every: 2)
        try context.save()

        await service.start()

        #expect(registeredIDs == [id(2), "reminder"])
        let category = try #require(center.categories.first { $0.identifier == id(2) })
        #expect(Set(category.actions.map(\.identifier))
                == [ReminderNotifications.toggleActionID, ReminderSnooze(amount: 2, unit: .minutes).actionID])
        let legacy = try #require(center.categories.first { $0.identifier == "reminder" })
        #expect(legacy.actions.map(\.identifier) == [ReminderNotifications.toggleActionID])
        #expect(legacy.actions.first?.title == "Перемкнути")
        #expect(legacy.actions.first?.options.contains(.foreground) == false)
        #expect(center.addedWithoutRegisteredCategory.isEmpty, "Запити додано до реєстрації їхньої категорії")
    }

    @Test func ruleWithoutRepeatsRegistersFifteenMinutes() async throws {
        let gas = makeGas()
        addRule(to: gas, repeats: false)
        try context.save()

        await service.start()

        #expect(registeredIDs == [id(15), "reminder"])
    }

    @Test func twoRulesWithDifferentIntervalsRegisterBoth() async throws {
        let gas = makeGas()
        addRule(to: gas, every: 2)
        addRule(to: gas, every: 1, .hours)
        try context.save()

        await service.start()

        #expect(registeredIDs == [id(2), id(1, .hours), "reminder"])
    }

    // MARK: - Оновлення при переплануванні

    // Правило змінили з 2 хв на 5 хв: нова категорія зареєстрована ще до того, як додано запити з нею;
    // стара (2 хв) зникає — показаних сповіщень із нею немає.
    @Test func changedIntervalUpdatesCategoriesBeforeAddingRequests() async throws {
        let gas = makeGas()
        let rule = addRule(to: gas, every: 2)
        try context.save()
        await service.start()
        try #require(registeredIDs == [id(2), "reminder"])

        clock.now = TestClock.date(day: 11, hour: 8, minute: 10)
        var draft = ReminderRuleDraft(rule: rule)
        draft.repeatIntervalAmount = 5
        draft.apply(to: rule, at: clock.now)
        try context.save()
        await service.reschedule()

        #expect(registeredIDs == [id(5), "reminder"])
        #expect(center.pending.allSatisfy { $0.content.categoryIdentifier == id(5) })
        #expect(center.addedWithoutRegisteredCategory.isEmpty, "Запити додано до реєстрації їхньої категорії")
    }

    // Показане сповіщення ще з «Нагадати через 10 хв», а правило вже змінено на 2 хв: обидві категорії
    // зареєстровані — у показаного сповіщення кнопки не зникають.
    @Test func deliveredNotificationKeepsItsCategory() async throws {
        let gas = makeGas()
        let rule = addRule(to: gas, every: 2)
        try context.save()
        center.delivered = [delivered("reminder.old.0", categoryID: id(10), switchID: gas.uuid, ruleID: rule.uuid)]

        await service.start()

        #expect(registeredIDs == [id(2), id(10), "reminder"])
        let kept = try #require(center.categories.first { $0.identifier == id(10) })
        #expect(Set(kept.actions.map(\.identifier))
                == [ReminderNotifications.toggleActionID, ReminderSnooze(amount: 10, unit: .minutes).actionID])
    }

    // Показане сповіщення прибрали — його категорія при наступному переплануванні зникає.
    @Test func categoryOfRemovedDeliveredNotificationIsDropped() async throws {
        let gas = makeGas()
        let rule = addRule(to: gas, every: 2)
        try context.save()
        center.delivered = [delivered("reminder.old.0", categoryID: id(10), switchID: gas.uuid, ruleID: rule.uuid)]
        await service.start()
        try #require(registeredIDs.contains(id(10)))

        center.delivered = []
        await service.reschedule()

        #expect(registeredIDs == [id(2), "reminder"])
    }

    // Правило видалили, показаних і запланованих сповіщень із його N немає — його категорія зникає.
    @Test func deletedRuleCategoryIsDropped() async throws {
        let gas = makeGas()
        let twoMinutes = addRule(to: gas, every: 2)
        addRule(to: gas, repeats: false)
        try context.save()
        await service.start()
        try #require(registeredIDs == [id(2), id(15), "reminder"])

        context.delete(twoMinutes)
        try context.save()
        await service.reschedule()

        #expect(registeredIDs == [id(15), "reminder"])
    }

    @Test func lastRuleDeletedLeavesOnlyLegacy() async throws {
        let gas = makeGas()
        let rule = addRule(to: gas, every: 2)
        try context.save()
        await service.start()

        context.delete(rule)
        try context.save()
        await service.reschedule()

        #expect(registeredIDs == ["reminder"])
    }

    // Перемикання теж перепланує — і категорії оновлюються: вимкнули газ, правило «коли увімкнено» більше
    // не діє, показаних немає — лишається стара.
    @Test func toggleUpdatesCategories() async throws {
        let gas = makeGas()
        addRule(to: gas, every: 2)
        try context.save()
        await service.start()

        clock.now = TestClock.date(day: 11, hour: 8, minute: 10)
        gas.setOn(false, at: clock.now)
        await service.didToggle(gas)

        #expect(registeredIDs == ["reminder"])
    }

    // MARK: - Не більше 100

    // 150 показаних сповіщень з різними N (1…120 хв і 1…30 год) і правило кожні 2 хв: зареєстровано не більше
    // 100 категорій; стара й категорія поточного плану серед них.
    @Test func neverMoreThanOneHundred() async throws {
        let gas = makeGas()
        let rule = addRule(to: gas, every: 2)
        try context.save()
        let snoozes = (1...120).map { ReminderSnooze(amount: $0, unit: .minutes) }
            + (1...30).map { ReminderSnooze(amount: $0, unit: .hours) }
        center.delivered = snoozes.enumerated().map { index, snooze in
            delivered("reminder.old.\(index)", categoryID: ReminderNotifications.categoryID(for: snooze),
                      switchID: gas.uuid, ruleID: rule.uuid)
        }

        await service.start()

        #expect(center.categories.count <= 100)
        #expect(registeredIDs.contains("reminder"))
        #expect(registeredIDs.contains(id(2)))
        #expect(center.addedWithoutRegisteredCategory.isEmpty, "Запити додано до реєстрації їхньої категорії")
    }
}
