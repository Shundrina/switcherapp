import Foundation
import SwiftData
import Testing
import UserNotifications
@testable import Switcher

// Планування правила «у певний час» у центрі сповіщень (поєднаний варіант, 2026-11-19):
// запит плану з `repeatingClock` стає `UNCalendarNotificationTrigger(dateMatching:, repeats: true)`
// з компонентами плану — без `calendar` і `timeZone`, тож iOS спрацьовує за годинником телефона;
// решта запитів (повтори й правила «через певний час») — `UNTimeIntervalNotificationTrigger`
// з інтервалом від `now`, як раніше. Центр — `FakeNotificationCenter` з `ReminderSchedulerTests.swift`.

@MainActor
struct ReminderAtTimeSchedulerTests {
    let container: ModelContainer
    var context: ModelContext { container.mainContext }
    let center = FakeNotificationCenter()
    let scheduler: ReminderScheduler
    let calendar = TestClock.calendar
    let createdAt = TestClock.date(day: 1, hour: 9, minute: 0)
    /// Правила створено 1 листопада: збігів, раніших за `editedAt`, у тестах немає.
    let ruleEditedAt = TestClock.date(day: 1, hour: 9, minute: 0)
    /// Середа, 11.11.2026, 08:05 за Києвом.
    let now = TestClock.date(day: 11, hour: 8, minute: 5)

    init() throws {
        let configuration = ModelConfiguration(isStoredInMemoryOnly: true)
        container = try ModelContainer(for: SwitchItem.self, configurations: configuration)
        scheduler = ReminderScheduler(center: center)
    }

    private func makeGas(isOn: Bool) -> SwitchItem {
        let item = SwitchItem(name: "Газ горить", icon: SwitchIcon(rawValue: "flame")!, createdAt: createdAt)
        context.insert(item)
        if isOn {
            item.setOn(true, at: TestClock.date(day: 2, hour: 8, minute: 0))
        }
        return item
    }

    @discardableResult
    private func addAtTimeRule(to item: SwitchItem, _ condition: ReminderCondition = .always, hour: Int = 9,
                               minute: Int = 0, weekdays: ReminderWeekdays = .all, repeats: Bool) -> ReminderRule {
        let rule = ReminderRule(condition: condition, hour: hour, minute: minute, weekdays: weekdays,
                                repeats: repeats, editedAt: ruleEditedAt)
        context.insert(rule)
        rule.item = item
        return rule
    }

    private func reschedule(at date: Date) async throws {
        try await scheduler.reschedule(try context.fetch(FetchDescriptor<SwitchItem>()), now: date, calendar: calendar)
    }

    private func pending(_ id: String) -> UNNotificationRequest? {
        center.pending.first { $0.identifier == id }
    }

    // MARK: - Повторюваний календарний тригер

