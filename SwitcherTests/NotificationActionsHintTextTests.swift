import Foundation
import SwiftData
import Testing
@testable import Switcher

// Тексти підказки про кнопки сповіщення (BACKLOG.md, «План етапу 3», пункт 2, «Погоджено 2026-12-11»).
// Назва другої кнопки — з правила, як у справжньому сповіщенні: `ReminderFormatting.snoozeButtonTitle` для N
// правила (є повтори, які планувальник справді планує, — їхній інтервал, інакше 15 хв). Число й одиниця —
// через нерозривний пробіл, як у самій кнопці.
//
// - `ReminderFormatting.actionsHintLine(_ snooze: ReminderSnooze) -> String` — постійний рядок у вікні правила
//   під прикладом сповіщення (варіант А).
// - `ReminderFormatting.actionsHintCardMessage(_ snooze: ReminderSnooze) -> String` — текст разової картки на
//   екрані перемикача (варіант Б) під заголовком «Перемикайте просто зі сповіщення».
// - `ReminderRuleDraft.snooze: ReminderSnooze` — N чернетки у вікні правила (рядок А змінюється разом із полями
//   вікна, ще до збереження) і `ReminderRule.snooze: ReminderSnooze` — N збереженого правила (картка Б на екрані
//   перемикача). Обидва — за тим самим правилом, що `ReminderRuleSnapshot.snooze` у планувальнику.

@MainActor
struct NotificationActionsHintTextTests {
    private let nbsp = "\u{00A0}"

    // MARK: - Рядок у вікні правила

    @Test func hintLineNamesBothButtonsWithRuleSnooze() {
        #expect(ReminderFormatting.actionsHintLine(ReminderSnooze(amount: 10, unit: .minutes))
            == "Затисніть сповіщення, щоб побачити кнопки «Перемкнути» і «Нагадати через 10\(nbsp)хв».")
        #expect(ReminderFormatting.actionsHintLine(.standard)
            == "Затисніть сповіщення, щоб побачити кнопки «Перемкнути» і «Нагадати через 15\(nbsp)хв».")
        #expect(ReminderFormatting.actionsHintLine(ReminderSnooze(amount: 2, unit: .hours))
            == "Затисніть сповіщення, щоб побачити кнопки «Перемкнути» і «Нагадати через 2\(nbsp)год».")
    }

    /// Назва кнопки в підказці — та сама, що на кнопці сповіщення.
    @Test(arguments: [ReminderSnooze(amount: 1, unit: .minutes), ReminderSnooze(amount: 120, unit: .minutes),
                      ReminderSnooze(amount: 1, unit: .hours), ReminderSnooze(amount: 60, unit: .minutes)])
    func hintTextsUseNotificationButtonTitle(snooze: ReminderSnooze) {
        let button = "«" + ReminderFormatting.snoozeButtonTitle(snooze) + "»"
        #expect(ReminderFormatting.actionsHintLine(snooze).contains(button))
        #expect(ReminderFormatting.actionsHintCardMessage(snooze).contains(button))
    }

    // MARK: - Разова картка

    @Test func cardMessageNamesBothButtonsWithRuleSnooze() {
        #expect(ReminderFormatting.actionsHintCardMessage(ReminderSnooze(amount: 10, unit: .minutes))
            == "Затисніть сповіщення — з'являться кнопки «Перемкнути» і «Нагадати через 10\(nbsp)хв».")
        #expect(ReminderFormatting.actionsHintCardMessage(.standard)
            == "Затисніть сповіщення — з'являться кнопки «Перемкнути» і «Нагадати через 15\(nbsp)хв».")
    }

    // MARK: - N чернетки

    /// Нове правило: повтор 2 рази кожні 10 хв — «Нагадати через 10 хв».
    @Test func newDraftSnoozesForRepeatInterval() {
        #expect(ReminderRuleDraft().snooze == ReminderSnooze(amount: 10, unit: .minutes))
    }

    /// «Повторювати» вимкнено — 15 хв.
    @Test func draftWithoutRepeatsSnoozesStandard() {
        var draft = ReminderRuleDraft()
        draft.repeats = false
        #expect(draft.snooze == .standard)
    }

    /// Інтервал у годинах — у годинах, без перерахунку.
    @Test func draftSnoozesForHourInterval() {
        var draft = ReminderRuleDraft()
        draft.repeatIntervalAmount = 2
        draft.repeatIntervalUnit = .hours
        #expect(draft.snooze == ReminderSnooze(amount: 2, unit: .hours))
    }

    /// Повтори, яких планувальник не планує (інтервал чи кількість поза межами), — 15 хв, як у сповіщенні.
    @Test func draftWithInvalidRepeatsSnoozesStandard() {
        var interval = ReminderRuleDraft()
        interval.repeatIntervalAmount = 0
        #expect(interval.snooze == .standard)

        var count = ReminderRuleDraft()
        count.repeatCount = 31
        #expect(count.snooze == .standard)
    }

    /// «У певний час» за замовчуванням без повтору — 15 хв.
    @Test func atTimeDraftSnoozesStandard() {
        var draft = ReminderRuleDraft()
        draft.kind = .atTime
        #expect(draft.snooze == .standard)
    }

    /// Збережене правило дає те саме N, що й чернетка, з якої його збережено.
    @Test func savedRuleSnoozesLikeItsDraft() {
        var hours = ReminderRuleDraft()
        hours.repeatIntervalAmount = 3
        hours.repeatIntervalUnit = .hours
        var untilToggled = ReminderRuleDraft()
        untilToggled.repeatsUntilToggled = true
        untilToggled.repeatIntervalAmount = 5
        var noRepeats = ReminderRuleDraft()
        noRepeats.repeats = false

        for draft in [ReminderRuleDraft(), hours, untilToggled, noRepeats] {
            let rule = draft.makeRule(at: TestClock.date(day: 11, hour: 9, minute: 0))
            #expect(rule.snooze == draft.snooze)
        }
    }
}

