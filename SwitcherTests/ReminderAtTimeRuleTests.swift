import Foundation
import SwiftData
import Testing
@testable import Switcher

// Етап 2а: правило «У певний час» — о HH:MM в обрані дні тижня.
//
// Модель `ReminderRule` отримує тип `.atTime` (сирий рядок "atTime") і поля зі значеннями
// за замовчуванням (CloudKit-сумісно, старі правила читаються без змін):
// - `hour` — 9, `minute` — 0;
// - `weekdayMask` — біти днів за нумерацією `Calendar` (1 — неділя … 7 — субота):
//   день `weekday` — це біт `1 << (weekday - 1)`, тож неділя — 1, понеділок — 2 … субота — 64,
//   усі 7 днів — 127 (значення за замовчуванням).
// Набір днів як значення — `ReminderWeekdays` (OptionSet поверх того самого `Int`).
// Повтор для «у певний час» за замовчуванням вимкнено.

private func fixedUUID(_ number: Int) -> UUID {
    UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", number))!
}

/// Набір днів тижня: біти за нумерацією `Calendar`.
@MainActor
struct ReminderWeekdaysTests {
    @Test(arguments: [
        (ReminderWeekdays.sunday, 1),
        (ReminderWeekdays.monday, 2),
        (ReminderWeekdays.tuesday, 3),
        (ReminderWeekdays.wednesday, 4),
        (ReminderWeekdays.thursday, 5),
        (ReminderWeekdays.friday, 6),
        (ReminderWeekdays.saturday, 7)
    ])
    func dayBitFollowsCalendarWeekdayNumber(day: ReminderWeekdays, calendarWeekday: Int) {
        #expect(day.rawValue == 1 << (calendarWeekday - 1))
    }

    @Test func allDaysIsSevenBits() {
        #expect(ReminderWeekdays.all.rawValue == 127)
        #expect(ReminderWeekdays.all == [.monday, .tuesday, .wednesday, .thursday, .friday, .saturday, .sunday])
    }

    @Test func workdaysAreMondayToFriday() {
        #expect(ReminderWeekdays.workdays == [.monday, .tuesday, .wednesday, .thursday, .friday])
    }

    @Test func weekendIsSaturdayAndSunday() {
        #expect(ReminderWeekdays.weekend == [.saturday, .sunday])
    }
}

@MainActor
struct ReminderAtTimeRuleTests {
    let container: ModelContainer
    var context: ModelContext { container.mainContext }

    init() throws {
        let configuration = ModelConfiguration(isStoredInMemoryOnly: true)
        container = try ModelContainer(for: SwitchItem.self, configurations: configuration)
    }

    @Test func atTimeRuleStoresItsFields() {
        let edited = TestClock.date(day: 11, hour: 8, minute: 0)
        let rule = ReminderRule(condition: .off, hour: 22, minute: 15, weekdays: [.monday, .friday],
                                repeats: true, editedAt: edited)
        context.insert(rule)

        #expect(rule.kind == .atTime)
        #expect(rule.kindRaw == "atTime")
        #expect(rule.condition == .off)
        #expect(rule.hour == 22)
        #expect(rule.minute == 15)
        #expect(rule.weekdays == [.monday, .friday])
        #expect(rule.weekdayMask == 2 | 32)
        #expect(rule.repeats == true)
        #expect(rule.editedAt == edited)
        #expect(rule.createdAt == edited)
    }

    @Test func atTimeRuleDoesNotRepeatByDefault() {
        let rule = ReminderRule(condition: .always, hour: 9, minute: 0, weekdays: .all)
        context.insert(rule)

        #expect(rule.repeats == false)
    }

    @Test func storedAtTimeKindIsRead() {
        let rule = ReminderRule(condition: .on, amount: 30, unit: .minutes)
        context.insert(rule)

        rule.kindRaw = "atTime"

        #expect(rule.kind == .atTime)
    }

    // Нові поля мають значення за замовчуванням: старі правила (і правила «через певний час») їх отримують.
    @Test func newFieldsDefaultToNineOClockEveryDay() {
        let rule = ReminderRule(condition: .on, amount: 30, unit: .minutes)
        context.insert(rule)

        #expect(rule.hour == 9)
        #expect(rule.minute == 0)
        #expect(rule.weekdayMask == 127)
        #expect(rule.weekdays == .all)
    }

    @Test func weekdaysPropertyReadsAndWritesMask() {
        let rule = ReminderRule(condition: .always, hour: 9, minute: 0, weekdays: .all)
        context.insert(rule)

        rule.weekdays = .workdays
        #expect(rule.weekdayMask == 2 | 4 | 8 | 16 | 32)

        rule.weekdayMask = 1 | 64
        #expect(rule.weekdays == .weekend)

        rule.weekdays = []
        #expect(rule.weekdayMask == 0)
    }

