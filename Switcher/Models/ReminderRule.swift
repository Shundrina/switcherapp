import Foundation
import SwiftData

/// Тип правила нагадування.
nonisolated enum ReminderKind: String, Sendable {
    /// Минуло N хвилин, годин чи днів від останнього перемикання.
    case afterDuration
    /// О HH:MM в обрані дні тижня.
    case atTime
}

/// Дні тижня правила «у певний час». Біти — за нумерацією `Calendar` (1 — неділя … 7 — субота):
/// день `weekday` — це біт `1 << (weekday - 1)`.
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

    /// День за номером `Calendar` (`calendar.component(.weekday, from:)`).
    init(calendarWeekday: Int) {
        self.init(rawValue: 1 << (calendarWeekday - 1))
    }

    init(rawValue: Int) {
        self.rawValue = rawValue
    }
}

/// Коли правило діє: лише коли перемикач увімкнено, лише коли вимкнено, або завжди.
nonisolated enum ReminderCondition: String, Sendable {
    case on
    case off
    case always
}

/// Одиниця тривалості в правилі «через певний час».
nonisolated enum ReminderUnit: String, Sendable {
    case minutes
    case hours
    case days

    /// Повтор за замовчуванням: увімкнено для хвилин і годин, вимкнено для днів.
    var repeatsByDefault: Bool {
        self != .days
    }
}

/// Одиниця інтервалу повторів: лише хвилини й години.
nonisolated enum ReminderRepeatUnit: String, Sendable {
    case minutes
    case hours

    /// Скільки хвилин в одній одиниці.
    var minutes: Int {
        switch self {
        case .minutes: 1
        case .hours: 60
        }
    }
}

/// Повтори правила після першого нагадування: скільки (або «поки не перемкну») і як часто.
/// Спільні межі для вікна правила, планувальника й рядка правила.
nonisolated struct ReminderRepeatSettings: Equatable, Sendable {
    /// Скільки повторів можна ввести.
    static let countRange = 1...30
    /// Скільки хвилин чи годин може бути в інтервалі.
    static let intervalRange = 1...999
    /// Повтори за замовчуванням — 2 рази кожні 10 хв, як у правил до гнучких повторів. Звідси беруть значення
    /// чернетка, знімок і рядок правила; поля `ReminderRule` мають ті самі значення літералами.
    static let standard = ReminderRepeatSettings(count: 2, untilToggled: false, intervalAmount: 10,
                                                 intervalUnit: .minutes)

    var count: Int
    var untilToggled: Bool
    var intervalAmount: Int
    var intervalUnit: ReminderRepeatUnit

    /// Чи плануються повтори: інтервал 1…999 і, крім «поки не перемкну», кількість 1…30.
    var isValid: Bool {
        Self.intervalRange.contains(intervalAmount) && (untilToggled || Self.countRange.contains(count))
    }

    /// Інтервал у хвилинах (для валідних значень).
    var intervalMinutes: Int {
        intervalAmount * intervalUnit.minutes
    }
}

