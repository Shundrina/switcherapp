import Foundation
import Testing
@testable import Switcher

// Відкладене нагадування в планувальнику (BACKLOG.md, «План етапу 3», пункт 1).
//
// Натискання «Нагадати через N» записує в правило `snoozedAt` (мить натискання) і `snoozeMinutes` (N у хвилинах).
// Планувальник — чиста функція — будує з цього один разовий запит `reminder.<switch>.<rule>.snooze` на
// `snoozedAt + N`, з найвищим пріоритетом у ліміті 64, і гасить решту повторів поточного нагадування:
//
// - «Через певний час»: після відкладеного — тиша до перемикання. Текст рахується на момент спрацювання
//   відкладеного («увімкнено вже 40 хв», а не «30 хв»).
// - «У певний час»: гаснуть повтори поточного збігу (останнього не пізніше за `snoozedAt`); наступний збіг
//   і його повтори — як завжди. Відкладене, що припадає на наступний збіг чи пізніше, не ставиться.
// - «Поки не перемкну»: відкладене лише зсуває ланцюжок — після нього знову кожні N, поки не перемкнеш
//   (для «у певний час» — як і звичайні повтори, строго до наступного збігу).
// - Перемикання після відкладення (`lastToggledAt > snoozedAt`) і зміна правила (`editedAt > snoozedAt`)
//   скасовують відкладене: план такий самий, як без нього.
// - Кнопка «Нагадати через N» (`PlannedReminder.snooze`): є повтори — інтервал повторів, як його ввели; немає
//   (чи числа повторів некоректні) — 15 хв. Відкладене сповіщення має ту саму кнопку — відкласти можна знову.
//
// Листопад 2026, Київ: 11 — середа, 12 — четвер.

private func fixedUUID(_ number: Int) -> UUID {
    UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", number))!
}

/// Мить листопада 2026 за Києвом.
private func nov(_ day: Int, _ hour: Int, _ minute: Int) -> Date {
    TestClock.date(day: day, hour: hour, minute: minute)
}

// MARK: - Кнопка «Нагадати через N» з правила

@MainActor
struct ReminderSnoozeButtonPlannerTests {
    let calendar = TestClock.calendar
    let gasID = fixedUUID(100)
    let ruleID = fixedUUID(1)
    let now = nov(11, 8, 5)

    private func rule(repeats: Bool, untilToggled: Bool = false, every interval: Int = 10,
                      _ intervalUnit: ReminderRepeatUnit = .minutes, id: UUID = fixedUUID(1)) -> ReminderRuleSnapshot {
        ReminderRuleSnapshot(id: id, condition: .on, amount: 30, unit: .minutes, repeats: repeats, repeatCount: 2,
                             repeatsUntilToggled: untilToggled, repeatIntervalAmount: interval,
                             repeatIntervalUnit: intervalUnit, editedAt: .distantPast)
    }

    private func atTime(repeats: Bool, every interval: Int = 10, id: UUID = fixedUUID(1)) -> ReminderRuleSnapshot {
        ReminderRuleSnapshot(id: id, kind: .atTime, condition: .always, hour: 9, minute: 0, weekdays: .all,
                             repeats: repeats, repeatIntervalAmount: interval, editedAt: .distantPast)
    }

    private func gas(_ rules: [ReminderRuleSnapshot]) -> ReminderSwitchSnapshot {
        ReminderSwitchSnapshot(id: gasID, name: "Газ горить", isOn: true, createdAt: nov(1, 9, 0),
                               lastToggledAt: nov(11, 8, 0), rules: rules)
    }

    private func plan(_ rules: [ReminderRuleSnapshot]) -> [PlannedReminder] {
        ReminderPlanner.plan(for: [gas(rules)], now: now, calendar: calendar)
    }

