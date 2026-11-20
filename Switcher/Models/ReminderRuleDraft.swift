import Foundation

/// Значення правила, які редагує вікно правила; у `ReminderRule` потрапляють лише після «Зберегти».
/// Значення обох типів живуть у чернетці одночасно: перемикання типу туди й назад нічого не губить.
nonisolated struct ReminderRuleDraft: Equatable {
    /// Скільки хвилин, годин чи днів можна ввести (поле — до трьох цифр).
    static let amountRange = 1...999

    /// Зміна типу скидає повтор на типовий для нового типу: «у певний час» — вимкнено,
    /// «через певний час» — `ReminderUnit.repeatsByDefault`.
    var kind: ReminderKind = .afterDuration {
        didSet {
            if kind != oldValue { repeats = kind == .atTime ? false : unit.repeatsByDefault }
        }
    }
    var condition: ReminderCondition = .on
    var amount = 30
    /// Зміна одиниці скидає повтор на типовий для неї (`ReminderUnit.repeatsByDefault`).
    var unit: ReminderUnit = .minutes {
        didSet {
            if unit != oldValue { repeats = unit.repeatsByDefault }
        }
    }
    var repeats = true
    /// Для «у певний час»: час на годиннику й дні.
    var hour = 9
    var minute = 0
    var weekdays: ReminderWeekdays = .all
    /// Повтори (коли «Повторювати» увімкнено): за замовчуванням `ReminderRepeatSettings.standard`.
    var repeatCount = ReminderRepeatSettings.standard.count
    var repeatsUntilToggled = ReminderRepeatSettings.standard.untilToggled
    var repeatIntervalAmount = ReminderRepeatSettings.standard.intervalAmount
    var repeatIntervalUnit = ReminderRepeatSettings.standard.intervalUnit

    /// Нове правило: «Через певний час», «Коли увімкнено», через 30 хв, з повтором.
    init() {}

    /// Значення наявного правила; його повтор лишається, поки тип чи одиницю не змінили.
    init(rule: ReminderRule) {
        kind = rule.kind
        condition = rule.condition
        amount = rule.amount
        unit = rule.unit
        repeats = rule.repeats
        hour = rule.hour
        minute = rule.minute
        weekdays = rule.weekdays
        repeatCount = rule.repeatCount
        repeatsUntilToggled = rule.repeatsUntilToggled
        repeatIntervalAmount = rule.repeatIntervalAmount
        repeatIntervalUnit = rule.repeatIntervalUnit
    }

    /// Час правила коректний, а з повтором — ще й повтори (`ReminderRepeatSettings.isValid`).
    var canSave: Bool {
        isTimingValid && (!repeats || repeatSettings.isValid)
    }

    /// Коли нагадувати: «через певний час» — число 1…999; «у певний час» — хоч один день.
    var isTimingValid: Bool {
        switch kind {
        case .afterDuration: Self.amountRange.contains(amount)
        case .atTime: (0...23).contains(hour) && (0...59).contains(minute) && !weekdays.intersection(.all).isEmpty
        }
    }

    /// Повтори чернетки.
    var repeatSettings: ReminderRepeatSettings {
        ReminderRepeatSettings(count: repeatCount, untilToggled: repeatsUntilToggled,
                               intervalAmount: repeatIntervalAmount, intervalUnit: repeatIntervalUnit)
    }

    /// Текст першого нагадування для прикладу сповіщення — той самий, що згенерує планувальник:
    /// «Увімкнено вже 30 хв» чи, для «у певний час», «Досі увімкнено» за станом перемикача `isOn`.
    func previewBody(isOn: Bool) -> String {
        switch kind {
        case .afterDuration: ReminderFormatting.previewBody(condition: condition, amount: amount, unit: unit)
        case .atTime: ReminderFormatting.atTimeBody(condition: condition, isOn: isOn)
        }
    }

    /// Час чернетки як `Date` для коліщатка: ця година й хвилина на годиннику в поясі `calendar`.
    /// День — 1 січня 2001 року: у жодному поясі тоді не переводили годинника, тож будь-який час існує.
    func time(in calendar: Calendar) -> Date {
        let components = DateComponents(year: 2001, month: 1, day: 1, hour: hour, minute: minute)
        return calendar.date(from: components) ?? .now
    }

    /// Записує годину й хвилину `date` на годиннику в поясі `calendar`.
    mutating func setTime(_ date: Date, in calendar: Calendar) {
        let components = calendar.dateComponents([.hour, .minute], from: date)
        hour = components.hour ?? hour
        minute = components.minute ?? minute
    }

    /// Нове правило, створене й змінене в мить `date`. Число й одиниця зберігаються і в правилі
    /// «у певний час» — щоб при зміні типу на «Через певний час» повернулися ті самі. Некоректні числа
    /// (див. `written`) — значення за замовчуванням.
    func makeRule(at date: Date) -> ReminderRule {
        let fallback = ReminderRuleDraft()
        let rule = ReminderRule(condition: condition, amount: fallback.amount, unit: fallback.unit, repeats: repeats,
                                editedAt: date)
        written(keepingInvalidFrom: rule).write(to: rule)
        return rule
    }

    /// Записує значення в `rule`. `editedAt` оновлюється лише якщо щось змінилося: «Зберегти» без змін
    /// не повторює запізнілого нагадування.
    func apply(to rule: ReminderRule, at date: Date) {
        let written = written(keepingInvalidFrom: rule)
        guard ReminderRuleDraft(rule: rule) != written else { return }
        written.write(to: rule)
        rule.editedAt = date
    }

    /// Те, що потрапить у правило: некоректне число, яке зберегти не заважає, не пишеться — лишається
    /// значення `rule`. Це число «Через» у правилі «у певний час» (поля на екрані немає; лишається й
    /// одиниця), кількість повторів для «поки не перемкну» чи без повтору й інтервал без повтору.
    private func written(keepingInvalidFrom rule: ReminderRule) -> ReminderRuleDraft {
        var written = self
        if kind == .atTime, !Self.amountRange.contains(amount) {
            written.amount = rule.amount
            written.unit = rule.unit
            // Зміна одиниці скинула б повтор (`unit.didSet`) — він лишається таким, як у чернетці.
            written.repeats = repeats
        }
        if !ReminderRepeatSettings.countRange.contains(repeatCount) {
            written.repeatCount = rule.repeatCount
        }
        if !ReminderRepeatSettings.intervalRange.contains(repeatIntervalAmount) {
            written.repeatIntervalAmount = rule.repeatIntervalAmount
        }
        return written
    }

    private func write(to rule: ReminderRule) {
        rule.kind = kind
        rule.condition = condition
        rule.amount = amount
        rule.unit = unit
        rule.repeats = repeats
        rule.hour = hour
        rule.minute = minute
        rule.weekdays = weekdays
        rule.repeatCount = repeatCount
        rule.repeatsUntilToggled = repeatsUntilToggled
        rule.repeatIntervalAmount = repeatIntervalAmount
        rule.repeatIntervalUnit = repeatIntervalUnit
    }
}
