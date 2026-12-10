import Foundation
import SwiftData
import Testing
import UserNotifications
@testable import Switcher

// Натискання на сповіщення відкриває екран перемикача (BACKLOG.md, «План етапу 3», пункт 1).
//
// - Спостережуваний роутер `NotificationRouter` живе в `AppServices` (`services.router`): делегат сповіщень
//   на натискання (`UNNotificationDefaultActionIdentifier`) з нашим payload кладе в нього UUID перемикача.
//   `ContentView` реагує через `onChange(of: router.pendingSwitchID, initial: true)` і скидає запит у `nil`.
//   Кнопки «Перемкнути» й «Нагадати», закриття сповіщення й чужі сповіщення нічого не відкривають.
// - Що робити із запитом, вирішує чиста функція `NotificationNavigation.resolve(switchID:switchExists:hasUnsavedChanges:)`:
//   відкрите вікно з незбереженими змінами (новий перемикач, правило) — застосунок лишається, де був, нічого
//   не губиться; інакше відкриті вікна закриваються і відкривається екран перемикача, а якщо перемикач уже
//   видалено — список.
// - Для екранних тестів (`NotificationTapUITests`): аргумент `-UITestingNotificationTapOnActivate <назва>` разом
//   з `-UITesting` — при кожному поверненні з фону застосунок поводиться так, ніби натиснули сповіщення
//   перемикача з цією назвою (`LaunchOptions.notificationTapSwitchName`).
//
// Очікуваний інтерфейс:
//
//     @MainActor @Observable final class NotificationRouter {
//         init()
//         var pendingSwitchID: UUID?          // ContentView скидає в nil, коли обробив
//         func open(switchID: UUID)
//     }
//     AppServices.router: NotificationRouter
//     nonisolated enum NotificationNavigation: Equatable {
//         case stay, showSwitch(UUID), showList
//         static func resolve(switchID: UUID, switchExists: Bool, hasUnsavedChanges: Bool) -> NotificationNavigation
//     }
//     LaunchOptions.notificationTapOnActivateArgument = "-UITestingNotificationTapOnActivate"
//     LaunchOptions.notificationTapSwitchName: String?

private func fixedUUID(_ number: Int) -> UUID {
    UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", number))!
}

// MARK: - Роутер

@MainActor
struct NotificationRouterTests {
    @Test func startsWithNothingToOpen() {
        #expect(NotificationRouter().pendingSwitchID == nil)
    }

    @Test func openRemembersSwitch() {
        let router = NotificationRouter()

        router.open(switchID: fixedUUID(1))

        #expect(router.pendingSwitchID == fixedUUID(1))
    }

    // Натиснули друге сповіщення, поки перше ще не оброблено, — відкривається друге.
    @Test func laterTapWins() {
        let router = NotificationRouter()

        router.open(switchID: fixedUUID(1))
        router.open(switchID: fixedUUID(2))

        #expect(router.pendingSwitchID == fixedUUID(2))
    }

    // Те саме сповіщення вдруге, після того як перше оброблено: значення знову змінюється — `onChange` спрацює.
    @Test func sameSwitchCanBeOpenedAgainAfterHandling() {
        let router = NotificationRouter()
        router.open(switchID: fixedUUID(1))
        router.pendingSwitchID = nil

        router.open(switchID: fixedUUID(1))

        #expect(router.pendingSwitchID == fixedUUID(1))
    }
}

// MARK: - Куди вести

@MainActor
struct NotificationNavigationTests {
    let switchID = fixedUUID(1)

    @Test func noUnsavedChangesOpensSwitchScreen() {
        #expect(NotificationNavigation.resolve(switchID: switchID, switchExists: true, hasUnsavedChanges: false)
                == .showSwitch(switchID))
    }

    @Test func deletedSwitchOpensList() {
        #expect(NotificationNavigation.resolve(switchID: switchID, switchExists: false, hasUnsavedChanges: false)
                == .showList)
    }

    // Незбережені зміни важливіші за перехід: нічого не губиться — і тоді, коли перемикач уже видалено.
    @Test(arguments: [true, false])
    func unsavedChangesStay(switchExists: Bool) {
        #expect(NotificationNavigation.resolve(switchID: switchID, switchExists: switchExists, hasUnsavedChanges: true)
                == .stay)
    }
}

// MARK: - Делегат сповіщень кладе натискання в роутер

/// Делегата викликають так, як UIKit (селектор із обробником завершення), з `AppServices` у тестовому режимі —
/// як у `NotificationDelegateCompletionTests`.
@MainActor
struct NotificationTapRoutingTests {
    let services: AppServices
    let delegate: AppDelegate
    var container: ModelContainer { services.container }
    let center = UNUserNotificationCenter.current()
    let deliveredAt = TestClock.date(day: 11, hour: 10, minute: 0)

    init() {
        services = AppServices(launchOptions: LaunchOptions(arguments: ["Switcher", LaunchOptions.uiTestingArgument]))
        delegate = AppDelegate(services: services)
    }

    /// Увімкнений перемикач із правилом, збережений. Повертає UUID перемикача й правила.
    private func makeSwitch() throws -> (switchID: UUID, ruleID: UUID) {
        let item = SwitchItem(name: "Газ", icon: SwitchIcon(rawValue: "flame")!, createdAt: TestClock.date(day: 1, hour: 9, minute: 0))
        container.mainContext.insert(item)
        item.setOn(true, at: TestClock.date(day: 11, hour: 8, minute: 0))
        let rule = ReminderRule(condition: .on, amount: 30, unit: .minutes, repeats: true,
                                editedAt: TestClock.date(day: 1, hour: 9, minute: 0))
        container.mainContext.insert(rule)
        rule.item = item
        try container.mainContext.save()
        return (item.uuid, rule.uuid)
    }

