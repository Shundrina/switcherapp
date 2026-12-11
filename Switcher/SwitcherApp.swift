import SwiftData
import SwiftUI

@main
struct SwitcherApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @Environment(\.scenePhase) private var scenePhase
    private let launchOptions = LaunchOptions.current
    /// Для тестового хука `notificationTapSwitchName`: «натискання» — лише повернення з фону.
    @State private var wasInBackground = false

    var body: some Scene {
        WindowGroup {
            RootView(onboarding: launchOptions.onboarding)
                // У тестовому режимі `@AppStorage` пише в окремий набір, а не в налаштування користувача.
                .defaultAppStorage(launchOptions.userDefaults)
                .environment(appDelegate.services.reminders)
                .environment(appDelegate.services.hints)
                .environment(appDelegate.services.router)
                .overlay(alignment: .topLeading) {
                    if let center = appDelegate.services.inMemoryCenter {
                        PendingRemindersProbe(center: center)
                    }
                }
        }
        // Той самий контейнер, що й у нагадувань: дія «Перемкнути» й екрани бачать ті самі дані.
        .modelContainer(appDelegate.services.container)
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active:
                // Повернулися в застосунок: дозвіл могли змінити в Параметрах, час — піти вперед.
                Task { await appDelegate.services.reminders.refresh() }
                if wasInBackground, let name = launchOptions.notificationTapSwitchName {
                    Task { await appDelegate.services.simulateNotificationTap(switchName: name) }
                }
                wasInBackground = false
            case .background:
                wasInBackground = true
            default:
                break
            }
        }
    }
}
