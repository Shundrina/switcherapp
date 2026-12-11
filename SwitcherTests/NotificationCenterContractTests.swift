import Foundation
import SwiftData
import Testing
import UserNotifications
@testable import Switcher

// Контрактні тести центру сповіщень: те, що код сповіщень вважає правдою про iOS (таблиця «Припущення про iOS»
// у BACKLOG.md), звіряється зі справжнім `UNUserNotificationCenter.current()` у симуляторі. Ті самі перевірки
// проходять і фейки (`FakeNotificationCenter`, `InMemoryNotificationCenter`), тож фейк, що поводиться не так,
// як iOS, сам стає падінням (урок: зі 241 категорією на iPhone не було жодної кнопки, бо iOS тримає лише 100,
// а фейки межі не мали й усі тести пройшли).
//
// Що встановлено на симуляторі вручну (2026-12-10) і що тут перевіряється автоматично:
// - категорій щонайбільше 100: зі 101, 128 чи 241 лишаються довільні 100; до 100 включно — усі;
// - запланованих щонайбільше 64: понад 64 лишаються ОСТАННІ ДОДАНІ, а не найраніші за датою;
// - календарний тригер, категорія й `userInfo` повертаються з центру такими, як додані (`Bool` — як `1`).
//
// Справжній центр:
// - дозвіл — `.provisional` (без діалогу); перший `add` після нього може впасти з `UNErrorDomain` 2003
//   («Source is not authorized») — повторюється кожні 200 мс, до 5 с; дозвіл скидається, коли xcodebuild
//   перевстановлює застосунок;
// - власні запити мають id з префіксом `contract.`; запити, які будує `ReminderScheduler` (id `reminder.<uuid>…`
//   з новими UUID), проходять через `ScopedSpyCenter`, який бачить і прибирає лише свої; після тесту прибирається
//   тільки своє, а категорії й чужі заплановані запити застосунку (якщо тест межі 64 їх витіснив) повертаються;
// - набір `.serialized`: усі тести на справжньому центрі — лише тут.

/// Що iOS тримає для одного застосунку (див. коментар угорі).
enum IOSNotificationLimits {
    static let categories = 100
    static let pending = 64
}

enum ContractCenterKind: String, CaseIterable, Sendable, CustomTestStringConvertible {
    case system
    case fake
    case inMemory

    var testDescription: String { rawValue }

    /// Справжній центр — лише в симуляторі: на iPhone це центр користувачки, і тест межі 64 витіснив би її
    /// нагадування (повернуті вони почали б відлік наново, а якщо процес уб'ють — зникли б), а категорії на час
    /// тестів замінилися б. На пристрої лишаються тільки фейки.
    static var testable: [ContractCenterKind] {
        #if targetEnvironment(simulator)
        allCases
        #else
        [.fake, .inMemory]
        #endif
    }
}

/// Центр для контрактного тесту й те, що протокол `ReminderNotificationCenter` не дає: зареєстровані категорії
/// й прибирання за собою.
@MainActor
final class ContractCenter {
    static let idPrefix = "contract."

    let kind: ContractCenterKind
    let center: any ReminderNotificationCenter
    private let readCategories: () async -> Set<UNNotificationCategory>

    /// Лише для справжнього центру: що було до тесту.
    private var savedCategories: Set<UNNotificationCategory> = []
    private var savedForeignPending: [UNNotificationRequest] = []
    /// id не з префіксом `contract.`, які тест додав (через `ScopedSpyCenter`).
    var trackedIDs: Set<String> = []

    private init(kind: ContractCenterKind, center: any ReminderNotificationCenter,
                 readCategories: @escaping () async -> Set<UNNotificationCategory>) {
        self.kind = kind
        self.center = center
        self.readCategories = readCategories
    }

    /// Центр, з яким працює тіло; після тіла (і коли воно кинуло помилку) прибирається лише своє.
    static func with(_ kind: ContractCenterKind,
                     _ body: (ContractCenter) async throws -> Void) async throws {
        let contract = try await make(kind)
        do {
            try await body(contract)
        } catch {
            await contract.cleanUp()
            throw error
        }
        await contract.cleanUp()
    }