    @Test func dailyFirstReminderIsRepeatingCalendarTrigger() async throws {
        let gas = makeGas(isOn: true)
        let rule = addAtTimeRule(to: gas, hour: 9, minute: 0, repeats: false)

        try await reschedule(at: now)

        let request = try #require(pending("reminder.\(gas.uuid.uuidString).\(rule.uuid.uuidString).daily"))
        #expect(center.pending.count == 1)
        let trigger = try #require(request.trigger as? UNCalendarNotificationTrigger)
        #expect(trigger.repeats == true)
        #expect(trigger.dateComponents == DateComponents(hour: 9, minute: 0))
        #expect(trigger.dateComponents.calendar == nil)
        #expect(trigger.dateComponents.timeZone == nil)
        #expect(request.content.title == "Газ горить")
        #expect(request.content.body == "Зараз увімкнено")
        // Без повтору — кнопка «Нагадати через 15 хв».
        #expect(request.content.categoryIdentifier == ReminderNotifications.categoryID(for: .standard))
        #expect(ReminderPayload(userInfo: request.content.userInfo)
                == ReminderPayload(switchID: gas.uuid, ruleID: rule.uuid, wasOn: true))
    }

    @Test func weekdayFirstRemindersAreRepeatingCalendarTriggersWithWeekday() async throws {
        let gas = makeGas(isOn: false)
        let rule = addAtTimeRule(to: gas, .off, hour: 22, minute: 30, weekdays: [.monday, .friday], repeats: false)

        try await reschedule(at: now)

        let prefix = "reminder.\(gas.uuid.uuidString).\(rule.uuid.uuidString)"
        #expect(Set(center.pending.map(\.identifier)) == ["\(prefix).weekday2", "\(prefix).weekday6"])
        for (id, weekday) in [("\(prefix).weekday2", 2), ("\(prefix).weekday6", 6)] {
            let trigger = try #require(pending(id)?.trigger as? UNCalendarNotificationTrigger)
            #expect(trigger.repeats == true)
            #expect(trigger.dateComponents == DateComponents(hour: 22, minute: 30, weekday: weekday))
            #expect(pending(id)?.content.body == "Досі вимкнено")
        }
    }

    // Повтори — разові інтервальні тригери від `now`: 11.11 09:10 і 09:20 — це 65 і 75 хв після 08:05.
    @Test func repeatsStayOneShotIntervalTriggers() async throws {
        let gas = makeGas(isOn: true)
        let rule = addAtTimeRule(to: gas, hour: 9, minute: 0, weekdays: .wednesday, repeats: true)

        try await reschedule(at: now)

        let prefix = "reminder.\(gas.uuid.uuidString).\(rule.uuid.uuidString)"
        let match = Int(TestClock.date(day: 11, hour: 9, minute: 0).timeIntervalSince1970)
        #expect(Set(center.pending.map(\.identifier)) == ["\(prefix).weekday4", "\(prefix).\(match).1", "\(prefix).\(match).2"])
        let first = try #require(pending("\(prefix).\(match).1")?.trigger as? UNTimeIntervalNotificationTrigger)
        let second = try #require(pending("\(prefix).\(match).2")?.trigger as? UNTimeIntervalNotificationTrigger)
        #expect(first.repeats == false)
        #expect(second.repeats == false)
        #expect(first.timeInterval == 65 * 60)
        #expect(second.timeInterval == 75 * 60)
    }

    // Правило «через певний час» поруч — як і раніше, інтервальний тригер.
    @Test func afterDurationRuleNextToAtTimeKeepsIntervalTrigger() async throws {
        let gas = makeGas(isOn: false)
        addAtTimeRule(to: gas, hour: 9, minute: 0, repeats: false)
        let duration = ReminderRule(condition: .on, amount: 30, unit: .minutes, repeats: false, editedAt: ruleEditedAt)
        context.insert(duration)
        duration.item = gas
        // Увімкнули щойно: «через 30 хв» — о 08:35, тобто через 30 хв після `now`.
        gas.setOn(true, at: now)

        try await reschedule(at: now)

        let intervalTriggers = center.pending.compactMap { $0.trigger as? UNTimeIntervalNotificationTrigger }
        let calendarTriggers = center.pending.compactMap { $0.trigger as? UNCalendarNotificationTrigger }
        #expect(intervalTriggers.map(\.timeInterval) == [30 * 60])
        #expect(calendarTriggers.count == 1)
    }

    // Повторюваний запит наш (payload) — перепланування його замінює й прибирає, коли правило не діє.
    @Test func reschedulingReplacesAndRemovesRepeatingRequest() async throws {
        let gas = makeGas(isOn: true)
        addAtTimeRule(to: gas, .on, hour: 9, minute: 0, repeats: false)

        try await reschedule(at: now)
        try await reschedule(at: now.addingTimeInterval(60))
        #expect(center.pending.count == 1)

        gas.setOn(false, at: now.addingTimeInterval(120))
        try await reschedule(at: now.addingTimeInterval(120))
        #expect(center.pending.isEmpty)
    }

    // MARK: - Незмінений повторюваний запит лишається (переглянуто 2026-11-19)

    // Видалити й додати наново повторюваний запит саме в мить спрацювання — загубити нагадування.
    // Тому незмінений (той самий id, компоненти, `repeats`, заголовок, текст, категорія, payload)
    // перепланування не чіпає; разові запити — як і раніше, прибираються й додаються щоразу.
    // Категорія — та, що має кнопку «Нагадати через N» цього правила (етап 3): запит, запланований зі старою
    // сталою категорією чи з іншим N, замінюється — інакше щоденне нагадування лишилося б без кнопки.
    @Test func unchangedRepeatingRequestSurvivesRescheduleWhileOneShotsAreRenewed() async throws {
        let gas = makeGas(isOn: true)
        let rule = addAtTimeRule(to: gas, hour: 9, minute: 0, repeats: true)
        let dailyID = "reminder.\(gas.uuid.uuidString).\(rule.uuid.uuidString).daily"
        try await reschedule(at: now)
        let original = try #require(pending(dailyID))
        let oneShotIDs = Set(center.pending.map(\.identifier)).subtracting([dailyID])
        try #require(!oneShotIDs.isEmpty)
        center.clearLog()

        try await reschedule(at: now.addingTimeInterval(60))

        #expect(pending(dailyID) === original)
        #expect(!center.removedIdentifiers.contains(dailyID))
        #expect(!center.addedIdentifiers.contains(dailyID))
        #expect(oneShotIDs.isSubset(of: Set(center.removedIdentifiers)))
        #expect(oneShotIDs.isSubset(of: Set(center.addedIdentifiers)))
        #expect(Set(center.pending.map(\.identifier)) == oneShotIDs.union([dailyID]))
    }

    /// Чим запит, що вже є в центрі, відрізняється від того, який дав би план.
    /// `legacyCategory` — запит, запланований до кнопки «Нагадати» (стала категорія `"reminder"` лише
    /// з «Перемкнути»); `otherSnoozeCategory` — категорія з іншим N («Нагадати через 10 хв» замість 15);
    /// `noRuleID` — payload без `ruleID`, як у запитів до цієї зміни.
    enum ExistingRequestChange: CaseIterable, Sendable {
        case unchanged, otherComponents, notRepeating, intervalTrigger, otherTitle, otherBody, otherCategory,
             legacyCategory, otherSnoozeCategory, otherPayload, noRuleID
    }

    /// Запит `.daily` для газу (увімкнено) з правилом «завжди, о 09:00 щодня» без повтору — такий, як дав би
    /// план (категорія з «Нагадати через 15 хв»), з однією зміною `change`.
    private func existingDailyRequest(id: String, switchID: UUID, ruleID: UUID,
                                      change: ExistingRequestChange) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = change == .otherTitle ? "Газ" : "Газ горить"
        content.body = change == .otherBody ? "Зараз вимкнено" : "Зараз увімкнено"
        content.sound = .default
        content.categoryIdentifier = switch change {
        case .otherCategory: ""
        case .legacyCategory: "reminder"
        case .otherSnoozeCategory: ReminderNotifications.categoryID(for: ReminderSnooze(amount: 10, unit: .minutes))
        default: ReminderNotifications.categoryID(for: .standard)
        }
        content.userInfo = ReminderPayload(switchID: switchID, ruleID: change == .noRuleID ? nil : ruleID,
                                           wasOn: change != .otherPayload).userInfo
        let trigger: UNNotificationTrigger = switch change {
        case .otherComponents: UNCalendarNotificationTrigger(dateMatching: DateComponents(hour: 10, minute: 0), repeats: true)
        case .notRepeating: UNCalendarNotificationTrigger(dateMatching: DateComponents(hour: 9, minute: 0), repeats: false)
        case .intervalTrigger: UNTimeIntervalNotificationTrigger(timeInterval: 3600, repeats: false)
        default: UNCalendarNotificationTrigger(dateMatching: DateComponents(hour: 9, minute: 0), repeats: true)
        }
        return UNNotificationRequest(identifier: id, content: content, trigger: trigger)
    }

    // Запит з тим самим id уже в центрі (від попереднього перепланування чи запуску): однаковий —
    // лишається тим самим об'єктом, без remove/add; хоч чимось інший — замінюється запитом з плану.
    @Test(arguments: ExistingRequestChange.allCases)
    func existingRepeatingRequestIsKeptOnlyWhenUnchanged(change: ExistingRequestChange) async throws {
        let gas = makeGas(isOn: true)
        let rule = addAtTimeRule(to: gas, hour: 9, minute: 0, repeats: false)
        let dailyID = "reminder.\(gas.uuid.uuidString).\(rule.uuid.uuidString).daily"
        let existing = existingDailyRequest(id: dailyID, switchID: gas.uuid, ruleID: rule.uuid, change: change)
        center.addForeign(existing)

        try await reschedule(at: now)

        #expect(center.pending.filter { $0.identifier == dailyID }.count == 1)
        let current = try #require(pending(dailyID))
        if change == .unchanged {
            #expect(current === existing)
            #expect(!center.removedIdentifiers.contains(dailyID))
            #expect(!center.addedIdentifiers.contains(dailyID))
        } else {
            #expect(current !== existing)
            let trigger = try #require(current.trigger as? UNCalendarNotificationTrigger)
            #expect(trigger.repeats == true)
            #expect(trigger.dateComponents == DateComponents(hour: 9, minute: 0))
            #expect(current.content.title == "Газ горить")
            #expect(current.content.body == "Зараз увімкнено")
            #expect(current.content.categoryIdentifier == ReminderNotifications.categoryID(for: .standard))
            #expect(ReminderPayload(userInfo: current.content.userInfo)
                    == ReminderPayload(switchID: gas.uuid, ruleID: rule.uuid, wasOn: true))
        }
    }

    // Зайвий повторюваний запит прибирається: правило «щодня» стало «у понеділок».
    @Test func obsoleteRepeatingRequestIsRemoved() async throws {
        let gas = makeGas(isOn: true)
        let rule = addAtTimeRule(to: gas, hour: 9, minute: 0, repeats: false)
        let prefix = "reminder.\(gas.uuid.uuidString).\(rule.uuid.uuidString)"
        try await reschedule(at: now)
        try #require(pending("\(prefix).daily") != nil)

        rule.weekdays = .monday
        try await reschedule(at: now.addingTimeInterval(60))

        #expect(Set(center.pending.map(\.identifier)) == ["\(prefix).weekday2"])
    }
}