    @Test(arguments: [
        (10, ReminderRepeatUnit.minutes, false, ReminderSnooze(amount: 10, unit: .minutes)),
        (60, ReminderRepeatUnit.minutes, false, ReminderSnooze(amount: 60, unit: .minutes)),
        (1, ReminderRepeatUnit.hours, false, ReminderSnooze(amount: 1, unit: .hours)),
        (2, ReminderRepeatUnit.hours, true, ReminderSnooze(amount: 2, unit: .hours)),
        (1, ReminderRepeatUnit.minutes, true, ReminderSnooze(amount: 1, unit: .minutes))
    ])
    func repeatingRuleSnoozesByRepeatInterval(interval: Int, unit: ReminderRepeatUnit, untilToggled: Bool,
                                              expected: ReminderSnooze) throws {
        let result = plan([rule(repeats: true, untilToggled: untilToggled, every: interval, unit)])

        try #require(!result.isEmpty)
        #expect(result.allSatisfy { $0.snooze == expected })
    }

    @Test func ruleWithoutRepeatsSnoozesFifteenMinutes() throws {
        let result = plan([rule(repeats: false)])

        try #require(result.count == 1)
        #expect(result[0].snooze == .standard)
    }

    // Некоректний інтервал — повторів планувальник не планує, тож і кнопка як без повторів.
    @Test(arguments: [0, 121])
    func invalidRepeatIntervalSnoozesFifteenMinutes(interval: Int) throws {
        let result = plan([rule(repeats: true, every: interval)])

        try #require(result.count == 1)
        #expect(result[0].snooze == .standard)
    }

    // «Повтори є» — це коли планувальник їх справді планує: інтервал коректний, а кількість ні (і не «поки не
    // перемкну») — повторів немає, кнопка — 15 хв.
    @Test(arguments: [0, 31])
    func invalidRepeatCountSnoozesFifteenMinutes(count: Int) throws {
        let rule = ReminderRuleSnapshot(id: ruleID, condition: .on, amount: 30, unit: .minutes, repeats: true,
                                        repeatCount: count, repeatsUntilToggled: false, repeatIntervalAmount: 10,
                                        repeatIntervalUnit: .minutes, editedAt: .distantPast)

        let result = plan([rule])

        try #require(result.count == 1)
        #expect(result[0].snooze == .standard)
    }

    @Test(arguments: [(false, ReminderSnooze.standard), (true, ReminderSnooze(amount: 10, unit: .minutes))])
    func atTimeRuleSnoozeFollowsRepeats(repeats: Bool, expected: ReminderSnooze) throws {
        let result = plan([atTime(repeats: repeats)])

        try #require(result.contains { $0.repeatingClock != nil })
        #expect(result.allSatisfy { $0.snooze == expected })
    }

    // Кожне сповіщення знає своє правило: «Нагадати» відкладає саме його.
    @Test func payloadCarriesRuleID() throws {
        let first = rule(repeats: false, id: fixedUUID(1))
        let second = ReminderRuleSnapshot(id: fixedUUID(2), condition: .on, amount: 2, unit: .hours, repeats: false,
                                          editedAt: .distantPast)

        let result = plan([first, second]).sorted { $0.date < $1.date }

        // 08:30 — перше правило, 10:00 — друге.
        try #require(result.count == 2)
        #expect(result.map(\.payload) == [
            ReminderPayload(switchID: gasID, ruleID: fixedUUID(1), wasOn: true),
            ReminderPayload(switchID: gasID, ruleID: fixedUUID(2), wasOn: true)
        ])
    }
}

// MARK: - «Через певний час»

@MainActor
struct ReminderSnoozeAfterDurationPlannerTests {
    let calendar = TestClock.calendar
    let gasID = fixedUUID(100)
    let ruleID = fixedUUID(1)
    /// Газ увімкнули 11 листопада о 08:00.
    let toggledAt = nov(11, 8, 0)

