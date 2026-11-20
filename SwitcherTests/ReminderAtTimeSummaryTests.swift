import Foundation
import Testing
@testable import Switcher

// Рядок правила «У певний час» на екрані перемикача — перевантаження наявних функцій етапу 1:
// `ReminderFormatting.ruleSummary(condition:hour:minute:weekdays:repeats:)` і
// `ReminderFormatting.ruleSummaryForDisplay(condition:hour:minute:weekdays:repeats:)`.
//
// - «О HH:MM» (години й хвилини з нулем попереду); «Об» — лише перед 11-ю годиною (11:00…11:59).
// - Дні: усі 7 — «щодня»; пн–пт — «у будні»; сб і нд — «у вихідні»; інакше — «у пн, ср, пт»
//   (скорочення пн, вт, ср, чт, пт, сб, нд; порядок з понеділка, неділя остання).
// - Умова: «, коли увімкнено» / «, коли вимкнено»; «завжди» — без доповнення.
// - З повтором — опис повторів, за замовчуванням « · 2 рази кожні 10 хв» (гнучкі повтори —
//   `ReminderRepeatSummaryTests`); видимий варіант має нерозривні пробіли навколо «·», як
//   `ruleSummaryForDisplay` етапу 1, і між числом і «рази»/«хв» в описі повторів.

@MainActor
struct ReminderAtTimeSummaryTests {
    private func summary(_ condition: ReminderCondition, _ hour: Int, _ minute: Int, _ weekdays: ReminderWeekdays,
                         repeats: Bool = false) -> String {
        ReminderFormatting.ruleSummary(condition: condition, hour: hour, minute: minute, weekdays: weekdays,
                                       repeats: repeats)
    }

    // Приклади з беклогу.
    nonisolated static let examples: [(ReminderCondition, Int, Int, ReminderWeekdays, Bool, String)] = [
        (.off, 22, 0, .all, false, "О 22:00 щодня, коли вимкнено"),
        (.always, 11, 0, .workdays, false, "Об 11:00 у будні"),
        (.always, 9, 0, .weekend, false, "О 09:00 у вихідні"),
        (.always, 9, 0, [.monday, .wednesday, .friday], true, "О 09:00 у пн, ср, пт · 2 рази кожні 10 хв")
    ]

    @Test(arguments: examples)
    func backlogExamples(condition: ReminderCondition, hour: Int, minute: Int, weekdays: ReminderWeekdays,
                         repeats: Bool, expected: String) {
        #expect(summary(condition, hour, minute, weekdays, repeats: repeats) == expected)
    }

    @Test(arguments: [
        (ReminderCondition.on, "О 09:00 щодня, коли увімкнено"),
        (ReminderCondition.off, "О 09:00 щодня, коли вимкнено"),
        (ReminderCondition.always, "О 09:00 щодня")
    ])
    func conditionSuffix(condition: ReminderCondition, expected: String) {
        #expect(summary(condition, 9, 0, .all) == expected)
    }

    @Test func repeatGoesAfterCondition() {
        #expect(summary(.on, 21, 30, .workdays, repeats: true) == "О 21:30 у будні, коли увімкнено · 2 рази кожні 10 хв")
    }

    // MARK: - «О» / «Об» і формат часу

    @Test(arguments: [(11, 0, "Об 11:00"), (11, 59, "Об 11:59")])
    func obBeforeEleven(hour: Int, minute: Int, expected: String) {
        #expect(summary(.always, hour, minute, .all) == "\(expected) щодня")
    }

    @Test(arguments: [
        (0, 0, "О 00:00"), (1, 0, "О 01:00"), (7, 5, "О 07:05"), (8, 0, "О 08:00"),
        (10, 59, "О 10:59"), (12, 0, "О 12:00"), (21, 0, "О 21:00"), (23, 59, "О 23:59")
    ])
    func oBeforeOtherHours(hour: Int, minute: Int, expected: String) {
        #expect(summary(.always, hour, minute, .all) == "\(expected) щодня")
    }

    // MARK: - Дні

    nonisolated static let listedDaySets: [(ReminderWeekdays, String)] = [
        ([.monday], "у пн"),
        ([.sunday], "у нд"),
        ([.sunday, .monday], "у пн, нд"),
        ([.tuesday, .thursday, .saturday, .sunday], "у вт, чт, сб, нд"),
        ([.monday, .tuesday, .wednesday, .thursday, .friday, .saturday], "у пн, вт, ср, чт, пт, сб"),
        ([.tuesday, .wednesday, .thursday, .friday, .saturday, .sunday], "у вт, ср, чт, пт, сб, нд"),
        ([.monday, .tuesday, .wednesday, .thursday], "у пн, вт, ср, чт"),
        ([.monday, .saturday, .sunday], "у пн, сб, нд"),
        ([.saturday], "у сб")
    ]

    @Test(arguments: listedDaySets)
    func otherDaySetsAreListedFromMonday(weekdays: ReminderWeekdays, expected: String) {
        #expect(summary(.always, 9, 0, weekdays) == "О 09:00 \(expected)")
    }

    @Test func namedDaySets() {
        #expect(summary(.always, 9, 0, .all) == "О 09:00 щодня")
        #expect(summary(.always, 9, 0, .workdays) == "О 09:00 у будні")
        #expect(summary(.always, 9, 0, .weekend) == "О 09:00 у вихідні")
    }

