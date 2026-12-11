import Foundation
import SwiftData
import Testing
import UserNotifications
@testable import Switcher

// Відповідь «Нагадати через N» на сповіщення (BACKLOG.md, «План етапу 3», пункт 1) — через
// `ReminderService.handleNotificationResponse(actionIdentifier:userInfo:)`, як і «Перемкнути».
//
// - id дії (`reminder.snooze.m10` / `.h2`) дає N; правило — з `ruleID` у payload. У правило записуються
//   `snoozedAt` (поточний час сервісу) і `snoozeMinutes`, і це одразу зберігається (застосунок у фоні можуть
//   закрити будь-якої миті); далі — перепланування: решта повторів гасне, через N — одне відкладене
//   (`reminder.<switch>.<rule>.snooze`) з тими самими кнопками.
// - Перемикач не перемикається, історія не змінюється.
// - Застаріле сповіщення (`wasOn` у payload ≠ поточний стан) — «Нагадати» ігнорується, як і «Перемкнути».
//   Так само — сповіщення без `ruleID` (заплановані до цієї зміни), видалене правило, чужа дія.
// - Перемикання (у застосунку чи кнопкою «Перемкнути») і зміна правила скасовують відкладене.
//
// Центр сповіщень — `FakeNotificationCenter` з `ReminderSchedulerTests.swift`, годинник — `MutableClock`
// з `ReminderServiceTests.swift`.

@MainActor
struct ReminderSnoozeServiceTests {
    let container: ModelContainer
    var context: ModelContext { container.mainContext }
    let center = FakeNotificationCenter()
    let authorization = FakeNotificationAuthorization(status: .allowed)
    let clock = MutableClock(now: TestClock.date(day: 11, hour: 8, minute: 5))
    /// Свій набір UserDefaults: кнопки сповіщення не пишуть прапорець підказки в налаштування хоста.
    let storage = TestDefaults()
    let service: ReminderService
    let ruleEditedAt = TestClock.date(day: 1, hour: 9, minute: 0)
    /// Газ увімкнули 11 листопада о 08:00.
    let turnedOnAt = TestClock.date(day: 11, hour: 8, minute: 0)

    init() throws {
        let configuration = ModelConfiguration(isStoredInMemoryOnly: true)
        container = try ModelContainer(for: SwitchItem.self, configurations: configuration)
        let testClock = self.clock
        service = ReminderService(
            container: container, center: center, authorization: authorization, systemEvents: NotificationCenter(),
            now: { testClock.now }, calendar: { testClock.calendar }, hints: NotificationHints(defaults: storage.defaults)
        )
    }

    private func makeGas() -> SwitchItem {
        let item = SwitchItem(name: "Газ горить", icon: SwitchIcon(rawValue: "flame")!,
                              createdAt: TestClock.date(day: 1, hour: 9, minute: 0))
        context.insert(item)
        item.setOn(true, at: turnedOnAt)
        return item
    }

    /// «Через `amount` `unit`»; з повтором — 2 рази кожні `interval` `intervalUnit`.
    @discardableResult
    private func addRule(to item: SwitchItem, _ condition: ReminderCondition = .on, _ amount: Int = 30,
                         _ unit: ReminderUnit = .minutes, repeats: Bool = true, every interval: Int = 10,
                         _ intervalUnit: ReminderRepeatUnit = .minutes) -> ReminderRule {
        let rule = ReminderRule(condition: condition, amount: amount, unit: unit, repeats: repeats, editedAt: ruleEditedAt)
        rule.repeatIntervalAmount = interval
        rule.repeatIntervalUnit = intervalUnit
        context.insert(rule)
        rule.item = item
        return rule
    }

    private func snoozeID(_ item: SwitchItem, _ rule: ReminderRule) -> String {
        "reminder.\(item.uuid.uuidString).\(rule.uuid.uuidString).snooze"
    }

    private func pending(_ id: String) -> UNNotificationRequest? {
        center.pending.first { $0.identifier == id }
    }

