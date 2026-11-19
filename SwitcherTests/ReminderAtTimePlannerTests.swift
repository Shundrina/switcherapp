import Foundation
import Testing
@testable import Switcher

// Планувальник для правила «У певний час» (`kind == .atTime`): о `hour`:`minute` в обрані дні.
//
// - Збіг — мить, коли годинник у поясі `calendar` показує `hour`:`minute` в обраний день тижня.
//   Якщо такого часу немає (перехід на літній час) — перший момент після нього (кінець пропуску);
//   якщо він повторюється (перехід на зимовий) — перше входження.
// - Вікно: збіги T, для яких `now < T ≤ now + 7 календарних днів` (та сама година на годиннику через
//   7 днів, а не 168 годин). Збіг рівно о `now` не планується, збіг рівно через 7 днів — планується.
// - Повтор (`repeats`): ще два через 10 і 20 хв після T (абсолютний час). Повтори збігу T не плануються,
//   якщо `lastToggledAt >= T`. Повтор збігу, що настав до `now` (чи рівно о `now`), а повтор ще
//   попереду, — планується. Будь-яке сповіщення має дату > `now`.
// - Умова — за поточним станом, як в етапі 1. Текст: `on` — «Досі увімкнено», `off` — «Досі вимкнено»,
//   `always` — «Зараз увімкнено» / «Зараз вимкнено». Заголовок і payload — як в етапі 1.
// - id: `reminder.<switch>.<rule>.<Int(T.timeIntervalSince1970)>.<0|1|2>` — секунди збігу, а не повтору.
// - Порожній набір днів, година поза 0…23 чи хвилина поза 0…59 — правило нічого не планує.
// - «Запізніле правило» етапу 1 тут не діє: план — лише збіги й повтори.
// - Ліміт 64 — спільний з правилами «через певний час»: лишаються найраніші.
//
// Листопад 2026: 9 — понеділок, 10 — вівторок … 15 — неділя, 16 — понеділок.
// Київ 2026: 29.03 03:00 → 04:00 (EET → EEST), 25.10 04:00 → 03:00 (EEST → EET).

private func fixedUUID(_ number: Int) -> UUID {
    UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", number))!
}

/// Мить за київським годинником, 2026 рік.
private func kyiv(_ month: Int, _ day: Int, _ hour: Int, _ minute: Int, _ second: Int = 0) -> Date {
    TestClock.calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour, minute: minute,
                                                 second: second))!
}

/// Мить за UTC, 2026 рік — щоб назвати час навколо переведення годинника однозначно.
private func utc(_ month: Int, _ day: Int, _ hour: Int, _ minute: Int) -> Date {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "UTC")!
    return calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour, minute: minute))!
}

/// Мить листопада 2026 за Києвом.
private func nov(_ day: Int, _ hour: Int, _ minute: Int, _ second: Int = 0) -> Date {
    kyiv(11, day, hour, minute, second)
}

@MainActor
struct ReminderAtTimePlannerTests {
    let calendar = TestClock.calendar
    let gasID = fixedUUID(100)
    let ruleID = fixedUUID(1)
    let createdAt = kyiv(1, 1, 9, 0)
    /// Давнє перемикання (01.11): повторів листопадових збігів не глушить. Для березня й жовтня з повтором
    /// передавати раніше перемикання.
    let longAgo = kyiv(11, 1, 8, 0)

    static let flame = SwitchIcon(rawValue: "🔥")!

    /// Правило «у певний час», змінене давно (`editedAt` — `.distantPast`).
    private func atTime(_ condition: ReminderCondition = .always, _ hour: Int = 9, _ minute: Int = 0,
                        on weekdays: ReminderWeekdays = .all, repeats: Bool = false,
                        id: UUID = fixedUUID(1), editedAt: Date = .distantPast) -> ReminderRuleSnapshot {
        ReminderRuleSnapshot(id: id, kind: .atTime, condition: condition, hour: hour, minute: minute,
                             weekdays: weekdays, repeats: repeats, editedAt: editedAt)
    }

