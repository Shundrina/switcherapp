import Foundation
import SwiftData
import Testing
import UserNotifications
@testable import Switcher

// Етап 3, гілка «Дії сповіщення» (BACKLOG.md, «План етапу 3», пункт 1): кнопка «Нагадати через N» у кожному
// сповіщенні нагадування, поруч із «Перемкнути».
//
// - N береться з правила, без нового поля: є повтори — інтервал повторів, як його ввели («10 хв», «1 год»,
//   «60 хв»); повторів немає (чи їхні числа некоректні й планувальник їх не планує) — 15 хв.
// - Категорія на кожне N: 1…120 хв і 1…120 год (240 можливих); у кожній — «Перемкнути» й «Нагадати через N».
//   iOS тримає щонайбільше 100 категорій (з більшого набору лишає довільні 100), тож реєструються лише
//   потрібні — див. `ReminderCategoryRegistrationTests`. id дії — `reminder.snooze.m10` / `reminder.snooze.h2`.
// - Обидві кнопки спрацьовують без відкриття застосунку.
// - Текст кнопки — «Нагадати через 10 хв», «Нагадати через 1 год»: між числом і одиницею нерозривний
//   пробіл (як у рядку правила), після «через» — звичайний.
// - `ruleID` у payload: «Нагадати» має знати, яке правило відкласти. Сповіщення, заплановані до цієї зміни,
//   `ruleID` не мають — «Перемкнути» на них працює й далі.
//
// Очікуваний інтерфейс:
//
//     nonisolated struct ReminderSnooze: Hashable, Sendable {
//         let amount: Int                   // 1…120
//         let unit: ReminderRepeatUnit      // .minutes / .hours
//         init(amount: Int, unit: ReminderRepeatUnit)
//         static let standard: ReminderSnooze   // 15 хв — для правила без повторів
//         static let all: [ReminderSnooze]      // 1…120 хв і 1…120 год
//         var minutes: Int                  // 2 год → 120
//         var actionID: String              // "reminder.snooze.m10", "reminder.snooze.h2"
//         init?(actionID: String)           // зворотне; чуже чи поза 1…120 — nil
//     }
//     ReminderFormatting.snoozeButtonTitle(_ snooze: ReminderSnooze) -> String
//     ReminderNotifications.categoryID(for: ReminderSnooze) -> String
//     ReminderNotifications.category(for: ReminderSnooze) -> UNNotificationCategory
//     ReminderNotifications.categories(for: [ReminderSnooze]) -> Set<UNNotificationCategory>  // ≤ 100, зі старою «reminder»
//     ReminderPayload(switchID: UUID, ruleID: UUID? = nil, wasOn: Bool), `let ruleID: UUID?`
//     ReminderRule.snoozedAt: Date? = nil, ReminderRule.snoozeMinutes: Int (зі значенням за замовчуванням)
//     ReminderRuleSnapshot: `snoozedAt: Date?`, `snoozeMinutes: Int` (параметри ініціалізатора перед `editedAt:`,
//         за замовчуванням `nil` і `0`)
//     PlannedReminder.snooze: ReminderSnooze — яку кнопку «Нагадати через N» має сповіщення

private func fixedUUID(_ number: Int) -> UUID {
    UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", number))!
}

// MARK: - N і id дії

@MainActor
struct ReminderSnoozeValueTests {
    @Test func standardIsFifteenMinutes() {
        #expect(ReminderSnooze.standard == ReminderSnooze(amount: 15, unit: .minutes))
        #expect(ReminderSnooze.standard.minutes == 15)
    }

    @Test(arguments: [
        (ReminderSnooze(amount: 1, unit: .minutes), 1),
        (ReminderSnooze(amount: 10, unit: .minutes), 10),
        (ReminderSnooze(amount: 120, unit: .minutes), 120),
        (ReminderSnooze(amount: 1, unit: .hours), 60),
        (ReminderSnooze(amount: 2, unit: .hours), 120),
        (ReminderSnooze(amount: 120, unit: .hours), 7200)
    ])
    func minutes(snooze: ReminderSnooze, expected: Int) {
        #expect(snooze.minutes == expected)
    }

    @Test(arguments: [
        (ReminderSnooze(amount: 10, unit: .minutes), "reminder.snooze.m10"),
        (ReminderSnooze(amount: 1, unit: .minutes), "reminder.snooze.m1"),
        (ReminderSnooze(amount: 120, unit: .minutes), "reminder.snooze.m120"),
        (ReminderSnooze(amount: 2, unit: .hours), "reminder.snooze.h2"),
        (ReminderSnooze(amount: 1, unit: .hours), "reminder.snooze.h1"),
        (ReminderSnooze(amount: 120, unit: .hours), "reminder.snooze.h120")
    ])
    func actionID(snooze: ReminderSnooze, expected: String) {
        #expect(snooze.actionID == expected)
        #expect(ReminderSnooze(actionID: expected) == snooze)
    }

