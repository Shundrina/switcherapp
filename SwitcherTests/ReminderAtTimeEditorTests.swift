import Foundation
import SwiftData
import Testing
@testable import Switcher

// Етап 2б: вікно правила з вибором типу «Через певний час» / «У певний час».
//
// Чернетка правила (`ReminderRuleDraft`) отримує поля:
// - `kind: ReminderKind` — за замовчуванням `.afterDuration`; зміна типу ставить «Повторювати»
//   за замовчуванням для нового типу (`.atTime` — вимкнено, `.afterDuration` — `unit.repeatsByDefault`);
// - `hour: Int` (9), `minute: Int` (0), `weekdays: ReminderWeekdays` (`.all`) — для «у певний час».
// Значення обох типів живуть у чернетці одночасно: перемикання типу туди й назад нічого не губить.
//
// Для коліщатка часу (`DatePicker`, який працює з `Date`) — перетворення годин і хвилин чернетки
// на `Date` і назад у поясі переданого календаря: `time(in:)` і `setTime(_:in:)`.
// Для прикладу сповіщення — `previewBody(isOn:)`: текст першого нагадування за типом правила
// й поточним станом перемикача.

/// Одна зміна в чернетці правила «у певний час».
enum AtTimeDraftChange: CaseIterable, Sendable { case condition, hour, minute, weekdays, repeats }

/// Чернетка правила з типом: значення за замовчуванням, зміна типу, «Зберегти» й запис у `ReminderRule`.
@MainActor
struct ReminderAtTimeDraftTests {
    let container: ModelContainer
    var context: ModelContext { container.mainContext }
    let createdAt = TestClock.date(day: 1, hour: 9, minute: 0)
    let savedAt = TestClock.date(day: 11, hour: 14, minute: 0)

    init() throws {
        let configuration = ModelConfiguration(isStoredInMemoryOnly: true)
        container = try ModelContainer(for: SwitchItem.self, configurations: configuration)
    }

    /// Правило етапу 1: «Коли вимкнено», через 2 год, без повтору.
    private func makeAfterDurationRule() -> ReminderRule {
        let rule = ReminderRule(condition: .off, amount: 2, unit: .hours, repeats: false, editedAt: createdAt)
        context.insert(rule)
        return rule
    }

    /// Правило «у певний час»: о 22:30 у пн, ср, пт, «Завжди», з повтором.
    private func makeAtTimeRule() -> ReminderRule {
        let rule = ReminderRule(condition: .always, hour: 22, minute: 30, weekdays: [.monday, .wednesday, .friday],
                                repeats: true, editedAt: createdAt)
        context.insert(rule)
        return rule
    }

    // MARK: - Нова чернетка

    // Нове правило відкривається з «Через певний час» і значеннями етапу 1; для «у певний час» уже
    // готові 09:00 і всі дні.
    @Test func newDraftIsAfterDurationWithAtTimeDefaults() {
        let draft = ReminderRuleDraft()

        #expect(draft.kind == .afterDuration)
        #expect(draft.condition == .on)
        #expect(draft.amount == 30)
        #expect(draft.unit == .minutes)
        #expect(draft.repeats == true)
        #expect(draft.hour == 9)
        #expect(draft.minute == 0)
        #expect(draft.weekdays == .all)
        #expect(draft.canSave)
    }

    // Нове правило, перемкнуте на «у певний час»: 09:00 щодня, без повтору, «Зберегти» доступна.
    @Test func newDraftSwitchedToAtTimeHasNineOClockEveryDayWithoutRepeat() {
        var draft = ReminderRuleDraft()

        draft.kind = .atTime

        #expect(draft.kind == .atTime)
        #expect(draft.condition == .on)
        #expect(draft.hour == 9)
        #expect(draft.minute == 0)
        #expect(draft.weekdays == .all)
        #expect(draft.repeats == false)
        #expect(draft.canSave)
    }

    // MARK: - Чернетка наявного правила

