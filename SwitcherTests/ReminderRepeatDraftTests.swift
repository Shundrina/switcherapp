import Foundation
import SwiftData
import Testing
@testable import Switcher

// Чернетка правила з гнучкими повторами (беклог «Гнучкі повтори»). `ReminderRuleDraft` отримує поля:
// - `repeatCount: Int` (2), `repeatsUntilToggled: Bool` (false), `repeatIntervalAmount: Int` (10),
//   `repeatIntervalUnit: ReminderRepeatUnit` (`.minutes`);
// - `init(rule:)` бере їх з правила, `makeRule(at:)` і `apply(to:at:)` записують; зміна будь-якого з них
//   у наявному правилі оновлює `editedAt`, «Зберегти» без змін — ні;
// - `canSave` — false, якщо «Повторювати» увімкнено, а кількість (коли не «Поки не перемкну») поза 1…30
//   чи інтервал поза 1…120 (і для хв, і для год); якщо «Повторювати» вимкнено — ці поля на `canSave` не впливають.
// Приклад сповіщення від повторів не залежить.

/// Одна зміна повторів у чернетці.
enum RepeatDraftChange: CaseIterable, Sendable { case count, untilToggled, intervalAmount, intervalUnit }

@MainActor
struct ReminderRepeatDraftTests {
    let container: ModelContainer
    var context: ModelContext { container.mainContext }
    let createdAt = TestClock.date(day: 1, hour: 9, minute: 0)
    let savedAt = TestClock.date(day: 11, hour: 14, minute: 0)

    init() throws {
        let configuration = ModelConfiguration(isStoredInMemoryOnly: true)
        container = try ModelContainer(for: SwitchItem.self, configurations: configuration)
    }

    /// «Коли увімкнено», через 30 хв, з повтором: 7 разів кожні 3 год.
    private func makeCustomRule() -> ReminderRule {
        let rule = ReminderRule(condition: .on, amount: 30, unit: .minutes, repeats: true, editedAt: createdAt)
        rule.repeatCount = 7
        rule.repeatsUntilToggled = false
        rule.repeatIntervalAmount = 3
        rule.repeatIntervalUnit = .hours
        context.insert(rule)
        return rule
    }

    // MARK: - Значення

    @Test func newDraftHasTwoRepeatsEveryTenMinutes() {
        let draft = ReminderRuleDraft()

        #expect(draft.repeatCount == 2)
        #expect(draft.repeatsUntilToggled == false)
        #expect(draft.repeatIntervalAmount == 10)
        #expect(draft.repeatIntervalUnit == .minutes)
        #expect(draft.canSave)
    }

    @Test func draftOfExistingRuleHasItsRepeatSettings() {
        let rule = makeCustomRule()
        rule.repeatsUntilToggled = true

        let draft = ReminderRuleDraft(rule: rule)

        #expect(draft.repeatCount == 7)
        #expect(draft.repeatsUntilToggled == true)
        #expect(draft.repeatIntervalAmount == 3)
        #expect(draft.repeatIntervalUnit == .hours)
    }

    // Старе правило (значення моделі за замовчуванням) відкривається з 2 повторами кожні 10 хв.
    @Test func draftOfOldRuleHasDefaults() {
        let rule = ReminderRule(condition: .off, amount: 2, unit: .hours, repeats: true, editedAt: createdAt)
        context.insert(rule)

        let draft = ReminderRuleDraft(rule: rule)

        #expect(draft.repeatCount == 2)
        #expect(draft.repeatsUntilToggled == false)
        #expect(draft.repeatIntervalAmount == 10)
        #expect(draft.repeatIntervalUnit == .minutes)
    }

    // MARK: - Запис у правило

    @Test(arguments: [ReminderKind.afterDuration, .atTime])
    func makeRuleWritesRepeatSettings(kind: ReminderKind) {
        var draft = ReminderRuleDraft()
        draft.kind = kind
        draft.repeats = true
        draft.repeatCount = 5
        draft.repeatsUntilToggled = true
        draft.repeatIntervalAmount = 15
        draft.repeatIntervalUnit = .hours

        let rule = draft.makeRule(at: savedAt)
        context.insert(rule)

        #expect(rule.kind == kind)
        #expect(rule.repeats == true)
        #expect(rule.repeatCount == 5)
        #expect(rule.repeatsUntilToggled == true)
        #expect(rule.repeatIntervalAmount == 15)
        #expect(rule.repeatIntervalUnit == .hours)
        #expect(rule.editedAt == savedAt)
    }

    @Test func makeRuleSummaryDescribesRepeats() {
        var draft = ReminderRuleDraft()
        draft.repeatCount = 5
        draft.repeatIntervalAmount = 15

        let rule = draft.makeRule(at: savedAt)
        context.insert(rule)

        #expect(rule.summary == "Через 30 хв, коли увімкнено · 5 разів кожні 15 хв")
    }

