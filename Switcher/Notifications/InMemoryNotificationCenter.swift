import Foundation
import Observation
import UserNotifications

/// Центр сповіщень у пам'яті для тестового режиму (`-UITesting`): нічого не показує й не питає дозволу.
/// Заплановане видно екранним тестам через `PendingRemindersProbe`. Межі — як в iOS: запитів не більше
/// `ReminderPlanner.limit` (понад це витісняються найраніше додані), категорій не більше
/// `ReminderNotifications.categoryLimit` (iOS лишає довільні, тут — детерміновано перші за відсортованим id).
@Observable
final class InMemoryNotificationCenter: ReminderNotificationCenter {
    private struct Entry {
        let request: UNNotificationRequest
        let fireDate: Date
    }

    private var entries: [Entry] = []
    /// Передані останнім викликом `setNotificationCategories` (кожен виклик замінює весь набір).
    private(set) var categories: Set<UNNotificationCategory> = []

    var pendingBodies: String {
        entries.sorted { $0.fireDate < $1.fireDate }.map(\.request.content.body).joined(separator: "\n")
    }

    /// Як і справжній центр, запит із тим самим id замінює попередній.
    func add(_ request: UNNotificationRequest) {
        let fireDate = Self.nextTriggerDate(of: request.trigger) ?? .now
        entries.removeAll { $0.request.identifier == request.identifier }
        entries.append(Entry(request: request, fireDate: fireDate))
        if entries.count > ReminderPlanner.limit {
            entries.removeFirst(entries.count - ReminderPlanner.limit)
        }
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

    func setNotificationCategories(_ categories: Set<UNNotificationCategory>) {
        let kept = categories.sorted { $0.identifier < $1.identifier }.prefix(ReminderNotifications.categoryLimit)
        self.categories = Set(kept)
    }

    func deliveredNotificationRequests() -> [UNNotificationRequest] {
        []
    }

    func removeDeliveredNotifications(withIdentifiers identifiers: [String]) {}
}
