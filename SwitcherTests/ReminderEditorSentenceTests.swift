import Foundation
import Testing
@testable import Switcher

// Тексти редизайну вікна правила (беклог «Переробити дизайн вікна нагадування», «Погоджено 2026-12-05
// (варіант Г)»).
//
// Інтерфейс:
// - `ReminderRuleDraft.summarySentence: String` — речення-підсумок угорі головного вікна й екрана «Повтори»:
//   - «через певний час»: «Нагадаю через 30 хв, якщо досі увімкнено/вимкнено» / «Нагадаю через 30 хв після
//     останнього перемикання» (число — як введене, дні — «1 день / 3 дні / 5 днів»);
//   - «у певний час»: «Нагадаю о 22:00 щодня, якщо вимкнено», «Нагадаю об 11:00 у будні» — «о/об», час і дні
//     як у рядку правила; умова «, якщо увімкнено/вимкнено», «завжди» — без умови;
//   - хвіст повторів: «, а далі ще 2 рази кожні 10 хв.», «, а далі ще 3 рази щогодини.», «, а далі кожні 10 хв,
//     поки не перемкнете.», «, а далі щохвилини, поки не перемкнете.»;
//   - без повтору — крапка; для «через певний час» ще й «Нагадаю один раз через …»;
//   - некоректне «Через» (поза 1…120 для хв, год і днів, лише для «через певний час»; «Доповнення 2026-12-05») /
//     жодного дня (лише для «у певний час») — замість речення підказка «Вкажіть число від 1 до 120» /
//     «Виберіть хоча б один день»;
//   - некоректні числа повторів (повтор увімкнено) — речення без хвоста повторів і без «один раз».
// - `ReminderFormatting.repeatSettingsValue(_ settings: ReminderRepeatSettings) -> String` — значення в рядку
//   «Налаштувати повтори»: «2 рази кожні 10 хв», «3 рази щогодини», «кожні 10 хв, поки не перемкну»;
//   некоректні числа — «Перевірте числа».
// - `ReminderFormatting.repeatCountCaption(_ count: Int) -> String` — підпис біля поля кількості:
//   «раз/рази/разів після першого».
// - `ReminderFormatting.repeatExplanation(_ settings: ReminderRepeatSettings) -> String` — пояснення внизу
//   екрана «Повтори»: «Повтори прийдуть через 10 і 20 хв після першого нагадування. Перемикання зупиняє їх.»;
//   один повтор — «Повтор прийде через 10 хв після першого нагадування. Перемикання зупиняє його.»; хвилини
//   в години не переводяться («через 30, 60 і 90 хв»); «поки не перемкну» — «Перемикання зупиняє повтори.».
//
// Пробіли між словами можуть бути й нерозривними (U+00A0), як у видимому рядку правила: тести порівнюють
// тексти, замінивши їх звичайними.

/// Текст зі звичайними пробілами замість нерозривних.
private func plain(_ text: String) -> String {
    text.replacingOccurrences(of: "\u{00A0}", with: " ")
}

private func times(_ count: Int, every interval: Int, _ unit: ReminderRepeatUnit = .minutes) -> RepeatSettings {
    RepeatSettings(count: count, untilToggled: false, interval: interval, unit: unit)
}

private func untilToggled(every interval: Int, _ unit: ReminderRepeatUnit = .minutes, count: Int = 2) -> RepeatSettings {
    RepeatSettings(count: count, untilToggled: true, interval: interval, unit: unit)
}

private func settings(_ repeats: RepeatSettings) -> ReminderRepeatSettings {
    ReminderRepeatSettings(count: repeats.count, untilToggled: repeats.untilToggled,
                           intervalAmount: repeats.interval, intervalUnit: repeats.unit)
}

/// Чернетка «через певний час». Тип і одиниця задаються першими: їх зміна скидає `repeats`.
private func afterDurationDraft(_ condition: ReminderCondition, _ amount: Int, _ unit: ReminderUnit,
                                repeats: Bool, _ repeatSettings: RepeatSettings = RepeatSettings())
    -> ReminderRuleDraft {
    var draft = ReminderRuleDraft()
    draft.kind = .afterDuration
    draft.unit = unit
    draft.condition = condition
    draft.amount = amount
    draft.repeats = repeats
    draft.repeatCount = repeatSettings.count
    draft.repeatsUntilToggled = repeatSettings.untilToggled
    draft.repeatIntervalAmount = repeatSettings.interval
    draft.repeatIntervalUnit = repeatSettings.unit
    return draft
}

