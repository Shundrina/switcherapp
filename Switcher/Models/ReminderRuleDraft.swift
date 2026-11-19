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
    }

    /// «Через певний час» — число 1…999; «у певний час» — хоч один день.
    var canSave: Bool {
        switch kind {
        case .afterDuration: Self.amountRange.contains(amount)
        case .atTime: (0...23).contains(hour) && (0...59).contains(minute) && !weekdays.intersection(.all).isEmpty
        }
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
    /// «у певний час» — щоб при зміні типу на «Через певний час» повернулися ті самі.
    func makeRule(at date: Date) -> ReminderRule {
        let fallback = ReminderRuleDraft()
        let rule = ReminderRule(condition: condition, amount: fallback.amount, unit: fallback.unit, repeats: repeats,
                                editedAt: date)
        written(keepingDurationOf: rule).write(to: rule)
        return rule
    }

    /// Записує значення в `rule`. `editedAt` оновлюється лише якщо щось змінилося: «Зберегти» без змін
    /// не повторює запізнілого нагадування.
    func apply(to rule: ReminderRule, at date: Date) {
        let written = written(keepingDurationOf: rule)
        guard ReminderRuleDraft(rule: rule) != written else { return }
        written.write(to: rule)
        rule.editedAt = date
    }

    /// Те, що потрапить у правило: для «у певний час» поля числа на екрані немає, тож некоректне число
    /// не пишеться — лишаються число й одиниця `rule`.
    private func written(keepingDurationOf rule: ReminderRule) -> ReminderRuleDraft {
        guard kind == .atTime, !Self.amountRange.contains(amount) else { return self }
        var written = self
        written.amount = rule.amount
        written.unit = rule.unit
        // Зміна одиниці скинула б повтор (`unit.didSet`) — він лишається таким, як у чернетці.
        written.repeats = repeats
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
    }
}