    private var pendingIDs: Set<String> {
        Set(center.pending.map(\.identifier))
    }

    private func interval(of request: UNNotificationRequest?) -> TimeInterval? {
        (request?.trigger as? UNTimeIntervalNotificationTrigger)?.timeInterval
    }

    /// Інтервали тригерів усіх запланованих запитів (секунди від моменту планування), відсортовані.
    private var pendingIntervals: [TimeInterval] {
        center.pending.compactMap { interval(of: $0) }.sorted()
    }

    private func minutes(_ values: Double...) -> [TimeInterval] {
        values.map { $0 * 60 }
    }

    private func respond(_ actionIdentifier: String, _ payload: ReminderPayload) async {
        await service.handleNotificationResponse(actionIdentifier: actionIdentifier, userInfo: payload.userInfo)
    }

    private let snoozeTenMinutes = ReminderSnooze(amount: 10, unit: .minutes)

    // MARK: - Відкладення

    // Перше нагадування о 08:30, о 08:31 «Нагадати через 10 хв»: повтори 08:40 і 08:50 гаснуть, о 08:41 —
    // одне відкладене з текстом на 08:41 і тими самими кнопками.
    @Test func snoozeActionSnoozesRuleAndReplacesRepeats() async throws {
        let gas = makeGas()
        let rule = addRule(to: gas)
        addRule(to: gas, .off, 2, .hours, repeats: false) // не діє: газ увімкнено
        try context.save()
        await service.start()
        try #require(center.pending.count == 3)
        clock.now = TestClock.date(day: 11, hour: 8, minute: 31)

        await respond(snoozeTenMinutes.actionID, ReminderPayload(switchID: gas.uuid, ruleID: rule.uuid, wasOn: true))

        #expect(rule.snoozedAt == clock.now)
        #expect(rule.snoozeMinutes == 10)
        #expect(gas.isOn == true)
        #expect(gas.sortedEvents.count == 1)
        #expect(pendingIDs == Set([snoozeID(gas, rule)]))
        let request = try #require(pending(snoozeID(gas, rule)))
        #expect(interval(of: request) == TimeInterval(10 * 60))
        #expect(request.trigger?.repeats == false)
        #expect(request.content.title == "Газ горить")
        #expect(request.content.body == "Увімкнено вже 41 хв")
        #expect(request.content.categoryIdentifier == ReminderNotifications.categoryID(for: snoozeTenMinutes))
        #expect(ReminderPayload(userInfo: request.content.userInfo)
                == ReminderPayload(switchID: gas.uuid, ruleID: rule.uuid, wasOn: true))
    }

    // Застосунок у фоні можуть закрити одразу після натискання — відкладення вже в сховищі.
    @Test func snoozeIsSaved() async throws {
        let gas = makeGas()
        let rule = addRule(to: gas)
        try context.save()
        await service.start()
        clock.now = TestClock.date(day: 11, hour: 8, minute: 31)

        await respond(snoozeTenMinutes.actionID, ReminderPayload(switchID: gas.uuid, ruleID: rule.uuid, wasOn: true))

        let ruleID = rule.uuid
        let stored = try ModelContext(container).fetch(FetchDescriptor<ReminderRule>(predicate: #Predicate { $0.uuid == ruleID }))
        #expect(stored.first?.snoozedAt == clock.now)
        #expect(stored.first?.snoozeMinutes == 10)
    }

    // «Нагадати через 2 год»: N у хвилинах — 120.
    @Test func snoozeByHours() async throws {
        let gas = makeGas()
        let rule = addRule(to: gas, every: 2, .hours)
        try context.save()
        await service.start()
        clock.now = TestClock.date(day: 11, hour: 8, minute: 31)

        await respond(ReminderSnooze(amount: 2, unit: .hours).actionID,
                      ReminderPayload(switchID: gas.uuid, ruleID: rule.uuid, wasOn: true))

        #expect(rule.snoozeMinutes == 120)
        #expect(pendingIDs == Set([snoozeID(gas, rule)]))
        #expect(interval(of: pending(snoozeID(gas, rule))) == TimeInterval(2 * 3600))
        #expect(pending(snoozeID(gas, rule))?.content.body == "Увімкнено вже 2 год 31 хв")
        #expect(pending(snoozeID(gas, rule))?.content.categoryIdentifier
                == ReminderNotifications.categoryID(for: ReminderSnooze(amount: 2, unit: .hours)))
    }

    // На відкладеному сповіщенні (08:41) «Нагадати» знову — ще 10 хв.
    @Test func snoozeAgainFromSnoozedNotification() async throws {
        let gas = makeGas()
        let rule = addRule(to: gas)
        try context.save()
        await service.start()
        let payload = ReminderPayload(switchID: gas.uuid, ruleID: rule.uuid, wasOn: true)
        clock.now = TestClock.date(day: 11, hour: 8, minute: 31)
        await respond(snoozeTenMinutes.actionID, payload)
        clock.now = TestClock.date(day: 11, hour: 8, minute: 41)

        await respond(snoozeTenMinutes.actionID, payload)

        #expect(rule.snoozedAt == clock.now)
        #expect(pendingIDs == Set([snoozeID(gas, rule)]))
        #expect(interval(of: pending(snoozeID(gas, rule))) == TimeInterval(10 * 60))
        #expect(pending(snoozeID(gas, rule))?.content.body == "Увімкнено вже 51 хв")
    }

    // MARK: - Що ігнорується

    // Сповіщення заплановане, коли газ був вимкнений («завжди, через 30 хв»); відтоді газ увімкнули.
    @Test func staleNotificationSnoozeIsIgnored() async throws {
        let gas = makeGas()
        let rule = addRule(to: gas, .always)
        try context.save()
        await service.start()
        let before = pendingIDs
        clock.now = TestClock.date(day: 11, hour: 8, minute: 31)

        await respond(snoozeTenMinutes.actionID, ReminderPayload(switchID: gas.uuid, ruleID: rule.uuid, wasOn: false))

        #expect(rule.snoozedAt == nil)
        #expect(gas.isOn == true)
        #expect(pendingIDs == before)
    }

    // Сповіщення, заплановане до цієї зміни, — без `ruleID`: відкладати нічого.
    @Test func snoozeWithoutRuleIDIsIgnored() async throws {
        let gas = makeGas()
        let rule = addRule(to: gas)
        try context.save()
        await service.start()
        let before = pendingIDs
        clock.now = TestClock.date(day: 11, hour: 8, minute: 31)

        await respond(snoozeTenMinutes.actionID, ReminderPayload(switchID: gas.uuid, wasOn: true))

        #expect(rule.snoozedAt == nil)
        #expect(pendingIDs == before)
    }

    // Правило вже видалили.
    @Test func snoozeForDeletedRuleIsIgnored() async throws {
        let gas = makeGas()
        let rule = addRule(to: gas)
        try context.save()
        await service.start()
        let before = pendingIDs
        clock.now = TestClock.date(day: 11, hour: 8, minute: 31)

        await respond(snoozeTenMinutes.actionID,
                      ReminderPayload(switchID: gas.uuid, ruleID: UUID(), wasOn: true))

        #expect(rule.snoozedAt == nil)
        #expect(pendingIDs == before)
    }

    // Не наша дія «Нагадати» (N поза 1…120), натискання на сповіщення, закриття — нічого не відкладають.
    @Test(arguments: ["reminder.snooze.m0", "reminder.snooze.m121", "reminder.snooze.x10",
                      UNNotificationDefaultActionIdentifier, UNNotificationDismissActionIdentifier])
    func otherActionsDoNotSnooze(actionIdentifier: String) async throws {
        let gas = makeGas()
        let rule = addRule(to: gas)
        try context.save()
        await service.start()
        let before = pendingIDs
        clock.now = TestClock.date(day: 11, hour: 8, minute: 31)

        await respond(actionIdentifier, ReminderPayload(switchID: gas.uuid, ruleID: rule.uuid, wasOn: true))

        #expect(rule.snoozedAt == nil)
        #expect(gas.isOn == true)
        #expect(pendingIDs == before)
    }

    // MARK: - Що скасовує відкладене

    // Вимкнули й знову увімкнули в застосунку — відкладеного немає, план від нового перемикання (08:36).
    @Test func toggleInAppCancelsSnooze() async throws {
        let gas = makeGas()
        let rule = addRule(to: gas)
        try context.save()
        await service.start()
        clock.now = TestClock.date(day: 11, hour: 8, minute: 31)
        await respond(snoozeTenMinutes.actionID, ReminderPayload(switchID: gas.uuid, ruleID: rule.uuid, wasOn: true))
        try #require(pendingIDs == Set([snoozeID(gas, rule)]))

        clock.now = TestClock.date(day: 11, hour: 8, minute: 35)
        gas.setOn(false, at: clock.now)
        await service.didToggle(gas)
        #expect(pending(snoozeID(gas, rule)) == nil)

        clock.now = TestClock.date(day: 11, hour: 8, minute: 36)
        gas.setOn(true, at: clock.now)
        await service.didToggle(gas)

        #expect(pending(snoozeID(gas, rule)) == nil)
        #expect(pendingIntervals == minutes(30, 40, 50))
    }

    // «Перемкнути» на відкладеному сповіщенні — газ вимкнено, відкладеного більше немає.
    @Test func toggleActionCancelsSnooze() async throws {
        let gas = makeGas()
        let rule = addRule(to: gas, .always)
        try context.save()
        await service.start()
        let payload = ReminderPayload(switchID: gas.uuid, ruleID: rule.uuid, wasOn: true)
        clock.now = TestClock.date(day: 11, hour: 8, minute: 31)
        await respond(snoozeTenMinutes.actionID, payload)
        try #require(pendingIDs == Set([snoozeID(gas, rule)]))
        clock.now = TestClock.date(day: 11, hour: 8, minute: 41)

        await respond(ReminderNotifications.toggleActionID, payload)

        #expect(gas.isOn == false)
        #expect(pending(snoozeID(gas, rule)) == nil)
        // «Завжди, через 30 хв» — від вимкнення о 08:41: 09:11, 09:21, 09:31.
        #expect(pendingIntervals == minutes(30, 40, 50))
    }

    // Змінили правило («через 45 хв» замість 30) — відкладеного немає, план — за новим правилом.
    @Test func editingRuleCancelsSnooze() async throws {
        let gas = makeGas()
        let rule = addRule(to: gas)
        try context.save()
        await service.start()
        clock.now = TestClock.date(day: 11, hour: 8, minute: 31)
        await respond(snoozeTenMinutes.actionID, ReminderPayload(switchID: gas.uuid, ruleID: rule.uuid, wasOn: true))
        try #require(pendingIDs == Set([snoozeID(gas, rule)]))

        clock.now = TestClock.date(day: 11, hour: 8, minute: 35)
        var draft = ReminderRuleDraft(rule: rule)
        draft.amount = 45
        draft.apply(to: rule, at: clock.now)
        try context.save()
        await service.reschedule()

        #expect(pending(snoozeID(gas, rule)) == nil)
        // 08:45, 08:55, 09:05 від 08:35.
        #expect(pendingIntervals == minutes(10, 20, 30))
    }

    // «Зберегти» без змін — це не зміна правила: відкладене лишається.
    @Test func savingRuleWithoutChangesKeepsSnooze() async throws {
        let gas = makeGas()
        let rule = addRule(to: gas)
        try context.save()
        await service.start()
        clock.now = TestClock.date(day: 11, hour: 8, minute: 31)
        await respond(snoozeTenMinutes.actionID, ReminderPayload(switchID: gas.uuid, ruleID: rule.uuid, wasOn: true))

        clock.now = TestClock.date(day: 11, hour: 8, minute: 35)
        ReminderRuleDraft(rule: rule).apply(to: rule, at: clock.now)
        try context.save()
        await service.reschedule()

        #expect(pendingIDs == Set([snoozeID(gas, rule)]))
        #expect(interval(of: pending(snoozeID(gas, rule))) == TimeInterval(6 * 60))
    }
}