    @Test func applyingChangedRepeatSettingsUpdatesRuleAndEditedAt() {
        let rule = makeCustomRule()
        var draft = ReminderRuleDraft(rule: rule)
        draft.repeatCount = 30
        draft.repeatsUntilToggled = true
        draft.repeatIntervalAmount = 1
        draft.repeatIntervalUnit = .minutes

        draft.apply(to: rule, at: savedAt)

        #expect(rule.repeatCount == 30)
        #expect(rule.repeatsUntilToggled == true)
        #expect(rule.repeatIntervalAmount == 1)
        #expect(rule.repeatIntervalUnit == .minutes)
        #expect(rule.editedAt == savedAt)
        #expect(rule.summary == "Через 30 хв, коли увімкнено · щохвилини, поки не перемкну")
    }

    @Test(arguments: RepeatDraftChange.allCases)
    func anySingleRepeatChangeUpdatesEditedAt(change: RepeatDraftChange) {
        let rule = makeCustomRule()
        var draft = ReminderRuleDraft(rule: rule)
        switch change {
        case .count: draft.repeatCount = 8
        case .untilToggled: draft.repeatsUntilToggled = true
        case .intervalAmount: draft.repeatIntervalAmount = 4
        case .intervalUnit: draft.repeatIntervalUnit = .minutes
        }

        draft.apply(to: rule, at: savedAt)

        #expect(rule.editedAt == savedAt)
    }

    @Test func applyingUnchangedRepeatSettingsKeepsEditedAt() {
        let rule = makeCustomRule()
        let draft = ReminderRuleDraft(rule: rule)

        draft.apply(to: rule, at: savedAt)

        #expect(rule.editedAt == createdAt)
        #expect(rule.repeatCount == 7)
        #expect(rule.repeatIntervalAmount == 3)
        #expect(rule.repeatIntervalUnit == .hours)
    }

    // MARK: - «Зберегти»

    /// Кількість, «поки не перемкну», інтервал → чи можна зберегти з увімкненим «Повторювати».
    nonisolated static let repeatValidity: [(count: Int, untilToggled: Bool, interval: Int, canSave: Bool)] = [
        (2, false, 10, true),
        (1, false, 1, true),
        (30, false, 120, true),
        (0, false, 10, false),
        (-1, false, 10, false),
        (31, false, 10, false),
        (2, false, 0, false),
        (2, false, -1, false),
        (2, false, 121, false),
        (2, false, 999, false),
        // «Поки не перемкну»: кількість не важить, інтервал — так.
        (0, true, 10, true),
        (31, true, 10, true),
        (2, true, 1, true),
        (2, true, 120, true),
        (2, true, 0, false),
        (2, true, 121, false),
        (2, true, 999, false)
    ]

    @Test(arguments: [ReminderKind.afterDuration, .atTime], repeatValidity)
    func repeatSettingsMustBeValidWhenRepeating(kind: ReminderKind,
                                                 values: (count: Int, untilToggled: Bool, interval: Int, canSave: Bool)) {
        var draft = ReminderRuleDraft()
        draft.kind = kind
        draft.repeats = true
        draft.repeatCount = values.count
        draft.repeatsUntilToggled = values.untilToggled
        draft.repeatIntervalAmount = values.interval

        #expect(draft.canSave == values.canSave)
    }

    // Межа інтервалу однакова для хвилин і годин: 120 — можна зберегти, 121 — ні.
    @Test(arguments: [ReminderRepeatUnit.minutes, .hours], [(120, true), (121, false)])
    func intervalLimitIsTheSameForMinutesAndHours(unit: ReminderRepeatUnit, values: (interval: Int, canSave: Bool)) {
        var draft = ReminderRuleDraft()
        draft.repeats = true
        draft.repeatIntervalUnit = unit
        draft.repeatIntervalAmount = values.interval

        #expect(draft.canSave == values.canSave)
    }

    // «Повторювати» вимкнено — невалідні повтори не заважають зберегти.
    nonisolated static let invalidRepeats: [(count: Int, interval: Int)] = [(0, 10), (31, 10), (2, 0), (2, 121), (2, 999), (0, 0)]

    @Test(arguments: [ReminderKind.afterDuration, .atTime], invalidRepeats)
    func repeatSettingsDoNotMatterWhenNotRepeating(kind: ReminderKind, values: (count: Int, interval: Int)) {
        var draft = ReminderRuleDraft()
        draft.kind = kind
        draft.repeats = false
        draft.repeatCount = values.count
        draft.repeatIntervalAmount = values.interval

        #expect(draft.canSave)
    }

    // Решта перевірок лишається: невалідне число «Через» не рятують валідні повтори.
    @Test func validRepeatsDoNotOverrideInvalidAmount() {
        var draft = ReminderRuleDraft()
        draft.repeats = true
        draft.amount = 0

        #expect(!draft.canSave)
    }

    // MARK: - Приклад сповіщення

    @Test func previewDoesNotDependOnRepeatSettings() {
        var draft = ReminderRuleDraft()
        let before = draft.previewBody(isOn: true)

        draft.repeatCount = 30
        draft.repeatsUntilToggled = true
        draft.repeatIntervalAmount = 2
        draft.repeatIntervalUnit = .hours

        #expect(before == "Увімкнено вже 30 хв")
        #expect(draft.previewBody(isOn: true) == before)
    }
}