    /// «Коли увімкнено, через 30 хв», 2 повтори кожні 10 хв (08:30, 08:40, 08:50).
    private func rule(_ condition: ReminderCondition = .on, _ amount: Int = 30, _ unit: ReminderUnit = .minutes,
                      repeats: Bool = true, count: Int = 2, untilToggled: Bool = false, every interval: Int = 10,
                      _ intervalUnit: ReminderRepeatUnit = .minutes, snoozedAt: Date? = nil, snoozeMinutes: Int = 0,
                      editedAt: Date = .distantPast, id: UUID = fixedUUID(1)) -> ReminderRuleSnapshot {
        ReminderRuleSnapshot(id: id, condition: condition, amount: amount, unit: unit, repeats: repeats,
                             repeatCount: count, repeatsUntilToggled: untilToggled, repeatIntervalAmount: interval,
                             repeatIntervalUnit: intervalUnit, snoozedAt: snoozedAt, snoozeMinutes: snoozeMinutes,
                             editedAt: editedAt)
    }

    private func gas(isOn: Bool = true, lastToggledAt: Date? = nil, _ rules: [ReminderRuleSnapshot]) -> ReminderSwitchSnapshot {
        ReminderSwitchSnapshot(id: gasID, name: "Газ горить", isOn: isOn, createdAt: nov(1, 9, 0),
                               lastToggledAt: lastToggledAt ?? toggledAt, rules: rules)
    }

    private func plan(_ switches: [ReminderSwitchSnapshot], now: Date) -> [PlannedReminder] {
        ReminderPlanner.plan(for: switches, now: now, calendar: calendar).sorted { ($0.date, $0.id) < ($1.date, $1.id) }
    }

    private var snoozeID: String { "reminder.\(gasID.uuidString).\(ruleID.uuidString).snooze" }

    // Перше нагадування о 08:30; о 08:31 «Нагадати через 10 хв» — повтори 08:40 і 08:50 гаснуть, о 08:41 —
    // одне відкладене з тими самими кнопками й текстом на 08:41.
    @Test func snoozeReplacesRemainingRepeatsWithOneRequest() throws {
        let snoozed = gas([rule(snoozedAt: nov(11, 8, 31), snoozeMinutes: 10)])

        let result = plan([snoozed], now: nov(11, 8, 31))

        try #require(result.count == 1)
        let reminder = result[0]
        #expect(reminder.id == snoozeID)
        #expect(reminder.date == nov(11, 8, 41))
        #expect(reminder.repeatingClock == nil)
        #expect(reminder.title == "Газ горить")
        #expect(reminder.body == "Увімкнено вже 41 хв")
        #expect(reminder.payload == ReminderPayload(switchID: gasID, ruleID: ruleID, wasOn: true))
        #expect(reminder.snooze == ReminderSnooze(amount: 10, unit: .minutes))
    }

    // Текст — прожитий час на момент спрацювання відкладеного, а не текст відкладеного сповіщення.
    @Test func snoozedTextCountsHoursAndMinutesAtFiringTime() throws {
        // «Через 2 год» без повторів: нагадало о 10:00, «Нагадати через 15 хв» о 10:02 — о 10:17.
        let snoozed = gas([rule(.on, 2, .hours, repeats: false, snoozedAt: nov(11, 10, 2), snoozeMinutes: 15)])

        let result = plan([snoozed], now: nov(11, 10, 2))

        #expect(result.map(\.id) == [snoozeID])
        #expect(result.map(\.date) == [nov(11, 10, 17)])
        #expect(result.map(\.body) == ["Увімкнено вже 2 год 17 хв"])
        #expect(result.map(\.snooze) == [.standard])
    }

    @Test func snoozedTextForOffCondition() {
        let snoozed = gas(isOn: false, [rule(.off, snoozedAt: nov(11, 8, 30), snoozeMinutes: 10)])

        let result = plan([snoozed], now: nov(11, 8, 30))

        #expect(result.map(\.date) == [nov(11, 8, 40)])
        #expect(result.map(\.body) == ["Вимкнено вже 40 хв"])
        #expect(result.map(\.payload) == [ReminderPayload(switchID: gasID, ruleID: ruleID, wasOn: false)])
    }

