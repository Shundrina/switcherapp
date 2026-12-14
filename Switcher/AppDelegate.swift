import SwiftData
import SwiftUI
import UIKit
import UserNotifications

/// Спільні для застосунку сховище, нагадування й перехід до перемикача зі сповіщення. Один екземпляр
/// на процес — у `AppDelegate`, бо дія «Перемкнути» може прийти, коли застосунок запущено у фоні й жодного
/// екрана ще немає.
final class AppServices {
    let container: ModelContainer
    let reminders: ReminderService
    /// Ті самі, що в `reminders.hints`.
    let hints: NotificationHints
    let router = NotificationRouter()
    /// Центр сповіщень у пам'яті — лише в тестовому режимі (для `PendingRemindersProbe`).
    let inMemoryCenter: InMemoryNotificationCenter?

    init(launchOptions: LaunchOptions) {
        // Скидання буває лише в тестовому режимі, тож стирається ключ в окремому тестовому наборі,
        // а не в налаштуваннях користувача.
        if launchOptions.resetsEmptyStateToggle {
            launchOptions.userDefaults.removeObject(forKey: EmptyStateToggle.storageKey)
        }
        hints = NotificationHints(defaults: launchOptions.userDefaults)
        // Тестовий набір налаштувань живе між запусками, а кожен екранний тест починає з чистого стану.
        if launchOptions.resetsNotificationHints {
            hints.reset()
        }

        do {
            let configuration = ModelConfiguration(isStoredInMemoryOnly: launchOptions.isStoredInMemoryOnly)
            container = try ModelContainer(for: SwitchItem.self, configurations: configuration)
        } catch {
            fatalError("Не вдалося відкрити сховище: \(error)")
        }

        switch launchOptions.notifications {
        case .system:
            let center = UNUserNotificationCenter.current()
            inMemoryCenter = nil
            reminders = ReminderService(container: container, center: center, authorization: center, hints: hints)
        case .inMemory(let permission):
            let center = InMemoryNotificationCenter()
            inMemoryCenter = center
            reminders = ReminderService(
                container: container, center: center, authorization: FixedNotificationAuthorization(permission),
                hints: hints
            )
        case .inMemoryAsking(let answer):
            let center = InMemoryNotificationCenter()
            inMemoryCenter = center
            reminders = ReminderService(
                container: container, center: center, authorization: AskingNotificationAuthorization(answer: answer),
                hints: hints
            )
        }
    }

    /// Натискання на сповіщення нагадування відкриває екран перемикача; кнопки обробляють нагадування.
    func handleNotificationResponse(actionIdentifier: String, userInfo: [AnyHashable: Any]) async {
        if actionIdentifier == UNNotificationDefaultActionIdentifier,
           let payload = ReminderPayload(userInfo: userInfo) {
            router.open(switchID: payload.switchID)
        }
        await reminders.handleNotificationResponse(actionIdentifier: actionIdentifier, userInfo: userInfo)
    }

    /// Тестовий хук `-UITestingNotificationTapOnActivate`: натискання на сповіщення перемикача з цією назвою
    /// тим самим шляхом, що й у делегаті. Такого перемикача немає — як сповіщення вже видаленого.
    func simulateNotificationTap(switchName: String) async {
        let item = (try? container.mainContext.fetch(FetchDescriptor<SwitchItem>()))?.first { $0.name == switchName }
        let payload = ReminderPayload(switchID: item?.uuid ?? UUID(), wasOn: item?.isOn ?? false)
        await handleNotificationResponse(actionIdentifier: UNNotificationDefaultActionIdentifier,
                                         userInfo: payload.userInfo)
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    let services: AppServices

    init(services: AppServices) {
        self.services = services
        super.init()
    }

    /// Для `@UIApplicationDelegateAdaptor`.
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

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        ReminderNotifications.presentationOptions
    }

    /// UIKit дізнається про завершення вже після того, як перемикання збережено.
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        await services.handleNotificationResponse(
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
