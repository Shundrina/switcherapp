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
    /// Чи надсилати ще два нагадування через 10 і 20 хв після першого.
    var repeats: Bool = true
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

    /// Рядок правила на екрані перемикача (див. `ReminderFormatting.ruleSummary`).
    var summary: String {
        switch kind {
        case .afterDuration:
            ReminderFormatting.ruleSummary(condition: condition, amount: amount, unit: unit, repeats: repeats)
        case .atTime:
            ReminderFormatting.ruleSummary(condition: condition, hour: hour, minute: minute, weekdays: weekdays,
                                           repeats: repeats)
        }
    }

    /// Видимий текст рядка правила (див. `ReminderFormatting.ruleSummaryForDisplay`).
    var summaryForDisplay: String {
        switch kind {
        case .afterDuration:
            ReminderFormatting.ruleSummaryForDisplay(condition: condition, amount: amount, unit: unit,
                                                     repeats: repeats)
        case .atTime:
            ReminderFormatting.ruleSummaryForDisplay(condition: condition, hour: hour, minute: minute,
                                                     weekdays: weekdays, repeats: repeats)
        }
    }
}
