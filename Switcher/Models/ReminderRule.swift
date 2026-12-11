import Foundation
import SwiftData

nonisolated enum ReminderKind: String, Sendable {
    case afterDuration
    case atTime
}

/// Біти — за нумерацією `Calendar` (1 — неділя … 7 — субота); маска зберігається в `ReminderRule.weekdayMask`.
nonisolated struct ReminderWeekdays: OptionSet, Hashable, Sendable {
    let rawValue: Int

    static let sunday = ReminderWeekdays(rawValue: 1 << 0)
    static let monday = ReminderWeekdays(rawValue: 1 << 1)
    static let tuesday = ReminderWeekdays(rawValue: 1 << 2)
    static let wednesday = ReminderWeekdays(rawValue: 1 << 3)
    static let thursday = ReminderWeekdays(rawValue: 1 << 4)
    static let friday = ReminderWeekdays(rawValue: 1 << 5)
    static let saturday = ReminderWeekdays(rawValue: 1 << 6)

    static let workdays: ReminderWeekdays = [.monday, .tuesday, .wednesday, .thursday, .friday]
    static let weekend: ReminderWeekdays = [.saturday, .sunday]
    static let all: ReminderWeekdays = [.workdays, .weekend]

    init(calendarWeekday: Int) {
        self.init(rawValue: 1 << (calendarWeekday - 1))
    }

    init(rawValue: Int) {
        self.rawValue = rawValue
    }
}

nonisolated enum ReminderCondition: String, Sendable {
    case on
    case off
    case always
}

nonisolated enum ReminderUnit: String, Sendable {
    case minutes
    case hours
    case days

    var repeatsByDefault: Bool {
        self != .days
    }
}

nonisolated enum ReminderRepeatUnit: String, Sendable {
    case minutes
    case hours

    var minutes: Int {
        switch self {
        case .minutes: 1
        case .hours: 60
        }
    }
}

nonisolated struct ReminderRepeatSettings: Equatable, Sendable {
    static let countRange = 1...30
    static let intervalRange = 1...120
    /// 2 рази кожні 10 хв — як у правил до гнучких повторів. Поля `ReminderRule` мають ті самі значення
    /// літералами: ними читаються старі правила без цих полів, тож літерали не міняти разом зі `standard`.
    static let standard = ReminderRepeatSettings(count: 2, untilToggled: false, intervalAmount: 10,
                                                 intervalUnit: .minutes)

    var count: Int
    var untilToggled: Bool
    var intervalAmount: Int
    var intervalUnit: ReminderRepeatUnit

    var isValid: Bool {
        Self.intervalRange.contains(intervalAmount) && (untilToggled || Self.countRange.contains(count))
    }

    var intervalMinutes: Int {
        intervalAmount * intervalUnit.minutes
    }

    /// Повтори, які планувальник справді планує: увімкнені й з коректними числами.
    static func planned(repeats: Bool, settings: ReminderRepeatSettings) -> ReminderRepeatSettings? {
        repeats && settings.isValid ? settings : nil
    }
}

/// Тип, умова й одиниці зберігаються сирими рядками; невідоме збережене значення читається
/// як значення за замовчуванням.
@Model
final class ReminderRule {
    /// Частина id запланованих сповіщень — має бути стабільним.
    var uuid: UUID = UUID()
    var kindRaw: String = "afterDuration"
    var conditionRaw: String = "always"
    var amount: Int = 1
    var unitRaw: String = "hours"
    var repeats: Bool = true
    /// Значення за замовчуванням полів `repeat…` — як у `ReminderRepeatSettings.standard`: старі правила
    /// без цих полів читаються як 2 повтори кожні 10 хв, як і було.
    var repeatCount: Int = 2
    var repeatsUntilToggled: Bool = false
    var repeatIntervalAmount: Int = 10
    var repeatIntervalUnitRaw: String = "minutes"
    var hour: Int = 9
    var minute: Int = 0
    var weekdayMask: Int = 127
    var createdAt: Date = Date.now
    /// «Через певний час»: якщо перше нагадування на цю мить уже минуло — «запізніле правило».
    /// «У певний час»: збіги, раніші за цю мить, пропускаються разом із повторами.
    var editedAt: Date = Date.now
    /// Мить натискання «Нагадати через N» на сповіщенні цього правила; `snoozeMinutes` — N у хвилинах.
    /// Перемикання чи зміна правила після цієї миті скасовують відкладення.
    var snoozedAt: Date? = nil
    var snoozeMinutes: Int = 0
    var item: SwitchItem?