    // Правило «через певний час» після збереження й читання — те саме, що в етапі 1.
    @Test func afterDurationRuleReadsAsBefore() throws {
        let item = SwitchItem(name: "Газ горить")
        context.insert(item)
        let rule = ReminderRule(condition: .on, amount: 30, unit: .minutes, repeats: true)
        context.insert(rule)
        rule.item = item
        try context.save()

        let fetched = try #require(try context.fetch(FetchDescriptor<ReminderRule>()).first)

        #expect(fetched.kind == .afterDuration)
        #expect(fetched.kindRaw == "afterDuration")
        #expect(fetched.condition == .on)
        #expect(fetched.amount == 30)
        #expect(fetched.unit == .minutes)
        #expect(fetched.repeats == true)
    }

    // MARK: - Рядок правила з моделі

    // `summary` / `summaryForDisplay` обирають функцію форматування за типом правила.
    @Test func afterDurationRuleSummaryMatchesDurationFormatting() {
        let rules = [
            ReminderRule(condition: .on, amount: 30, unit: .minutes, repeats: true),
            ReminderRule(condition: .always, amount: 3, unit: .days, repeats: false)
        ]
        for rule in rules {
            context.insert(rule)
            #expect(rule.summary == ReminderFormatting.ruleSummary(
                condition: rule.condition, amount: rule.amount, unit: rule.unit, repeats: rule.repeats))
            #expect(rule.summaryForDisplay == ReminderFormatting.ruleSummaryForDisplay(
                condition: rule.condition, amount: rule.amount, unit: rule.unit, repeats: rule.repeats))
        }
    }

    @Test func atTimeRuleSummaryMatchesTimeFormatting() {
        let rules = [
            ReminderRule(condition: .off, hour: 22, minute: 0, weekdays: .all, repeats: true),
            ReminderRule(condition: .always, hour: 11, minute: 5, weekdays: [.monday, .friday], repeats: false)
        ]
        for rule in rules {
            context.insert(rule)
            #expect(rule.summary == ReminderFormatting.ruleSummary(
                condition: rule.condition, hour: rule.hour, minute: rule.minute, weekdays: rule.weekdays,
                repeats: rule.repeats))
            #expect(rule.summaryForDisplay == ReminderFormatting.ruleSummaryForDisplay(
                condition: rule.condition, hour: rule.hour, minute: rule.minute, weekdays: rule.weekdays,
                repeats: rule.repeats))
        }
    }

    // MARK: - Знімок для планувальника

    @Test func snapshotCarriesAtTimeFields() throws {
        let item = SwitchItem(name: "Двері зачинені")
        context.insert(item)
        let edited = TestClock.date(day: 11, hour: 8, minute: 0)
        let rule = ReminderRule(condition: .off, hour: 22, minute: 30, weekdays: .workdays, repeats: true,
                                editedAt: edited)
        context.insert(rule)
        rule.item = item

        let snapshot = ReminderSwitchSnapshot(item)

        try #require(snapshot.rules.count == 1)
        let ruleSnapshot = snapshot.rules[0]
        #expect(ruleSnapshot.id == rule.uuid)
        #expect(ruleSnapshot.kind == .atTime)
        #expect(ruleSnapshot.condition == .off)
        #expect(ruleSnapshot.hour == 22)
        #expect(ruleSnapshot.minute == 30)
        #expect(ruleSnapshot.weekdays == .workdays)
        #expect(ruleSnapshot.repeats == true)
        #expect(ruleSnapshot.editedAt == edited)
    }

    @Test func snapshotOfAfterDurationRuleKeepsItsKind() throws {
        let item = SwitchItem(name: "Газ горить")
        context.insert(item)
        let rule = ReminderRule(condition: .on, amount: 30, unit: .minutes)
        context.insert(rule)
        rule.item = item

        let snapshot = ReminderSwitchSnapshot(item)

        try #require(snapshot.rules.count == 1)
        #expect(snapshot.rules[0].kind == .afterDuration)
        #expect(snapshot.rules[0].amount == 30)
        #expect(snapshot.rules[0].unit == .minutes)
    }

    // Ініціалізатор знімка етапу 1 (без нових параметрів) дає правило «через певний час»
    // зі значеннями нових полів за замовчуванням — як у моделі.
    @Test func snapshotInitializerDefaultsToAfterDuration() {
        let snapshot = ReminderRuleSnapshot(id: fixedUUID(1), condition: .on, amount: 30, unit: .minutes,
                                            repeats: true, editedAt: .distantPast)

        #expect(snapshot.kind == .afterDuration)
        #expect(snapshot.hour == 9)
        #expect(snapshot.minute == 0)
        #expect(snapshot.weekdays == .all)
    }
}