/// Чернетка «у певний час».
private func atTimeDraft(_ condition: ReminderCondition, _ hour: Int, _ minute: Int, _ weekdays: ReminderWeekdays,
                         repeats: Bool, _ repeatSettings: RepeatSettings = RepeatSettings()) -> ReminderRuleDraft {
    var draft = ReminderRuleDraft()
    draft.kind = .atTime
    draft.condition = condition
    draft.hour = hour
    draft.minute = minute
    draft.weekdays = weekdays
    draft.repeats = repeats
    draft.repeatCount = repeatSettings.count
    draft.repeatsUntilToggled = repeatSettings.untilToggled
    draft.repeatIntervalAmount = repeatSettings.interval
    draft.repeatIntervalUnit = repeatSettings.unit
    return draft
}

// MARK: - Речення-підсумок

@MainActor
struct ReminderSummarySentenceTests {
    // «Через певний час» з повтором: умова × скінченні / «поки не перемкну» × хв / год × інтервал 1 × дні.
    nonisolated static let afterDurationWithRepeats: [(ReminderCondition, Int, ReminderUnit, RepeatSettings, String)] = [
        (.on, 30, .minutes, times(2, every: 10),
         "Нагадаю через 30 хв, якщо досі увімкнено, а далі ще 2 рази кожні 10 хв."),
        (.off, 30, .minutes, times(2, every: 10),
         "Нагадаю через 30 хв, якщо досі вимкнено, а далі ще 2 рази кожні 10 хв."),
        (.always, 30, .minutes, times(2, every: 10),
         "Нагадаю через 30 хв після останнього перемикання, а далі ще 2 рази кожні 10 хв."),
        (.on, 30, .minutes, times(5, every: 15),
         "Нагадаю через 30 хв, якщо досі увімкнено, а далі ще 5 разів кожні 15 хв."),
        (.on, 30, .minutes, times(1, every: 10),
         "Нагадаю через 30 хв, якщо досі увімкнено, а далі ще 1 раз кожні 10 хв."),
        (.on, 2, .hours, times(3, every: 1, .hours),
         "Нагадаю через 2 год, якщо досі увімкнено, а далі ще 3 рази щогодини."),
        (.off, 45, .minutes, times(4, every: 1),
         "Нагадаю через 45 хв, якщо досі вимкнено, а далі ще 4 рази щохвилини."),
        (.always, 3, .days, times(21, every: 2, .hours),
         "Нагадаю через 3 дні після останнього перемикання, а далі ще 21 раз кожні 2 год."),
        (.on, 30, .minutes, untilToggled(every: 10),
         "Нагадаю через 30 хв, якщо досі увімкнено, а далі кожні 10 хв, поки не перемкнете."),
        (.off, 1, .hours, untilToggled(every: 1),
         "Нагадаю через 1 год, якщо досі вимкнено, а далі щохвилини, поки не перемкнете."),
        (.always, 1, .days, untilToggled(every: 1, .hours),
         "Нагадаю через 1 день після останнього перемикання, а далі щогодини, поки не перемкнете."),
        (.on, 5, .days, untilToggled(every: 2, .hours),
         "Нагадаю через 5 днів, якщо досі увімкнено, а далі кожні 2 год, поки не перемкнете.")
    ]

    @Test(arguments: afterDurationWithRepeats)
    func afterDurationSentenceWithRepeats(condition: ReminderCondition, amount: Int, unit: ReminderUnit,
                                          repeats: RepeatSettings, expected: String) {
        #expect(plain(afterDurationDraft(condition, amount, unit, repeats: true, repeats).summarySentence) == expected)
    }

    // Без повтору «через певний час» — «Нагадаю один раз через …» і крапка.
    nonisolated static let afterDurationWithoutRepeats: [(ReminderCondition, Int, ReminderUnit, String)] = [
        (.on, 30, .minutes, "Нагадаю один раз через 30 хв, якщо досі увімкнено."),
        (.off, 2, .hours, "Нагадаю один раз через 2 год, якщо досі вимкнено."),
        (.always, 3, .days, "Нагадаю один раз через 3 дні після останнього перемикання."),
        (.always, 45, .minutes, "Нагадаю один раз через 45 хв після останнього перемикання.")
    ]