    // Дні — цілі календарні дні, як у повторах правил у днях.
    @Test func snoozedTextForDaysRule() {
        let snoozed = gas(isOn: false, lastToggledAt: nov(8, 9, 0),
                          [rule(.always, 3, .days, repeats: false, snoozedAt: nov(11, 9, 0), snoozeMinutes: 15)])

        let result = plan([snoozed], now: nov(11, 9, 0))

        #expect(result.map(\.date) == [nov(11, 9, 15)])
        #expect(result.map(\.body) == ["Не перемикали вже 3 дні"])
    }

    // Відкладене вже прийшло (08:41) — далі тиша до перемикання: повтору 08:50 немає.
    @Test func afterSnoozedReminderSilenceUntilToggle() {
        let snoozed = gas([rule(snoozedAt: nov(11, 8, 31), snoozeMinutes: 10)])

        #expect(plan([snoozed], now: nov(11, 8, 45)).isEmpty)
        #expect(plan([snoozed], now: nov(11, 9, 30)).isEmpty)
    }

    // «Нагадати» на відкладеному сповіщенні (08:41) — нове відкладене на 08:51.
    @Test func snoozeAgainFromSnoozedReminder() {
        let snoozedAgain = gas([rule(snoozedAt: nov(11, 8, 41), snoozeMinutes: 10)])

        let result = plan([snoozedAgain], now: nov(11, 8, 41))

        #expect(result.map(\.id) == [snoozeID])
        #expect(result.map(\.date) == [nov(11, 8, 51)])
        #expect(result.map(\.body) == ["Увімкнено вже 51 хв"])
    }

    // Відкладене одного правила не чіпає інших правил того самого перемикача.
    @Test func snoozeLeavesOtherRulesAlone() {
        let other = rule(.on, 2, .hours, repeats: false, id: fixedUUID(2))
        let snoozed = gas([rule(snoozedAt: nov(11, 8, 31), snoozeMinutes: 10), other])

        let result = plan([snoozed], now: nov(11, 8, 31))

        #expect(result.map(\.id) == [snoozeID, "reminder.\(gasID.uuidString).\(fixedUUID(2).uuidString).0"])
        #expect(result.map(\.date) == [nov(11, 8, 41), nov(11, 10, 0)])
    }

    // Перемкнули після відкладення (вимкнули о 08:33, знову увімкнули о 08:35) — відкладеного немає,
    // план — як без нього: від нового перемикання.
    @Test func toggleAfterSnoozeCancelsIt() {
        let toggled = nov(11, 8, 35)
        let snoozed = gas(lastToggledAt: toggled, [rule(snoozedAt: nov(11, 8, 31), snoozeMinutes: 10)])
        let plain = gas(lastToggledAt: toggled, [rule()])

        let result = plan([snoozed], now: nov(11, 8, 36))

        #expect(!result.map(\.id).contains(snoozeID))
        #expect(result.map(\.date) == [nov(11, 9, 5), nov(11, 9, 15), nov(11, 9, 25)])
        #expect(result == plan([plain], now: nov(11, 8, 36)))
    }

    // Правило змінили після відкладення — відкладеного немає, план — як без нього.
    @Test func editingRuleAfterSnoozeCancelsIt() {
        let snoozed = gas([rule(snoozedAt: nov(11, 8, 31), snoozeMinutes: 10, editedAt: nov(11, 8, 35))])
        let plain = gas([rule(editedAt: nov(11, 8, 35))])

        let result = plan([snoozed], now: nov(11, 8, 36))

        #expect(!result.map(\.id).contains(snoozeID))
        #expect(!result.isEmpty)
        #expect(result == plan([plain], now: nov(11, 8, 36)))
    }

    // MARK: Відкладення зі старого сповіщення після подвійного перемикання (рецензія)

