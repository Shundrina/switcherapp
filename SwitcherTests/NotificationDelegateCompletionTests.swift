import Foundation
import SwiftData
import Synchronization
import Testing
import UserNotifications
@testable import Switcher

// Баг: застосунок відкритий, користувачка затискає банер нагадування й натискає «Перемкнути» —
// застосунок падає (SIGABRT в `-[UIApplication _performBlockAfterCATransactionCommitSynchronizes:]`).
// UIKit викликає делегата сповіщень у формі з обробником завершення
// (`userNotificationCenter(_:didReceive:withCompletionHandler:)`, `…willPresent…withCompletionHandler:`),
// а обробник завершення має вимогу: лише з головного потоку. Async-реалізація методу делегата експонує
// той самий селектор, і Swift-перехідник кличе обробник там, де закінчився async-метод, — для
// `nonisolated` методу це потік кооперативного пулу.
//
// Вимога: обробник завершення обох методів викликається на головному потоці й рівно один раз;
// для `didReceive` — після того, як дію «Перемкнути» виконано (перемикач перемкнуто, подію записано
// в історію й збережено).
//
// Тест викликає делегата саме так, як UIKit: через протокол `UNUserNotificationCenterDelegate`
// (опційна вимога з `withCompletionHandler` — виклик Objective-C за селектором) з головного потоку.
//
// `AppDelegate` створюється з `AppServices` у тестовому режимі (`-UITesting`): сховище в памʼяті й
// `InMemoryNotificationCenter`, справжній `UNUserNotificationCenter` не чіпається (лише передається
// аргументом `center`, як від UIKit). Для цього потрібен ініціалізатор `AppDelegate(services:)`.

// MARK: - Тестові сповіщення

/// Створює справжні `UNNotification` / `UNNotificationResponse`: публічних ініціалізаторів у них немає,
/// але обидва класи підтримують `NSSecureCoding`, тож їх можна розкодувати з архіву з тими ключами,
/// які вони самі кодують (`request`, `date`; `notification`, `actionIdentifier`).
enum TestNotifications {
    struct DecodingFailed: Error, CustomStringConvertible {
        var description: String {
            "Не вдалося зібрати UNNotification / UNNotificationResponse з архіву — можливо, Apple змінила ключі "
                + "NSCoding. Це збій тестового помічника, а не застосунку."
        }
    }

    static func notification(userInfo: [AnyHashable: Any], date: Date) throws -> UNNotification {
        let content = UNMutableNotificationContent()
        content.title = "Газ"
        content.body = "Увімкнено вже 2 год"
        // Категорія на відповідь делегата не впливає.
        content.categoryIdentifier = "reminder"
        content.userInfo = userInfo
        let request = UNNotificationRequest(identifier: "test-request", content: content, trigger: nil)

        let archiver = NSKeyedArchiver(requiringSecureCoding: true)
        archiver.encode(request, forKey: "request")
        archiver.encode(date, forKey: "date")
        archiver.finishEncoding()
        let unarchiver = try NSKeyedUnarchiver(forReadingFrom: archiver.encodedData)
        guard let notification = UNNotification(coder: unarchiver),
              notification.request.identifier == request.identifier,
              notification.date == date
        else { throw DecodingFailed() }
        return notification
    }

    static func response(actionIdentifier: String, userInfo: [AnyHashable: Any], date: Date) throws -> UNNotificationResponse {
        let notification = try notification(userInfo: userInfo, date: date)

        let archiver = NSKeyedArchiver(requiringSecureCoding: true)
        archiver.encode(notification, forKey: "notification")
        archiver.encode(actionIdentifier, forKey: "actionIdentifier")
        archiver.finishEncoding()
        let unarchiver = try NSKeyedUnarchiver(forReadingFrom: archiver.encodedData)
        guard let response = UNNotificationResponse(coder: unarchiver),
              response.actionIdentifier == actionIdentifier,
              response.notification.request.identifier == notification.request.identifier
        else { throw DecodingFailed() }
        return response
    }
}