/// Центр сповіщень у пам'яті для екранних тестів: `pendingBodies` — у порядку спрацювання, зокрема
/// для календарних тригерів (найближче спрацювання). Фейк рахує від справжнього `Date.now`, тому
/// компоненти календарного тригера взято від нього ж — «через ~12 год» у поточному поясі. З переведенням
/// годинника чи без нього найближче спрацювання — десь між 11 і 37 год, тож воно надійно стоїть між
/// інтервальними «через 1 год» і «через 2 дні».
@MainActor
struct InMemoryNotificationCenterOrderTests {
    private func request(_ id: String, body: String, trigger: UNNotificationTrigger) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.body = body
        return UNNotificationRequest(identifier: id, content: content, trigger: trigger)
    }

    @Test func pendingBodiesOrderCalendarTriggerByNextFiring() {
        let center = InMemoryNotificationCenter()
        let inTwelveHours = Calendar.current.dateComponents([.hour, .minute], from: Date.now.addingTimeInterval(12 * 3600))

        center.add(request("later", body: "через 2 дні",
                           trigger: UNTimeIntervalNotificationTrigger(timeInterval: 2 * 24 * 3600, repeats: false)))
        center.add(request("calendar", body: "календарний",
                           trigger: UNCalendarNotificationTrigger(dateMatching: inTwelveHours, repeats: true)))
        center.add(request("sooner", body: "через 1 год",
                           trigger: UNTimeIntervalNotificationTrigger(timeInterval: 3600, repeats: false)))

        #expect(center.pendingBodies == "через 1 год\nкалендарний\nчерез 2 дні")
    }
}