    @Test func draftOfAtTimeRuleHasItsValues() {
        let draft = ReminderRuleDraft(rule: makeAtTimeRule())

        #expect(draft.kind == .atTime)
        #expect(draft.condition == .always)
        #expect(draft.hour == 22)
        #expect(draft.minute == 30)
        #expect(draft.weekdays == [.monday, .wednesday, .friday])
        // Повтор правила лишається, поки тип не змінили (за замовчуванням для «у певний час» — вимкнено).
        #expect(draft.repeats == true)
    }

    // Правило етапу 1 відкривається як раніше; для «у певний час» — значення за замовчуванням моделі.
    @Test func draftOfAfterDurationRuleIsAsBefore() {
        let draft = ReminderRuleDraft(rule: makeAfterDurationRule())

        #expect(draft.kind == .afterDuration)
        #expect(draft.condition == .off)
        #expect(draft.amount == 2)
        #expect(draft.unit == .hours)
        #expect(draft.repeats == false)
        #expect(draft.hour == 9)
        #expect(draft.minute == 0)
        #expect(draft.weekdays == .all)
    }

    // MARK: - Зміна типу

    // Зміна типу ставить «Повторювати» за замовчуванням для нового типу — навіть якщо його перед тим
    // змінили вручну.
    @Test func changingKindResetsRepeatToItsDefault() {
        var draft = ReminderRuleDraft()

        draft.kind = .atTime
        #expect(draft.repeats == false)

        draft.repeats = true
        draft.kind = .afterDuration
        #expect(draft.repeats == true, "Хвилини: повтор за замовчуванням увімкнено")

        draft.repeats = false
        draft.kind = .atTime
        draft.kind = .afterDuration
        #expect(draft.repeats == true, "Хвилини: повтор за замовчуванням увімкнено")

        draft.unit = .days
        draft.kind = .atTime
        draft.repeats = true
        draft.kind = .afterDuration
        #expect(draft.repeats == false, "Дні: повтор за замовчуванням вимкнено")
    }

    @Test(arguments: [(ReminderUnit.minutes, true), (ReminderUnit.hours, true), (ReminderUnit.days, false)])
    func changingAtTimeRuleToAfterDurationUsesUnitDefault(unit: ReminderUnit, repeats: Bool) {
        let rule = makeAtTimeRule()
        rule.unit = unit
        var draft = ReminderRuleDraft(rule: rule)

        draft.kind = .afterDuration

        #expect(draft.repeats == repeats)
    }

    @Test func changingAfterDurationRuleToAtTimeTurnsRepeatOff() {
        let rule = ReminderRule(condition: .on, amount: 30, unit: .minutes, repeats: true, editedAt: createdAt)
        context.insert(rule)
        var draft = ReminderRuleDraft(rule: rule)

        draft.kind = .atTime

        #expect(draft.repeats == false)
    }

    // Вибір того самого типу — не зміна: повтор, обраний вручну, лишається.
    @Test func settingSameKindKeepsRepeat() {
        var draft = ReminderRuleDraft(rule: makeAtTimeRule())

        draft.kind = .atTime
        #expect(draft.repeats == true)

        var afterDuration = ReminderRuleDraft()
        afterDuration.repeats = false
        afterDuration.kind = .afterDuration
        #expect(afterDuration.repeats == false)
    }

    // Перемкнули тип, щось ввели, перемкнули назад — введене для обох типів на місці.
    @Test func switchingKindBackAndForthKeepsEnteredValues() {
        var draft = ReminderRuleDraft()
        draft.condition = .off
        draft.amount = 45
        draft.unit = .hours

        draft.kind = .atTime
        draft.hour = 22
        draft.minute = 15
        draft.weekdays = [.monday, .saturday]

        draft.kind = .afterDuration
        #expect(draft.condition == .off)
        #expect(draft.amount == 45)
        #expect(draft.unit == .hours)

        draft.kind = .atTime
        #expect(draft.condition == .off)
        #expect(draft.hour == 22)
        #expect(draft.minute == 15)
        #expect(draft.weekdays == [.monday, .saturday])
    }