    /// `repeats: nil` — `ReminderUnit.repeatsByDefault`.
    init(condition: ReminderCondition, amount: Int, unit: ReminderUnit, repeats: Bool? = nil, editedAt: Date = .now) {
        self.kindRaw = ReminderKind.afterDuration.rawValue
        self.conditionRaw = condition.rawValue
        self.amount = amount
        self.unitRaw = unit.rawValue
        self.repeats = repeats ?? unit.repeatsByDefault
        self.createdAt = editedAt
        self.editedAt = editedAt
    }

    init(condition: ReminderCondition, hour: Int, minute: Int, weekdays: ReminderWeekdays, repeats: Bool = false,
         editedAt: Date = .now) {
        self.kindRaw = ReminderKind.atTime.rawValue
        self.conditionRaw = condition.rawValue
        self.hour = hour
        self.minute = minute
        self.weekdayMask = weekdays.rawValue
        self.repeats = repeats
        self.createdAt = editedAt
        self.editedAt = editedAt
    }

    var kind: ReminderKind {
        get { ReminderKind(rawValue: kindRaw) ?? .afterDuration }
        set { kindRaw = newValue.rawValue }
    }

    var condition: ReminderCondition {
        get { ReminderCondition(rawValue: conditionRaw) ?? .always }
        set { conditionRaw = newValue.rawValue }
    }

    var unit: ReminderUnit {
        get { ReminderUnit(rawValue: unitRaw) ?? .hours }
        set { unitRaw = newValue.rawValue }
    }

    var weekdays: ReminderWeekdays {
        get { ReminderWeekdays(rawValue: weekdayMask) }
        set { weekdayMask = newValue.rawValue }
    }

    var repeatIntervalUnit: ReminderRepeatUnit {
        get { ReminderRepeatUnit(rawValue: repeatIntervalUnitRaw) ?? .minutes }
        set { repeatIntervalUnitRaw = newValue.rawValue }
    }

    var repeatSettings: ReminderRepeatSettings {
        ReminderRepeatSettings(count: repeatCount, untilToggled: repeatsUntilToggled,
                               intervalAmount: repeatIntervalAmount, intervalUnit: repeatIntervalUnit)
    }

    /// Кнопка «Нагадати через N» у сповіщеннях правила — те саме, що планує `ReminderRuleSnapshot.snooze`.
    var snooze: ReminderSnooze {
        ReminderSnooze(repeats: .planned(repeats: repeats, settings: repeatSettings))
    }

    var summary: String {
        switch kind {
        case .afterDuration:
            ReminderFormatting.ruleSummary(condition: condition, amount: amount, unit: unit, repeats: repeats,
                                           settings: repeatSettings)
        case .atTime:
            ReminderFormatting.ruleSummary(condition: condition, hour: hour, minute: minute, weekdays: weekdays,
                                           repeats: repeats, settings: repeatSettings)
        }
    }

    var summaryForDisplay: String {
        switch kind {
        case .afterDuration:
            ReminderFormatting.ruleSummaryForDisplay(condition: condition, amount: amount, unit: unit,
                                                     repeats: repeats, settings: repeatSettings)
        case .atTime:
            ReminderFormatting.ruleSummaryForDisplay(condition: condition, hour: hour, minute: minute,
                                                     weekdays: weekdays, repeats: repeats, settings: repeatSettings)
        }
    }

    var summaryForLargeText: String {
        ReminderFormatting.largeTextSummary(summaryForDisplay)
    }
}