    // «Нагадати» з поточного циклу не буває раніше за його перше нагадування. Якщо `snoozedAt` раніше —
    // натиснули на сповіщенні минулого циклу (перемикач вимкнули й знову ввімкнули чи навпаки, і `wasOn`
    // випадково збігся): відкладення ігнорується, план — як без нього.

    // «Завжди, через 3 дні»: о 09:05 перемикач увімкнули й вимкнули (вимкнено), о 09:10 «Нагадати через 15 хв»
    // на старому сповіщенні. Нагадування через 3 дні (14.11 09:05) має лишитися.
    @Test func snoozeBeforeFirstReminderOfCurrentCycleIsIgnoredForDays() {
        let toggled = nov(11, 9, 5)
        let snoozed = gas(isOn: false, lastToggledAt: toggled,
                          [rule(.always, 3, .days, repeats: false, snoozedAt: nov(11, 9, 10), snoozeMinutes: 15)])
        let plain = gas(isOn: false, lastToggledAt: toggled, [rule(.always, 3, .days, repeats: false)])

        let result = plan([snoozed], now: nov(11, 9, 10))

        #expect(!result.map(\.id).contains(snoozeID))
        #expect(result.map(\.date) == [nov(14, 9, 5)])
        #expect(result == plan([plain], now: nov(11, 9, 10)))
    }

    // «Коли увімкнено, через 2 год» з повтором: о 09:05 вимкнули й знову ввімкнули, о 09:10 «Нагадати через
    // 10 хв» на старому сповіщенні. Цикл від 09:05: 11:05, 11:15, 11:25 — без відкладеного о 09:20.
    @Test func snoozeBeforeFirstReminderOfCurrentCycleIsIgnoredForHours() {
        let toggled = nov(11, 9, 5)
        let snoozed = gas(lastToggledAt: toggled, [rule(.on, 2, .hours, snoozedAt: nov(11, 9, 10), snoozeMinutes: 10)])
        let plain = gas(lastToggledAt: toggled, [rule(.on, 2, .hours)])

        let result = plan([snoozed], now: nov(11, 9, 10))

        #expect(!result.map(\.id).contains(snoozeID))
        #expect(result.map(\.date) == [nov(11, 11, 5), nov(11, 11, 15), nov(11, 11, 25)])
        #expect(result == plan([plain], now: nov(11, 9, 10)))
    }

    // Те саме, коли відкладене вже мало б спрацювати: «з'їдений» цикл не повертається пізніше.
    @Test func snoozeBeforeFirstReminderIsIgnoredAfterItsFiringTime() {
        let toggled = nov(11, 9, 5)
        let snoozed = gas(lastToggledAt: toggled, [rule(.on, 2, .hours, snoozedAt: nov(11, 9, 10), snoozeMinutes: 10)])
        let plain = gas(lastToggledAt: toggled, [rule(.on, 2, .hours)])

        #expect(plan([snoozed], now: nov(11, 10, 0)) == plan([plain], now: nov(11, 10, 0)))
        #expect(plan([snoozed], now: nov(11, 10, 0)).map(\.date) == [nov(11, 11, 5), nov(11, 11, 15), nov(11, 11, 25)])
    }

    // Межа: «Нагадати» рівно в мить першого нагадування (11:05) чи пізніше — звичайне відкладення.
    @Test(arguments: [nov(11, 11, 5), nov(11, 11, 6)])
    func snoozeAtOrAfterFirstReminderOfCurrentCycleIsKept(snoozedAt: Date) {
        let snoozed = gas(lastToggledAt: nov(11, 9, 5),
                          [rule(.on, 2, .hours, snoozedAt: snoozedAt, snoozeMinutes: 10)])

        let result = plan([snoozed], now: snoozedAt)

        #expect(result.map(\.id) == [snoozeID])
        #expect(result.map(\.date) == [snoozedAt.addingTimeInterval(600)])
    }