    // 60 хв і 1 год — різні кнопки: N таке, як його ввели в правилі.
    @Test func sixtyMinutesIsNotOneHour() {
        let minutes = ReminderSnooze(amount: 60, unit: .minutes)
        let hour = ReminderSnooze(amount: 1, unit: .hours)

        #expect(minutes.actionID != hour.actionID)
        #expect(ReminderNotifications.categoryID(for: minutes) != ReminderNotifications.categoryID(for: hour))
    }

    // Дія не з наших категорій — не відкладення.
    @Test(arguments: [
        "reminder.snooze.m0", "reminder.snooze.m121", "reminder.snooze.h0", "reminder.snooze.h121",
        "reminder.snooze.m-5", "reminder.snooze.d2", "reminder.snooze.m", "reminder.snooze.", "reminder.snooze.m10x",
        "reminder.toggle", UNNotificationDefaultActionIdentifier, UNNotificationDismissActionIdentifier, ""
    ])
    func foreignActionIDIsNotSnooze(actionID: String) {
        #expect(ReminderSnooze(actionID: actionID) == nil)
    }

    @Test func allCoversOneToHundredTwentyMinutesAndHours() {
        let all = ReminderSnooze.all

        #expect(all.count == 240)
        #expect(Set(all) == Set((1...120).map { ReminderSnooze(amount: $0, unit: .minutes) }
            + (1...120).map { ReminderSnooze(amount: $0, unit: .hours) }))
    }
}

// MARK: - Текст кнопки

@MainActor
struct ReminderSnoozeTitleTests {
    @Test(arguments: [
        (ReminderSnooze(amount: 10, unit: .minutes), "Нагадати через 10\u{00A0}хв"),
        (ReminderSnooze(amount: 15, unit: .minutes), "Нагадати через 15\u{00A0}хв"),
        (ReminderSnooze(amount: 1, unit: .minutes), "Нагадати через 1\u{00A0}хв"),
        (ReminderSnooze(amount: 60, unit: .minutes), "Нагадати через 60\u{00A0}хв"),
        (ReminderSnooze(amount: 120, unit: .minutes), "Нагадати через 120\u{00A0}хв"),
        (ReminderSnooze(amount: 1, unit: .hours), "Нагадати через 1\u{00A0}год"),
        (ReminderSnooze(amount: 2, unit: .hours), "Нагадати через 2\u{00A0}год"),
        (ReminderSnooze(amount: 5, unit: .hours), "Нагадати через 5\u{00A0}год"),
        (ReminderSnooze(amount: 120, unit: .hours), "Нагадати через 120\u{00A0}год")
    ])
    func buttonTitle(snooze: ReminderSnooze, expected: String) {
        #expect(ReminderFormatting.snoozeButtonTitle(snooze) == expected)
    }

    // Та сама назва — на кнопці в категорії.
    @Test(arguments: [ReminderSnooze(amount: 10, unit: .minutes), ReminderSnooze(amount: 1, unit: .hours), .standard])
    func categoryButtonUsesTitle(snooze: ReminderSnooze) throws {
        let action = try #require(ReminderNotifications.category(for: snooze).actions.first { $0.identifier == snooze.actionID })

        #expect(action.title == ReminderFormatting.snoozeButtonTitle(snooze))
    }
}

// MARK: - Категорії

@MainActor
struct ReminderSnoozeCategoryTests {
    @Test(arguments: [ReminderSnooze(amount: 10, unit: .minutes), ReminderSnooze(amount: 2, unit: .hours), .standard])
    func categoryHasToggleAndSnoozeOnly(snooze: ReminderSnooze) {
        let category = ReminderNotifications.category(for: snooze)

        #expect(category.identifier == ReminderNotifications.categoryID(for: snooze))
        #expect(category.actions.count == 2)
        #expect(Set(category.actions.map(\.identifier)) == [ReminderNotifications.toggleActionID, snooze.actionID])
    }

    // Натискання «Нагадати» не відкриває застосунок.
    @Test(arguments: [ReminderSnooze(amount: 10, unit: .minutes), ReminderSnooze(amount: 2, unit: .hours)])
    func snoozeActionDoesNotOpenTheApp(snooze: ReminderSnooze) throws {
        let action = try #require(ReminderNotifications.category(for: snooze).actions.first { $0.identifier == snooze.actionID })

        #expect(!action.options.contains(.foreground))
    }