/// Правило нагадування перемикача. Тип, умова й одиниця зберігаються сирими рядками, як значок
/// і колір перемикача; невідоме збережене значення читається як значення за замовчуванням нижче.
@Model
final class ReminderRule {
    /// Стабільний ідентифікатор — частина id запланованих сповіщень.
    var uuid: UUID = UUID()
    var kindRaw: String = "afterDuration"
    var conditionRaw: String = "always"
    var amount: Int = 1
    var unitRaw: String = "hours"
    /// Чи повторювати нагадування — як саме, задають поля `repeat…` нижче.
    var repeats: Bool = true
    /// Скільки повторів після першого нагадування (1…30); для «поки не перемкну» не важить.
    /// Значення за замовчуванням полів `repeat…` — `ReminderRepeatSettings.standard`; тут літералами,
    /// як і решта полів моделі.
    var repeatCount: Int = 2
    /// «Поки не перемкну»: повтори без кінця, скільки влазить у ліміт iOS.
    var repeatsUntilToggled: Bool = false
    /// Інтервал повторів — `repeatIntervalAmount` (1…999) одиниць `repeatIntervalUnitRaw`; повтор k —
    /// через k інтервалів після першого нагадування. Старі правила — 2 повтори кожні 10 хв, як і було.
    var repeatIntervalAmount: Int = 10
    var repeatIntervalUnitRaw: String = "minutes"
    /// Година й хвилина правила «у певний час» на годиннику в поясі календаря.
    var hour: Int = 9
    var minute: Int = 0
    /// Дні правила «у певний час» — біти `ReminderWeekdays`; за замовчуванням усі 7 днів.
    var weekdayMask: Int = 127
    /// Коли правило створили — для порядку рядків на екрані перемикача.
    var createdAt: Date = Date.now
    /// Коли правило створили чи востаннє змінили. «Через певний час»: якщо перше нагадування на той момент
    /// уже минуло, планувальник нагадує через 1 хв після цієї миті («запізніле правило»). «У певний час»:
    /// збіги, раніші за цю мить, пропускаються разом із повторами.
    var editedAt: Date = Date.now
    var item: SwitchItem?

    /// `repeats`: не передано — за замовчуванням для одиниці (`ReminderUnit.repeatsByDefault`).
    init(condition: ReminderCondition, amount: Int, unit: ReminderUnit, repeats: Bool? = nil, editedAt: Date = .now) {
        self.kindRaw = ReminderKind.afterDuration.rawValue
        self.conditionRaw = condition.rawValue
        self.amount = amount
        self.unitRaw = unit.rawValue
        self.repeats = repeats ?? unit.repeatsByDefault
        self.createdAt = editedAt
        self.editedAt = editedAt
    }

    /// Правило «у певний час»; повтор за замовчуванням вимкнено.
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

    /// Тип правила; невідоме збережене значення читається як «через певний час».
    var kind: ReminderKind {
        get { ReminderKind(rawValue: kindRaw) ?? .afterDuration }
        set { kindRaw = newValue.rawValue }
    }

    /// Умова правила; невідоме збережене значення читається як «завжди».
    var condition: ReminderCondition {
        get { ReminderCondition(rawValue: conditionRaw) ?? .always }
        set { conditionRaw = newValue.rawValue }
    }

    /// Одиниця тривалості; невідоме збережене значення читається як години.
    var unit: ReminderUnit {
        get { ReminderUnit(rawValue: unitRaw) ?? .hours }
        set { unitRaw = newValue.rawValue }
    }

    /// Дні правила «у певний час».
    var weekdays: ReminderWeekdays {
        get { ReminderWeekdays(rawValue: weekdayMask) }
        set { weekdayMask = newValue.rawValue }
    }

    /// Одиниця інтервалу повторів; невідоме збережене значення читається як хвилини.
    var repeatIntervalUnit: ReminderRepeatUnit {
        get { ReminderRepeatUnit(rawValue: repeatIntervalUnitRaw) ?? .minutes }
        set { repeatIntervalUnitRaw = newValue.rawValue }
    }

    /// Повтори правила одним значенням.
    var repeatSettings: ReminderRepeatSettings {
        ReminderRepeatSettings(count: repeatCount, untilToggled: repeatsUntilToggled,
                               intervalAmount: repeatIntervalAmount, intervalUnit: repeatIntervalUnit)
    }

    /// Рядок правила на екрані перемикача (див. `ReminderFormatting.ruleSummary`).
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

    /// Видимий текст рядка правила (див. `ReminderFormatting.ruleSummaryForDisplay`).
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

    /// Видимий текст рядка правила на найбільших розмірах шрифту (див. `ReminderFormatting.largeTextSummary`).
    var summaryForLargeText: String {
        ReminderFormatting.largeTextSummary(summaryForDisplay)
    }
}
