import SwiftData
import SwiftUI
import UIKit
import UserNotifications

/// Спільні для застосунку сховище й нагадування. Один екземпляр на процес — у `AppDelegate`, бо дія
/// «Перемкнути» може прийти, коли застосунок запущено у фоні й жодного екрана ще немає.
final class AppServices {
    let container: ModelContainer
    let reminders: ReminderService
    /// Центр сповіщень у пам'яті — лише в тестовому режимі (для `PendingRemindersProbe`).
    let inMemoryCenter: InMemoryNotificationCenter?

    init(launchOptions: LaunchOptions) {
        // До показу екранів: стан картинки-перемикача — як на першому запуску. Скидання буває лише
        // в тестовому режимі, тож стирається ключ в окремому тестовому наборі, а не в налаштуваннях користувача.
        if launchOptions.resetsEmptyStateToggle {
            launchOptions.userDefaults.removeObject(forKey: EmptyStateToggle.storageKey)
        }

        do {
            // Звичайний запуск — сховище на диску; екранні тести (`-UITesting`) — лише в пам'яті,
            // тож файл сховища на диску не відкривається.
            let configuration = ModelConfiguration(isStoredInMemoryOnly: launchOptions.isStoredInMemoryOnly)
            container = try ModelContainer(for: SwitchItem.self, configurations: configuration)
        } catch {
            fatalError("Не вдалося відкрити сховище: \(error)")
        }

        switch launchOptions.notifications {
        case .system:
            let center = UNUserNotificationCenter.current()
            inMemoryCenter = nil
            reminders = ReminderService(container: container, center: center, authorization: center)
        case .inMemory(let permission):
            let center = InMemoryNotificationCenter()
            inMemoryCenter = center
            reminders = ReminderService(
                container: container, center: center, authorization: FixedNotificationAuthorization(permission)
            )
        }
    }
}

/// Делегат застосунку: при запуску підключає нагадування й приймає відповіді на сповіщення.
final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    let services: AppServices

    init(services: AppServices) {
        self.services = services
        super.init()
    }

    /// Для `@UIApplicationDelegateAdaptor`: сервіси за аргументами запуску.
    override convenience init() {
        self.init(services: AppServices(launchOptions: .current))
    }

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        // Делегат треба призначити до кінця запуску: інакше відповідь на сповіщення, через яку
        // застосунок запустився у фоні, не дійде.
        if services.inMemoryCenter == nil {
            UNUserNotificationCenter.current().delegate = self
        }
        Task { await services.reminders.start() }
        return true
    }

    // Обидва методи делегата — на головному акторі, не `nonisolated`: UIKit викликає їх у формі
    // з обробником завершення, а Swift кличе цей обробник там, де закінчився async-метод. UIKit
    // вимагає головного потоку: виклик з фонового потоку зупиняє застосунок (так падала «Перемкнути»).

    /// Застосунок відкритий — сповіщення все одно показується банером.
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        ReminderNotifications.presentationOptions
    }

    /// Відповідь на сповіщення: дія виконується на головному акторі, де живе контекст сховища, і UIKit
    /// дізнається про завершення вже після того, як перемикання збережено.
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        await services.reminders.handleNotificationResponse(
            actionIdentifier: response.actionIdentifier,
            userInfo: response.notification.request.content.userInfo
        )
    }
}

/// Лише в тестовому режимі: невидимий елемент, `accessibilityValue` якого — тексти запланованих
/// сповіщень у порядку спрацювання. Натискань не перехоплює.
struct PendingRemindersProbe: View {
    let center: InMemoryNotificationCenter

    var body: some View {
        Color.clear
            .frame(width: 1, height: 1)
            .allowsHitTesting(false)
            .accessibilityElement()
            .accessibilityLabel("Заплановані нагадування")
            .accessibilityValue(center.pendingBodies)
            .accessibilityIdentifier("pendingRemindersProbe")
    }
}