    // MARK: - Без жодного дня й сторонні біти маски

    // Без жодного дня: «О 09:00, дні не вибрано», далі умова й повтор як завжди.
    nonisolated static let noDaysExamples: [(ReminderCondition, Bool, String)] = [
        (.always, false, "О 09:00, дні не вибрано"),
        (.on, false, "О 09:00, дні не вибрано, коли увімкнено"),
        (.off, false, "О 09:00, дні не вибрано, коли вимкнено"),
        (.always, true, "О 09:00, дні не вибрано · 2 рази кожні 10 хв"),
        (.on, true, "О 09:00, дні не вибрано, коли увімкнено · 2 рази кожні 10 хв")
    ]

    @Test(arguments: noDaysExamples)
    func emptyWeekdaysSayNoDaysSelected(condition: ReminderCondition, repeats: Bool, expected: String) {
        #expect(summary(condition, 9, 0, [], repeats: repeats) == expected)
    }

    @Test func emptyWeekdaysDisplayVariantUsesNonBreakingSpacesAroundDot() {
        let display = ReminderFormatting.ruleSummaryForDisplay(condition: .on, hour: 9, minute: 0, weekdays: [],
                                                               repeats: true)

        // Опис повторів (за замовчуванням) — «2 рази кожні 10 хв»; інші пробіли в ньому не задано.
        #expect(display.hasPrefix("О\u{00A0}09:00, дні не вибрано, коли увімкнено\u{00A0}·\u{00A0}"))
        #expect(display.replacingOccurrences(of: "\u{00A0}", with: " ")
            == "О 09:00, дні не вибрано, коли увімкнено · 2 рази кожні 10 хв")
        #expect(display.contains("2\u{00A0}рази") && display.contains("10\u{00A0}хв"))
    }

    // Біти поза 7 днями (≥ 128) у рядку ігноруються: 255 — це 127, «щодня»; 128 — жодного дня.
    @Test func extraMaskBitsAreIgnored() {
        #expect(summary(.always, 9, 0, ReminderWeekdays(rawValue: 255)) == "О 09:00 щодня")
        #expect(summary(.always, 9, 0, ReminderWeekdays(rawValue: 128)) == "О 09:00, дні не вибрано")
        #expect(summary(.always, 9, 0, ReminderWeekdays(rawValue: 128 | 62)) == "О 09:00 у будні")
    }

    // MARK: - Видимий варіант

    // Видимий рядок (переглянуто 2026-11-19): нерозривні пробіли після «О»/«Об», після «у» перед днями
    // й навколо «·» — щоб на великому шрифті «О», «у» чи «·» не лишалися в кінці рядка; в описі повторів —
    // між числом і «рази»/«хв» (гнучкі повтори; решту пробілів опису не задано, тож для рядків з повтором
    // перевіряється лише частина до опису). Точний `ruleSummary` — без нерозривних пробілів.

    @Test func displayVariantKeepsPrepositionsAndRepeatTogether() {
        let display = ReminderFormatting.ruleSummaryForDisplay(condition: .always, hour: 9, minute: 0,
                                                               weekdays: [.monday, .wednesday, .friday], repeats: true)

        #expect(display.hasPrefix("О\u{00A0}09:00 у\u{00A0}пн, ср, пт\u{00A0}·\u{00A0}"))
        #expect(display.replacingOccurrences(of: "\u{00A0}", with: " ") == "О 09:00 у пн, ср, пт · 2 рази кожні 10 хв")
        #expect(display.contains("2\u{00A0}рази") && display.contains("10\u{00A0}хв"))
    }

    nonisolated static let displayExamples: [(ReminderCondition, Int, Int, ReminderWeekdays, Bool, String)] = [
        (.off, 22, 0, .all, false, "О\u{00A0}22:00 щодня, коли вимкнено"),
        // З повтором — лише частина до опису повторів (див. вище).
        (.on, 11, 15, .workdays, true, "Об\u{00A0}11:15 у\u{00A0}будні, коли увімкнено\u{00A0}·\u{00A0}"),
        (.always, 9, 0, .weekend, false, "О\u{00A0}09:00 у\u{00A0}вихідні"),
        (.always, 9, 0, [.monday, .saturday, .sunday], false, "О\u{00A0}09:00 у\u{00A0}пн, сб, нд")
    ]

    @Test(arguments: displayExamples)
    func displayVariantUsesNonBreakingSpacesAfterPrepositions(condition: ReminderCondition, hour: Int, minute: Int,
                                                             weekdays: ReminderWeekdays, repeats: Bool,
                                                             expected: String) {
        let display = ReminderFormatting.ruleSummaryForDisplay(condition: condition, hour: hour, minute: minute,
                                                               weekdays: weekdays, repeats: repeats)
        let exact = summary(condition, hour, minute, weekdays, repeats: repeats)

        if repeats {
            #expect(display.hasPrefix(expected))
            #expect(display.contains("2\u{00A0}рази") && display.contains("10\u{00A0}хв"))
        } else {
            #expect(display == expected)
        }
        #expect(!exact.contains("\u{00A0}"), "Точний рядок — без нерозривних пробілів")
        #expect(display.replacingOccurrences(of: "\u{00A0}", with: " ") == exact)
    }
}
