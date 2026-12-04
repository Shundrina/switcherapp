import Foundation

nonisolated enum ReminderFormatting {
    static func title(icon: SwitchIcon, name: String) -> String {
        "\(icon.rawValue) \(name)"
    }

    static func body(condition: ReminderCondition, elapsed: String) -> String {
        let prefix = switch condition {
        case .on: "Увімкнено вже"
        case .off: "Вимкнено вже"
        case .always: "Не перемикали вже"
        }
        return "\(prefix) \(elapsed)"
    }

    /// `isOn` — стан при плануванні.
    static func atTimeBody(condition: ReminderCondition, isOn: Bool) -> String {
        switch condition {
        case .on: "Досі увімкнено"
        case .off: "Досі вимкнено"
        case .always: isOn ? "Зараз увімкнено" : "Зараз вимкнено"
        }
    }

    /// Годин скільки завгодно, без переходу в дні.
    static func elapsed(hours: Int, minutes: Int) -> String {
        let hours = hours + minutes / 60
        let minutes = minutes % 60
        if hours == 0 { return "\(minutes) хв" }
        return minutes == 0 ? "\(hours) год" : "\(hours) год \(minutes) хв"
    }

    static func elapsed(days: Int) -> String {
        "\(days) " + plural(days, one: "день", few: "дні", many: "днів")
    }

    /// Для нагадування, що прийшло вчасно. Для днів — лише `amount`; повтори правил у днях рахує
    /// `elapsed(from:to:…)`.
    static func elapsed(amount: Int, unit: ReminderUnit, extraMinutes: Int = 0) -> String {
        switch unit {
        case .minutes: elapsed(hours: 0, minutes: amount + extraMinutes)
        case .hours: elapsed(hours: amount, minutes: extraMinutes)
        case .days: elapsed(days: amount)
        }
    }

    /// Фактичний прожитий час (запізніле правило; повтори правил у днях).
    static func elapsed(from start: Date, to end: Date, unit: ReminderUnit, calendar: Calendar) -> String {
        switch unit {
        case .minutes, .hours:
            elapsed(hours: 0, minutes: Int(end.timeIntervalSince(start) / 60))
        case .days:
            elapsed(days: calendar.dateComponents([.day], from: start, to: end).day ?? 0)
        }
    }

    static func previewBody(condition: ReminderCondition, amount: Int, unit: ReminderUnit) -> String {
        body(condition: condition, elapsed: elapsed(amount: amount, unit: unit))
    }

    /// Число — як його ввели, без перерахунку в години.
    static func ruleSummary(condition: ReminderCondition, amount: Int, unit: ReminderUnit, repeats: Bool,
                            repeatCount: Int = ReminderRepeatSettings.standard.count,
                            repeatsUntilToggled: Bool = ReminderRepeatSettings.standard.untilToggled,
                            repeatIntervalAmount: Int = ReminderRepeatSettings.standard.intervalAmount,
                            repeatIntervalUnit: ReminderRepeatUnit = ReminderRepeatSettings.standard.intervalUnit)
        -> String {
        ruleSummary(condition: condition, amount: amount, unit: unit, repeats: repeats,
                    settings: ReminderRepeatSettings(count: repeatCount, untilToggled: repeatsUntilToggled,
                                                     intervalAmount: repeatIntervalAmount,
                                                     intervalUnit: repeatIntervalUnit))
    }

    static func ruleSummary(condition: ReminderCondition, amount: Int, unit: ReminderUnit, repeats: Bool,
                            settings: ReminderRepeatSettings) -> String {
        afterDurationSummary(condition: condition, amount: amount, unit: unit, repeats: repeats,
                             settings: settings, space: " ")
    }

    /// Нерозривні пробіли навколо «·» і між числом і словом: перенос не лишає крапку чи число в кінці рядка.
    static func ruleSummaryForDisplay(condition: ReminderCondition, amount: Int, unit: ReminderUnit,
                                      repeats: Bool, repeatCount: Int = ReminderRepeatSettings.standard.count,
                                      repeatsUntilToggled: Bool = ReminderRepeatSettings.standard.untilToggled,
                                      repeatIntervalAmount: Int = ReminderRepeatSettings.standard.intervalAmount,
                                      repeatIntervalUnit: ReminderRepeatUnit
                                          = ReminderRepeatSettings.standard.intervalUnit) -> String {
        ruleSummaryForDisplay(condition: condition, amount: amount, unit: unit, repeats: repeats,
                              settings: ReminderRepeatSettings(count: repeatCount, untilToggled: repeatsUntilToggled,
                                                               intervalAmount: repeatIntervalAmount,
                                                               intervalUnit: repeatIntervalUnit))
    }

    static func ruleSummaryForDisplay(condition: ReminderCondition, amount: Int, unit: ReminderUnit,
                                      repeats: Bool, settings: ReminderRepeatSettings) -> String {
        afterDurationSummary(condition: condition, amount: amount, unit: unit, repeats: repeats,
                             settings: settings, space: "\u{00A0}")
            .replacingOccurrences(of: " · ", with: "\u{00A0}·\u{00A0}")
    }

    static func ruleSummary(condition: ReminderCondition, hour: Int, minute: Int, weekdays: ReminderWeekdays,
                            repeats: Bool, repeatCount: Int = ReminderRepeatSettings.standard.count,
                            repeatsUntilToggled: Bool = ReminderRepeatSettings.standard.untilToggled,
                            repeatIntervalAmount: Int = ReminderRepeatSettings.standard.intervalAmount,
                            repeatIntervalUnit: ReminderRepeatUnit = ReminderRepeatSettings.standard.intervalUnit)
        -> String {
        ruleSummary(condition: condition, hour: hour, minute: minute, weekdays: weekdays, repeats: repeats,
                    settings: ReminderRepeatSettings(count: repeatCount, untilToggled: repeatsUntilToggled,
                                                     intervalAmount: repeatIntervalAmount,
                                                     intervalUnit: repeatIntervalUnit))
    }

    static func ruleSummary(condition: ReminderCondition, hour: Int, minute: Int, weekdays: ReminderWeekdays,
                            repeats: Bool, settings: ReminderRepeatSettings) -> String {
        atTimeSummary(condition: condition, hour: hour, minute: minute, weekdays: weekdays, repeats: repeats,
                      settings: settings, space: " ")
    }

    /// Нерозривні пробіли ще й після «О»/«Об» і «у»: на великому шрифті вони не лишаються в кінці рядка.
    static func ruleSummaryForDisplay(condition: ReminderCondition, hour: Int, minute: Int,
                                      weekdays: ReminderWeekdays, repeats: Bool,
                                      repeatCount: Int = ReminderRepeatSettings.standard.count,
                                      repeatsUntilToggled: Bool = ReminderRepeatSettings.standard.untilToggled,
                                      repeatIntervalAmount: Int = ReminderRepeatSettings.standard.intervalAmount,
                                      repeatIntervalUnit: ReminderRepeatUnit
                                          = ReminderRepeatSettings.standard.intervalUnit) -> String {
        ruleSummaryForDisplay(condition: condition, hour: hour, minute: minute, weekdays: weekdays, repeats: repeats,
                              settings: ReminderRepeatSettings(count: repeatCount, untilToggled: repeatsUntilToggled,
                                                               intervalAmount: repeatIntervalAmount,
                                                               intervalUnit: repeatIntervalUnit))
    }

    static func ruleSummaryForDisplay(condition: ReminderCondition, hour: Int, minute: Int,
                                      weekdays: ReminderWeekdays, repeats: Bool,
                                      settings: ReminderRepeatSettings) -> String {
        atTimeSummary(condition: condition, hour: hour, minute: minute, weekdays: weekdays, repeats: repeats,
                      settings: settings, space: "\u{00A0}")
            .replacingOccurrences(of: " · ", with: "\u{00A0}·\u{00A0}")
    }

    /// Після «·» звичайний пробіл: інакше на найбільшому шрифті «коли увімкнено · 5 разів» — одне нерозривне
    /// слово, ширше за рядок, і iOS рве його де завгодно, зокрема між числом і словом.
    static func largeTextSummary(_ display: String) -> String {
        display.replacingOccurrences(of: "\u{00A0}·\u{00A0}", with: "\u{00A0}· ")
    }

    static func timesWord(_ count: Int) -> String {
        plural(count, one: "раз", few: "рази", many: "разів")
    }

    private static func afterDurationSummary(condition: ReminderCondition, amount: Int, unit: ReminderUnit,
                                             repeats: Bool, settings: ReminderRepeatSettings,
                                             space: String) -> String {
        let duration = switch unit {
        case .minutes: "\(amount) хв"
        case .hours: "\(amount) год"
        case .days: elapsed(days: amount)
        }
        let when = switch condition {
        case .on: ", коли увімкнено"
        case .off: ", коли вимкнено"
        case .always: " без перемикань"
        }
        return "Через \(duration)\(when)" + repeatSuffix(repeats: repeats, settings: settings, space: space)
    }

    private static func atTimeSummary(condition: ReminderCondition, hour: Int, minute: Int,
                                      weekdays: ReminderWeekdays, repeats: Bool, settings: ReminderRepeatSettings,
                                      space: String) -> String {
        let preposition = hour == 11 ? "Об" : "О"
        let time = twoDigits(hour) + ":" + twoDigits(minute)
        let when = switch condition {
        case .on: ", коли увімкнено"
        case .off: ", коли вимкнено"
        case .always: ""
        }
        return preposition + space + time + days(weekdays, space: space) + when
            + repeatSuffix(repeats: repeats, settings: settings, space: space)
    }

    /// Невалідні повтори не показуються: планувальник їх не планує.
    private static func repeatSuffix(repeats: Bool, settings: ReminderRepeatSettings, space: String) -> String {
        guard repeats, settings.isValid else { return "" }
        let interval = switch (settings.intervalAmount, settings.intervalUnit) {
        case (1, .minutes): "щохвилини"
        case (1, .hours): "щогодини"
        case (let amount, .minutes): "кожні" + space + "\(amount)" + space + "хв"
        case (let amount, .hours): "кожні" + space + "\(amount)" + space + "год"
        }
        if settings.untilToggled { return " · \(interval), поки не перемкну" }
        return " · \(settings.count)" + space + timesWord(settings.count) + " " + interval
    }

    private static let dayAbbreviations: [(ReminderWeekdays, String)] = [
        (.monday, "пн"), (.tuesday, "вт"), (.wednesday, "ср"), (.thursday, "чт"),
        (.friday, "пт"), (.saturday, "сб"), (.sunday, "нд")
    ]

    private static func days(_ weekdays: ReminderWeekdays, space: String) -> String {
        let weekdays = weekdays.intersection(.all)
        return switch weekdays {
        case []: ", дні не вибрано"
        case .all: " щодня"
        case .workdays: " у" + space + "будні"
        case .weekend: " у" + space + "вихідні"
        default: " у" + space + dayAbbreviations.filter { weekdays.contains($0.0) }.map(\.1).joined(separator: ", ")
        }
    }

    private static func plural(_ number: Int, one: String, few: String, many: String) -> String {
        let lastTwo = number % 100
        let last = number % 10
        return if last == 1 && lastTwo != 11 {
            one
        } else if (2...4).contains(last) && !(12...14).contains(lastTwo) {
            few
        } else {
            many
        }
    }

    private static func twoDigits(_ number: Int) -> String {
        number < 10 ? "0\(number)" : "\(number)"
    }
}
