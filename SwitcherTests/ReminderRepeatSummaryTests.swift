import Foundation
import Testing
@testable import Switcher

// Рядок правила з гнучкими повторами (беклог «Гнучкі повтори»): « · повтор» замінює опис повторів.
//
// Функції `ReminderFormatting.ruleSummary` / `ruleSummaryForDisplay` обох типів отримують параметри
// після `repeats:` зі значеннями за замовчуванням, як у моделі:
// `repeatCount: Int = 2, repeatsUntilToggled: Bool = false, repeatIntervalAmount: Int = 10,
//  repeatIntervalUnit: ReminderRepeatUnit = .minutes`.
//
// - Скінченні: « · 5 разів кожні 15 хв», « · 2 рази кожні 10 хв», « · 1 раз кожні 10 хв»,
//   « · 3 рази щогодини» (інтервал 1 — «щохвилини» / «щогодини»).
// - «Поки не перемкну»: « · кожні 2 год, поки не перемкну», « · щохвилини, поки не перемкну»; кількість не важить.
// - «Повторювати» вимкнено — без доповнення.
// - Видимий варіант: нерозривні пробіли навколо «·» і між числом і «раз(и/ів)», «хв», «год»
//   (інші пробіли в описі повторів не задано); якщо їх замінити звичайними — точний рядок.

/// Значення повторів для прикладів.
struct RepeatSettings: Sendable, CustomTestStringConvertible {
    var count = 2
    var untilToggled = false
    var interval = 10
    var unit: ReminderRepeatUnit = .minutes

    var testDescription: String {
        "\(untilToggled ? "поки не перемкну" : "\(count) разів"), кожні \(interval) \(unit.rawValue)"
    }
}

private func every(_ interval: Int, _ unit: ReminderRepeatUnit = .minutes, times count: Int) -> RepeatSettings {
    RepeatSettings(count: count, untilToggled: false, interval: interval, unit: unit)
}

private func everyUntilToggled(_ interval: Int, _ unit: ReminderRepeatUnit = .minutes, count: Int = 2) -> RepeatSettings {
    RepeatSettings(count: count, untilToggled: true, interval: interval, unit: unit)
}

@MainActor
struct ReminderRepeatSummaryTests {
    private func afterDuration(_ condition: ReminderCondition, _ amount: Int, _ unit: ReminderUnit,
                               repeats: Bool = true, _ settings: RepeatSettings) -> String {
        ReminderFormatting.ruleSummary(condition: condition, amount: amount, unit: unit, repeats: repeats,
                                       repeatCount: settings.count, repeatsUntilToggled: settings.untilToggled,
                                       repeatIntervalAmount: settings.interval, repeatIntervalUnit: settings.unit)
    }

    private func afterDurationForDisplay(_ condition: ReminderCondition, _ amount: Int, _ unit: ReminderUnit,
                                         _ settings: RepeatSettings) -> String {
        ReminderFormatting.ruleSummaryForDisplay(condition: condition, amount: amount, unit: unit, repeats: true,
                                                 repeatCount: settings.count, repeatsUntilToggled: settings.untilToggled,
                                                 repeatIntervalAmount: settings.interval, repeatIntervalUnit: settings.unit)
    }

    private func atTime(_ condition: ReminderCondition, _ hour: Int, _ minute: Int, _ weekdays: ReminderWeekdays,
                        repeats: Bool = true, _ settings: RepeatSettings) -> String {
        ReminderFormatting.ruleSummary(condition: condition, hour: hour, minute: minute, weekdays: weekdays,
                                       repeats: repeats, repeatCount: settings.count,
                                       repeatsUntilToggled: settings.untilToggled,
                                       repeatIntervalAmount: settings.interval, repeatIntervalUnit: settings.unit)
    }

    private func atTimeForDisplay(_ condition: ReminderCondition, _ hour: Int, _ minute: Int,
                                  _ weekdays: ReminderWeekdays, _ settings: RepeatSettings) -> String {
        ReminderFormatting.ruleSummaryForDisplay(condition: condition, hour: hour, minute: minute, weekdays: weekdays,
                                                 repeats: true, repeatCount: settings.count,
                                                 repeatsUntilToggled: settings.untilToggled,
                                                 repeatIntervalAmount: settings.interval,
                                                 repeatIntervalUnit: settings.unit)
    }