    /// Правило «через певний час», як в етапі 1.
    private func afterDuration(_ condition: ReminderCondition, _ amount: Int, _ unit: ReminderUnit,
                               id: UUID) -> ReminderRuleSnapshot {
        ReminderRuleSnapshot(id: id, condition: condition, amount: amount, unit: unit, repeats: false,
                             editedAt: .distantPast)
    }

    /// Газ. `lastToggledAt`: не передано — `longAgo`; `.some(nil)` — ще не перемикали.
    private func gas(isOn: Bool = true, lastToggledAt: Date?? = .none, id: UUID? = nil,
                     _ rules: [ReminderRuleSnapshot]) -> ReminderSwitchSnapshot {
        let lastToggle: Date? = switch lastToggledAt {
        case .none: longAgo
        case .some(let date): date
        }
        return ReminderSwitchSnapshot(
            id: id ?? gasID, name: "Газ горить", icon: Self.flame, isOn: isOn,
            createdAt: createdAt, lastToggledAt: lastToggle, rules: rules
        )
    }

    /// План, відсортований за датою.
    private func plan(_ switches: [ReminderSwitchSnapshot], now: Date, calendar: Calendar? = nil) -> [PlannedReminder] {
        ReminderPlanner.plan(for: switches, now: now, calendar: calendar ?? self.calendar)
            .sorted { ($0.date, $0.id) < ($1.date, $1.id) }
    }

    private func expectedID(match: Date, index: Int, switchID: UUID? = nil, ruleID: UUID? = nil) -> String {
        "reminder.\((switchID ?? gasID).uuidString).\((ruleID ?? self.ruleID).uuidString)."
            + "\(Int(match.timeIntervalSince1970)).\(index)"
    }

    // MARK: - Дні тижня й вікно 7 днів

    @Test func dailyRulePlansOneReminderPerDayForSevenDays() {
        let result = plan([gas(isOn: true, [atTime(.always, 9, 0)])], now: nov(9, 8, 0))

        #expect(result.map(\.date) == (9...15).map { nov($0, 9, 0) })
        #expect(result.allSatisfy { $0.title == "🔥 Газ горить" })
        #expect(result.allSatisfy { $0.payload == ReminderPayload(switchID: gasID, wasOn: true) })
    }

    @Test func onlySelectedWeekdaysArePlanned() {
        let rule = atTime(.always, 9, 0, on: [.monday, .wednesday, .friday])

        let result = plan([gas([rule])], now: nov(9, 8, 0))

        #expect(result.map(\.date) == [nov(9, 9, 0), nov(11, 9, 0), nov(13, 9, 0)])
    }

    @Test func weekendRulePlansSaturdayAndSunday() {
        let result = plan([gas([atTime(.always, 9, 0, on: .weekend)])], now: nov(9, 8, 0))

        #expect(result.map(\.date) == [nov(14, 9, 0), nov(15, 9, 0)])
    }

    // Кожен біт — свій день за нумерацією `Calendar`.
    @Test(arguments: [
        (ReminderWeekdays.monday, 9),
        (ReminderWeekdays.tuesday, 10),
        (ReminderWeekdays.wednesday, 11),
        (ReminderWeekdays.thursday, 12),
        (ReminderWeekdays.friday, 13),
        (ReminderWeekdays.saturday, 14),
        (ReminderWeekdays.sunday, 15)
    ])
    func singleWeekdayFallsOnThatDay(day: ReminderWeekdays, expectedDay: Int) {
        let result = plan([gas([atTime(.always, 9, 0, on: day)])], now: nov(9, 8, 0))

        #expect(result.map(\.date) == [nov(expectedDay, 9, 0)])
    }