    // Зміна типу не змінює одиниці: тож і повтор не скидається вдруге через `unit.didSet`.
    @Test func changingKindKeepsUnit() {
        var draft = ReminderRuleDraft()
        draft.unit = .days

        draft.kind = .atTime
        draft.kind = .afterDuration

        #expect(draft.unit == .days)
        #expect(draft.repeats == false)
    }

    // MARK: - «Зберегти»

    @Test(arguments: [
        (ReminderWeekdays(), false),
        (ReminderWeekdays.monday, true),
        (ReminderWeekdays.sunday, true),
        (ReminderWeekdays.saturday, true),
        (ReminderWeekdays.weekend, true),
        (ReminderWeekdays.workdays, true),
        (ReminderWeekdays.all, true)
    ])
    func atTimeNeedsAtLeastOneDay(weekdays: ReminderWeekdays, canSave: Bool) {
        var draft = ReminderRuleDraft()
        draft.kind = .atTime
        draft.weekdays = weekdays

        #expect(draft.canSave == canSave)
    }

    // Для «у певний час» число «Через» не важить: його поля на екрані немає.
    @Test(arguments: [0, -1, 121, 1000, 30])
    func atTimeIgnoresAmount(amount: Int) {
        var draft = ReminderRuleDraft()
        draft.amount = amount
        draft.kind = .atTime

        #expect(draft.canSave)
    }

    // Для «через певний час» дні не важать, а число — 1…120.
    @Test(arguments: [(0, false), (1, true), (120, true), (121, false), (999, false)])
    func afterDurationIgnoresWeekdays(amount: Int, canSave: Bool) {
        var draft = ReminderRuleDraft()
        draft.kind = .atTime
        draft.weekdays = []
        draft.kind = .afterDuration
        draft.amount = amount

        #expect(draft.canSave == canSave)
    }

    // MARK: - Нове правило

    @Test(arguments: [
        (22, 30, ReminderWeekdays([.monday, .wednesday, .friday]), ReminderCondition.on,
         "О 22:30 у пн, ср, пт, коли увімкнено"),
        (0, 0, ReminderWeekdays.all, ReminderCondition.off, "О 00:00 щодня, коли вимкнено"),
        (23, 59, ReminderWeekdays.weekend, ReminderCondition.always, "О 23:59 у вихідні"),
        (11, 5, ReminderWeekdays.sunday, ReminderCondition.on, "Об 11:05 у нд, коли увімкнено")
    ])
    func makeRuleCreatesAtTimeRule(hour: Int, minute: Int, weekdays: ReminderWeekdays,
                                   condition: ReminderCondition, summary: String) {
        var draft = ReminderRuleDraft()
        draft.kind = .atTime
        draft.condition = condition
        draft.hour = hour
        draft.minute = minute
        draft.weekdays = weekdays

        let rule = draft.makeRule(at: savedAt)
        context.insert(rule)

        #expect(rule.kind == .atTime)
        #expect(rule.condition == condition)
        #expect(rule.hour == hour)
        #expect(rule.minute == minute)
        #expect(rule.weekdays == weekdays)
        #expect(rule.repeats == false)
        #expect(rule.createdAt == savedAt)
        #expect(rule.editedAt == savedAt)
        #expect(rule.summary == summary)
    }

    @Test func makeRuleKeepsRepeatTurnedOnByHand() {
        var draft = ReminderRuleDraft()
        draft.kind = .atTime
        draft.repeats = true

        let rule = draft.makeRule(at: savedAt)
        context.insert(rule)

        #expect(rule.kind == .atTime)
        #expect(rule.repeats == true)
        #expect(rule.summary == "О 09:00 щодня, коли увімкнено · 2 рази кожні 10 хв")
    }