    // MARK: - «Через певний час»

    nonisolated static let afterDurationExamples: [(ReminderCondition, Int, ReminderUnit, RepeatSettings, String)] = [
        (.on, 30, .minutes, every(15, times: 5), "Через 30 хв, коли увімкнено · 5 разів кожні 15 хв"),
        (.on, 30, .minutes, every(10, times: 2), "Через 30 хв, коли увімкнено · 2 рази кожні 10 хв"),
        (.on, 30, .minutes, every(10, times: 1), "Через 30 хв, коли увімкнено · 1 раз кожні 10 хв"),
        (.off, 2, .hours, every(1, .hours, times: 3), "Через 2 год, коли вимкнено · 3 рази щогодини"),
        (.on, 30, .minutes, every(1, times: 4), "Через 30 хв, коли увімкнено · 4 рази щохвилини"),
        (.always, 3, .days, every(2, .hours, times: 30), "Через 3 дні без перемикань · 30 разів кожні 2 год"),
        (.always, 3, .days, everyUntilToggled(2, .hours), "Через 3 дні без перемикань · кожні 2 год, поки не перемкну"),
        (.on, 30, .minutes, everyUntilToggled(10), "Через 30 хв, коли увімкнено · кожні 10 хв, поки не перемкну"),
        (.on, 30, .minutes, everyUntilToggled(1), "Через 30 хв, коли увімкнено · щохвилини, поки не перемкну"),
        (.off, 1, .hours, everyUntilToggled(1, .hours), "Через 1 год, коли вимкнено · щогодини, поки не перемкну")
    ]

    @Test(arguments: afterDurationExamples)
    func afterDurationSummary(condition: ReminderCondition, amount: Int, unit: ReminderUnit,
                              settings: RepeatSettings, expected: String) {
        #expect(afterDuration(condition, amount, unit, settings) == expected)
    }

