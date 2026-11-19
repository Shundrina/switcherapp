import Foundation
import Observation
import UserNotifications

/// Центр сповіщень у пам'яті для тестового режиму (`-UITesting`): нічого не показує й не питає дозволу.
/// Заплановане видно екранним тестам через `PendingRemindersProbe`.
@Observable
final class InMemoryNotificationCenter: ReminderNotificationCenter {
    private struct Entry {
        let request: UNNotificationRequest
        let fireDate: Date
    }

    private var entries: [Entry] = []

    /// Тексти запланованих сповіщень у порядку спрацювання, через "\n"; порожньо, якщо нічого.
    var pendingBodies: String {
        entries.sorted { $0.fireDate < $1.fireDate }.map(\.request.content.body).joined(separator: "\n")
    }

    /// Як і справжній центр, запит із тим самим id замінює попередній. Дата спрацювання — найближча
    /// за тригером (інтервальним чи календарним).
    func add(_ request: UNNotificationRequest) {
        let fireDate = Self.nextTriggerDate(of: request.trigger) ?? .now
        entries.removeAll { $0.request.identifier == request.identifier }
        entries.append(Entry(request: request, fireDate: fireDate))
    }

    /// `nextTriggerDate()` є лише в підкласів `UNNotificationTrigger`, яких план використовує.
    private static func nextTriggerDate(of trigger: UNNotificationTrigger?) -> Date? {
        switch trigger {
        case let trigger as UNTimeIntervalNotificationTrigger: trigger.nextTriggerDate()
        case let trigger as UNCalendarNotificationTrigger: trigger.nextTriggerDate()
        default: nil
        }
    }

    func pendingNotificationRequests() -> [UNNotificationRequest] {
        entries.map(\.request)
    }

    func removePendingNotificationRequests(withIdentifiers identifiers: [String]) {
        entries.removeAll { identifiers.contains($0.request.identifier) }
    }

    func setNotificationCategories(_ categories: Set<UNNotificationCategory>) {}

    func deliveredNotificationRequests() -> [UNNotificationRequest] {
        []
    }

    func removeDeliveredNotifications(withIdentifiers identifiers: [String]) {}
}
