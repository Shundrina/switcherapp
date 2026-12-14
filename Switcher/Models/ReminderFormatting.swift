import Foundation

nonisolated enum ReminderFormatting {
    /// Нерозривний пробіл.
    private static let nbsp = "\u{00A0}"

    /// Лише назва перемикача: значок застосунку й так стоїть у сповіщенні ліворуч.
    static func title(name: String) -> String {
        name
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

    /// «Нагадати через 10 хв»: число — як у правилі, без перерахунку в години.
    static func snoozeButtonTitle(_ snooze: ReminderSnooze) -> String {
        let unit = snooze.unit == .minutes ? "хв" : "год"
        return "Нагадати через \(snooze.amount)" + nbsp + unit
    }

    /// Рядок у вікні правила під прикладом сповіщення.
    static func actionsHintLine(_ snooze: ReminderSnooze) -> String {
        "Затисніть сповіщення, щоб побачити кнопки «\(ReminderNotifications.toggleButtonTitle)» і «"
            + snoozeButtonTitle(snooze) + "»."
    }

    /// Разова картка-підказка на екрані перемикача, під заголовком «Перемикайте просто зі сповіщення».
    static func actionsHintCardMessage(_ snooze: ReminderSnooze) -> String {
        "Затисніть сповіщення — з'являться кнопки «\(ReminderNotifications.toggleButtonTitle)» і «"
            + snoozeButtonTitle(snooze) + "»."
    }

    static func previewBody(condition: ReminderCondition, amount: Int, unit: ReminderUnit) -> String {
        body(condition: condition, elapsed: elapsed(amount: amount, unit: unit))
    }

    /// Заглушка назви, поки її не вказали у вікні «Новий перемикач» (як у картці-зразку «Вигляд у списку»).
    static let namePlaceholder = "Назва перемикача"

    /// Рядок прикладу сповіщення у вікні правила. Назва — без змін, як у заголовку справжнього сповіщення
    /// (`ReminderPlanner` бере `item.name` як є; стара назва понад межу — повна); без назви — заглушка. Вікно
    /// «Новий перемикач» передає назву, як її збережуть (`NewSwitchForm.savedName`).
    static func previewLine(name: String, body: String) -> String {
        "Сповіщення: " + title(name: name.isEmpty ? namePlaceholder : name) + " · " + body
    }

    /// VoiceOver не читає заглушку як справжній заголовок.
    static func previewAccessibilityLabel(name: String, body: String) -> String {
        guard name.isEmpty else {
            return previewLine(name: name, body: body)
        }
        return "Приклад сповіщення: назву ще не вказано, " + body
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

    /// Нерозривні пробіли навколо «·» і між числом і словом («30 хв», «5 разів», «кожні 15 хв»): перенос
    /// не лишає крапку чи число в кінці рядка. Після «Через» — звичайний пробіл.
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
                             settings: settings, space: nbsp)
            .replacingOccurrences(of: " · ", with: nbsp + "·" + nbsp)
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
                      settings: settings, space: nbsp)
            .replacingOccurrences(of: " · ", with: nbsp + "·" + nbsp)
    }

    /// Після «·» звичайний пробіл: інакше на найбільшому шрифті «коли увімкнено · 5 разів» — одне нерозривне
    /// слово, ширше за рядок, і iOS рве його де завгодно, зокрема між числом і словом.
    static func largeTextSummary(_ display: String) -> String {
        display.replacingOccurrences(of: nbsp + "·" + nbsp, with: nbsp + "· ")
    }

    static func timesWord(_ count: Int) -> String {
        plural(count, one: "раз", few: "рази", many: "разів")
    }

    /// Речення-підсумок угорі вікна правила. Некоректні повтори — без хвоста, але й без «один раз»:
    /// повтор увімкнено, просто числа ще не дописано.
    static func summarySentence(condition: ReminderCondition, amount: Int, unit: ReminderUnit, repeats: Bool,
                                settings: ReminderRepeatSettings) -> String {
        let when = switch condition {
        case .on: ", якщо досі увімкнено"
        case .off: ", якщо досі вимкнено"
        case .always: " після останнього перемикання"
        }
        let start = repeats ? "Нагадаю через " : "Нагадаю один раз через "
        return start + duration(amount: amount, unit: unit, space: nbsp) + when
            + summaryTail(repeats: repeats, settings: settings) + "."
    }

    static func summarySentence(condition: ReminderCondition, hour: Int, minute: Int, weekdays: ReminderWeekdays,
                                repeats: Bool, settings: ReminderRepeatSettings) -> String {
        let preposition = hour == 11 ? "об" : "о"
        let when = switch condition {
        case .on: ", якщо увімкнено"
        case .off: ", якщо вимкнено"
        case .always: ""
        }
        return "Нагадаю " + preposition + nbsp + twoDigits(hour) + ":" + twoDigits(minute)
            + days(weekdays, space: nbsp) + when + summaryTail(repeats: repeats, settings: settings) + "."
    }

    /// Значення в рядку «Налаштувати повтори».
    static func repeatSettingsValue(_ settings: ReminderRepeatSettings) -> String {
        settings.isValid ? repeatDescription(settings, space: nbsp) : "Перевірте числа"
    }

    static func repeatCountCaption(_ count: Int) -> String {
        timesWord(count) + " після першого"
    }

    /// Для коректних повторів: числа — в одиниці інтервалу, без переходу хвилин у години.
    static func repeatExplanation(_ settings: ReminderRepeatSettings) -> String {
        if settings.untilToggled { return "Перемикання зупиняє повтори." }
        let unit = settings.intervalUnit == .minutes ? "хв" : "год"
        let moments = (1...max(settings.count, 1)).map { "\($0 * settings.intervalAmount)" }
        let list = switch moments.count {
        case 1: moments[0]
        case 2...3: moments.dropLast().joined(separator: ", ") + " і " + moments[moments.count - 1]
        default: "\(moments[0]), \(moments[1]), … \(moments[moments.count - 1])"
        }
        let when = "через " + list + nbsp + unit + " після першого нагадування."
        return moments.count == 1
            ? "Повтор прийде \(when) Перемикання зупиняє його."
            : "Повтори прийдуть \(when) Перемикання зупиняє їх."
    }

    /// Те саме, що опис повторів у рядку правила, але на «ви» («поки не перемкнете») і з «ще».
    private static func summaryTail(repeats: Bool, settings: ReminderRepeatSettings) -> String {
        guard repeats, settings.isValid else { return "" }
        return ", а далі " + repeatDescription(settings, space: nbsp, countPrefix: "ще ", stopVerb: "перемкнете")
    }

    private static func afterDurationSummary(condition: ReminderCondition, amount: Int, unit: ReminderUnit,
                                             repeats: Bool, settings: ReminderRepeatSettings,
                                             space: String) -> String {
        let when = switch condition {
        case .on: ", коли увімкнено"
        case .off: ", коли вимкнено"
        case .always: " без перемикань"
        }
        return "Через " + duration(amount: amount, unit: unit, space: space) + when
            + repeatSuffix(repeats: repeats, settings: settings, space: space)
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
        return " · " + repeatDescription(settings, space: space)
    }

    private static func repeatDescription(_ settings: ReminderRepeatSettings, space: String,
                                          countPrefix: String = "", stopVerb: String = "перемкну") -> String {
        let interval = intervalDescription(settings, space: space)
        if settings.untilToggled { return "\(interval), поки не \(stopVerb)" }
        return countPrefix + "\(settings.count)" + space + timesWord(settings.count) + " " + interval
    }

    /// Число — як його ввели: хвилини й години без перерахунку, дні — з відмінюванням.
    private static func duration(amount: Int, unit: ReminderUnit, space: String) -> String {
        switch unit {
        case .minutes: "\(amount)" + space + "хв"
        case .hours: "\(amount)" + space + "год"
        case .days: "\(amount)" + space + plural(amount, one: "день", few: "дні", many: "днів")
        }
    }

    private static func intervalDescription(_ settings: ReminderRepeatSettings, space: String) -> String {
        switch (settings.intervalAmount, settings.intervalUnit) {
        case (1, .minutes): "щохвилини"
        case (1, .hours): "щогодини"
        case (let amount, .minutes): "кожні" + space + "\(amount)" + space + "хв"
        case (let amount, .hours): "кожні" + space + "\(amount)" + space + "год"
        }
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

    static func plural(_ number: Int, one: String, few: String, many: String) -> String {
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