    @Test(arguments: afterDurationWithoutRepeats)
    func afterDurationWithoutRepeatsSaysOnce(condition: ReminderCondition, amount: Int, unit: ReminderUnit,
                                             expected: String) {
        #expect(plain(afterDurationDraft(condition, amount, unit, repeats: false).summarySentence) == expected)
    }

    // Межі поля «Через» (1 і 120) — коректні для кожної одиниці.
    @Test(arguments: [
        (1, ReminderUnit.minutes, "Нагадаю через 1 хв"), (120, ReminderUnit.minutes, "Нагадаю через 120 хв"),
        (1, ReminderUnit.hours, "Нагадаю через 1 год"), (120, ReminderUnit.hours, "Нагадаю через 120 год"),
        (1, ReminderUnit.days, "Нагадаю через 1 день"), (120, ReminderUnit.days, "Нагадаю через 120 днів")
    ])
    func afterDurationAmountBoundsAreValid(amount: Int, unit: ReminderUnit, start: String) {
        #expect(plain(afterDurationDraft(.on, amount, unit, repeats: true, times(2, every: 10)).summarySentence)
            == "\(start), якщо досі увімкнено, а далі ще 2 рази кожні 10 хв.")
    }

    // Українська множина кількості повторів у хвості.
    @Test(arguments: [
        (1, "1 раз"), (2, "2 рази"), (4, "4 рази"), (5, "5 разів"), (11, "11 разів"), (12, "12 разів"),
        (14, "14 разів"), (21, "21 раз"), (22, "22 рази"), (25, "25 разів"), (30, "30 разів")
    ])
    func repeatCountPluralInTail(count: Int, expected: String) {
        #expect(plain(afterDurationDraft(.on, 30, .minutes, repeats: true, times(count, every: 10)).summarySentence)
            == "Нагадаю через 30 хв, якщо досі увімкнено, а далі ще \(expected) кожні 10 хв.")
    }

    // «Поки не перемкну» — кількість не згадується, навіть некоректна.
    @Test(arguments: [0, 1, 5, 31])
    func untilToggledIgnoresCount(count: Int) {
        #expect(plain(afterDurationDraft(.on, 30, .minutes, repeats: true, untilToggled(every: 10, count: count))
            .summarySentence) == "Нагадаю через 30 хв, якщо досі увімкнено, а далі кожні 10 хв, поки не перемкнете.")
    }

    // «У певний час»: «о/об», час з нулем попереду, дні як у рядку правила; умова — «якщо увімкнено/вимкнено»
    // (без «досі»); без повтору — лише крапка, без «один раз».
    nonisolated static let atTimeExamples: [(ReminderCondition, Int, Int, ReminderWeekdays, Bool, RepeatSettings, String)] = [
        (.off, 22, 0, .all, false, RepeatSettings(), "Нагадаю о 22:00 щодня, якщо вимкнено."),
        (.always, 11, 0, .workdays, false, RepeatSettings(), "Нагадаю об 11:00 у будні."),
        (.on, 9, 0, .weekend, false, RepeatSettings(), "Нагадаю о 09:00 у вихідні, якщо увімкнено."),
        (.always, 7, 5, [.monday, .wednesday, .friday], false, RepeatSettings(), "Нагадаю о 07:05 у пн, ср, пт."),
        (.always, 11, 59, [.sunday, .monday], false, RepeatSettings(), "Нагадаю об 11:59 у пн, нд."),
        (.always, 10, 59, .all, false, RepeatSettings(), "Нагадаю о 10:59 щодня."),
        (.always, 0, 0, .all, false, RepeatSettings(), "Нагадаю о 00:00 щодня."),
        (.off, 22, 0, .all, true, times(2, every: 10),
         "Нагадаю о 22:00 щодня, якщо вимкнено, а далі ще 2 рази кожні 10 хв."),
        (.always, 11, 0, .workdays, true, times(3, every: 1, .hours),
         "Нагадаю об 11:00 у будні, а далі ще 3 рази щогодини."),
        (.on, 23, 59, .all, true, untilToggled(every: 1),
         "Нагадаю о 23:59 щодня, якщо увімкнено, а далі щохвилини, поки не перемкнете."),
        (.always, 9, 30, [.tuesday, .thursday], true, untilToggled(every: 2, .hours),
         "Нагадаю о 09:30 у вт, чт, а далі кожні 2 год, поки не перемкнете.")
    ]

    @Test(arguments: atTimeExamples)
    func atTimeSentence(condition: ReminderCondition, hour: Int, minute: Int, weekdays: ReminderWeekdays,
                        repeats: Bool, repeatSettings: RepeatSettings, expected: String) {
        #expect(plain(atTimeDraft(condition, hour, minute, weekdays, repeats: repeats, repeatSettings).summarySentence)
            == expected)
    }

    // MARK: Некоректні значення

    // Некоректне «Через» (0, 121 — сусіди меж; 500, 999 — з тризначного поля чи збережені до зміни межі) —
    // замість речення підказка для кожної одиниці, хоч би що було з повторами.
    @Test(arguments: [0, 121, 500, 999, 1000], [ReminderUnit.minutes, .hours, .days])
    func invalidAmountShowsHint(amount: Int, unit: ReminderUnit) {
        for repeats in [true, false] {
            #expect(afterDurationDraft(.on, amount, unit, repeats: repeats, times(2, every: 10)).summarySentence
                == "Вкажіть число від 1 до 120", "повтор: \(repeats)")
        }
    }

    // Жодного дня — підказка; біти поза тижнем днем не вважаються.
    @Test(arguments: [ReminderWeekdays(), ReminderWeekdays(rawValue: 128)], [true, false])
    func noWeekdaysShowsHint(weekdays: ReminderWeekdays, repeats: Bool) {
        #expect(atTimeDraft(.off, 22, 0, weekdays, repeats: repeats, times(2, every: 10)).summarySentence
            == "Виберіть хоча б один день")
    }

    // Приховане поле іншого типу не впливає: «у певний час» з некоректним «Через» — звичайне речення;
    // «через певний час» без жодного дня — теж.
    @Test func hiddenFieldOfOtherKindIsIgnored() {
        var atTime = atTimeDraft(.on, 9, 0, .all, repeats: false)
        atTime.amount = 0
        #expect(plain(atTime.summarySentence) == "Нагадаю о 09:00 щодня, якщо увімкнено.")

        var afterDuration = afterDurationDraft(.on, 30, .minutes, repeats: false)
        afterDuration.weekdays = []
        #expect(plain(afterDuration.summarySentence) == "Нагадаю один раз через 30 хв, якщо досі увімкнено.")
    }

    // Некоректні числа повторів (кількість поза 1…30 при «Кількість», інтервал поза 1…120) — речення
    // без хвоста повторів.
    nonisolated static let invalidRepeats: [RepeatSettings] = [
        times(0, every: 10), times(31, every: 10), times(2, every: 0), times(2, every: 121),
        untilToggled(every: 0), untilToggled(every: 121, .hours)
    ]

    @Test(arguments: invalidRepeats)
    func invalidRepeatNumbersDropTailAtTime(repeats: RepeatSettings) {
        #expect(plain(atTimeDraft(.off, 22, 0, .all, repeats: true, repeats).summarySentence)
            == "Нагадаю о 22:00 щодня, якщо вимкнено.")
    }

    // «Через певний час» з увімкненим повтором і некоректними числами — речення без хвоста і без «один раз»
    // (повтор увімкнено, просто числа ще не дописано).
    @Test(arguments: invalidRepeats)
    func invalidRepeatNumbersDropTailAfterDuration(repeats: RepeatSettings) {
        #expect(plain(afterDurationDraft(.on, 30, .minutes, repeats: true, repeats).summarySentence)
            == "Нагадаю через 30 хв, якщо досі увімкнено.")
    }
}