    /// Викликає делегата й чекає на обробник завершення.
    private func receive(_ actionIdentifier: String, userInfo: [AnyHashable: Any]) async throws {
        let response = try TestNotifications.response(actionIdentifier: actionIdentifier, userInfo: userInfo, date: deliveredAt)
        let recorder = CompletionRecorder<Bool>()
        let uiKitView: any UNUserNotificationCenterDelegate = delegate
        let called: Void? = uiKitView.userNotificationCenter?(center, didReceive: response, withCompletionHandler: { @Sendable in
            recorder.record(true)
        })
        try #require(called != nil, "AppDelegate має відповідати на didReceive…withCompletionHandler:")
        let calls = try await recorder.waitForCalls()
        try #require(calls.count == 1, "обробник завершення має бути викликано рівно один раз")
    }

    @Test func tapOnNotificationOpensItsSwitch() async throws {
        let (switchID, ruleID) = try makeSwitch()

        try await receive(UNNotificationDefaultActionIdentifier,
                          userInfo: ReminderPayload(switchID: switchID, ruleID: ruleID, wasOn: true).userInfo)

        #expect(services.router.pendingSwitchID == switchID)
    }

    // Сповіщення, заплановане до цієї зміни (без `ruleID`), теж відкриває свій перемикач.
    @Test func tapOnOldNotificationWithoutRuleOpensItsSwitch() async throws {
        let (switchID, _) = try makeSwitch()

        try await receive(UNNotificationDefaultActionIdentifier,
                          userInfo: ReminderPayload(switchID: switchID, wasOn: true).userInfo)

        #expect(services.router.pendingSwitchID == switchID)
    }

    // Перемикач уже видалено — запит однаково йде в роутер: куди вести, вирішує `NotificationNavigation`
    // (список).
    @Test func tapOnNotificationOfDeletedSwitchStillReachesRouter() async throws {
        let deletedID = fixedUUID(999)

        try await receive(UNNotificationDefaultActionIdentifier,
                          userInfo: ReminderPayload(switchID: deletedID, ruleID: fixedUUID(998), wasOn: true).userInfo)

        #expect(services.router.pendingSwitchID == deletedID)
    }

    enum OtherResponse: String, CaseIterable, Sendable {
        case dismiss, toggle, snooze, foreignTap
    }

    // Кнопки «Перемкнути» й «Нагадати», закриття й натискання на чуже сповіщення нічого не відкривають.
    @Test(arguments: OtherResponse.allCases)
    func otherResponsesOpenNothing(_ kind: OtherResponse) async throws {
        let (switchID, ruleID) = try makeSwitch()
        let payload = ReminderPayload(switchID: switchID, ruleID: ruleID, wasOn: true).userInfo

        switch kind {
        case .dismiss: try await receive(UNNotificationDismissActionIdentifier, userInfo: payload)
        case .toggle: try await receive(ReminderNotifications.toggleActionID, userInfo: payload)
        case .snooze: try await receive(ReminderSnooze(amount: 10, unit: .minutes).actionID, userInfo: payload)
        case .foreignTap:
            try await receive(UNNotificationDefaultActionIdentifier, userInfo: ["aps": ["alert": "Інший застосунок"]])
        }

        #expect(services.router.pendingSwitchID == nil)
    }
}

// MARK: - Тестовий хук для екранних тестів

@MainActor
struct LaunchOptionsNotificationTapTests {
    private let executable = "/private/var/containers/Bundle/Application/X/Switcher.app/Switcher"

    @Test func argumentName() {
        #expect(LaunchOptions.notificationTapOnActivateArgument == "-UITestingNotificationTapOnActivate")
    }

    @Test func uiTestingWithArgumentGivesSwitchName() {
        let options = LaunchOptions(arguments: [executable, "-UITesting", "-UITestingNotificationTapOnActivate", "Газ горить"])

        #expect(options.notificationTapSwitchName == "Газ горить")
        #expect(options.isStoredInMemoryOnly == true)
        #expect(options.onboarding == .skipped)
    }

    @Test func argumentOrderDoesNotMatter() {
        let options = LaunchOptions(arguments: [executable, "-UITestingNotificationTapOnActivate", "Праска", "-UITesting"])

        #expect(options.notificationTapSwitchName == "Праска")
    }

    @Test func normalLaunchHasNoHook() {
        #expect(LaunchOptions(arguments: [executable]).notificationTapSwitchName == nil)
        #expect(LaunchOptions(arguments: [executable, "-UITesting"]).notificationTapSwitchName == nil)
    }

    // Без `-UITesting` хук не діє, навіть з аргументом.
    @Test func argumentWithoutUITestingIsIgnored() {
        let options = LaunchOptions(arguments: [executable, "-UITestingNotificationTapOnActivate", "Газ горить"])

        #expect(options.notificationTapSwitchName == nil)
        #expect(options.isStoredInMemoryOnly == false)
    }

    // Аргумент без назви після нього.
    @Test func argumentWithoutNameIsIgnored() {
        let options = LaunchOptions(arguments: [executable, "-UITesting", "-UITestingNotificationTapOnActivate"])

        #expect(options.notificationTapSwitchName == nil)
    }
}