    // Для днів межа та сама: «Нагадати» о 09:05 14.11 (рівно перше нагадування) — відкладене на 09:20.
    @Test func snoozeAtFirstReminderForDaysIsKept() {
        let snoozed = gas(isOn: false, lastToggledAt: nov(11, 9, 5),
                          [rule(.always, 3, .days, repeats: false, snoozedAt: nov(14, 9, 5), snoozeMinutes: 15)])

        let result = plan([snoozed], now: nov(14, 9, 5))

        #expect(result.map(\.id) == [snoozeID])
        #expect(result.map(\.date) == [nov(14, 9, 20)])
        #expect(result.map(\.body) == ["Не перемикали вже 3 дні"])
    }

    // MARK: «Поки не перемкну»

    // Повтори кожні 10 хв (08:30, 08:40, 08:50, …). О 08:42 «Нагадати через 10 хв» — ланцюжок зсувається:
    // 08:52, 09:02, 09:12, … замість 08:50, 09:00, 09:10.
    @Test func untilToggledChainContinuesAfterSnooze() throws {
        let snoozed = gas([rule(untilToggled: true, snoozedAt: nov(11, 8, 42), snoozeMinutes: 10)])

        let result = plan([snoozed], now: nov(11, 8, 45))

        try #require(result.count >= 4)
        #expect(result[0].id == snoozeID)
        #expect(result.prefix(4).map(\.date) == [nov(11, 8, 52), nov(11, 9, 2), nov(11, 9, 12), nov(11, 9, 22)])
        #expect(result.prefix(2).map(\.body) == ["Увімкнено вже 52 хв", "Увімкнено вже 1 год 2 хв"])
        let dates = Set(result.map(\.date))
        #expect(!dates.contains(nov(11, 8, 50)))
        #expect(!dates.contains(nov(11, 9, 0)))
        #expect(!dates.contains(nov(11, 9, 10)))
        // Крок — рівно 10 хв по всьому ланцюжку; id не повторюються.
        #expect(zip(result, result.dropFirst()).allSatisfy { $1.date.timeIntervalSince($0.date) == 600 })
        #expect(Set(result.map(\.id)).count == result.count)
        #expect(result.allSatisfy { $0.snooze == ReminderSnooze(amount: 10, unit: .minutes) })
    }

    // Відкладене вже прийшло (08:52) — ланцюжок іде далі від нього.
    @Test func untilToggledChainContinuesAfterSnoozedReminderFired() throws {
        let snoozed = gas([rule(untilToggled: true, snoozedAt: nov(11, 8, 42), snoozeMinutes: 10)])

        let result = plan([snoozed], now: nov(11, 9, 5))

        try #require(result.count >= 2)
        #expect(!result.map(\.id).contains(snoozeID))
        #expect(result.prefix(2).map(\.date) == [nov(11, 9, 12), nov(11, 9, 22)])
    }

    // MARK: Ліміт 64

    // 64 повторюваних перших нагадування «у певний час» займають увесь ліміт, а відкладене — пізніше
    // за них усіх (через 48 год). Воно однаково лишається: найвищий пріоритет.
    @Test func snoozeHasHighestPriorityInLimit() throws {
        let now = nov(11, 8, 31)
        let dailies = (0..<64).map { index in
            ReminderRuleSnapshot(id: fixedUUID(1_000 + index), kind: .atTime, condition: .always, hour: 9, minute: 0,
                                 weekdays: .all, repeats: false, editedAt: .distantPast)
        }
        // Нагадало о 08:30, о 08:31 «Нагадати через 48 год».
        let snoozedRule = rule(every: 48, .hours, snoozedAt: now, snoozeMinutes: 48 * 60)
        let snoozed = gas([snoozedRule] + dailies)

        let result = plan([snoozed], now: now)

        #expect(result.count == ReminderPlanner.limit)
        let snooze = try #require(result.first { $0.id == snoozeID })
        #expect(snooze.date == nov(13, 8, 31))
    }
}