// MARK: - Значення рядка «Налаштувати повтори»

@MainActor
struct ReminderRepeatSettingsValueTests {
    nonisolated static let examples: [(RepeatSettings, String)] = [
        (times(2, every: 10), "2 рази кожні 10 хв"),
        (times(3, every: 1, .hours), "3 рази щогодини"),
        (times(5, every: 15), "5 разів кожні 15 хв"),
        (times(1, every: 1), "1 раз щохвилини"),
        (times(21, every: 2, .hours), "21 раз кожні 2 год"),
        (times(30, every: 120), "30 разів кожні 120 хв"),
        (untilToggled(every: 10), "кожні 10 хв, поки не перемкну"),
        (untilToggled(every: 1), "щохвилини, поки не перемкну"),
        (untilToggled(every: 1, .hours), "щогодини, поки не перемкну"),
        (untilToggled(every: 2, .hours), "кожні 2 год, поки не перемкну"),
        // «Поки не перемкну» — кількість не важить, навіть некоректна.
        (untilToggled(every: 10, count: 0), "кожні 10 хв, поки не перемкну")
    ]

    @Test(arguments: examples)
    func valueDescribesRepeats(repeats: RepeatSettings, expected: String) {
        #expect(plain(ReminderFormatting.repeatSettingsValue(settings(repeats))) == expected)
    }