// MARK: - Делегат сповіщень: «Нагадати» з банера

/// Відкладення правила, прочитане зі сховища новим контекстом (працює з будь-якого потоку).
struct StoredSnooze: Equatable, Sendable {
    let snoozedAt: Date?
    let snoozeMinutes: Int
}

func storedSnooze(of ruleID: UUID, in container: ModelContainer) -> StoredSnooze? {
    let context = ModelContext(container)
    var descriptor = FetchDescriptor<ReminderRule>(predicate: #Predicate { $0.uuid == ruleID })
    descriptor.fetchLimit = 1
    guard let rule = try? context.fetch(descriptor).first else { return nil }
    return StoredSnooze(snoozedAt: rule.snoozedAt, snoozeMinutes: rule.snoozeMinutes)
}

/// Як `NotificationDelegateCompletionTests`: делегата викликають так, як UIKit (селектор із обробником
/// завершення), з `AppServices` у тестовому режимі.
@MainActor
struct NotificationDelegateSnoozeTests {
    let services: AppServices
    let delegate: AppDelegate
    var container: ModelContainer { services.container }
    let center = UNUserNotificationCenter.current()
    let deliveredAt = TestClock.date(day: 11, hour: 10, minute: 0)

    init() {
        services = AppServices(launchOptions: LaunchOptions(arguments: ["Switcher", LaunchOptions.uiTestingArgument]))
        delegate = AppDelegate(services: services)
    }

    // «Нагадати» на банері: обробник завершення — на головному потоці, один раз і вже після того, як
    // відкладення записано в сховище.
    @Test func snoozeActionCompletesOnMainThreadOnceAfterSnoozeIsSaved() async throws {
        let item = SwitchItem(name: "Газ", icon: SwitchIcon(rawValue: "flame")!, createdAt: TestClock.date(day: 1, hour: 9, minute: 0))
        container.mainContext.insert(item)
        item.setOn(true, at: .now.addingTimeInterval(-3600))
        let rule = ReminderRule(condition: .on, amount: 30, unit: .minutes, repeats: true, editedAt: TestClock.date(day: 1, hour: 9, minute: 0))
        container.mainContext.insert(rule)
        rule.item = item
        try container.mainContext.save()
        let ruleID = rule.uuid
        let payload = ReminderPayload(switchID: item.uuid, ruleID: ruleID, wasOn: true)
        let response = try TestNotifications.response(
            actionIdentifier: ReminderSnooze(amount: 10, unit: .minutes).actionID, userInfo: payload.userInfo,
            date: deliveredAt
        )
        let recorder = CompletionRecorder<StoredSnooze?>()
        let container = self.container

        let uiKitView: any UNUserNotificationCenterDelegate = delegate
        let called: Void? = uiKitView.userNotificationCenter?(self.center, didReceive: response, withCompletionHandler: { @Sendable in
            recorder.record(storedSnooze(of: ruleID, in: container))
        })
        try #require(called != nil, "AppDelegate має відповідати на didReceive…withCompletionHandler:")
        let calls = try await recorder.waitForCalls()

        #expect(calls.count == 1, "обробник завершення має бути викликано рівно один раз")
        let call = try #require(calls.first, "обробник завершення не викликано")
        #expect(call.isMainThread, "UIKit вимагає викликати обробник завершення на головному потоці")
        #expect(call.value?.snoozedAt != nil, "до виклику обробника відкладення має бути збережено")
        #expect(call.value?.snoozeMinutes == 10)
    }
}
