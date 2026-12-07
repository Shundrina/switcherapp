import Foundation
import SwiftData
import Testing
@testable import Switcher

// Некоректні значення гнучких повторів (рішення 2026-11-19 до беклогу «Гнучкі повтори»):
// - Чернетка: кількість поза 1…30 чи інтервал поза 1…120, які не заважають зберегти («Поки не перемкну»
//   або «Повторювати» вимкнено), у правило не записуються — лишаються попередні значення правила (у новому —
//   за замовчуванням, 2 і 10), як число «Через» у правилі «у певний час». Коректні значення поруч
//   записуються. `editedAt` оновлюється лише тоді, коли записане значення справді змінилося.
// - «Поки не перемкну»: кількість не важить ні для планувальника, ні для рядка правила, навіть некоректна.
// - Повтори некоректні (планувальник їх не планує) — у рядку правила частини про повтори немає.

@MainActor
struct ReminderRepeatInvalidDraftTests {
    let container: ModelContainer
    var context: ModelContext { container.mainContext }
    let createdAt = TestClock.date(day: 1, hour: 9, minute: 0)
    let savedAt = TestClock.date(day: 11, hour: 14, minute: 0)

    init() throws {
        let configuration = ModelConfiguration(isStoredInMemoryOnly: true)
        container = try ModelContainer(for: SwitchItem.self, configurations: configuration)
    }

    /// «Коли увімкнено», через 30 хв; повтор `repeats`: 7 разів кожні 3 год.
    private func makeRule(kind: ReminderKind = .afterDuration, repeats: Bool = true,
                          untilToggled: Bool = false) -> ReminderRule {
        let rule = ReminderRule(condition: .on, amount: 30, unit: .minutes, repeats: repeats, editedAt: createdAt)
        rule.kind = kind
        rule.repeatCount = 7
        rule.repeatsUntilToggled = untilToggled
        rule.repeatIntervalAmount = 3
        rule.repeatIntervalUnit = .hours
        context.insert(rule)
        return rule
    }

    // «Поки не перемкну» з некоректною кількістю в полі: кількість лишається, решта записується.
    @Test(arguments: [ReminderKind.afterDuration, .atTime], [0, -1, 31, 99])
    func untilToggledKeepsPreviousCountWhenFieldIsInvalid(kind: ReminderKind, count: Int) {
        let rule = makeRule(kind: kind)
        var draft = ReminderRuleDraft(rule: rule)
        draft.repeatsUntilToggled = true
        draft.repeatCount = count

        #expect(draft.canSave)
        draft.apply(to: rule, at: savedAt)

        #expect(rule.repeatsUntilToggled == true)
        #expect(rule.repeatCount == 7)
        #expect(rule.editedAt == savedAt)
    }

    // Змінилася лише некоректна кількість — у правилі нічого не змінилося, `editedAt` той самий.
    @Test(arguments: [0, 31])
    func onlyInvalidCountChangedKeepsEditedAt(count: Int) {
        let rule = makeRule(untilToggled: true)
        var draft = ReminderRuleDraft(rule: rule)
        draft.repeatCount = count

        draft.apply(to: rule, at: savedAt)

        #expect(rule.repeatCount == 7)
        #expect(rule.editedAt == createdAt)
    }

    // «Повторювати» вимкнули з некоректними полями: вмикач і коректна одиниця записуються, числа — ні.
    @Test(arguments: [ReminderKind.afterDuration, .atTime])
    func turningRepeatOffKeepsPreviousInvalidNumbers(kind: ReminderKind) {
        let rule = makeRule(kind: kind)
        var draft = ReminderRuleDraft(rule: rule)
        draft.repeats = false
        draft.repeatCount = 0
        draft.repeatIntervalAmount = 121
        draft.repeatIntervalUnit = .minutes

        #expect(draft.canSave)
        draft.apply(to: rule, at: savedAt)

        #expect(rule.repeats == false)
        #expect(rule.repeatCount == 7)
        #expect(rule.repeatIntervalAmount == 3)
        #expect(rule.repeatIntervalUnit == .minutes)
        #expect(rule.editedAt == savedAt)
    }

    // Без повтору коректне значення записується, некоректне поруч — ні.
    @Test func withoutRepeatValidNumberIsWrittenNextToInvalid() {
        let rule = makeRule(repeats: false)
        var draft = ReminderRuleDraft(rule: rule)
        draft.repeatCount = 31
        draft.repeatIntervalAmount = 45

        draft.apply(to: rule, at: savedAt)

        #expect(rule.repeatCount == 7)
        #expect(rule.repeatIntervalAmount == 45)
        #expect(rule.editedAt == savedAt)
    }