// MARK: - «У певний час»

@MainActor
struct ReminderSnoozeAtTimePlannerTests {
    let calendar = TestClock.calendar
    let gasID = fixedUUID(100)
    let ruleID = fixedUUID(1)

    /// «Завжди, о 09:00 щодня»; з повтором — 2 рази кожні 10 хв (09:10, 09:20).
    private func atTime(repeats: Bool = true, untilToggled: Bool = false, every interval: Int = 10,
                        _ intervalUnit: ReminderRepeatUnit = .minutes, snoozedAt: Date? = nil, snoozeMinutes: Int = 0,
                        editedAt: Date = .distantPast) -> ReminderRuleSnapshot {
        ReminderRuleSnapshot(id: ruleID, kind: .atTime, condition: .always, hour: 9, minute: 0, weekdays: .all,
                             repeats: repeats, repeatCount: 2, repeatsUntilToggled: untilToggled,
                             repeatIntervalAmount: interval, repeatIntervalUnit: intervalUnit, snoozedAt: snoozedAt,
                             snoozeMinutes: snoozeMinutes, editedAt: editedAt)
    }

    /// Увімкнено давно (2 листопада): повторів збігів перемикання не глушить.
    private func gas(lastToggledAt: Date = nov(2, 8, 0), _ rules: [ReminderRuleSnapshot]) -> ReminderSwitchSnapshot {
        ReminderSwitchSnapshot(id: gasID, name: "Газ горить", isOn: true, createdAt: nov(1, 9, 0),
                               lastToggledAt: lastToggledAt, rules: rules)
    }

    private func plan(_ switches: [ReminderSwitchSnapshot], now: Date) -> [PlannedReminder] {
        ReminderPlanner.plan(for: switches, now: now, calendar: calendar).sorted { ($0.date, $0.id) < ($1.date, $1.id) }
    }

    private var idPrefix: String { "reminder.\(gasID.uuidString).\(ruleID.uuidString)" }
    private var snoozeID: String { "\(idPrefix).snooze" }
    private var dailyID: String { "\(idPrefix).daily" }

    private func repeatID(match: Date, _ index: Int) -> String {
        "\(idPrefix).\(Int(match.timeIntervalSince1970)).\(index)"
    }

    // Збіг 11.11 о 09:00; о 09:01 «Нагадати через 10 хв» — повтори 09:10 і 09:20 гаснуть, о 09:11 — відкладене.
    // Наступний збіг (12.11 09:00, повторюваний запит) і його повтори лишаються.
    @Test func snoozeReplacesRepeatsOfCurrentMatchOnly() throws {
        let snoozed = gas([atTime(snoozedAt: nov(11, 9, 1), snoozeMinutes: 10)])

        let result = plan([snoozed], now: nov(11, 9, 1))
        let ids = Set(result.map(\.id))

        let snooze = try #require(result.first { $0.id == snoozeID })
        #expect(snooze.date == nov(11, 9, 11))
        #expect(snooze.repeatingClock == nil)
        #expect(snooze.body == "Зараз увімкнено")
        #expect(snooze.payload == ReminderPayload(switchID: gasID, ruleID: ruleID, wasOn: true))
        #expect(snooze.snooze == ReminderSnooze(amount: 10, unit: .minutes))
        #expect(!ids.contains(repeatID(match: nov(11, 9, 0), 1)))
        #expect(!ids.contains(repeatID(match: nov(11, 9, 0), 2)))
        #expect(ids.contains(dailyID))
        #expect(ids.contains(repeatID(match: nov(12, 9, 0), 1)))
        #expect(ids.contains(repeatID(match: nov(12, 9, 0), 2)))
        #expect(!result.contains { $0.date == nov(11, 9, 10) || $0.date == nov(11, 9, 20) })
    }