    private static func make(_ kind: ContractCenterKind) async throws -> ContractCenter {
        switch kind {
        case .fake:
            let fake = FakeNotificationCenter()
            return ContractCenter(kind: kind, center: fake, readCategories: { fake.categories })
        case .inMemory:
            let inMemory = InMemoryNotificationCenter()
            return ContractCenter(kind: kind, center: inMemory, readCategories: { inMemory.categories })
        case .system:
            #if !targetEnvironment(simulator)
            // Захист на випадок, якщо `.system` колись потрапить в аргументи не через `testable`.
            try #require(Bool(false), "Справжній центр сповіщень у тестах — лише в симуляторі")
            #endif
            let system = UNUserNotificationCenter.current()
            let contract = ContractCenter(kind: kind, center: system,
                                          readCategories: { await system.notificationCategories() })
            try await contract.prepareSystem(system)
            return contract
        }
    }

    private func prepareSystem(_ system: UNUserNotificationCenter) async throws {
        // Перший виклик справжнього центру після встановлення застосунку чекає 25–135 с (симулятор реєструє
        // щойно встановлений застосунок); далі виклики — мілісекунди.
        // Залишки впалого раніше прогону.
        let leftovers = await system.pendingNotificationRequests().map(\.identifier).filter(Self.isContractID)
        system.removePendingNotificationRequests(withIdentifiers: leftovers)

        savedCategories = await system.notificationCategories()
        savedForeignPending = await system.pendingNotificationRequests().filter { !Self.isContractID($0.identifier) }

        let granted = try await system.requestAuthorization(options: [.provisional, .alert, .sound])
        try #require(granted, "Тимчасовий дозвіл (.provisional) не дано — сповіщення симулятора заборонено вручну?")

        // Дозвіл доходить до центру не одразу: пробний запит повторюється, доки центр його не прийме.
        let probe = UNNotificationRequest(identifier: Self.idPrefix + "probe", content: Self.content(),
                                          trigger: UNTimeIntervalNotificationTrigger(timeInterval: 3600, repeats: false))
        try await add(probe)
        system.removePendingNotificationRequests(withIdentifiers: [probe.identifier])
    }

    static func isContractID(_ identifier: String) -> Bool {
        identifier.hasPrefix(idPrefix)
    }

    static func content(title: String = "Контрактний тест", categoryID: String = "",
                        userInfo: [AnyHashable: Any] = [:]) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = "Перевірка припущень про iOS"
        content.categoryIdentifier = categoryID
        content.userInfo = userInfo
        return content
    }

    /// На справжньому центрі повторює запит, доки центр не перестане відповідати «не дозволено» (до 5 с).
    func add(_ request: UNNotificationRequest) async throws {
        guard kind == .system else {
            try await center.add(request)
            return
        }
        let deadline = ContinuousClock.now + .seconds(5)
        while true {
            do {
                try await center.add(request)
                return
            } catch let error as NSError
                where error.domain == UNErrorDomain && [1, 2003].contains(error.code)
                && ContinuousClock.now < deadline {
                try await Task.sleep(for: .milliseconds(200))
            }
        }
    }

    func registeredCategories() async -> Set<UNNotificationCategory> {
        await readCategories()
    }

    func pending() async -> [UNNotificationRequest] {
        await center.pendingNotificationRequests()
    }

    /// Лише справжній центр: прибирає свої запити, повертає категорії й витіснені чужі запити.
    private func cleanUp() async {
        guard kind == .system else { return }
        let pendingNow = await center.pendingNotificationRequests()
        let own = pendingNow.map(\.identifier).filter { Self.isContractID($0) || trackedIDs.contains($0) }
        await center.removePendingNotificationRequests(withIdentifiers: own)

        let present = Set(pendingNow.map(\.identifier))
        for request in savedForeignPending where !present.contains(request.identifier) {
            try? await center.add(request)
        }
        await center.setNotificationCategories(savedCategories)
    }
}

/// Обгортка-«шпигун»: передає виклики центру й записує їх. Бачить і прибирає лише запити, які додала сама, —
/// тож `ReminderScheduler` на справжньому центрі не чіпає чужих запитів застосунку в симуляторі.
@MainActor
final class ScopedSpyCenter: ReminderNotificationCenter {
    private let base: ContractCenter
    private var ownIDs: Set<String> = []
    private(set) var addedIdentifiers: [String] = []
    private(set) var removedIdentifiers: [String] = []

