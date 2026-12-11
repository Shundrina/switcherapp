import UserNotifications

/// Не прив'язано до головного актора: делегат центру сповіщень читає це з будь-якого потоку.
nonisolated enum ReminderNotifications {
    static let toggleActionID = "reminder.toggle"
    /// Назва кнопки — і в підказках про кнопки (`ReminderFormatting.actionsHintLine`).
    static let toggleButtonTitle = "Перемкнути"
    /// Категорія сповіщень, запланованих до кнопки «Нагадати», — лише з «Перемкнути». Лишається
    /// зареєстрованою, щоб уже показані сповіщення не втратили кнопки.
    static let legacyCategoryID = "reminder"
    /// Коли застосунок відкритий, сповіщення все одно показується банером і зі звуком.
    static let presentationOptions: UNNotificationPresentationOptions = [.banner, .list, .sound]

    /// iOS тримає щонайбільше стільки категорій: з більшого набору лишається довільна сотня.
    static let categoryLimit = 100
    private static let categoryPrefix = "reminder."

    /// Кнопки категорії сталі, тож на кожне N «Нагадати через N» — своя категорія. Усіх 240 зареєструвати
    /// не можна (`categoryLimit`) — реєструються лише потрібні (`categories(for:)`).
    static func categoryID(for snooze: ReminderSnooze) -> String {
        categoryPrefix + snooze.code
    }

    /// Зворотне до `categoryID(for:)`; стара й чужі категорії — `nil`.
    static func snooze(forCategoryID categoryID: String) -> ReminderSnooze? {
        guard categoryID.hasPrefix(categoryPrefix) else { return nil }
        return ReminderSnooze(code: categoryID.dropFirst(categoryPrefix.count))
    }

    /// Обидві кнопки спрацьовують без відкриття застосунку.
    static func category(for snooze: ReminderSnooze) -> UNNotificationCategory {
        let snoozeAction = UNNotificationAction(identifier: snooze.actionID,
                                                title: ReminderFormatting.snoozeButtonTitle(snooze), options: [])
        return UNNotificationCategory(identifier: categoryID(for: snooze), actions: [toggleAction, snoozeAction],
                                      intentIdentifiers: [], options: [])
    }

    /// Стара категорія й категорії `snoozes` за порядком, разом не більше `categoryLimit`: спершу мають іти N
    /// поточного плану, далі — уже показаних сповіщень.
    static func categories(for snoozes: [ReminderSnooze]) -> Set<UNNotificationCategory> {
        var unique: [ReminderSnooze] = []
        for snooze in snoozes where !unique.contains(snooze) {
            unique.append(snooze)
        }
        let legacy = UNNotificationCategory(identifier: legacyCategoryID, actions: [toggleAction],
                                            intentIdentifiers: [], options: [])
        return Set(unique.prefix(categoryLimit - 1).map(category(for:))).union([legacy])
    }

    private static var toggleAction: UNNotificationAction {
        UNNotificationAction(identifier: toggleActionID, title: toggleButtonTitle, options: [])
    }
}

protocol ReminderNotificationCenter: AnyObject {
    func setNotificationCategories(_ categories: Set<UNNotificationCategory>) async
    func add(_ request: UNNotificationRequest) async throws
    func pendingNotificationRequests() async -> [UNNotificationRequest]
    func removePendingNotificationRequests(withIdentifiers identifiers: [String]) async
    func deliveredNotificationRequests() async -> [UNNotificationRequest]
    func removeDeliveredNotifications(withIdentifiers identifiers: [String]) async
}

extension UNUserNotificationCenter: ReminderNotificationCenter {
    func deliveredNotificationRequests() async -> [UNNotificationRequest] {
        await deliveredNotifications().map(\.request)
    }
}
