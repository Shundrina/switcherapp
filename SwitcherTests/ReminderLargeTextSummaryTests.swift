import Foundation
import SwiftData
import Testing
@testable import Switcher

// Рядок правила в розділі «Нагадування» на найбільших розмірах шрифту (знахідка тестувальника, AX5):
// у `summaryForDisplay` нерозривні пробіли і навколо «·», і між числом і словом, тож «увімкнено · 5 разів» —
// одне нерозривне слово, ширше за рядок, і iOS рве його де завгодно: «увімкнено · 5 / разів / кожні 15 хв».
//
// Видимий текст на великих розмірах (`ReminderRule.summaryForLargeText`): як `summaryForDisplay`, але після «·»
// звичайний пробіл — «·» лишається з попереднім словом, а опис повторів переноситься з нового рядка,
// число разом зі словом: «увімкнено · / 5 разів / кожні 15 хв». Якщо нерозривні пробіли замінити
// звичайними — точний рядок `summary`.

@MainActor
struct ReminderLargeTextSummaryTests {
    let container: ModelContainer
    var context: ModelContext { container.mainContext }

    init() throws {
        let configuration = ModelConfiguration(isStoredInMemoryOnly: true)
        container = try ModelContainer(for: SwitchItem.self, configurations: configuration)
    }

    /// Перевіряє видимий текст на великих розмірах: точний рядок без нерозривних пробілів, «·» прилягає
    /// до попереднього слова, після нього можна перенести рядок, а кожна з пар `pairs` (число й слово) нерозривна.
    private func expectLargeText(_ rule: ReminderRule, pairs: [String],
                                 sourceLocation: SourceLocation = #_sourceLocation) {
        let text = rule.summaryForLargeText
        #expect(text.replacingOccurrences(of: "\u{00A0}", with: " ") == rule.summary, sourceLocation: sourceLocation)
        #expect(text.contains("\u{00A0}· "), "«·» має прилягати до попереднього слова: «\(text)»",
                sourceLocation: sourceLocation)
        #expect(!text.contains("·\u{00A0}"), "Після «·» має бути звичайний пробіл: «\(text)»",
                sourceLocation: sourceLocation)
        for pair in pairs {
            #expect(text.contains(pair),
                    "У «\(text)» немає «\(pair.replacingOccurrences(of: "\u{00A0}", with: "⍽"))»",
                    sourceLocation: sourceLocation)
        }
    }

    @Test func afterDurationRuleKeepsNumbersWithWords() {
        let rule = ReminderRule(condition: .on, amount: 30, unit: .minutes, repeats: true)
        rule.repeatCount = 5
        rule.repeatIntervalAmount = 15
        context.insert(rule)

        #expect(rule.summary == "Через 30 хв, коли увімкнено · 5 разів кожні 15 хв")
        expectLargeText(rule, pairs: ["30\u{00A0}хв", "5\u{00A0}разів", "15\u{00A0}хв"])
    }

    @Test func defaultRepeatsKeepNumbersWithWords() {
        let rule = ReminderRule(condition: .off, amount: 2, unit: .hours, repeats: true)
        context.insert(rule)

        #expect(rule.summary == "Через 2 год, коли вимкнено · 2 рази кожні 10 хв")
        expectLargeText(rule, pairs: ["2\u{00A0}год", "2\u{00A0}рази", "10\u{00A0}хв"])
    }

    // Видимий рядок правила «через певний час»: число «Через» нерозривне зі словом (погоджено 2026-12-05),
    // як уже в описі повторів; дні — як у `elapsed(days:)` («1 день», «3 дні», «5 днів»).
    @Test(arguments: [
        (30, ReminderUnit.minutes, "30\u{00A0}хв"), (2, .hours, "2\u{00A0}год"), (1, .days, "1\u{00A0}день"),
        (3, .days, "3\u{00A0}дні"), (5, .days, "5\u{00A0}днів")
    ])
    func displayKeepsAmountWithUnit(amount: Int, unit: ReminderUnit, duration: String) {
        #expect(ReminderFormatting.ruleSummaryForDisplay(condition: .on, amount: amount, unit: unit, repeats: false)
            == "Через \(duration), коли увімкнено")
        #expect(ReminderFormatting.ruleSummaryForDisplay(condition: .always, amount: amount, unit: unit, repeats: false)
            == "Через \(duration) без перемикань")

        let withRepeats = ReminderFormatting.ruleSummaryForDisplay(condition: .off, amount: amount, unit: unit, repeats: true)
        #expect(withRepeats.hasPrefix("Через \(duration), коли вимкнено\u{00A0}·\u{00A0}"),
                "Видимий рядок: «\(withRepeats.replacingOccurrences(of: "\u{00A0}", with: "⍽"))»")

        // Те саме в моделі: `ReminderRule.summaryForDisplay` (видимий рядок у розділі «Нагадування»).
        let rule = ReminderRule(condition: .on, amount: amount, unit: unit, repeats: true)
        context.insert(rule)
        #expect(rule.summaryForDisplay.hasPrefix("Через \(duration), коли увімкнено"),
                "Видимий рядок моделі: «\(rule.summaryForDisplay.replacingOccurrences(of: "\u{00A0}", with: "⍽"))»")
    }

    // Текст для VoiceOver (`ruleSummary`, мітка рядка) — без нерозривних пробілів.
    @Test(arguments: [
        (30, ReminderUnit.minutes, "30 хв"), (2, .hours, "2 год"), (1, .days, "1 день"), (3, .days, "3 дні"),
        (5, .days, "5 днів")
    ])
    func voiceOverSummaryHasPlainSpaces(amount: Int, unit: ReminderUnit, duration: String) {
        #expect(ReminderFormatting.ruleSummary(condition: .on, amount: amount, unit: unit, repeats: false)
            == "Через \(duration), коли увімкнено")
        let withRepeats = ReminderFormatting.ruleSummary(condition: .off, amount: amount, unit: unit, repeats: true)
        #expect(withRepeats.hasPrefix("Через \(duration), коли вимкнено · "))
        #expect(!withRepeats.contains("\u{00A0}"), "У тексті для VoiceOver нерозривні пробіли: «\(withRepeats)»")

        let rule = ReminderRule(condition: .on, amount: amount, unit: unit, repeats: true)
        context.insert(rule)
        #expect(!rule.summary.contains("\u{00A0}"), "У `summary` нерозривні пробіли: «\(rule.summary)»")
    }

    @Test func atTimeUntilToggledRuleKeepsNumbersWithWords() {
        let rule = ReminderRule(condition: .on, hour: 9, minute: 0, weekdays: .all, repeats: true)
        rule.repeatsUntilToggled = true
        rule.repeatIntervalAmount = 2
        rule.repeatIntervalUnit = .hours
        context.insert(rule)

        #expect(rule.summary == "О 09:00 щодня, коли увімкнено · кожні 2 год, поки не перемкну")
        expectLargeText(rule, pairs: ["2\u{00A0}год", "О\u{00A0}09:00"])
    }

    // Без повтору «·» немає — текст той самий, що й на звичайних розмірах.
    @Test func ruleWithoutRepeatsIsUnchanged() {
        let rule = ReminderRule(condition: .off, hour: 22, minute: 0, weekdays: .workdays)
        context.insert(rule)

        #expect(rule.summaryForLargeText == rule.summaryForDisplay)
    }
}