    init(_ base: ContractCenter) {
        self.base = base
    }

    func clearLog() {
        addedIdentifiers = []
        removedIdentifiers = []
    }

    func setNotificationCategories(_ categories: Set<UNNotificationCategory>) async {
        await base.center.setNotificationCategories(categories)
    }

    func add(_ request: UNNotificationRequest) async throws {
        ownIDs.insert(request.identifier)
        base.trackedIDs.insert(request.identifier)
        try await base.add(request)
        addedIdentifiers.append(request.identifier)
    }

    func pendingNotificationRequests() async -> [UNNotificationRequest] {
        await base.center.pendingNotificationRequests().filter { ownIDs.contains($0.identifier) }
    }

    func removePendingNotificationRequests(withIdentifiers identifiers: [String]) async {
        let own = identifiers.filter(ownIDs.contains)
        removedIdentifiers += own
        await base.center.removePendingNotificationRequests(withIdentifiers: own)
    }

    func deliveredNotificationRequests() async -> [UNNotificationRequest] {
        await base.center.deliveredNotificationRequests().filter { ownIDs.contains($0.identifier) }
    }

    func removeDeliveredNotifications(withIdentifiers identifiers: [String]) async {
        await base.center.removeDeliveredNotifications(withIdentifiers: identifiers.filter(ownIDs.contains))
    }
}

@MainActor
@Suite(.serialized)
struct NotificationCenterContractTests {
    let container: ModelContainer
    var context: ModelContext { container.mainContext }
    let calendar = TestClock.calendar
    /// Середа, 11.11.2026, 08:05 за Києвом.
    let now = TestClock.date(day: 11, hour: 8, minute: 5)
    let ruleEditedAt = TestClock.date(day: 1, hour: 9, minute: 0)

    init() throws {
        let configuration = ModelConfiguration(isStoredInMemoryOnly: true)
        container = try ModelContainer(for: SwitchItem.self, configurations: configuration)
    }

    // MARK: - Категорії