    // Перемкнули на «у певний час» і назад — створюється правило етапу 1, як раніше.
    @Test func makeRuleAfterSwitchingBackCreatesAfterDurationRule() {
        var draft = ReminderRuleDraft()
        draft.kind = .atTime
        draft.hour = 22
        draft.kind = .afterDuration

        let rule = draft.makeRule(at: savedAt)
        context.insert(rule)

        #expect(rule.kind == .afterDuration)
        #expect(rule.amount == 30)
        #expect(rule.unit == .minutes)
        #expect(rule.repeats == true)
        #expect(rule.summary == "Через 30 хв, коли увімкнено · 2 рази кожні 10 хв")
    }

    // MARK: - Запис у наявне правило

    @Test func applyingChangedAtTimeDraftUpdatesRuleAndEditedAt() {
        let rule = makeAtTimeRule()
        var draft = ReminderRuleDraft(rule: rule)
        draft.condition = .off
        draft.hour = 7
        draft.minute = 45
        draft.weekdays = .workdays
        draft.repeats = false

        draft.apply(to: rule, at: savedAt)

        #expect(rule.kind == .atTime)
        #expect(rule.condition == .off)
        #expect(rule.hour == 7)
        #expect(rule.minute == 45)
        #expect(rule.weekdays == .workdays)
        #expect(rule.repeats == false)
        #expect(rule.editedAt == savedAt)
        #expect(rule.createdAt == createdAt)
    }

    // «Зберегти» без змін — не зміна правила: `editedAt` лишається.
    @Test func applyingUnchangedAtTimeDraftKeepsEditedAt() {
        let rule = makeAtTimeRule()
        let draft = ReminderRuleDraft(rule: rule)

        draft.apply(to: rule, at: savedAt)

        #expect(rule.editedAt == createdAt)
        #expect(rule.kind == .atTime)
        #expect(rule.hour == 22)
        #expect(rule.minute == 30)
        #expect(rule.weekdays == [.monday, .wednesday, .friday])
    }

    @Test(arguments: AtTimeDraftChange.allCases)
    func anySingleAtTimeChangeUpdatesEditedAt(change: AtTimeDraftChange) {
        let rule = makeAtTimeRule()
        var draft = ReminderRuleDraft(rule: rule)
        switch change {
        case .condition: draft.condition = .on
        case .hour: draft.hour = 23
        case .minute: draft.minute = 31
        case .weekdays: draft.weekdays = [.monday, .wednesday]
        case .repeats: draft.repeats = false
        }

        draft.apply(to: rule, at: savedAt)

        #expect(rule.editedAt == savedAt)
    }

    // Зміна типу — теж зміна правила, навіть якщо повтор за замовчуванням збігся з наявним.
    @Test func changingKindUpdatesEditedAt() {
        let rule = makeAfterDurationRule()
        var draft = ReminderRuleDraft(rule: rule)
        draft.kind = .atTime
        #expect(draft.repeats == rule.repeats, "Передумова: повтор не змінився")

        draft.apply(to: rule, at: savedAt)

        #expect(rule.kind == .atTime)
        #expect(rule.editedAt == savedAt)
    }

    // Перемкнули тип туди й назад, нічого не змінивши, — правило не змінилося.
    @Test func switchingKindBackAndForthWithoutChangesKeepsEditedAt() {
        let rule = makeAfterDurationRule()
        var draft = ReminderRuleDraft(rule: rule)
        draft.kind = .atTime
        draft.kind = .afterDuration
        draft.repeats = false

        draft.apply(to: rule, at: savedAt)

        #expect(rule.editedAt == createdAt)
    }

