import Foundation

/// N кнопки «Нагадати через N» — таке, як його ввели в правилі: 60 хв і 1 год — різні кнопки.
/// Правило з повторами відкладається на інтервал повторів, без повторів — на `standard`.
nonisolated struct ReminderSnooze: Hashable, Sendable {
    let amount: Int
    let unit: ReminderRepeatUnit

    private static let actionPrefix = "reminder.snooze."

    init(amount: Int, unit: ReminderRepeatUnit) {
        self.amount = amount
        self.unit = unit
    }

    static let standard = ReminderSnooze(amount: 15, unit: .minutes)

    /// На кожне N — своя категорія сповіщень (кнопки в категорії сталі), тож N — лише з цих 240.
    static let all: [ReminderSnooze] = [ReminderRepeatUnit.minutes, .hours].flatMap { unit in
        ReminderRepeatSettings.intervalRange.map { ReminderSnooze(amount: $0, unit: unit) }
    }

    /// N, на яке відкладаються нагадування правила: повтори, які планувальник справді планує, — їхній інтервал.
    init(repeats settings: ReminderRepeatSettings?) {
        self = settings.map { ReminderSnooze(amount: $0.intervalAmount, unit: $0.intervalUnit) } ?? .standard
    }

    var minutes: Int {
        amount * unit.minutes
    }

    /// `m10` — 10 хв, `h2` — 2 год.
    var code: String {
        (unit == .minutes ? "m" : "h") + "\(amount)"
    }

    var actionID: String {
        Self.actionPrefix + code
    }

    /// Лише id дій із наших категорій: інша одиниця, N поза 1…120 чи будь-який інший запис числа — `nil`.
    init?(actionID: String) {
        guard actionID.hasPrefix(Self.actionPrefix) else { return nil }
        self.init(code: actionID.dropFirst(Self.actionPrefix.count))
    }

    /// Зворотне до `code`.
    init?(code: Substring) {
        let unit: ReminderRepeatUnit
        switch code.first {
        case "m": unit = .minutes
        case "h": unit = .hours
        default: return nil
        }
        let digits = code.dropFirst()
        guard let amount = Int(digits), String(amount) == digits,
              ReminderRepeatSettings.intervalRange.contains(amount)
        else { return nil }
        self.init(amount: amount, unit: unit)
    }
}