    @Test func withoutRepeatValidCountIsWrittenNextToInvalidInterval() {
        let rule = makeRule(repeats: false)
        var draft = ReminderRuleDraft(rule: rule)
        draft.repeatCount = 12
        draft.repeatIntervalAmount = 0

        draft.apply(to: rule, at: savedAt)

        #expect(rule.repeatCount == 12)
        #expect(rule.repeatIntervalAmount == 3)
        #expect(rule.editedAt == savedAt)
    }

    // Без повтору змінилися лише некоректні числа — `editedAt` той самий.
    @Test func withoutRepeatOnlyInvalidNumbersChangedKeepsEditedAt() {
        let rule = makeRule(repeats: false)
        var draft = ReminderRuleDraft(rule: rule)
        draft.repeatCount = 0
        draft.repeatIntervalAmount = 0

        draft.apply(to: rule, at: savedAt)

        #expect(rule.repeatCount == 7)
        #expect(rule.repeatIntervalAmount == 3)
        #expect(rule.editedAt == createdAt)
    }

    // Нове правило з некоректними числами, які не заважають зберегти, — значення за замовчуванням.
    @Test(arguments: [ReminderKind.afterDuration, .atTime])
    func newRuleGetsDefaultsForInvalidNumbers(kind: ReminderKind) {
        var draft = ReminderRuleDraft()
        draft.kind = kind
        draft.repeats = true
        draft.repeatsUntilToggled = true
        draft.repeatCount = 31
        draft.repeatIntervalAmount = 5

        let endless = draft.makeRule(at: savedAt)
        draft.repeats = false
        draft.repeatsUntilToggled = false
        draft.repeatCount = 0
        draft.repeatIntervalAmount = 121
        let plain = draft.makeRule(at: savedAt)
        context.insert(endless)
        context.insert(plain)

        #expect(endless.repeatsUntilToggled == true)
        #expect(endless.repeatCount == 2)
        #expect(endless.repeatIntervalAmount == 5)
        #expect(plain.repeats == false)
        #expect(plain.repeatCount == 2)
        #expect(plain.repeatIntervalAmount == 10)
    }
}

@MainActor
struct ReminderRepeatInvalidSummaryTests {
    private func afterDuration(count: Int, untilToggled: Bool, interval: Int,
                               unit: ReminderRepeatUnit = .minutes) -> String {
        ReminderFormatting.ruleSummary(condition: .on, amount: 30, unit: .minutes, repeats: true,
                                       repeatCount: count, repeatsUntilToggled: untilToggled,
                                       repeatIntervalAmount: interval, repeatIntervalUnit: unit)
    }

    private func atTime(count: Int, untilToggled: Bool, interval: Int,
                        unit: ReminderRepeatUnit = .minutes) -> String {
        ReminderFormatting.ruleSummary(condition: .off, hour: 22, minute: 0, weekdays: .all, repeats: true,
                                       repeatCount: count, repeatsUntilToggled: untilToggled,
                                       repeatIntervalAmount: interval, repeatIntervalUnit: unit)
    }