    // Відкладене прийшло (09:11) — до наступного збігу тиша: повтору 09:20 немає.
    @Test func afterSnoozedReminderSilenceUntilNextMatch() {
        let snoozed = gas([atTime(snoozedAt: nov(11, 9, 1), snoozeMinutes: 10)])

        let result = plan([snoozed], now: nov(11, 9, 15))

        #expect(!result.map(\.id).contains(snoozeID))
        #expect(!result.contains { $0.date < nov(12, 9, 0) })
        #expect(result.map(\.id).contains(dailyID))
        #expect(result.map(\.id).contains(repeatID(match: nov(12, 9, 0), 1)))
    }

    // Без повторів відкладення — 15 хв. Нагадування 11.11 о 09:00 відкладають 12.11 зранку: якщо відкладене
    // припадає на наступний збіг (12.11 09:00) чи пізніше — його не ставимо, нагадає сам збіг.
    @Test(arguments: [
        (nov(12, 8, 44), true),   // 08:59 — ще до збігу
        (nov(12, 8, 45), false),  // 09:00 — рівно на збіг
        (nov(12, 8, 50), false)   // 09:05 — після збігу
    ])
    func snoozeOnOrAfterNextMatchIsNotPlanned(snoozedAt: Date, isPlanned: Bool) {
        let snoozed = gas([atTime(repeats: false, snoozedAt: snoozedAt, snoozeMinutes: 15)])

        let result = plan([snoozed], now: snoozedAt)

        #expect(result.map(\.id).contains(snoozeID) == isPlanned)
        #expect(result.map(\.id).contains(dailyID))
    }

    // «Поки не перемкну» кожні 2 год: повтори збігу 11.11 09:00 — 11:00, 13:00, … 07:00 (до збігу 12.11 09:00).
    // О 09:05 «Нагадати через 2 год» — ланцюжок зсувається: 11:05, 13:05, … 07:05, і далі — вже повтори
    // наступного збігу (12.11 11:00, …).
    @Test func untilToggledChainContinuesAfterSnoozeUntilNextMatch() {
        let snoozed = gas([atTime(untilToggled: true, every: 2, .hours, snoozedAt: nov(11, 9, 5), snoozeMinutes: 120)])

        let result = plan([snoozed], now: nov(11, 9, 5))

        let beforeNextMatch = result.filter { $0.repeatingClock == nil && $0.date < nov(12, 9, 0) }
        let expected = (0...10).map { nov(11, 11, 5).addingTimeInterval(Double($0) * 2 * 3600) }
        #expect(beforeNextMatch.map(\.date) == expected)
        #expect(beforeNextMatch.first?.id == snoozeID)
        #expect(result.contains { $0.date == nov(12, 11, 0) })
        #expect(result.map(\.id).contains(dailyID))
    }

    // Перемкнули після відкладення — відкладеного немає, план — як без нього.
    @Test func toggleAfterSnoozeCancelsIt() {
        let toggledAt = nov(11, 9, 3)
        let snoozed = gas(lastToggledAt: toggledAt, [atTime(snoozedAt: nov(11, 9, 1), snoozeMinutes: 10)])
        let plain = gas(lastToggledAt: toggledAt, [atTime()])

        let result = plan([snoozed], now: nov(11, 9, 4))

        #expect(!result.map(\.id).contains(snoozeID))
        #expect(result == plan([plain], now: nov(11, 9, 4)))
    }

    // Правило змінили після відкладення — відкладеного немає, план — як без нього.
    @Test func editingRuleAfterSnoozeCancelsIt() {
        let snoozed = gas([atTime(snoozedAt: nov(11, 9, 1), snoozeMinutes: 10, editedAt: nov(11, 9, 3))])
        let plain = gas([atTime(editedAt: nov(11, 9, 3))])

        let result = plan([snoozed], now: nov(11, 9, 4))

        #expect(!result.map(\.id).contains(snoozeID))
        #expect(result == plan([plain], now: nov(11, 9, 4)))
    }
}