    // Кожне з 240 N має свою категорію з різним id — з «Перемкнути» і своєю «Нагадати через N». Реєструються
    // не всі одразу (iOS тримає щонайбільше 100 категорій), а лише потрібні — див. `ReminderCategoryRegistrationTests`.
    @Test func everySnoozeHasItsOwnCategory() {
        let ids = ReminderSnooze.all.map { ReminderNotifications.categoryID(for: $0) }

        #expect(Set(ids).count == 240)
        for snooze in ReminderSnooze.all {
            let category = ReminderNotifications.category(for: snooze)
            #expect(category.identifier == ReminderNotifications.categoryID(for: snooze))
            #expect(Set(category.actions.map(\.identifier)) == [ReminderNotifications.toggleActionID, snooze.actionID],
                    "\(snooze)")
        }
    }
}

/// Стара стала категорія `"reminder"` (лише «Перемкнути»). Що вона завжди зареєстрована — у
/// `ReminderCategoryRegistrationTests`.
@MainActor
struct ReminderLegacyCategoryTests {
    // Нові сповіщення стару категорію не беруть: id категорій із «Нагадати» — інші.
    @Test func snoozeCategoriesDoNotReuseLegacyID() {
        #expect(!ReminderSnooze.all.map { ReminderNotifications.categoryID(for: $0) }.contains("reminder"))
    }
}

// MARK: - `ruleID` у payload

@MainActor
struct ReminderPayloadRuleTests {
    @Test(arguments: [true, false])
    func ruleIDSurvivesUserInfoRoundTrip(wasOn: Bool) {
        let payload = ReminderPayload(switchID: fixedUUID(42), ruleID: fixedUUID(7), wasOn: wasOn)

        let decoded = ReminderPayload(userInfo: payload.userInfo)

        #expect(decoded == payload)
        #expect(decoded?.ruleID == fixedUUID(7))
    }

    @Test func userInfoWithRuleIsPropertyListSerializable() {
        let payload = ReminderPayload(switchID: fixedUUID(42), ruleID: fixedUUID(7), wasOn: true)

        #expect(PropertyListSerialization.propertyList(NSDictionary(dictionary: payload.userInfo), isValidFor: .binary))
    }

    // Сповіщення, заплановане до цієї зміни: без `ruleID` — payload є (для «Перемкнути»), правила немає.
    @Test func userInfoWithoutRuleIDStillGivesPayload() {
        let old: [AnyHashable: Any] = ["switchID": fixedUUID(42).uuidString, "wasOn": true]

        let payload = ReminderPayload(userInfo: old)

        #expect(payload?.switchID == fixedUUID(42))
        #expect(payload?.wasOn == true)
        #expect(payload?.ruleID == nil)
    }

    @Test func differentRulesGiveDifferentPayloads() {
        #expect(ReminderPayload(switchID: fixedUUID(42), ruleID: fixedUUID(1), wasOn: true)
                != ReminderPayload(switchID: fixedUUID(42), ruleID: fixedUUID(2), wasOn: true))
    }
}

// MARK: - Відкладення в моделі

@MainActor
struct ReminderRuleSnoozeModelTests {
    let container: ModelContainer
    var context: ModelContext { container.mainContext }

    init() throws {
        let configuration = ModelConfiguration(isStoredInMemoryOnly: true)
        container = try ModelContainer(for: SwitchItem.self, configurations: configuration)
    }

    // Нове й старе (після міграції) правило не відкладене.
    @Test func newRuleIsNotSnoozed() throws {
        let rule = ReminderRule(condition: .on, amount: 30, unit: .minutes, editedAt: TestClock.date(day: 1, hour: 9, minute: 0))
        context.insert(rule)
        try context.save()

        #expect(rule.snoozedAt == nil)
    }

    @Test func snapshotCarriesSnooze() throws {
        let item = SwitchItem(name: "Газ горить", createdAt: TestClock.date(day: 1, hour: 9, minute: 0))
        context.insert(item)
        let rule = ReminderRule(condition: .on, amount: 30, unit: .minutes, editedAt: TestClock.date(day: 1, hour: 9, minute: 0))
        context.insert(rule)
        rule.item = item
        rule.snoozedAt = TestClock.date(day: 11, hour: 8, minute: 31)
        rule.snoozeMinutes = 10

        let snapshot = try #require(ReminderSwitchSnapshot(item).rules.first)

        #expect(snapshot.snoozedAt == TestClock.date(day: 11, hour: 8, minute: 31))
        #expect(snapshot.snoozeMinutes == 10)
    }

    @Test func snapshotOfUnsnoozedRuleHasNoSnooze() throws {
        let item = SwitchItem(name: "Газ горить", createdAt: TestClock.date(day: 1, hour: 9, minute: 0))
        context.insert(item)
        let rule = ReminderRule(condition: .on, amount: 30, unit: .minutes, editedAt: TestClock.date(day: 1, hour: 9, minute: 0))
        context.insert(rule)
        rule.item = item

        let snapshot = try #require(ReminderSwitchSnapshot(item).rules.first)

        #expect(snapshot.snoozedAt == nil)
    }
}