    // «Поки не перемкну» — кількість не важить, навіть некоректна.
    @Test(arguments: [0, -3, 31, Int.max])
    func untilToggledIgnoresInvalidCount(count: Int) {
        #expect(afterDuration(count: count, untilToggled: true, interval: 15)
            == "Через 30 хв, коли увімкнено · кожні 15 хв, поки не перемкну")
        #expect(atTime(count: count, untilToggled: true, interval: 2, unit: .hours)
            == "О 22:00 щодня, коли вимкнено · кожні 2 год, поки не перемкну")
    }

    // Некоректні повтори планувальник не планує — і в рядку їх немає.
    @Test(arguments: [(0, false, 10), (31, false, 10), (-1, false, 10), (2, false, 0), (2, false, 121),
                      (2, false, 999), (2, true, 0), (2, true, 121), (2, true, 999), (0, false, 0)])
    func invalidRepeatsHaveNoRepeatPart(count: Int, untilToggled: Bool, interval: Int) {
        #expect(afterDuration(count: count, untilToggled: untilToggled, interval: interval)
            == "Через 30 хв, коли увімкнено")
        #expect(atTime(count: count, untilToggled: untilToggled, interval: interval)
            == "О 22:00 щодня, коли вимкнено")
        #expect(ReminderFormatting.ruleSummaryForDisplay(
            condition: .on, amount: 30, unit: .minutes, repeats: true, repeatCount: count,
            repeatsUntilToggled: untilToggled, repeatIntervalAmount: interval
        ) == "Через 30\u{00A0}хв, коли увімкнено")
        #expect(ReminderFormatting.ruleSummaryForDisplay(
            condition: .off, hour: 22, minute: 0, weekdays: .all, repeats: true, repeatCount: count,
            repeatsUntilToggled: untilToggled, repeatIntervalAmount: interval
        ) == "О\u{00A0}22:00 щодня, коли вимкнено")
    }

    // Рядок з моделі — те саме: правило з некоректною кількістю без «поки не перемкну».
    @Test func ruleWithInvalidRepeatsHasNoRepeatPart() throws {
        let container = try ModelContainer(for: SwitchItem.self,
                                           configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let rule = ReminderRule(condition: .on, amount: 30, unit: .minutes, repeats: true)
        container.mainContext.insert(rule)
        rule.repeatCount = 0

        #expect(rule.summary == "Через 30 хв, коли увімкнено")

        rule.repeatsUntilToggled = true
        #expect(rule.summary == "Через 30 хв, коли увімкнено · кожні 10 хв, поки не перемкну")
    }
}

// Межа інтервалу повторів — 1…120 і для хвилин, і для годин; кількість — 1…30 (без «поки не перемкну»).
@MainActor
struct ReminderRepeatSettingsValidityTests {
    @Test(arguments: [ReminderRepeatUnit.minutes, .hours],
          [(1, true), (120, true), (121, false), (999, false), (0, false)])
    func intervalMustBeFromOneTo120(unit: ReminderRepeatUnit, values: (interval: Int, isValid: Bool)) {
        let counted = ReminderRepeatSettings(count: 2, untilToggled: false, intervalAmount: values.interval,
                                             intervalUnit: unit)
        let endless = ReminderRepeatSettings(count: 2, untilToggled: true, intervalAmount: values.interval,
                                             intervalUnit: unit)

        #expect(counted.isValid == values.isValid)
        #expect(endless.isValid == values.isValid)
    }

    // Кількість повторів не змінюється: 1…30.
    @Test(arguments: [(1, true), (30, true), (0, false), (31, false)])
    func countStaysFromOneTo30(count: Int, isValid: Bool) {
        let settings = ReminderRepeatSettings(count: count, untilToggled: false, intervalAmount: 120,
                                              intervalUnit: .hours)

        #expect(settings.isValid == isValid)
    }
}

@MainActor
struct ReminderRepeatInvalidPlannerTests {
    let calendar = TestClock.calendar
    let switchID = UUID(uuidString: "00000000-0000-0000-0000-000000000100")!
    let ruleID = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!
    let toggledAt = TestClock.date(day: 11, hour: 8, minute: 0)

    private func plan(_ rule: ReminderRuleSnapshot, now: Date) -> [PlannedReminder] {
        let item = ReminderSwitchSnapshot(id: switchID, name: "Газ горить", icon: SwitchIcon(rawValue: "🔥")!,
                                          isOn: true, createdAt: TestClock.date(day: 1, hour: 9, minute: 0),
                                          lastToggledAt: toggledAt, rules: [rule])
        return ReminderPlanner.plan(for: [item], now: now, calendar: calendar)
    }

    // «Поки не перемкну» з некоректною кількістю — повтори без кінця, як і з коректною.
    @Test(arguments: [0, -1, 31, Int.min, Int.max])
    func untilToggledPlansRepeatsWhateverTheCount(count: Int) {
        let afterDuration = ReminderRuleSnapshot(id: ruleID, condition: .on, amount: 30, unit: .minutes,
                                                 repeats: true, repeatCount: count, repeatsUntilToggled: true,
                                                 editedAt: .distantPast)
        let atTime = ReminderRuleSnapshot(id: ruleID, kind: .atTime, condition: .always, hour: 9, minute: 0,
                                          weekdays: .all, repeats: true, repeatCount: count,
                                          repeatsUntilToggled: true, repeatIntervalAmount: 1,
                                          repeatIntervalUnit: .hours, editedAt: .distantPast)
        let now = TestClock.date(day: 11, hour: 8, minute: 5)

        #expect(plan(afterDuration, now: now).count == 64)
        #expect(plan(atTime, now: now).count == 64)
    }
}
