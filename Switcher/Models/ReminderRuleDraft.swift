import Foundation

/// Значення обох типів правила живуть у чернетці одночасно: перемикання типу туди й назад нічого не губить.
nonisolated struct ReminderRuleDraft: Equatable {
    /// Поле — до трьох цифр, тож у ньому можна набрати й більше. Збережені раніше правила з числом понад 120
    /// планувальник планує як були; у вікні правила таке число треба виправити, щоб зберегти.
    static let amountRange = 1...120

    /// Текст панелі «Скасувати» у вікні правила зі змінами: `isNew` — нове правило чи нова чернетка, інакше —
    /// збережене правило чи вже додана чернетка.
    static func discardMessage(isNew: Bool) -> String {
        isNew ? "Нове нагадування не збережеться." : "Зміни в нагадуванні не збережуться."
    }

    var kind: ReminderKind = .afterDuration {
        didSet {
            if kind != oldValue { repeats = kind == .atTime ? false : unit.repeatsByDefault }
        }
    }
    var condition: ReminderCondition = .on
    var amount = 30
    var unit: ReminderUnit = .minutes {
        didSet {
            if unit != oldValue { repeats = unit.repeatsByDefault }
        }
    }
    var repeats = true
    var hour = 9
    var minute = 0
    var weekdays: ReminderWeekdays = .all
    var repeatCount = ReminderRepeatSettings.standard.count
    var repeatsUntilToggled = ReminderRepeatSettings.standard.untilToggled
    var repeatIntervalAmount = ReminderRepeatSettings.standard.intervalAmount
    var repeatIntervalUnit = ReminderRepeatSettings.standard.intervalUnit

    init() {}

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

    var canSave: Bool {
        isTimingValid && (!repeats || repeatSettings.isValid)
    }

    var isTimingValid: Bool {
        switch kind {
        case .afterDuration: Self.amountRange.contains(amount)
        case .atTime: (0...23).contains(hour) && (0...59).contains(minute) && !weekdays.intersection(.all).isEmpty
        }
    }

    var repeatSettings: ReminderRepeatSettings {
        ReminderRepeatSettings(count: repeatCount, untilToggled: repeatsUntilToggled,
                               intervalAmount: repeatIntervalAmount, intervalUnit: repeatIntervalUnit)
    }

    /// N кнопки «Нагадати через N» — як у сповіщеннях правила, яке з чернетки збережеться.
    var snooze: ReminderSnooze {
        ReminderSnooze(repeats: .planned(repeats: repeats, settings: repeatSettings))
    }

    /// Некоректний час — замість речення підказка, що виправити.
    var summarySentence: String {
        guard isTimingValid else { return timingHint }
        return switch kind {
        case .afterDuration:
            ReminderFormatting.summarySentence(condition: condition, amount: amount, unit: unit, repeats: repeats,
                                               settings: repeatSettings)
        case .atTime:
            ReminderFormatting.summarySentence(condition: condition, hour: hour, minute: minute, weekdays: weekdays,
                                               repeats: repeats, settings: repeatSettings)
        }
    }

    private var timingHint: String {
        kind == .atTime ? "Виберіть хоча б один день" : "Вкажіть число від \(Self.amountRange.lowerBound) до \(Self.amountRange.upperBound)"
    }

    /// Рядок правила в розділі «Нагадування» (і мітка для VoiceOver).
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

    /// Той самий текст, що згенерує планувальник.
    func previewBody(isOn: Bool) -> String {
        switch kind {
        case .afterDuration: ReminderFormatting.previewBody(condition: condition, amount: amount, unit: unit)
        case .atTime: ReminderFormatting.atTimeBody(condition: condition, isOn: isOn)
        }
    }

    /// День — 1 січня 2001 року: у жодному поясі тоді не переводили годинника, тож будь-який час існує.
    func time(in calendar: Calendar) -> Date {
        let components = DateComponents(year: 2001, month: 1, day: 1, hour: hour, minute: minute)
        return calendar.date(from: components) ?? .now
    }

    mutating func setTime(_ date: Date, in calendar: Calendar) {
        let components = calendar.dateComponents([.hour, .minute], from: date)
        hour = components.hour ?? hour
        minute = components.minute ?? minute
    }

    /// Число й одиниця зберігаються і в правилі «у певний час» — щоб при зміні типу на «Через певний час»
    /// повернулися ті самі.
    func makeRule(at date: Date) -> ReminderRule {
        let fallback = ReminderRuleDraft()
        let rule = ReminderRule(condition: condition, amount: fallback.amount, unit: fallback.unit, repeats: repeats,
                                editedAt: date)
        written(keepingInvalidFrom: fallback).write(to: rule)
        return rule
    }

    /// `editedAt` оновлюється лише якщо щось змінилося: «Зберегти» без змін не повторює запізнілого нагадування.
    func apply(to rule: ReminderRule, at date: Date) {
        let written = written(keepingInvalidFrom: ReminderRuleDraft(rule: rule))
        guard ReminderRuleDraft(rule: rule) != written else { return }
        written.write(to: rule)
        rule.editedAt = date
    }

    /// Некоректне число, яке зберегти не заважає (поле приховане чи не діє), не пишеться — лишається
    /// значення `rule` (для нового правила — `ReminderRuleDraft()`). Так зберігається й чернетка у вікні
    /// «Новий перемикач».
    func written(keepingInvalidFrom rule: ReminderRuleDraft) -> ReminderRuleDraft {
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