    // Найгірший для реєстрації випадок: потрібні всі 240 N — `categories(for:)` дає 99 різних N і стару, разом 100.
    // Центр повертає їх усі, і в кожної — обидві кнопки: «Перемкнути» й «Нагадати через N» (у старої — лише
    // «Перемкнути»).
    @Test(arguments: ContractCenterKind.testable)
    func worstCaseCategoriesAreAllKeptWithBothButtons(kind: ContractCenterKind) async throws {
        try await ContractCenter.with(kind) { contract in
            let categories = ReminderNotifications.categories(for: ReminderSnooze.all)
            try #require(categories.count == IOSNotificationLimits.categories)

            await contract.center.setNotificationCategories(categories)
            let registered = await contract.registeredCategories()

            #expect(Set(registered.map(\.identifier)) == Set(categories.map(\.identifier)))
            for category in registered {
                let actions = category.actions.map { [$0.identifier, $0.title] }
                if category.identifier == ReminderNotifications.legacyCategoryID {
                    #expect(actions == [[ReminderNotifications.toggleActionID, "Перемкнути"]])
                } else {
                    let snooze = try #require(ReminderNotifications.snooze(forCategoryID: category.identifier))
                    #expect(actions == [[ReminderNotifications.toggleActionID, "Перемкнути"],
                                        [snooze.actionID, ReminderFormatting.snoozeButtonTitle(snooze)]],
                            "категорія \(category.identifier)")
                }
            }
        }
    }

    // Сторожовий: зі 101 категорії iOS лишає не більше 100 (і лише з переданих). Якщо iOS колись підніме межу —
    // тест упаде, і `ReminderNotifications.categoryLimit` можна буде переглянути.
    @Test(arguments: ContractCenterKind.testable)
    func moreThanHundredCategoriesKeepAtMostHundred(kind: ContractCenterKind) async throws {
        try await ContractCenter.with(kind) { contract in
            let ids = (0...100).map { ContractCenter.idPrefix + "category." + String(format: "%03d", $0) }
            let categories = Set(ids.map {
                UNNotificationCategory(identifier: $0, actions: [], intentIdentifiers: [], options: [])
            })
            try #require(categories.count == IOSNotificationLimits.categories + 1)

            await contract.center.setNotificationCategories(categories)
            let registered = Set((await contract.registeredCategories()).map(\.identifier))

            #expect(registered.count <= IOSNotificationLimits.categories)
            #expect(registered.isSubset(of: Set(ids)))
        }
    }

    // Межа застосунку не більша за межу iOS.
    @Test func appCategoryLimitFitsIOS() {
        #expect(ReminderNotifications.categoryLimit <= IOSNotificationLimits.categories)
        #expect(ReminderPlanner.limit <= IOSNotificationLimits.pending)
    }

    // MARK: - Межа 64

    // Сторожовий: 71 запит (спершу щоденний календарний, потім 70 разових) — лишаються 64 останні додані.
    // Разові додано від найпізнішого до найранішого за датою, тож викинуті — найраніше додані, але найпізніші
    // за датою: iOS витісняє за порядком додавання, не за датою.
    @Test(arguments: ContractCenterKind.testable)
    func overSixtyFourPendingKeepsLastAdded(kind: ContractCenterKind) async throws {
        try await ContractCenter.with(kind, PendingLimitScenarios.overSixtyFourKeepsLastAdded)
    }

    // Видалення встигає до додавання. `ReminderScheduler` не чіпає незмінених повторюваних запитів, тож саме вони
    // в центрі найраніше додані — і саме їх iOS витіснила б першими, якби `removePendingNotificationRequests`
    // ще не застосувалося, коли йдуть нові `add`. 64 запити (перший — календарний), прибрати 10 останніх
    // і одразу (як планувальник: без очікування) додати 10 нових — перші додані, зокрема календарний, лишаються.
    @Test(arguments: ContractCenterKind.testable)
    func removalIsAppliedBeforeFollowingAdds(kind: ContractCenterKind) async throws {
        try await ContractCenter.with(kind, PendingLimitScenarios.removalIsAppliedBeforeFollowingAdds)
    }

    // MARK: - Запит, прочитаний із центру

    nonisolated static let payloads = [
        ReminderPayload(switchID: UUID(uuidString: "11111111-1111-1111-1111-111111111111")!,
                        ruleID: UUID(uuidString: "22222222-2222-2222-2222-222222222222")!, wasOn: true),
        ReminderPayload(switchID: UUID(uuidString: "33333333-3333-3333-3333-333333333333")!,
                        ruleID: UUID(uuidString: "44444444-4444-4444-4444-444444444444")!, wasOn: false),
        // Як у сповіщень, запланованих до кнопки «Нагадати».
        ReminderPayload(switchID: UUID(uuidString: "55555555-5555-5555-5555-555555555555")!, wasOn: true),
    ]

    // `userInfo` з центру (де `Bool` повертається як `NSNumber`) читається в той самий `ReminderPayload`.
    @Test(arguments: ContractCenterKind.testable, payloads)
    func payloadSurvivesRoundTrip(kind: ContractCenterKind, payload: ReminderPayload) async throws {
        try await ContractCenter.with(kind) { contract in
            let id = ContractCenter.idPrefix + "payload"
            try await contract.add(UNNotificationRequest(
                identifier: id,
                content: ContractCenter.content(categoryID: ReminderNotifications.categoryID(for: .standard),
                                                userInfo: payload.userInfo),
                trigger: UNCalendarNotificationTrigger(dateMatching: DateComponents(hour: 9, minute: 0), repeats: true)
            ))

            let pending = await contract.pending()
            let request = try #require(pending.first { $0.identifier == id })

            #expect(ReminderPayload(userInfo: request.content.userInfo) == payload)
            #expect(request.content.categoryIdentifier == ReminderNotifications.categoryID(for: .standard))
        }
    }

    // MARK: - Планувальник на справжньому центрі

    enum RepeatingSchedule: String, CaseIterable, Sendable, CustomTestStringConvertible {
        /// Щодня о 09:00 — один запит `.daily` з `hour`+`minute`.
        case daily
        /// У понеділок і п'ятницю о 22:30 — запити `.weekday2` і `.weekday6` з `hour`+`minute`+`weekday`.
        case weekdays

        var testDescription: String { rawValue }
    }

    private func makeGas(isOn: Bool) -> SwitchItem {
        let item = SwitchItem(name: "Газ горить", icon: SwitchIcon(rawValue: "flame")!,
                              createdAt: TestClock.date(day: 1, hour: 9, minute: 0))
        context.insert(item)
        if isOn {
            item.setOn(true, at: TestClock.date(day: 11, hour: 8, minute: 0))
        }
        return item
    }

    private func reschedule(_ scheduler: ReminderScheduler, at date: Date) async throws {
        try await scheduler.reschedule(try context.fetch(FetchDescriptor<SwitchItem>()), now: date, calendar: calendar)
    }

    // Найважливіше: повторюваний календарний запит, прочитаний назад із центру, `ReminderScheduler` визнає
    // незміненим (`isUnchangedRepeating`) — повторне перепланування з тим самим станом його не видаляє й не додає
    // наново. Інакше щоденне нагадування перестворювалося б щоразу й могло загубитися в мить спрацювання.
    @Test(arguments: ContractCenterKind.testable, RepeatingSchedule.allCases)
    func unchangedRepeatingRequestsAreNotReplaced(kind: ContractCenterKind,
                                                  schedule: RepeatingSchedule) async throws {
        try await ContractCenter.with(kind) { contract in
            let spy = ScopedSpyCenter(contract)
            let scheduler = ReminderScheduler(center: spy)
            let gas = makeGas(isOn: true)
            let rule = switch schedule {
            case .daily:
                ReminderRule(condition: .always, hour: 9, minute: 0, weekdays: .all, repeats: false,
                             editedAt: ruleEditedAt)
            case .weekdays:
                ReminderRule(condition: .always, hour: 22, minute: 30, weekdays: [.monday, .friday], repeats: false,
                             editedAt: ruleEditedAt)
            }
            context.insert(rule)
            rule.item = gas
            try context.save()
            let prefix = "reminder.\(gas.uuid.uuidString).\(rule.uuid.uuidString)"
            let repeatingIDs: Set<String> = switch schedule {
            case .daily: ["\(prefix).daily"]
            case .weekdays: ["\(prefix).weekday2", "\(prefix).weekday6"]
            }

            try await reschedule(scheduler, at: now)
            try #require(Set(spy.addedIdentifiers) == repeatingIDs, "Перше перепланування не додало запитів правила")
            let pendingAfterFirst = await spy.pendingNotificationRequests()
            try #require(Set(pendingAfterFirst.map(\.identifier)) == repeatingIDs)
            spy.clearLog()

            try await reschedule(scheduler, at: now.addingTimeInterval(60))

            #expect(spy.removedIdentifiers.isEmpty, "Незмінений повторюваний запит видалено")
            #expect(spy.addedIdentifiers.isEmpty, "Незмінений повторюваний запит додано наново")
            let pendingAfterSecond = await spy.pendingNotificationRequests()
            #expect(Set(pendingAfterSecond.map(\.identifier)) == repeatingIDs)
        }
    }

    // Після перепланування кожен наш запит у центрі має зареєстровану категорію з кнопками «Перемкнути» й
    // «Нагадати через N» свого правила: щоденне з повторами кожні 7 хв — N = 7 хв; «через 30 хв» без повтору —
    // N = 15 хв.
    @Test(arguments: ContractCenterKind.testable)
    func everyScheduledRequestHasRegisteredCategoryWithItsSnoozeButton(kind: ContractCenterKind) async throws {
        try await ContractCenter.with(kind) { contract in
            let spy = ScopedSpyCenter(contract)
            let scheduler = ReminderScheduler(center: spy)
            let gas = makeGas(isOn: true)
            let daily = ReminderRule(condition: .always, hour: 9, minute: 0, weekdays: .all, repeats: true,
                                     editedAt: ruleEditedAt)
            daily.repeatIntervalAmount = 7
            daily.repeatIntervalUnit = .minutes
            context.insert(daily)
            daily.item = gas
            let afterDuration = ReminderRule(condition: .on, amount: 30, unit: .minutes, repeats: false,
                                             editedAt: ruleEditedAt)
            context.insert(afterDuration)
            afterDuration.item = gas
            try context.save()
            let expectedSnoozes = [daily.uuid: ReminderSnooze(amount: 7, unit: .minutes),
                                   afterDuration.uuid: ReminderSnooze.standard]

            try await reschedule(scheduler, at: now)

            let requests = await spy.pendingNotificationRequests()
            try #require(!requests.isEmpty, "Перепланування не додало запитів")
            #expect(Set(requests.compactMap { ReminderPayload(userInfo: $0.content.userInfo)?.ruleID })
                    == Set(expectedSnoozes.keys))
            let registered = await contract.registeredCategories()
            for request in requests {
                let ruleID = try #require(ReminderPayload(userInfo: request.content.userInfo)?.ruleID)
                let snooze = try #require(expectedSnoozes[ruleID])
                guard let category = registered.first(where: { $0.identifier == request.content.categoryIdentifier })
                else {
                    Issue.record("Категорію «\(request.content.categoryIdentifier)» запиту \(request.identifier) не зареєстровано")
                    continue
                }
                #expect(category.actions.map(\.identifier) == [ReminderNotifications.toggleActionID, snooze.actionID],
                        "запит \(request.identifier)")
                #expect(category.actions.last?.title == ReminderFormatting.snoozeButtonTitle(snooze))
            }
        }
    }
}