    // Правило етапу 1 стає «у певний час», а потім знову «через певний час»: число й одиниця
    // правила збереглися, повтор — за замовчуванням для одиниці.
    @Test func afterDurationRuleBecomesAtTimeAndBack() {
        let rule = makeAfterDurationRule()

        var toAtTime = ReminderRuleDraft(rule: rule)
        toAtTime.kind = .atTime
        toAtTime.hour = 22
        toAtTime.minute = 0
        toAtTime.weekdays = [.monday, .wednesday, .friday]
        toAtTime.apply(to: rule, at: savedAt)

        #expect(rule.kind == .atTime)
        #expect(rule.condition == .off)
        #expect(rule.hour == 22)
        #expect(rule.minute == 0)
        #expect(rule.weekdays == [.monday, .wednesday, .friday])
        #expect(rule.repeats == false)
        #expect(rule.editedAt == savedAt)
        #expect(rule.summary == "О 22:00 у пн, ср, пт, коли вимкнено")

        let later = TestClock.date(day: 12, hour: 8, minute: 0)
        var back = ReminderRuleDraft(rule: rule)
        #expect(back.kind == .atTime)
        back.kind = .afterDuration
        #expect(back.amount == 2)
        #expect(back.unit == .hours)
        back.apply(to: rule, at: later)

        #expect(rule.kind == .afterDuration)
        #expect(rule.condition == .off)
        #expect(rule.amount == 2)
        #expect(rule.unit == .hours)
        #expect(rule.repeats == true)
        #expect(rule.editedAt == later)
        #expect(rule.summary == "Через 2 год, коли вимкнено · 2 рази кожні 10 хв")
    }

    // Правило «у певний час» стає «через певний час» з уведеними числом і одиницею.
    @Test func atTimeRuleBecomesAfterDuration() {
        let rule = makeAtTimeRule()
        var draft = ReminderRuleDraft(rule: rule)
        draft.kind = .afterDuration
        draft.amount = 3
        draft.unit = .days

        draft.apply(to: rule, at: savedAt)

        #expect(rule.kind == .afterDuration)
        #expect(rule.condition == .always)
        #expect(rule.amount == 3)
        #expect(rule.unit == .days)
        #expect(rule.repeats == false)
        #expect(rule.editedAt == savedAt)
        #expect(rule.summary == "Через 3 дні без перемикань")
    }
}