    // Українська множина для 1…30: 1 і 21 — «раз», 2–4 і 22–24 — «рази», решта (зокрема 11–14) — «разів».
    @Test(arguments: [
        (1, "1 раз"), (2, "2 рази"), (3, "3 рази"), (4, "4 рази"), (5, "5 разів"), (10, "10 разів"),
        (11, "11 разів"), (12, "12 разів"), (13, "13 разів"), (14, "14 разів"), (15, "15 разів"), (20, "20 разів"),
        (21, "21 раз"), (22, "22 рази"), (23, "23 рази"), (24, "24 рази"), (25, "25 разів"), (29, "29 разів"),
        (30, "30 разів")
    ])
    func repeatCountUsesUkrainianPluralForms(count: Int, expected: String) {
        #expect(afterDuration(.on, 30, .minutes, every(10, times: count))
            == "Через 30 хв, коли увімкнено · \(expected) кожні 10 хв")
    }

    // «Поки не перемкну» — кількість не згадується, хоч би яка вона була.
    @Test(arguments: [1, 2, 5, 30])
    func untilToggledIgnoresCount(count: Int) {
        #expect(afterDuration(.on, 30, .minutes, everyUntilToggled(15, count: count))
            == "Через 30 хв, коли увімкнено · кожні 15 хв, поки не перемкну")
    }

    // «Повторювати» вимкнено — рядок без опису повторів.
    @Test(arguments: [every(15, times: 5), everyUntilToggled(1)])
    func repeatsOffHasNoRepeatPart(settings: RepeatSettings) {
        #expect(afterDuration(.on, 30, .minutes, repeats: false, settings) == "Через 30 хв, коли увімкнено")
        #expect(atTime(.off, 22, 0, .all, repeats: false, settings) == "О 22:00 щодня, коли вимкнено")
    }

    // Старі правила (значення за замовчуванням): «· 2 рази кожні 10 хв» замість «· повтор».
    @Test func defaultsDescribeTwoRepeatsEveryTenMinutes() {
        let afterDuration = ReminderFormatting.ruleSummary(condition: .on, amount: 30, unit: .minutes, repeats: true)
        let atTime = ReminderFormatting.ruleSummary(condition: .always, hour: 9, minute: 0,
                                                    weekdays: [.monday, .wednesday, .friday], repeats: true)

        #expect(afterDuration == "Через 30 хв, коли увімкнено · 2 рази кожні 10 хв")
        #expect(atTime == "О 09:00 у пн, ср, пт · 2 рази кожні 10 хв")
        #expect(!afterDuration.contains("повтор") && !atTime.contains("повтор"))
    }

    // MARK: - «У певний час»

    nonisolated static let atTimeExamples: [(ReminderCondition, Int, Int, ReminderWeekdays, RepeatSettings, String)] = [
        (.always, 9, 0, [.monday, .wednesday, .friday], every(15, times: 5), "О 09:00 у пн, ср, пт · 5 разів кожні 15 хв"),
        (.off, 22, 0, .all, every(10, times: 2), "О 22:00 щодня, коли вимкнено · 2 рази кожні 10 хв"),
        (.always, 11, 0, .workdays, every(1, .hours, times: 3), "Об 11:00 у будні · 3 рази щогодини"),
        (.on, 9, 0, .weekend, everyUntilToggled(2, .hours), "О 09:00 у вихідні, коли увімкнено · кожні 2 год, поки не перемкну"),
        (.always, 9, 0, [], everyUntilToggled(1), "О 09:00, дні не вибрано · щохвилини, поки не перемкну"),
        (.always, 7, 30, .all, every(5, times: 21), "О 07:30 щодня · 21 раз кожні 5 хв")
    ]

    @Test(arguments: atTimeExamples)
    func atTimeSummary(condition: ReminderCondition, hour: Int, minute: Int, weekdays: ReminderWeekdays,
                       settings: RepeatSettings, expected: String) {
        #expect(atTime(condition, hour, minute, weekdays, settings) == expected)
    }

    // MARK: - Видимий варіант

    /// Перевіряє видимий рядок: без нерозривних пробілів він — точний рядок; навколо «·» — нерозривні
    /// пробіли; в описі повторів (після «·») є кожна з пар `pairs` (число й слово через нерозривний пробіл).
    private func expectDisplay(_ display: String, matches exact: String, pairs: [String],
                               sourceLocation: SourceLocation = #_sourceLocation) {
        #expect(!exact.contains("\u{00A0}"), "Точний рядок — без нерозривних пробілів", sourceLocation: sourceLocation)
        #expect(display.replacingOccurrences(of: "\u{00A0}", with: " ") == exact, sourceLocation: sourceLocation)
        let parts = display.components(separatedBy: "\u{00A0}·\u{00A0}")
        #expect(parts.count == 2, "Навколо «·» мають бути нерозривні пробіли: «\(display)»", sourceLocation: sourceLocation)
        let repeatPart = parts.last ?? ""
        for pair in pairs {
            #expect(repeatPart.contains(pair),
                    "В описі повторів «\(repeatPart)» немає «\(pair.replacingOccurrences(of: "\u{00A0}", with: "⍽"))»",
                    sourceLocation: sourceLocation)
        }
    }

    nonisolated static let displayExamples: [(RepeatSettings, [String])] = [
        (every(15, times: 5), ["5\u{00A0}разів", "15\u{00A0}хв"]),
        (every(10, times: 2), ["2\u{00A0}рази", "10\u{00A0}хв"]),
        (every(2, .hours, times: 1), ["1\u{00A0}раз", "2\u{00A0}год"]),
        (every(1, .hours, times: 3), ["3\u{00A0}рази"]),
        (everyUntilToggled(2, .hours), ["2\u{00A0}год"]),
        (everyUntilToggled(45), ["45\u{00A0}хв"]),
        (everyUntilToggled(1), [])
    ]

    @Test(arguments: displayExamples)
    func afterDurationDisplayVariant(settings: RepeatSettings, pairs: [String]) {
        expectDisplay(afterDurationForDisplay(.on, 30, .minutes, settings),
                      matches: afterDuration(.on, 30, .minutes, settings), pairs: pairs)
    }

    @Test(arguments: displayExamples)
    func atTimeDisplayVariant(settings: RepeatSettings, pairs: [String]) {
        let display = atTimeForDisplay(.always, 9, 0, [.monday, .wednesday, .friday], settings)

        expectDisplay(display, matches: atTime(.always, 9, 0, [.monday, .wednesday, .friday], settings), pairs: pairs)
        // Нерозривні пробіли етапу 2 (після «О» і «у») лишаються.
        #expect(display.hasPrefix("О\u{00A0}09:00 у\u{00A0}пн, ср, пт\u{00A0}·\u{00A0}"))
    }
}