    @Test(arguments: ReminderSummarySentenceTests.invalidRepeats)
    func invalidNumbersAskToCheck(repeats: RepeatSettings) {
        #expect(ReminderFormatting.repeatSettingsValue(settings(repeats)) == "Перевірте числа")
    }
}

// MARK: - Підпис «раз/рази/разів після першого»

@MainActor
struct ReminderRepeatCountCaptionTests {
    @Test(arguments: [
        (1, "раз"), (2, "рази"), (3, "рази"), (4, "рази"), (5, "разів"), (10, "разів"), (11, "разів"),
        (12, "разів"), (14, "разів"), (21, "раз"), (22, "рази"), (24, "рази"), (25, "разів"), (30, "разів")
    ])
    func captionUsesPluralAndAfterFirst(count: Int, word: String) {
        #expect(plain(ReminderFormatting.repeatCountCaption(count)) == "\(word) після першого")
    }
}

// MARK: - Пояснення на екрані «Повтори»

@MainActor
struct ReminderRepeatExplanationTests {
    private let stopsThem = " після першого нагадування. Перемикання зупиняє їх."

    // До трьох повторів — усі моменти; більше — перші два, «…» і останній. Числа — в одиниці інтервалу.
    nonisolated static let examples: [(RepeatSettings, String)] = [
        (times(2, every: 10), "через 10 і 20 хв"),
        (times(3, every: 10), "через 10, 20 і 30 хв"),
        (times(4, every: 10), "через 10, 20, … 40 хв"),
        (times(5, every: 10), "через 10, 20, … 50 хв"),
        (times(3, every: 1), "через 1, 2 і 3 хв"),
        (times(30, every: 1), "через 1, 2, … 30 хв"),
        (times(10, every: 5), "через 5, 10, … 50 хв"),
        (times(2, every: 1, .hours), "через 1 і 2 год"),
        (times(3, every: 2, .hours), "через 2, 4 і 6 год"),
        (times(30, every: 1, .hours), "через 1, 2, … 30 год"),
        (times(5, every: 3, .hours), "через 3, 6, … 15 год")
    ]

    @Test(arguments: examples)
    func finiteRepeatsListWhenTheyCome(repeats: RepeatSettings, moments: String) {
        #expect(plain(ReminderFormatting.repeatExplanation(settings(repeats)))
            == "Повтори прийдуть \(moments)\(stopsThem)")
    }

    // Хвилини не переводяться в години, навіть коли моменти доходять до години й більше.
    @Test(arguments: [(times(3, every: 30), "через 30, 60 і 90 хв"),
                      (times(2, every: 60), "через 60 і 120 хв"),
                      (times(4, every: 120), "через 120, 240, … 480 хв")])
    func minutesStayMinutes(repeats: RepeatSettings, moments: String) {
        #expect(plain(ReminderFormatting.repeatExplanation(settings(repeats)))
            == "Повтори прийдуть \(moments)\(stopsThem)")
    }

    // Один повтор — однина: «Повтор прийде … Перемикання зупиняє його.»
    @Test(arguments: [(times(1, every: 10), "Повтор прийде через 10 хв після першого нагадування. Перемикання зупиняє його."),
                      (times(1, every: 2, .hours), "Повтор прийде через 2 год після першого нагадування. Перемикання зупиняє його.")])
    func singleRepeatSaysWhen(repeats: RepeatSettings, expected: String) {
        #expect(plain(ReminderFormatting.repeatExplanation(settings(repeats))) == expected)
    }

    // «Поки не перемкну» — лише про зупинку; кількість (навіть некоректна) і інтервал не важать.
    @Test(arguments: [untilToggled(every: 10), untilToggled(every: 1, .hours), untilToggled(every: 45, count: 0)])
    func untilToggledOnlySaysToggleStops(repeats: RepeatSettings) {
        #expect(plain(ReminderFormatting.repeatExplanation(settings(repeats))) == "Перемикання зупиняє повтори.")
    }
}