/// N у підказках (`ReminderRule.snooze`) — те саме, що планувальник ставить на кнопку «Нагадати через N»
/// (`ReminderSwitchSnapshot(item).rules[…].snooze`): з повтором і без, з повторами, яких планувальник не планує.
@MainActor
struct NotificationActionsHintRuleSnoozeTests {
    let container: ModelContainer
    var context: ModelContext { container.mainContext }

    init() throws {
        let configuration = ModelConfiguration(isStoredInMemoryOnly: true)
        container = try ModelContainer(for: SwitchItem.self, configurations: configuration)
    }

    struct Case: CustomTestStringConvertible, Sendable {
        let name: String
        let repeats: Bool
        var count = ReminderRepeatSettings.standard.count
        var untilToggled = false
        var intervalAmount = ReminderRepeatSettings.standard.intervalAmount
        var intervalUnit = ReminderRepeatSettings.standard.intervalUnit
        let expected: ReminderSnooze
        var testDescription: String { name }
    }

    nonisolated static let cases: [Case] = [
        Case(name: "повтор кожні 10 хв", repeats: true, expected: ReminderSnooze(amount: 10, unit: .minutes)),
        Case(name: "без повтору", repeats: false, intervalAmount: 10, expected: .standard),
        Case(name: "повтор кожні 2 год", repeats: true, intervalAmount: 2, intervalUnit: .hours,
             expected: ReminderSnooze(amount: 2, unit: .hours)),
        Case(name: "поки не перемкну, кожні 5 хв", repeats: true, untilToggled: true, intervalAmount: 5,
             expected: ReminderSnooze(amount: 5, unit: .minutes)),
        Case(name: "інтервал 0 — повторів не плануємо", repeats: true, intervalAmount: 0, expected: .standard),
    ]

    @Test(arguments: cases)
    func ruleSnoozeMatchesPlannerSnapshot(_ testCase: Case) throws {
        let edited = TestClock.date(day: 11, hour: 9, minute: 0)
        let item = SwitchItem(name: "Газ горить", createdAt: edited)
        context.insert(item)
        let rule = ReminderRule(condition: .on, amount: 30, unit: .minutes, repeats: testCase.repeats, editedAt: edited)
        context.insert(rule)
        rule.repeatCount = testCase.count
        rule.repeatsUntilToggled = testCase.untilToggled
        rule.repeatIntervalAmount = testCase.intervalAmount
        rule.repeatIntervalUnit = testCase.intervalUnit
        rule.item = item

        let planned = try #require(ReminderSwitchSnapshot(item).rules.first)

        #expect(rule.snooze == planned.snooze)
        #expect(rule.snooze == testCase.expected)
    }
}
