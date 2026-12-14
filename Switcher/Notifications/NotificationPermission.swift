import UserNotifications

nonisolated enum NotificationPermission: Equatable, Sendable {
    /// Ще не питали — системне вікно покажеться при збереженні правила.
    case notDetermined
    case denied
    case allowed

    init(_ status: UNAuthorizationStatus) {
        switch status {
        case .notDetermined: self = .notDetermined
        case .denied: self = .denied
        case .authorized, .provisional, .ephemeral: self = .allowed
        @unknown default: self = .allowed
        }
    }

    var showsDisabledNotice: Bool {
        self == .denied
    }
}

protocol NotificationAuthorizing: AnyObject {
    /// Без системного вікна.
    func permission() async -> NotificationPermission
    func requestPermission() async -> NotificationPermission
}

extension UNUserNotificationCenter: NotificationAuthorizing {
    nonisolated func permission() async -> NotificationPermission {
        NotificationPermission(await notificationSettings().authorizationStatus)
    }

    nonisolated func requestPermission() async -> NotificationPermission {
        // Помилка запиту означає, що дозволу немає; що саме вирішено — покаже `permission()`.
        _ = try? await requestAuthorization(options: [.alert, .sound])
        return await permission()
    }
}

/// Тестовий режим: дозвіл заданий аргументом запуску, системне вікно не показується.
final class FixedNotificationAuthorization: NotificationAuthorizing {
    private let status: NotificationPermission

    init(_ status: NotificationPermission) {
        self.status = status
    }

    func permission() -> NotificationPermission {
        status
    }

    func requestPermission() -> NotificationPermission {
        status
    }
}

/// Тестовий режим: дозволу ще не питали; запит «відповідає» `answer` без системного вікна, далі дозвіл — `answer`.
final class AskingNotificationAuthorization: NotificationAuthorizing {
    private let answer: NotificationPermission
    private var status = NotificationPermission.notDetermined

    init(answer: NotificationPermission) {
        self.answer = answer
    }

    func permission() -> NotificationPermission {
        status
    }

    func requestPermission() -> NotificationPermission {
        status = answer
        return status
    }
}