    // Збіг рівно о `now` не планується; збіг рівно через 7 днів — планується.
    @Test func windowExcludesNowAndIncludesSevenDaysLater() {
        let result = plan([gas([atTime(.always, 9, 0)])], now: nov(9, 9, 0))

        #expect(result.map(\.date) == (10...16).map { nov($0, 9, 0) })
    }

    @Test func matchOneSecondAfterSevenDaysIsNotPlanned() {
        let result = plan([gas([atTime(.always, 9, 0)])], now: nov(9, 8, 59, 59))

        #expect(result.map(\.date) == (9...15).map { nov($0, 9, 0) })
    }

    // Вікно — 7 календарних днів: через перехід на зимовий час це 169 годин, і збіг о тій самій годині
    // через тиждень ще в ньому.
    @Test func windowIsSevenCalendarDaysAcrossFallBack() throws {
        let now = kyiv(10, 24, 9, 0)

        let result = plan([gas([atTime(.always, 9, 0)])], now: now)

        #expect(result.map(\.date) == (25...31).map { kyiv(10, $0, 9, 0) })
        let last = try #require(result.last)
        #expect(last.date.timeIntervalSince(now) == 169 * 3600)
    }

    // Через перехід на літній час 7 календарних днів — це 167 годин: 04.04 09:30 ще в межах 168 годин,
    // але вже за межею тижня.
    @Test func windowIsSevenCalendarDaysAcrossSpringForward() {
        let result = plan([gas([atTime(.always, 9, 30)])], now: kyiv(3, 28, 9, 0))

        #expect(result.map(\.date) == [
            kyiv(3, 28, 9, 30), kyiv(3, 29, 9, 30), kyiv(3, 30, 9, 30), kyiv(3, 31, 9, 30),
            kyiv(4, 1, 9, 30), kyiv(4, 2, 9, 30), kyiv(4, 3, 9, 30)
        ])
    }

    // MARK: - Час на годиннику в поясі календаря

    @Test func clockTimeIsInTimeZoneOfGivenCalendar() throws {
        var newYork = Calendar(identifier: .gregorian)
        newYork.timeZone = TimeZone(identifier: "America/New_York")!
        func ny(_ day: Int, _ hour: Int) -> Date {
            newYork.date(from: DateComponents(year: 2026, month: 11, day: day, hour: hour))!
        }

        let result = plan([gas([atTime(.always, 9, 0, on: .monday)])], now: ny(9, 8), calendar: newYork)

        #expect(result.map(\.date) == [ny(9, 9)])
    }

    // 29.03.2026 у Києві годинник переводять з 03:00 на 04:00: 03:00 і 03:30 того дня немає —
    // збіг о 04:00 (перший момент після пропуску), а не о 04:30.
    @Test(arguments: [(3, 0), (3, 30), (3, 59)])
    func nonexistentTimeOnSpringForwardMovesToFirstMomentAfter(hour: Int, minute: Int) throws {
        let result = plan([gas([atTime(.always, hour, minute)])], now: kyiv(3, 28, 12, 0))

        try #require(result.count >= 2)
        #expect(result[0].date == utc(3, 29, 1, 0))
        #expect(result[0].date == kyiv(3, 29, 4, 0))
        #expect(result[0].id == expectedID(match: utc(3, 29, 1, 0), index: 0))
        #expect(result[1].date == kyiv(3, 30, hour, minute))
    }

    // Повтори збігу з пропуску — через 10 і 20 хв після 04:00.
    @Test func repeatsOfShiftedSpringForwardMatchFollowIt() {
        let rule = atTime(.always, 3, 30, on: .sunday, repeats: true)

        let result = plan([gas(lastToggledAt: .some(kyiv(3, 1, 8, 0)), [rule])], now: kyiv(3, 28, 12, 0))

        #expect(result.map(\.date) == [utc(3, 29, 1, 0), utc(3, 29, 1, 10), utc(3, 29, 1, 20)])
    }

    // 25.10.2026 у Києві о 04:00 годинник повертають на 03:00: 03:30 буває двічі — береться перше входження
    // (03:30 за літнім часом, 00:30 UTC), а не друге (01:30 UTC).
    @Test func repeatedTimeOnFallBackUsesFirstOccurrence() throws {
        let result = plan([gas([atTime(.always, 3, 30)])], now: kyiv(10, 24, 12, 0))

        try #require(result.count >= 2)
        #expect(result[0].date == utc(10, 25, 0, 30))
        #expect(result[1].date == utc(10, 26, 1, 30))
    }

    // Перехід на 30 хв: на острові Лорд-Хау 04.10.2026 годинник переводять з 02:00 на 02:30
    // (UTC+10:30 → UTC+11). 02:15 того дня немає — збіг о 02:30 (перший момент після пропуску);
    // наступного дня — знову о 02:15.
    @Test func nonexistentTimeInHalfHourShiftMovesToFirstMomentAfter() throws {
        var lordHowe = Calendar(identifier: .gregorian)
        lordHowe.timeZone = try #require(TimeZone(identifier: "Australia/Lord_Howe"))
        func local(_ month: Int, _ day: Int, _ hour: Int, _ minute: Int) -> Date {
            lordHowe.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour, minute: minute))!
        }

        let result = plan([gas([atTime(.always, 2, 15)])], now: local(10, 3, 12, 0), calendar: lordHowe)

        try #require(result.count >= 2)
        #expect(result[0].date == utc(10, 3, 15, 30))
        #expect(result[0].id == expectedID(match: utc(10, 3, 15, 30), index: 0))
        #expect(result[1].date == utc(10, 4, 15, 15))
        #expect(result[1].date == local(10, 5, 2, 15))
    }

    // MARK: - Умова й текст

    @Test(arguments: [
        (ReminderCondition.on, true, 7),
        (ReminderCondition.on, false, 0),
        (ReminderCondition.off, true, 0),
        (ReminderCondition.off, false, 7),
        (ReminderCondition.always, true, 7),
        (ReminderCondition.always, false, 7)
    ])
    func conditionDecidesByCurrentState(condition: ReminderCondition, isOn: Bool, expectedCount: Int) {
        let result = plan([gas(isOn: isOn, [atTime(condition, 9, 0)])], now: nov(9, 8, 0))

        #expect(result.count == expectedCount)
    }

    // Текст — однаковий для першого сповіщення й повторів; payload — поточний стан.
    @Test(arguments: [
        (ReminderCondition.on, true, "Досі увімкнено"),
        (ReminderCondition.off, false, "Досі вимкнено"),
        (ReminderCondition.always, true, "Зараз увімкнено"),
        (ReminderCondition.always, false, "Зараз вимкнено")
    ])
    func bodyDependsOnConditionAndState(condition: ReminderCondition, isOn: Bool, expected: String) {
        let rule = atTime(condition, 9, 0, on: .monday, repeats: true)

        let result = plan([gas(isOn: isOn, [rule])], now: nov(9, 8, 0))

        #expect(result.map(\.body) == [expected, expected, expected])
        #expect(result.allSatisfy { $0.title == "🔥 Газ горить" })
        #expect(result.allSatisfy { $0.payload == ReminderPayload(switchID: gasID, wasOn: isOn) })
    }

    // MARK: - Повтор

    @Test func repeatingRuleAddsTwoMoreEveryTenMinutes() {
        let rule = atTime(.always, 9, 0, on: .monday, repeats: true)

        let result = plan([gas([rule])], now: nov(9, 8, 0))

        #expect(result.map(\.date) == [nov(9, 9, 0), nov(9, 9, 10), nov(9, 9, 20)])
        #expect(result.map(\.id) == (0...2).map { expectedID(match: nov(9, 9, 0), index: $0) })
    }

    @Test func nonRepeatingRuleGivesOneReminderPerMatch() {
        let rule = atTime(.always, 9, 0, on: .monday, repeats: false)

        let result = plan([gas([rule])], now: nov(9, 8, 0))

        #expect(result.map(\.date) == [nov(9, 9, 0)])
    }

    // Збіг о 09:00 уже минув, застосунок відкрили о 09:05, перемикач не чіпали — лишаються повтори
    // 09:10 і 09:20 з id цього збігу.
    @Test func repeatsOfMatchThatStartedBeforeNowArePlanned() {
        let rule = atTime(.always, 9, 0, on: .monday, repeats: true)

        let result = plan([gas([rule])], now: nov(9, 9, 5))

        // 16.11 09:00 — ще в межах тижня від 09.11 09:05.
        #expect(result.map(\.date) == [nov(9, 9, 10), nov(9, 9, 20), nov(16, 9, 0), nov(16, 9, 10), nov(16, 9, 20)])
        #expect(Array(result.map(\.id).prefix(2)) == [
            expectedID(match: nov(9, 9, 0), index: 1), expectedID(match: nov(9, 9, 0), index: 2)
        ])
    }

    // Збіг рівно о `now`: сам він не планується, повтори — так. Збіг через 7 днів — разом із повторами.
    @Test func matchExactlyAtNowKeepsItsRepeats() {
        let rule = atTime(.always, 9, 0, on: .monday, repeats: true)

        let result = plan([gas([rule])], now: nov(9, 9, 0))

        #expect(result.map(\.date) == [nov(9, 9, 10), nov(9, 9, 20), nov(16, 9, 0), nov(16, 9, 10), nov(16, 9, 20)])
    }

    // Повтори збігу о 09:00 глушить перемикання о 09:00 чи пізніше; перемикання до 09:00 — ні.
    // Наступний збіг (16.11) — з повторами в будь-якому разі.
    @Test(arguments: [
        (nov(9, 8, 59, 59), true),
        (nov(9, 9, 0), false),
        (nov(9, 9, 0, 1), false),
        (nov(9, 9, 4), false)
    ])
    func toggleAtOrAfterMatchSilencesItsRepeats(toggledAt: Date, repeatsKept: Bool) {
        let rule = atTime(.always, 9, 0, on: .monday, repeats: true)

        let result = plan([gas(lastToggledAt: .some(toggledAt), [rule])], now: nov(9, 9, 5))

        let today = repeatsKept ? [nov(9, 9, 10), nov(9, 9, 20)] : []
        #expect(result.map(\.date) == today + [nov(16, 9, 0), nov(16, 9, 10), nov(16, 9, 20)])
    }

    @Test func neverToggledSwitchKeepsRepeats() {
        let rule = atTime(.always, 9, 0, on: .monday, repeats: true)

        let result = plan([gas(lastToggledAt: .some(nil), [rule])], now: nov(9, 9, 5))

        #expect(Array(result.map(\.date).prefix(2)) == [nov(9, 9, 10), nov(9, 9, 20)])
    }

    // MARK: - Ідентифікатори

    // 09.11.2026 09:00 за Києвом = 07:00 UTC = 1794207600 с від 1970.
    @Test func identifierUsesWholeSecondsOfMatch() {
        let rule = atTime(.always, 9, 0, on: .monday, repeats: true)

        let result = plan([gas([rule])], now: nov(9, 8, 0))

        let prefix = "reminder.\(gasID.uuidString).\(ruleID.uuidString).1794207600"
        #expect(result.map(\.id) == ["\(prefix).0", "\(prefix).1", "\(prefix).2"])
    }

    // Перепланування пізніше дає тим самим сповіщенням ті самі id.
    @Test func identifiersSurviveReplanning() {
        let rule = atTime(.always, 9, 0, on: [.monday, .tuesday], repeats: true)
        let switches = [gas([rule])]

        let early = plan(switches, now: nov(9, 8, 0))
        let later = plan(switches, now: nov(9, 9, 5))

        let earlyByDate = Dictionary(uniqueKeysWithValues: early.map { ($0.date, $0.id) })
        for reminder in later where reminder.date <= nov(10, 9, 20) {
            #expect(earlyByDate[reminder.date] == reminder.id)
        }
        #expect(later.count == 2 + 3 + 3)
    }

    @Test func differentRulesAndSwitchesGetDifferentIdentifiers() {
        let first = atTime(.always, 9, 0, on: .monday, repeats: true, id: fixedUUID(1))
        let second = atTime(.always, 9, 0, on: .monday, repeats: true, id: fixedUUID(2))
        let switches = [gas(id: fixedUUID(100), [first, second]), gas(id: fixedUUID(101), [first])]

        let ids = plan(switches, now: nov(9, 8, 0)).map(\.id)

        #expect(ids.count == 9)
        #expect(Set(ids).count == 9)
    }

    // MARK: - Порожні й некоректні значення

    @Test func emptyWeekdaysPlanNothing() {
        let result = plan([gas([atTime(.always, 9, 0, on: [], repeats: true)])], now: nov(9, 8, 0))

        #expect(result.isEmpty)
    }

    @Test(arguments: [(-1, 0), (24, 0), (Int.max, 0), (Int.min, 0), (9, -1), (9, 60), (9, Int.max)])
    func invalidTimePlansNothing(hour: Int, minute: Int) {
        let result = plan([gas([atTime(.always, hour, minute, repeats: true)])], now: nov(9, 8, 0))

        #expect(result.isEmpty)
    }

    @Test func invalidRuleDoesNotAffectOtherRules() {
        let rules = [
            atTime(.always, 24, 0, repeats: true, id: fixedUUID(1)),
            atTime(.always, 9, 0, on: [], repeats: true, id: fixedUUID(2)),
            atTime(.always, 9, 0, on: .monday, id: fixedUUID(3))
        ]

        let result = plan([gas(rules)], now: nov(9, 8, 0))

        #expect(result.map(\.date) == [nov(9, 9, 0)])
    }

    // Межі доби: 00:00 і 23:59 — коректний час.
    @Test func midnightIsValid() {
        let result = plan([gas([atTime(.always, 0, 0)])], now: nov(9, 8, 0))

        #expect(result.map(\.date) == (10...16).map { nov($0, 0, 0) })
    }

    @Test func lastMinuteOfDayIsValid() {
        let result = plan([gas([atTime(.always, 23, 59)])], now: nov(9, 8, 0))

        #expect(result.map(\.date) == (9...15).map { nov($0, 23, 59) })
    }

    // Повтори через північ: збіг учора о 23:50, застосунок відкрили о 00:05, не перемикали —
    // лишається повтор о 00:10 з id учорашнього збігу, далі звичайні збіги з повторами.
    @Test func repeatsOfYesterdaysLateMatchCrossMidnight() {
        let rule = atTime(.always, 23, 50, repeats: true)

        let result = plan([gas([rule])], now: nov(10, 0, 5))

        let following = (10...16).flatMap { day in [nov(day, 23, 50), nov(day + 1, 0, 0), nov(day + 1, 0, 10)] }
        #expect(result.map(\.date) == [nov(10, 0, 10)] + following)
        #expect(result.first?.id == expectedID(match: nov(9, 23, 50), index: 2))
    }

    // MARK: - «Запізніле правило» етапу 1 не діє

    // Правило на 09:00 створили о 12:00 — сьогоднішній збіг минув; нагадування через 1 хв немає,
    // перше — завтра о 09:00.
    @Test func ruleEditedAfterTodaysMatchWaitsForNextMatch() {
        let edited = nov(9, 12, 0)
        let rule = atTime(.always, 9, 0, repeats: true, editedAt: edited)

        let result = plan([gas([rule])], now: edited)

        #expect(result.first?.date == nov(10, 9, 0))
        #expect(result.count == 7 * 3)
    }

    // MARK: - Збіг раніше за зміну правила (рішення 2026-11-19)

    // Збіг о T < `editedAt` не планується разом з усіма повторами: правило на 09:00 з повтором
    // створили о 09:05 — 09:10 і 09:20 не надсилаються, перше сповіщення — завтра о 09:00.
    @Test func matchBeforeRuleEditIsSkippedWithItsRepeats() {
        let edited = nov(9, 9, 5)
        let rule = atTime(.always, 9, 0, repeats: true, editedAt: edited)

        let result = plan([gas([rule])], now: edited)

        #expect(result.map(\.date) == (10...16).flatMap { day in [0, 10, 20].map { nov(day, 9, $0) } })
    }

    // Межа: збіг рівно о `editedAt` (і раніша зміна) — звичайна логіка, повтори 09:10 і 09:20 плануються;
    // зміна хоч на секунду пізніша за збіг — збіг пропускається з повторами. Наступний збіг (16.11) — завжди.
    @Test(arguments: [
        (nov(9, 8, 59, 59), true),
        (nov(9, 9, 0), true),
        (nov(9, 9, 0, 1), false),
        (nov(9, 9, 5), false)
    ])
    func matchAtOrAfterRuleEditFollowsUsualLogic(editedAt: Date, todayKept: Bool) {
        let rule = atTime(.always, 9, 0, on: .monday, repeats: true, editedAt: editedAt)

        let result = plan([gas([rule])], now: nov(9, 9, 5))

        let today = todayKept ? [nov(9, 9, 10), nov(9, 9, 20)] : []
        #expect(result.map(\.date) == today + [nov(16, 9, 0), nov(16, 9, 10), nov(16, 9, 20)])
    }

    // Збіг рівно о `editedAt`, який ще й рівно о `now`: сам не планується (≤ now), повтори — так.
    @Test func matchExactlyAtRuleEditAndNowKeepsItsRepeats() {
        let edited = nov(9, 9, 0)
        let rule = atTime(.always, 9, 0, on: .monday, repeats: true, editedAt: edited)

        let result = plan([gas([rule])], now: edited)

        #expect(result.map(\.date) == [nov(9, 9, 10), nov(9, 9, 20), nov(16, 9, 0), nov(16, 9, 10), nov(16, 9, 20)])
    }

    // MARK: - Ліміт 64, спільний з правилами «через певний час»

    @Test func limitIsSharedWithAfterDurationRulesAndKeepsEarliest() {
        // 4 щоденні правила з повтором (09, 10, 11, 12 год) — 7 днів × 4 × 3 = 84 сповіщення;
        // «через 30 хв» — 08:20 (найраніше), «через 6 днів» — 15.11 07:50 (пізніше за 64-те).
        let atTimeRules = (0..<4).map { atTime(.always, 9 + $0, 0, repeats: true, id: fixedUUID(10 + $0)) }
        let rules = [afterDuration(.on, 30, .minutes, id: fixedUUID(1)), afterDuration(.always, 6, .days, id: fixedUUID(2))]
            + atTimeRules
        let switchItem = gas(isOn: true, lastToggledAt: .some(nov(9, 7, 50)), rules)

        let result = plan([switchItem], now: nov(9, 8, 0))

        let atTimeDates = (9...15).flatMap { day in
            (9...12).flatMap { hour in [0, 10, 20].map { nov(day, hour, $0) } }
        }
        let expected = [nov(9, 8, 20)] + Array(atTimeDates.prefix(63))
        #expect(result.count == 64)
        #expect(result.map(\.date) == expected)
        #expect(result.last?.date == nov(14, 9, 20))
        #expect(result.first?.body == "Увімкнено вже 30 хв")
    }
}