// MARK: - Детермінована межа категорій у фейках

/// Фейки обрізають категорії понад 100 детерміновано й «на зло»: лишаються перші 100 за відсортованим id
/// (iOS лишає довільні 100 — тест з фейком має падати щоразу, а не через раз).
@MainActor
struct NotificationCenterFakeLimitTests {
    @Test(arguments: [ContractCenterKind.fake, .inMemory])
    func categoriesBeyondHundredKeepFirstHundredBySortedID(kind: ContractCenterKind) async throws {
        try await ContractCenter.with(kind) { contract in
            // Як до виправлення: усі 240 «Нагадати через N» і стара — 241.
            let categories = Set(ReminderSnooze.all.map(ReminderNotifications.category(for:)))
                .union([UNNotificationCategory(identifier: ReminderNotifications.legacyCategoryID,
                                               actions: [], intentIdentifiers: [], options: [])])
            try #require(categories.count == 241)

            await contract.center.setNotificationCategories(categories)
            let registered = (await contract.registeredCategories()).map(\.identifier)

            #expect(Set(registered)
                    == Set(categories.map(\.identifier).sorted().prefix(IOSNotificationLimits.categories)))
        }
    }

    // Кожен виклик замінює весь набір: після обрізаного набору менший набір повертається повністю.
    @Test(arguments: [ContractCenterKind.fake, .inMemory])
    func smallerSetAfterTrimmedOneIsKeptWhole(kind: ContractCenterKind) async throws {
        try await ContractCenter.with(kind) { contract in
            await contract.center.setNotificationCategories(ReminderNotifications.categories(for: ReminderSnooze.all))
            let small = ReminderNotifications.categories(for: [ReminderSnooze(amount: 2, unit: .hours)])

            await contract.center.setNotificationCategories(small)

            let registered = await contract.registeredCategories()
            #expect(Set(registered.map(\.identifier)) == Set(small.map(\.identifier)))
        }
    }

    // Межа 64 фейків — і в швидкому прогоні, який пропускає `NotificationCenterContractTests`.
    @Test(arguments: [ContractCenterKind.fake, .inMemory])
    func overSixtyFourPendingKeepsLastAdded(kind: ContractCenterKind) async throws {
        try await ContractCenter.with(kind, PendingLimitScenarios.overSixtyFourKeepsLastAdded)
    }

    @Test(arguments: [ContractCenterKind.fake, .inMemory])
    func removalIsAppliedBeforeFollowingAdds(kind: ContractCenterKind) async throws {
        try await ContractCenter.with(kind, PendingLimitScenarios.removalIsAppliedBeforeFollowingAdds)
    }

    // Запит, доданий понад 64, витісняє найраніше доданий — і серед запитів, доданих як чужі.
    @Test func fakeForeignRequestsCountTowardsSixtyFour() {
        let center = FakeNotificationCenter()
        for index in 0..<IOSNotificationLimits.pending {
            center.addForeign(UNNotificationRequest(
                identifier: "чуже.\(index)", content: UNMutableNotificationContent(),
                trigger: UNTimeIntervalNotificationTrigger(timeInterval: 3600, repeats: false)
            ))
        }

        center.addForeign(UNNotificationRequest(
            identifier: "чуже.нове", content: UNMutableNotificationContent(),
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: 3600, repeats: false)
        ))

        #expect(center.pending.count == IOSNotificationLimits.pending)
        #expect(!center.pending.contains { $0.identifier == "чуже.0" })
        #expect(center.pending.last?.identifier == "чуже.нове")
    }
}