// MARK: - Що побачив обробник завершення

/// Стан перемикача, прочитаний зі сховища (новим контекстом — працює з будь-якого потоку).
struct StoredSwitchState: Equatable, Sendable {
    let isOn: Bool
    let eventCount: Int
}

func storedState(of switchID: UUID, in container: ModelContainer) -> StoredSwitchState? {
    let context = ModelContext(container)
    var descriptor = FetchDescriptor<SwitchItem>(predicate: #Predicate { $0.uuid == switchID })
    descriptor.fetchLimit = 1
    guard let item = try? context.fetch(descriptor).first else { return nil }
    return StoredSwitchState(isOn: item.isOn, eventCount: item.events?.count ?? 0)
}

/// Записує кожен виклик обробника завершення: чи на головному потоці й що він побачив.
final class CompletionRecorder<Value: Sendable>: Sendable {
    struct Call: Sendable {
        let isMainThread: Bool
        let value: Value
    }

    private let storage = Mutex<[Call]>([])

    func record(_ value: Value) {
        let isMainThread = Thread.isMainThread
        storage.withLock { $0.append(Call(isMainThread: isMainThread, value: value)) }
    }

    var calls: [Call] {
        storage.withLock { $0 }
    }

    /// Чекає першого виклику (до 5 с), потім ще трохи — щоб помітити повторний виклик.
    func waitForCalls() async throws -> [Call] {
        for _ in 0..<500 where calls.isEmpty {
            try await Task.sleep(for: .milliseconds(10))
        }
        try await Task.sleep(for: .milliseconds(500))
        return calls
    }
}

/// Відповідь на сповіщення, яка нічого не перемикає.
enum NonToggleResponse: String, CaseIterable, Sendable {
    /// Натискання на сам банер.
    case defaultAction
    /// Сповіщення закрили.
    case dismissAction
    /// «Перемкнути», але `userInfo` чуже (не з нашого плану).
    case toggleWithForeignUserInfo
}

// MARK: - Тести

@MainActor
struct NotificationDelegateCompletionTests {
    let services: AppServices
    let delegate: AppDelegate
    var container: ModelContainer { services.container }
    /// Як від UIKit: справжній центр лише передається аргументом, делегат його не використовує.
    let center = UNUserNotificationCenter.current()
    let initiallyToggledAt = TestClock.date(day: 11, hour: 8, minute: 0)
    let deliveredAt = TestClock.date(day: 11, hour: 10, minute: 0)

    init() {
        services = AppServices(launchOptions: LaunchOptions(arguments: ["Switcher", LaunchOptions.uiTestingArgument]))
        delegate = AppDelegate(services: services)
    }

    /// Увімкнений перемикач з однією подією в історії, збережений.
    private func makeSwitchedOnItem() throws -> UUID {
        let item = SwitchItem(name: "Газ", icon: SwitchIcon(rawValue: "flame")!, createdAt: TestClock.date(day: 1, hour: 9, minute: 0))
        container.mainContext.insert(item)
        item.setOn(true, at: initiallyToggledAt)
        try container.mainContext.save()
        return item.uuid
    }

    /// Викликає делегата так, як UIKit: селектор `…didReceiveNotificationResponse:withCompletionHandler:`.
    private func receive(_ response: UNNotificationResponse, recorder: CompletionRecorder<StoredSwitchState?>,
                         switchID: UUID) throws {
        let uiKitView: any UNUserNotificationCenterDelegate = delegate
        let container = self.container
        let called: Void? = uiKitView.userNotificationCenter?(center, didReceive: response, withCompletionHandler: { @Sendable in
            recorder.record(storedState(of: switchID, in: container))
        })
        try #require(called != nil, "AppDelegate має відповідати на didReceive…withCompletionHandler:")
    }

    // Сценарій бага: «Перемкнути» на банері. Обробник — на головному потоці, один раз і вже після того,
    // як перемикач вимкнено й подію записано та збережено.
    @Test func toggleActionCompletesOnMainThreadOnceAfterToggleIsSaved() async throws {
        let switchID = try makeSwitchedOnItem()
        let payload = ReminderPayload(switchID: switchID, wasOn: true)
        let response = try TestNotifications.response(
            actionIdentifier: ReminderNotifications.toggleActionID, userInfo: payload.userInfo, date: deliveredAt
        )
        let recorder = CompletionRecorder<StoredSwitchState?>()

        try receive(response, recorder: recorder, switchID: switchID)
        let calls = try await recorder.waitForCalls()

        #expect(calls.count == 1, "обробник завершення має бути викликано рівно один раз")
        let call = try #require(calls.first, "обробник завершення не викликано")
        #expect(call.isMainThread, "UIKit вимагає викликати обробник завершення на головному потоці")
        #expect(call.value == StoredSwitchState(isOn: false, eventCount: 2),
                "до виклику обробника перемикач має бути вимкнено, а подію — записано й збережено")
    }

    // Інші відповіді (натискання на банер, закриття, чуже `userInfo`) нічого не перемикають, але
    // обробник однаково має бути викликано — на головному потоці й один раз.
    @Test(arguments: NonToggleResponse.allCases)
    func nonToggleResponseCompletesOnMainThreadOnce(_ kind: NonToggleResponse) async throws {
        let switchID = try makeSwitchedOnItem()
        let payload = ReminderPayload(switchID: switchID, wasOn: true).userInfo
        let response = switch kind {
        case .defaultAction:
            try TestNotifications.response(actionIdentifier: UNNotificationDefaultActionIdentifier, userInfo: payload, date: deliveredAt)
        case .dismissAction:
            try TestNotifications.response(actionIdentifier: UNNotificationDismissActionIdentifier, userInfo: payload, date: deliveredAt)
        case .toggleWithForeignUserInfo:
            try TestNotifications.response(
                actionIdentifier: ReminderNotifications.toggleActionID, userInfo: ["aps": ["alert": "Інший застосунок"]],
                date: deliveredAt
            )
        }
        let recorder = CompletionRecorder<StoredSwitchState?>()

        try receive(response, recorder: recorder, switchID: switchID)
        let calls = try await recorder.waitForCalls()

        #expect(calls.count == 1, "обробник завершення має бути викликано рівно один раз")
        let call = try #require(calls.first, "обробник завершення не викликано")
        #expect(call.isMainThread, "UIKit вимагає викликати обробник завершення на головному потоці")
        #expect(call.value == StoredSwitchState(isOn: true, eventCount: 1), "перемикач не мав змінитися")
    }

    // Застосунок відкритий, приходить сповіщення: банер показується, обробник — на головному потоці, один раз.
    @Test func willPresentCompletesOnMainThreadOnceWithBanner() async throws {
        let switchID = try makeSwitchedOnItem()
        let notification = try TestNotifications.notification(
            userInfo: ReminderPayload(switchID: switchID, wasOn: true).userInfo, date: deliveredAt
        )
        let recorder = CompletionRecorder<UNNotificationPresentationOptions>()
        let uiKitView: any UNUserNotificationCenterDelegate = delegate

        let called: Void? = uiKitView.userNotificationCenter?(center, willPresent: notification, withCompletionHandler: { @Sendable options in
            recorder.record(options)
        })
        try #require(called != nil, "AppDelegate має відповідати на willPresent…withCompletionHandler:")
        let calls = try await recorder.waitForCalls()

        #expect(calls.count == 1, "обробник завершення має бути викликано рівно один раз")
        let call = try #require(calls.first, "обробник завершення не викликано")
        #expect(call.isMainThread, "UIKit вимагає викликати обробник завершення на головному потоці")
        #expect(call.value == ReminderNotifications.presentationOptions)
    }
}
