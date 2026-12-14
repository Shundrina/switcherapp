import Foundation

/// Тестовий режим вмикається лише явно аргументом `-UITesting` (його передають екранні тести). Хост модульних
/// тестів (`XCTestConfigurationFilePath` у середовищі) теж не чіпає справжнього сховища й центру сповіщень.
nonisolated struct LaunchOptions: Equatable {
    /// `skipped` і `shown` прапорця `hasSeenOnboarding` не враховують і не записують.
    enum Onboarding: Equatable {
        case stored
        case skipped
        case shown
    }

    /// Картка-зразок «Вигляд у списку» на екрані додавання.
    enum AddPreview: Equatable {
        case autoToggling
        /// Увімкнене кольорове тло розтікається за межі картки — найгірший для натискань стан, — тож
        /// екранні тести ловлять натискання, які перехоплює картка, щоразу.
        case alwaysOn
    }

    enum Notifications: Equatable {
        case system
        case inMemory(permission: NotificationPermission)
        /// Дозволу ще не питали; перший запит «відповідає» `answer` без системного вікна.
        case inMemoryAsking(answer: NotificationPermission)
    }

    static let uiTestingArgument = "-UITesting"
    /// Решта аргументів діють лише разом з `-UITesting`.
    static let showOnboardingArgument = "-UITestingShowOnboarding"
    static let notificationsDeniedArgument = "-UITestingNotificationsDenied"
    /// Так і за замовчуванням у тестовому режимі.
    static let notificationsAllowedArgument = "-UITestingNotificationsAllowed"
    /// Дозволу ще не питали, перший запит «відповідає» «Дозволити» / «Не дозволяти»: екранні тести бачать,
    /// у який момент застосунок питає. Важливіші за `-UITestingNotificationsDenied`.
    static let notificationsAskAllowsArgument = "-UITestingNotificationsAskAllows"
    static let notificationsAskDeniesArgument = "-UITestingNotificationsAskDenies"
    static let resetEmptyStateToggleArgument = "-UITestingResetEmptyStateToggle"
    /// Наступним аргументом — назва перемикача: кожне повернення з фону — як натискання сповіщення
    /// нагадування цього перемикача (справжнього сповіщення екранний тест не натисне).
    static let notificationTapOnActivateArgument = "-UITestingNotificationTapOnActivate"
    /// Окремий набір UserDefaults тестового режиму: на iPhone користувачки екранні тести не чіпають її налаштувань.
    static let uiTestingDefaultsSuiteName = "UITesting"
    /// xcodebuild задає цю змінну середовища, коли запускає застосунок як хост модульних тестів (`TEST_HOST`).
    static let unitTestHostEnvironmentKey = "XCTestConfigurationFilePath"

    /// Тестовий режим — лише в пам'яті: файл сховища не відкривається, тож тести на iPhone користувачки не чіпають її перемикачів.
    let isStoredInMemoryOnly: Bool
    let onboarding: Onboarding
    let addPreview: AddPreview
    let notifications: Notifications
    let resetsEmptyStateToggle: Bool
    /// «Не зараз» і «Зрозуміло» з попереднього запуску в тестовому наборі налаштувань скидаються.
    let resetsNotificationHints: Bool
    let defaultsSuiteName: String?
    let notificationTapSwitchName: String?

    /// `arguments` — як у `ProcessInfo.processInfo.arguments`: перший елемент — шлях до програми.
    /// Аргументи порівнюються повністю, тож схожі рядки тестовий режим не вмикають.
    /// `environment` — як у `ProcessInfo.processInfo.environment`.
    init(arguments: [String], environment: [String: String] = [:]) {
        let flags = Set(arguments.dropFirst())
        guard flags.contains(Self.uiTestingArgument) else {
            // Хост модульних тестів: на старті `AppDelegate` кличе `reminders.start()`, і зі справжнім центром
            // це переписувало б категорії й заплановані запити симулятора. Решта — як у звичайному запуску.
            let isUnitTestHost = environment[Self.unitTestHostEnvironmentKey] != nil
            isStoredInMemoryOnly = isUnitTestHost
            onboarding = .stored
            addPreview = .autoToggling
            notifications = isUnitTestHost ? .inMemory(permission: .allowed) : .system
            resetsEmptyStateToggle = false
            resetsNotificationHints = false
            defaultsSuiteName = nil
            notificationTapSwitchName = nil
            return
        }
        isStoredInMemoryOnly = true
        addPreview = .alwaysOn
        onboarding = flags.contains(Self.showOnboardingArgument) ? .shown : .skipped
        notifications = if flags.contains(Self.notificationsAskAllowsArgument) {
            .inMemoryAsking(answer: .allowed)
        } else if flags.contains(Self.notificationsAskDeniesArgument) {
            .inMemoryAsking(answer: .denied)
        } else {
            .inMemory(permission: flags.contains(Self.notificationsDeniedArgument) ? .denied : .allowed)
        }
        resetsEmptyStateToggle = flags.contains(Self.resetEmptyStateToggleArgument)
        resetsNotificationHints = true
        defaultsSuiteName = Self.uiTestingDefaultsSuiteName
        notificationTapSwitchName = arguments.dropFirst()
            .firstIndex(of: Self.notificationTapOnActivateArgument)
            .flatMap { arguments.indices.contains($0 + 1) ? arguments[$0 + 1] : nil }
    }

    var userDefaults: UserDefaults {
        guard let defaultsSuiteName else { return .standard }
        guard let defaults = UserDefaults(suiteName: defaultsSuiteName) else {
            fatalError("Не вдалося відкрити набір налаштувань «\(defaultsSuiteName)»")
        }
        return defaults
    }

    static let current = LaunchOptions(arguments: ProcessInfo.processInfo.arguments,
                                       environment: ProcessInfo.processInfo.environment)
}

nonisolated extension LaunchOptions.Onboarding {
    func showsList(hasSeenOnboarding: Bool, finishedThisLaunch: Bool) -> Bool {
        switch self {
        case .stored: hasSeenOnboarding || finishedThisLaunch
        case .skipped: true
        case .shown: finishedThisLaunch
        }
    }

    var persistsCompletion: Bool {
        self == .stored
    }
}

nonisolated extension LaunchOptions.AddPreview {
    var startsOn: Bool {
        self == .alwaysOn
    }

    func togglesItself(reduceMotion: Bool) -> Bool {
        switch self {
        case .autoToggling: !reduceMotion
        case .alwaysOn: false
        }
    }
}