// MARK: - Сценарії межі 64 (спільні для контрактних тестів і швидкого прогону фейків)

@MainActor
enum PendingLimitScenarios {
    private static func calendarRequest(_ id: String) -> UNNotificationRequest {
        UNNotificationRequest(
            identifier: id, content: ContractCenter.content(),
            trigger: UNCalendarNotificationTrigger(dateMatching: DateComponents(hour: 9, minute: 0), repeats: true)
        )
    }

    private static func oneShotRequest(_ id: String, after interval: TimeInterval) -> UNNotificationRequest {
        UNNotificationRequest(identifier: id, content: ContractCenter.content(),
                              trigger: UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false))
    }

    private static func keptIDs(_ contract: ContractCenter, prefix: String) async -> Set<String> {
        Set(await contract.pending().map(\.identifier).filter { $0.hasPrefix(prefix) })
    }

    /// 71 запит (спершу щоденний календарний, потім 70 разових) — лишаються 64 останні додані. Разові додано від
    /// найпізнішого до найранішого за датою, тож викинуті — найраніше додані, але найпізніші за датою: iOS
    /// витісняє за порядком додавання, не за датою.
    static func overSixtyFourKeepsLastAdded(_ contract: ContractCenter) async throws {
        let prefix = ContractCenter.idPrefix + "limit."
        let calendarID = prefix + "calendar"
        let oneShotIDs = (0..<70).map { prefix + String(format: "%02d", $0) }

        try await contract.add(calendarRequest(calendarID))
        for (index, id) in oneShotIDs.enumerated() {
            try await contract.add(oneShotRequest(id, after: TimeInterval((80 - index) * 600)))
        }

        let kept = await keptIDs(contract, prefix: prefix)
        let addedInOrder = [calendarID] + oneShotIDs

        #expect(kept.count == IOSNotificationLimits.pending)
        #expect(kept == Set(addedInOrder.suffix(IOSNotificationLimits.pending)))
        #expect(!kept.contains(calendarID), "Найраніше доданий календарний запит мав бути витіснений")
    }

    /// 64 запити (перший — календарний), через протокол прибрати 10 останніх доданих і одразу додати 10 нових:
    /// лишаються всі перші додані, зокрема календарний, і 10 нових — разом 64.
    static func removalIsAppliedBeforeFollowingAdds(_ contract: ContractCenter) async throws {
        let prefix = ContractCenter.idPrefix + "order."
        let calendarID = prefix + "calendar"
        let oneShotIDs = (0..<(IOSNotificationLimits.pending - 1)).map { prefix + String(format: "%02d", $0) }
        let newIDs = (0..<10).map { prefix + "new." + String(format: "%02d", $0) }

        try await contract.add(calendarRequest(calendarID))
        for (index, id) in oneShotIDs.enumerated() {
            try await contract.add(oneShotRequest(id, after: TimeInterval(3600 + index * 600)))
        }
        let before = await keptIDs(contract, prefix: prefix)
        try #require(before == Set([calendarID] + oneShotIDs), "Не вдалося запланувати 64 запити")

        let removed = Array(oneShotIDs.suffix(10))
        await contract.center.removePendingNotificationRequests(withIdentifiers: removed)
        for (index, id) in newIDs.enumerated() {
            try await contract.add(oneShotRequest(id, after: TimeInterval(1800 + index * 60)))
        }

        let kept = await keptIDs(contract, prefix: prefix)
        let firstAdded = Set([calendarID] + oneShotIDs.dropLast(10))

        #expect(kept.contains(calendarID), "Найраніше доданий календарний запит витіснено: видалення не встигло")
        #expect(firstAdded.subtracting(kept).isEmpty, "Витіснено перші додані: \(firstAdded.subtracting(kept).sorted())")
        #expect(kept == firstAdded.union(newIDs))
        #expect(kept.count == IOSNotificationLimits.pending)
    }
}
