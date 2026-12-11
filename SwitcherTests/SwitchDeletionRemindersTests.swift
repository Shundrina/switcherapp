import Foundation
import SwiftData
import Testing
import UserNotifications
@testable import Switcher

/// `SwitchDeletion.delete(_:from:reminders:)` — спільне для «Видалити» в списку й на екрані перемикача:
/// видаляє перемикач і прибирає його заплановані й показані нагадування, не чіпаючи чужих.
@MainActor
struct SwitchDeletionRemindersTests {
    let container: ModelContainer
    var context: ModelContext { container.mainContext }
    let center = FakeNotificationCenter()
    let now = TestClock.date(day: 11, hour: 8, minute: 5)
    /// Свій набір UserDefaults: кнопки сповіщення не пишуть прапорець підказки в налаштування хоста.
    let storage = TestDefaults()
    let service: ReminderService

    init() throws {
        let configuration = ModelConfiguration(isStoredInMemoryOnly: true)
        container = try ModelContainer(for: SwitchItem.self, configurations: configuration)
        let now = self.now
        service = ReminderService(
            container: container, center: center,
            authorization: FakeNotificationAuthorization(status: .allowed), systemEvents: NotificationCenter(),
            now: { now }, calendar: { TestClock.calendar }, hints: NotificationHints(defaults: storage.defaults)
        )
    }

    private func makeSwitch(_ name: String, icon: String) -> SwitchItem {
        let item = SwitchItem(name: name, icon: SwitchIcon(rawValue: icon)!, createdAt: TestClock.date(day: 1, hour: 9, minute: 0))
        context.insert(item)
        item.setOn(true, at: TestClock.date(day: 11, hour: 8, minute: 0))
        let rule = ReminderRule(condition: .on, amount: 30, unit: .minutes, repeats: false,
                                editedAt: TestClock.date(day: 1, hour: 9, minute: 0))
        context.insert(rule)
        rule.item = item
        return item
    }

    private func delivered(for item: SwitchItem) -> [UNNotificationRequest] {
        ReminderPlanner.plan(for: [ReminderSwitchSnapshot(item)], now: now, calendar: TestClock.calendar).map { reminder in
            let content = UNMutableNotificationContent()
            content.title = reminder.title
            content.body = reminder.body
            content.userInfo = reminder.payload.userInfo
            return UNNotificationRequest(identifier: reminder.id, content: content, trigger: nil)
        }
    }

    @Test func deleteRemovesSwitchAndOnlyItsReminders() async throws {
        let gas = makeSwitch("Газ горить", icon: "flame")
        let iron = makeSwitch("Праска", icon: "powerplug")
        try context.save()
        await service.start()
        center.delivered = delivered(for: gas) + delivered(for: iron)
        let ironDelivered = delivered(for: iron).map(\.identifier)
        try #require(center.pending.count == 2)

        await SwitchDeletion.delete(gas, from: context, reminders: service).value

        #expect(try context.fetch(FetchDescriptor<SwitchItem>()).map(\.name) == ["Праска"])
        #expect(center.pending.map(\.content.title) == ["Праска"])
        #expect(center.delivered.map(\.identifier) == ironDelivered)
    }

    // Без служби нагадувань (наприклад, у превʼю) перемикач однаково видаляється.
    @Test func deleteWithoutReminderServiceStillDeletesSwitch() async throws {
        let gas = makeSwitch("Газ горить", icon: "flame")
        try context.save()

        await SwitchDeletion.delete(gas, from: context, reminders: nil).value

        #expect(try context.fetch(FetchDescriptor<SwitchItem>()).isEmpty)
    }
}