/// Коліщатко часу працює з `Date`: години й хвилини чернетки — це час на годиннику в поясі
/// календаря, у будь-який день (зокрема без зсуву через перехід на літній чи зимовий час).
@MainActor
struct ReminderDraftTimeTests {
    private func calendar(_ identifier: String) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: identifier)!
        return calendar
    }

    // Кожна година доби (зокрема 03:xx, якої немає в день переходу на літній час у Києві)
    // показується на коліщатку саме такою, як у чернетці.
    @Test(arguments: ["Europe/Kyiv", "America/St_Johns", "Pacific/Kiritimati", "Australia/Lord_Howe"])
    func timeShowsDraftHourAndMinuteInCalendarZone(zone: String) {
        let calendar = calendar(zone)
        for hour in 0..<24 {
            for minute in [0, 1, 30, 59] {
                var draft = ReminderRuleDraft()
                draft.hour = hour
                draft.minute = minute

                let time = draft.time(in: calendar)

                let components = calendar.dateComponents([.hour, .minute], from: time)
                #expect(components.hour == hour && components.minute == minute,
                        "\(zone): \(hour):\(minute) показано як \(components.hour ?? -1):\(components.minute ?? -1)")
            }
        }
    }

    @Test(arguments: ["Europe/Kyiv", "America/St_Johns", "Pacific/Kiritimati"])
    func timeRoundTripsThroughPicker(zone: String) {
        let calendar = calendar(zone)
        for hour in 0..<24 {
            for minute in [0, 15, 59] {
                var source = ReminderRuleDraft()
                source.hour = hour
                source.minute = minute
                var draft = ReminderRuleDraft()

                draft.setTime(source.time(in: calendar), in: calendar)

                #expect(draft.hour == hour && draft.minute == minute, "\(zone): \(hour):\(minute)")
            }
        }
    }

    // Вибраний на коліщатку час записується в поясі календаря, а не системному.
    @Test func setTimeUsesCalendarZone() {
        let kyiv = calendar("Europe/Kyiv")
        let tokyo = calendar("Asia/Tokyo")
        // 2026-11-11 22:30 у Токіо = 15:30 у Києві.
        let date = tokyo.date(from: DateComponents(year: 2026, month: 11, day: 11, hour: 22, minute: 30))!

        var inTokyo = ReminderRuleDraft()
        inTokyo.setTime(date, in: tokyo)
        var inKyiv = ReminderRuleDraft()
        inKyiv.setTime(date, in: kyiv)

        #expect(inTokyo.hour == 22 && inTokyo.minute == 30)
        #expect(inKyiv.hour == 15 && inKyiv.minute == 30)
    }

    // Дата з дня переходу на літній час (у Києві 2026-03-29 03:00 → 04:00) і секунди не заважають.
    @Test func setTimeTakesOnlyHourAndMinute() {
        let kyiv = calendar("Europe/Kyiv")
        let afterGap = kyiv.date(from: DateComponents(year: 2026, month: 3, day: 29, hour: 4, minute: 30, second: 59))!
        var draft = ReminderRuleDraft()

        draft.setTime(afterGap, in: kyiv)

        #expect(draft.hour == 4)
        #expect(draft.minute == 30)
    }

    // Зміна часу на коліщатку не чіпає ні днів, ні повтору, ні типу.
    @Test func setTimeChangesOnlyTime() {
        let kyiv = calendar("Europe/Kyiv")
        var draft = ReminderRuleDraft()
        draft.kind = .atTime
        draft.weekdays = [.friday]
        draft.repeats = true
        let date = kyiv.date(from: DateComponents(year: 2026, month: 11, day: 11, hour: 6, minute: 5))!

        draft.setTime(date, in: kyiv)

        #expect(draft.hour == 6 && draft.minute == 5)
        #expect(draft.kind == .atTime)
        #expect(draft.weekdays == [.friday])
        #expect(draft.repeats == true)
    }
}

/// Приклад сповіщення у вікні правила — той самий текст, що згенерує планувальник: для «у певний час» —
/// за умовою й поточним станом перемикача.
@MainActor
struct ReminderDraftPreviewBodyTests {
    @Test(arguments: [
        (ReminderCondition.on, true, "Досі увімкнено"),
        (ReminderCondition.on, false, "Досі увімкнено"),
        (ReminderCondition.off, true, "Досі вимкнено"),
        (ReminderCondition.off, false, "Досі вимкнено"),
        (ReminderCondition.always, true, "Зараз увімкнено"),
        (ReminderCondition.always, false, "Зараз вимкнено")
    ])
    func atTimePreviewFollowsConditionAndSwitchState(condition: ReminderCondition, isOn: Bool, expected: String) {
        var draft = ReminderRuleDraft()
        draft.kind = .atTime
        draft.condition = condition

        #expect(draft.previewBody(isOn: isOn) == expected)
    }

    // «Через певний час» — як в етапі 1, стан перемикача не важить.
    @Test(arguments: [true, false])
    func afterDurationPreviewIsAsBefore(isOn: Bool) {
        var draft = ReminderRuleDraft()
        draft.condition = .always
        draft.unit = .hours
        draft.amount = 2

        #expect(draft.previewBody(isOn: isOn) == "Не перемикали вже 2 год")
    }

    // Перемкнули тип — приклад змінився відповідно.
    @Test func previewFollowsKind() {
        var draft = ReminderRuleDraft()
        #expect(draft.previewBody(isOn: true) == "Увімкнено вже 30 хв")

        draft.kind = .atTime
        #expect(draft.previewBody(isOn: true) == "Досі увімкнено")

        draft.kind = .afterDuration
        #expect(draft.previewBody(isOn: true) == "Увімкнено вже 30 хв")
    }
}
