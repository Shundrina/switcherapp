import Foundation
import Testing
@testable import Switcher

// Планувальник для правила «У певний час» (`kind == .atTime`): о `hour`:`minute` в обрані дні.
// Поєднаний варіант (рішення 2026-11-19):
//
// Перше нагадування — повторюваний календарний запит (`PlannedReminder.repeatingClock != nil`;
// планувальник віддає компоненти без `calendar` і `timeZone`, iOS спрацьовує за годинником телефона):
// - усі 7 днів — один запит `reminder.<switch>.<rule>.daily`, компоненти `hour` + `minute`;
// - інакше — по запиту на кожен вибраний день `reminder.<switch>.<rule>.weekday<1…7>` (нумерація
//   `Calendar`), компоненти `weekday` + `hour` + `minute`;
// - `date` — найближче спрацювання строго після `now` у поясі `calendar` (для сортування й ліміту 64);
// - не залежить від вікна 7 днів, `editedAt` і `lastToggledAt`; умова on/off/always — за поточним станом.
//
// Повтори (+10 і +20 хв) — разові запити (`repeatingClock == nil`) на збіги T у вікні
// `now − 20 хв ≤ … ≤ T ≤ now + 7 календарних днів` (збіг рівно через 7 днів — так), з датами > `now`:
// - id `reminder.<switch>.<rule>.<Int(T.timeIntervalSince1970)>.<1|2>` — секунди збігу, а не повтору;
//   разових `.0` для «у певний час» немає;
// - повтори збігу T не плануються, якщо `lastToggledAt >= T`; збіг T < `editedAt` пропускається разом
//   із повторами; повтори вже минулого (чи рівно о `now`) збігу ще плануються;
// - T — мить, коли годинник у поясі `calendar` показує `hour`:`minute`; якщо такого часу немає (перехід
//   на літній час) — перший момент після пропуску, якщо повторюється (на зимовий) — перше входження.
//
// Текст: `on` — «Досі увімкнено», `off` — «Досі вимкнено», `always` — «Зараз увімкнено» / «Зараз вимкнено».
// Заголовок і payload — як в етапі 1. Порожній набір днів, година поза 0…23 чи хвилина поза 0…59 —
// нічого. Біти маски понад 7 днів ігноруються. Ліміт 64 — спільний з правилами «через певний час»:
// повторюваний запит займає одне місце. Пріоритет (гнучкі повтори): повторювані перші нагадування,
// решта перших, скінченні повтори, повтори «поки не перемкну»; у межах групи — найраніші за `date`
// (див. також `ReminderRepeatLimitTests`).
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

/// Компоненти повторюваного запиту: лише година, хвилина й (для окремих днів) день тижня.
private func clock(_ hour: Int, _ minute: Int, weekday: Int? = nil) -> DateComponents {
    DateComponents(hour: hour, minute: minute, weekday: weekday)
}

/// Повторювані запити (перше нагадування) і разові (повтори) з плану.
private func repeating(_ plan: [PlannedReminder]) -> [PlannedReminder] {
    plan.filter { $0.repeatingClock != nil }
}

private func oneShots(_ plan: [PlannedReminder]) -> [PlannedReminder] {
    plan.filter { $0.repeatingClock == nil }
}

@MainActor
struct ReminderAtTimePlannerTests {
    let calendar = TestClock.calendar
    let gasID = fixedUUID(100)
    let ruleID = fixedUUID(1)
    let createdAt = kyiv(1, 1, 8, 0)
    /// Давнє перемикання (01.01.2026): повторів жодного збігу в тестах не глушить.
    let longAgo = kyiv(1, 1, 9, 0)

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

    /// План, відсортований за датою (і id при однаковій даті).
    private func plan(_ switches: [ReminderSwitchSnapshot], now: Date, calendar: Calendar? = nil) -> [PlannedReminder] {
        ReminderPlanner.plan(for: switches, now: now, calendar: calendar ?? self.calendar)
            .sorted { ($0.date, $0.id) < ($1.date, $1.id) }
    }

    private var idPrefix: String { "reminder.\(gasID.uuidString).\(ruleID.uuidString)" }
    private var dailyID: String { "\(idPrefix).daily" }
    private func weekdayID(_ calendarWeekday: Int) -> String { "\(idPrefix).weekday\(calendarWeekday)" }

    /// id повтору збігу `match` (`index` — 1 або 2).
    private func repeatID(match: Date, _ index: Int) -> String {
        "\(idPrefix).\(Int(match.timeIntervalSince1970)).\(index)"
    }

    /// Дати повторів (+10, +20 хв) збігів о `hour`:`minute` у дні листопада `days`.
    private func novRepeats(_ days: ClosedRange<Int>, _ hour: Int = 9, _ minute: Int = 0) -> [Date] {
        days.flatMap { day in [10, 20].map { nov(day, hour, minute).addingTimeInterval(Double($0) * 60) } }
    }

    // MARK: - Перше нагадування: повторюваний календарний запит

    @Test func dailyRuleIsOneRepeatingRequest() throws {
        let result = plan([gas(isOn: true, [atTime(.always, 9, 0)])], now: nov(9, 8, 0))

        try #require(result.count == 1)
        let request = result[0]
        #expect(request.id == dailyID)
        #expect(request.repeatingClock == clock(9, 0))
        #expect(request.repeatingClock?.calendar == nil)
        #expect(request.repeatingClock?.timeZone == nil)
        #expect(request.date == nov(9, 9, 0))
        #expect(request.title == "🔥 Газ горить")
        #expect(request.body == "Зараз увімкнено")
        #expect(request.payload == ReminderPayload(switchID: gasID, wasOn: true))
    }

    @Test func selectedWeekdaysGetOneRepeatingRequestEach() {
        let rule = atTime(.always, 9, 0, on: [.monday, .wednesday, .friday])

        let result = plan([gas([rule])], now: nov(9, 8, 0))

        #expect(result.map(\.id) == [weekdayID(2), weekdayID(4), weekdayID(6)])
        #expect(result.map(\.repeatingClock) == [clock(9, 0, weekday: 2), clock(9, 0, weekday: 4), clock(9, 0, weekday: 6)])
        #expect(result.map(\.date) == [nov(9, 9, 0), nov(11, 9, 0), nov(13, 9, 0)])
    }

    @Test func weekendRuleGetsSaturdayAndSundayRequests() {
        let result = plan([gas([atTime(.always, 9, 0, on: .weekend)])], now: nov(9, 8, 0))

        #expect(result.map(\.id) == [weekdayID(7), weekdayID(1)])
        #expect(result.map(\.repeatingClock) == [clock(9, 0, weekday: 7), clock(9, 0, weekday: 1)])
        #expect(result.map(\.date) == [nov(14, 9, 0), nov(15, 9, 0)])
    }

    // Кожен біт — свій день за нумерацією `Calendar`.
    @Test(arguments: [
        (ReminderWeekdays.monday, 2, 9),
        (ReminderWeekdays.tuesday, 3, 10),
        (ReminderWeekdays.wednesday, 4, 11),
        (ReminderWeekdays.thursday, 5, 12),
        (ReminderWeekdays.friday, 6, 13),
        (ReminderWeekdays.saturday, 7, 14),
        (ReminderWeekdays.sunday, 1, 15)
    ])
    func singleWeekdayGetsItsRequest(day: ReminderWeekdays, calendarWeekday: Int, expectedDay: Int) {
        let result = plan([gas([atTime(.always, 9, 0, on: day)])], now: nov(9, 8, 0))

        #expect(result.map(\.id) == [weekdayID(calendarWeekday)])
        #expect(result.map(\.repeatingClock) == [clock(9, 0, weekday: calendarWeekday)])
        #expect(result.map(\.date) == [nov(expectedDay, 9, 0)])
    }

    // Лише «усі 7 днів» дають один щоденний запит; 6 днів чи будні — по запиту на день.
    @Test func incompleteWeekGetsRequestPerDay() {
        let sixDays: ReminderWeekdays = [.monday, .tuesday, .wednesday, .thursday, .friday, .saturday]

        let six = plan([gas([atTime(.always, 9, 0, on: sixDays)])], now: nov(9, 8, 0))
        let workdays = plan([gas([atTime(.always, 9, 0, on: .workdays)])], now: nov(9, 8, 0))

        #expect(six.map(\.id) == (2...7).map { weekdayID($0) })
        #expect(workdays.map(\.id) == (2...6).map { weekdayID($0) })
    }

    // `date` повторюваного запиту — найближче спрацювання строго після `now`.
    nonisolated static let nextFiringExamples: [(Date, ReminderWeekdays, Date)] = [
        (nov(9, 8, 59, 59), .all, nov(9, 9, 0)),
        (nov(9, 9, 0), .all, nov(10, 9, 0)),
        (nov(9, 9, 0), .monday, nov(16, 9, 0)),
        (nov(9, 9, 0, 1), .monday, nov(16, 9, 0)),
        (nov(10, 9, 0), .monday, nov(16, 9, 0))
    ]

    @Test(arguments: nextFiringExamples)
    func repeatingRequestDateIsNextFiringAfterNow(now: Date, weekdays: ReminderWeekdays, expected: Date) {
        let result = plan([gas([atTime(.always, 9, 0, on: weekdays)])], now: now)

        #expect(result.map(\.date) == [expected])
    }

    // Перше нагадування не залежить ні від перемикання, ні від зміни правила: правило створили
    // й перемикач перемкнули після сьогоднішнього збігу — запит той самий, найближче спрацювання — завтра.
    @Test func firstReminderIgnoresLastToggleAndRuleEdit() {
        let now = nov(9, 9, 5)
        let rule = atTime(.always, 9, 0, editedAt: now)

        let result = plan([gas(lastToggledAt: .some(now), [rule])], now: now)

        #expect(result.map(\.id) == [dailyID])
        #expect(result.map(\.repeatingClock) == [clock(9, 0)])
        #expect(result.map(\.date) == [nov(10, 9, 0)])
    }

    @Test func clockIsInTimeZoneOfGivenCalendarButRequestHasNone() {
        var newYork = Calendar(identifier: .gregorian)
        newYork.timeZone = TimeZone(identifier: "America/New_York")!
        func ny(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
            newYork.date(from: DateComponents(year: 2026, month: 11, day: day, hour: hour, minute: minute))!
        }
        let rule = atTime(.always, 9, 0, on: .monday, repeats: true)

        let result = plan([gas([rule])], now: ny(9, 8), calendar: newYork)

        #expect(result.map(\.date) == [ny(9, 9), ny(9, 9, 10), ny(9, 9, 20)])
        #expect(result.first?.repeatingClock == clock(9, 0, weekday: 2))
    }

    // MARK: - Умова й текст

    // Правило на понеділок з повтором: діє — повторюваний запит і два повтори, ні — нічого.
    @Test(arguments: [
        (ReminderCondition.on, true, 3),
        (ReminderCondition.on, false, 0),
        (ReminderCondition.off, true, 0),
        (ReminderCondition.off, false, 3),
        (ReminderCondition.always, true, 3),
        (ReminderCondition.always, false, 3)
    ])
    func conditionDecidesByCurrentState(condition: ReminderCondition, isOn: Bool, expectedCount: Int) {
        let rule = atTime(condition, 9, 0, on: .monday, repeats: true)

        let result = plan([gas(isOn: isOn, [rule])], now: nov(9, 8, 0))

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

    // MARK: - Повтори: разові запити на тиждень

    @Test func repeatsAreOneShotsForEachMatchInWeek() {
        let result = plan([gas([atTime(.always, 9, 0, repeats: true)])], now: nov(9, 8, 0))

        #expect(repeating(result).map(\.id) == [dailyID])
        #expect(oneShots(result).map(\.date) == novRepeats(9...15))
        #expect(oneShots(result).map(\.id) == (9...15).flatMap { day in
            [repeatID(match: nov(day, 9, 0), 1), repeatID(match: nov(day, 9, 0), 2)]
        })
        #expect(!result.contains { $0.id.hasSuffix(".0") }, "Разових перших нагадувань більше немає")
    }

    @Test func nonRepeatingRuleHasNoOneShots() {
        let result = plan([gas([atTime(.always, 9, 0, on: [.monday, .friday], repeats: false)])], now: nov(9, 8, 0))

        #expect(oneShots(result).isEmpty)
        #expect(result.map(\.id) == [weekdayID(2), weekdayID(6)])
    }

    // 09.11.2026 09:00 за Києвом = 07:00 UTC = 1794207600 с від 1970.
    @Test func repeatIdentifierUsesWholeSecondsOfMatch() {
        let rule = atTime(.always, 9, 0, on: .monday, repeats: true)

        let result = plan([gas([rule])], now: nov(9, 8, 0))

        #expect(result.map(\.id) == [weekdayID(2), "\(idPrefix).1794207600.1", "\(idPrefix).1794207600.2"])
        #expect(result.map(\.date) == [nov(9, 9, 0), nov(9, 9, 10), nov(9, 9, 20)])
    }

    // Збіг рівно о `now`: його повтори плануються; збіг рівно через 7 днів — з повторами.
    @Test func repeatWindowIncludesMatchAtNowAndSevenDaysLater() {
        let result = plan([gas([atTime(.always, 9, 0, repeats: true)])], now: nov(9, 9, 0))

        #expect(oneShots(result).map(\.date) == novRepeats(9...16))
    }

    @Test func repeatsOfMatchOneSecondAfterSevenDaysAreNotPlanned() {
        let result = plan([gas([atTime(.always, 9, 0, repeats: true)])], now: nov(9, 8, 59, 59))

        #expect(oneShots(result).map(\.date) == novRepeats(9...15))
    }

    // Вікно — 7 календарних днів: через перехід на зимовий час 31.10 09:00 — це 168,5 год після
    // 24.10 09:30, а збіг ще в тижні.
    @Test func repeatWindowIsSevenCalendarDaysAcrossFallBack() {
        let result = plan([gas([atTime(.always, 9, 0, repeats: true)])], now: kyiv(10, 24, 9, 30))

        #expect(oneShots(result).map(\.date) == (25...31).flatMap { [kyiv(10, $0, 9, 10), kyiv(10, $0, 9, 20)] })
    }

    // Через перехід на літній час 7 календарних днів — 167 год: збіг 04.04 09:30 ще в межах 168 год,
    // але вже за межею тижня.
    @Test func repeatWindowIsSevenCalendarDaysAcrossSpringForward() {
        let result = plan([gas([atTime(.always, 9, 30, repeats: true)])], now: kyiv(3, 28, 9, 0))

        let days = [(3, 28), (3, 29), (3, 30), (3, 31), (4, 1), (4, 2), (4, 3)]
        #expect(oneShots(result).map(\.date) == days.flatMap { [kyiv($0.0, $0.1, 9, 40), kyiv($0.0, $0.1, 9, 50)] })
    }

    // 29.03.2026 у Києві 03:00 → 04:00: 03:00 … 03:59 того дня немає — збіг о 04:00 (перший момент
    // після пропуску), повтори о 04:10 і 04:20 з id від 04:00; наступного дня — звичайний час.
    @Test(arguments: [(3, 0), (3, 30), (3, 59)])
    func repeatsOfNonexistentSpringForwardTimeFollowFirstMomentAfter(hour: Int, minute: Int) throws {
        let result = plan([gas([atTime(.always, hour, minute, repeats: true)])], now: kyiv(3, 28, 12, 0))

        let repeats = oneShots(result)
        try #require(repeats.count >= 3)
        #expect(repeats[0].date == utc(3, 29, 1, 10))
        #expect(repeats[1].date == utc(3, 29, 1, 20))
        #expect(repeats[0].id == repeatID(match: utc(3, 29, 1, 0), 1))
        #expect(repeats[1].id == repeatID(match: utc(3, 29, 1, 0), 2))
        #expect(repeats[2].date == kyiv(3, 30, hour, minute).addingTimeInterval(10 * 60))
    }

    // 25.10.2026 у Києві 04:00 → 03:00: 03:30 буває двічі — береться перше входження (00:30 UTC).
    @Test func repeatsOfRepeatedFallBackTimeFollowFirstOccurrence() throws {
        let result = plan([gas([atTime(.always, 3, 30, repeats: true)])], now: kyiv(10, 24, 12, 0))

        let repeats = oneShots(result)
        try #require(repeats.count >= 3)
        #expect(repeats[0].date == utc(10, 25, 0, 40))
        #expect(repeats[1].date == utc(10, 25, 0, 50))
        #expect(repeats[0].id == repeatID(match: utc(10, 25, 0, 30), 1))
        #expect(repeats[2].date == utc(10, 26, 1, 40))
    }

    // Перехід на 30 хв: на острові Лорд-Хау 04.10.2026 годинник переводять з 02:00 на 02:30
    // (UTC+10:30 → UTC+11). 02:15 того дня немає — збіг о 02:30, повтори о 02:40 і 02:50;
    // наступного дня — від 02:15.
    @Test func repeatsOfNonexistentTimeInHalfHourShiftFollowFirstMomentAfter() throws {
        var lordHowe = Calendar(identifier: .gregorian)
        lordHowe.timeZone = try #require(TimeZone(identifier: "Australia/Lord_Howe"))
        func local(_ month: Int, _ day: Int, _ hour: Int, _ minute: Int) -> Date {
            lordHowe.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour, minute: minute))!
        }

        let result = plan([gas([atTime(.always, 2, 15, repeats: true)])], now: local(10, 3, 12, 0), calendar: lordHowe)

        let repeats = oneShots(result)
        try #require(repeats.count >= 3)
        #expect(repeats[0].date == utc(10, 3, 15, 40))
        #expect(repeats[1].date == utc(10, 3, 15, 50))
        #expect(repeats[0].id == repeatID(match: utc(10, 3, 15, 30), 1))
        #expect(repeats[2].date == local(10, 5, 2, 25))
    }

    // Збіг о 09:00 уже минув, застосунок відкрили о 09:05, перемикач не чіпали — лишаються повтори
    // 09:10 і 09:20 з id цього збігу; перше нагадування — запит на понеділок.
    @Test func repeatsOfMatchThatStartedBeforeNowArePlanned() {
        let rule = atTime(.always, 9, 0, on: .monday, repeats: true)

        let result = plan([gas([rule])], now: nov(9, 9, 5))

        #expect(result.map(\.id) == [
            repeatID(match: nov(9, 9, 0), 1), repeatID(match: nov(9, 9, 0), 2),
            weekdayID(2), repeatID(match: nov(16, 9, 0), 1), repeatID(match: nov(16, 9, 0), 2)
        ])
        #expect(result.map(\.date) == [nov(9, 9, 10), nov(9, 9, 20), nov(16, 9, 0), nov(16, 9, 10), nov(16, 9, 20)])
    }

    @Test func matchExactlyAtNowKeepsItsRepeats() {
        let rule = atTime(.always, 9, 0, on: .monday, repeats: true)

        let result = plan([gas([rule])], now: nov(9, 9, 0))

        #expect(result.map(\.date) == [nov(9, 9, 10), nov(9, 9, 20), nov(16, 9, 0), nov(16, 9, 10), nov(16, 9, 20)])
    }

    // Повтори збігу о 09:00 глушить перемикання о 09:00 чи пізніше; перемикання до 09:00 — ні.
    // Повтори наступного збігу (16.11) і повторюваний запит — у будь-якому разі.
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
        #expect(oneShots(result).map(\.date) == today + [nov(16, 9, 10), nov(16, 9, 20)])
        #expect(repeating(result).map(\.id) == [weekdayID(2)])
    }

    @Test func neverToggledSwitchKeepsRepeats() {
        let rule = atTime(.always, 9, 0, on: .monday, repeats: true)

        let result = plan([gas(lastToggledAt: .some(nil), [rule])], now: nov(9, 9, 5))

        #expect(Array(oneShots(result).map(\.date).prefix(2)) == [nov(9, 9, 10), nov(9, 9, 20)])
    }

    // Повтори через північ: збіг учора о 23:50, застосунок відкрили о 00:05, не перемикали —
    // лишається повтор о 00:10 з id учорашнього збігу, далі повтори звичайних збігів.
    @Test func repeatsOfYesterdaysLateMatchCrossMidnight() {
        let rule = atTime(.always, 23, 50, repeats: true)

        let result = plan([gas([rule])], now: nov(10, 0, 5))

        let following = (10...16).flatMap { day in [nov(day + 1, 0, 0), nov(day + 1, 0, 10)] }
        #expect(oneShots(result).map(\.date) == [nov(10, 0, 10)] + following)
        #expect(oneShots(result).first?.id == repeatID(match: nov(9, 23, 50), 2))
        #expect(repeating(result).map(\.date) == [nov(10, 23, 50)])
    }

    // MARK: - Ідентифікатори

    // Перепланування пізніше дає тим самим сповіщенням ті самі id; повторювані запити — ті самі.
    @Test func identifiersSurviveReplanning() {
        let rule = atTime(.always, 9, 0, on: [.monday, .tuesday], repeats: true)
        let switches = [gas([rule])]

        let early = plan(switches, now: nov(9, 8, 0))
        let later = plan(switches, now: nov(9, 9, 5))

        let earlyByDate = Dictionary(uniqueKeysWithValues: oneShots(early).map { ($0.date, $0.id) })
        for reminder in oneShots(later) where reminder.date <= nov(10, 9, 20) {
            #expect(earlyByDate[reminder.date] == reminder.id)
        }
        #expect(Set(repeating(early).map(\.id)) == [weekdayID(2), weekdayID(3)])
        #expect(Set(repeating(later).map(\.id)) == [weekdayID(2), weekdayID(3)])
        #expect(oneShots(later).count == 2 + 2 + 2)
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
        #expect(result.map(\.repeatingClock) == [clock(9, 0, weekday: 2)])
    }

    // Біти маски понад 7 днів ігноруються, як і в рядку правила: 255 — щодня, 128 — жодного дня.
    @Test func extraMaskBitsAreIgnored() {
        let all = plan([gas([atTime(.always, 9, 0, on: ReminderWeekdays(rawValue: 255))])], now: nov(9, 8, 0))
        let none = plan([gas([atTime(.always, 9, 0, on: ReminderWeekdays(rawValue: 128))])], now: nov(9, 8, 0))
        let monday = plan([gas([atTime(.always, 9, 0, on: ReminderWeekdays(rawValue: 128 | 2))])], now: nov(9, 8, 0))

        #expect(all.map(\.id) == [dailyID])
        #expect(none.isEmpty)
        #expect(monday.map(\.id) == [weekdayID(2)])
    }

    // Межі доби: 00:00 і 23:59 — коректний час.
    @Test func midnightIsValid() {
        let result = plan([gas([atTime(.always, 0, 0)])], now: nov(9, 8, 0))

        #expect(result.map(\.repeatingClock) == [clock(0, 0)])
        #expect(result.map(\.date) == [nov(10, 0, 0)])
    }

    @Test func lastMinuteOfDayIsValid() {
        let result = plan([gas([atTime(.always, 23, 59)])], now: nov(9, 8, 0))

        #expect(result.map(\.repeatingClock) == [clock(23, 59)])
        #expect(result.map(\.date) == [nov(9, 23, 59)])
    }

    // MARK: - Зміна правила: збіги, раніші за `editedAt`; «запізнілого правила» немає

    // Правило на 09:00 створили о 12:00 — нагадування через 1 хв немає; перше — завтра о 09:00.
    @Test func ruleEditedAfterTodaysMatchWaitsForNextMatch() {
        let edited = nov(9, 12, 0)
        let rule = atTime(.always, 9, 0, repeats: true, editedAt: edited)

        let result = plan([gas([rule])], now: edited)

        #expect(!result.contains { $0.date == nov(9, 12, 1) })
        #expect(repeating(result).map(\.date) == [nov(10, 9, 0)])
        #expect(oneShots(result).map(\.date) == novRepeats(10...16))
    }

    // Збіг о T < `editedAt` не планується разом з усіма повторами: правило на 09:00 з повтором
    // створили о 09:05 — 09:10 і 09:20 не надсилаються, перше сповіщення — завтра о 09:00.
    @Test func matchBeforeRuleEditIsSkippedWithItsRepeats() {
        let edited = nov(9, 9, 5)
        let rule = atTime(.always, 9, 0, repeats: true, editedAt: edited)

        let result = plan([gas([rule])], now: edited)

        #expect(result.first?.date == nov(10, 9, 0))
        #expect(oneShots(result).map(\.date) == novRepeats(10...16))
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
        #expect(oneShots(result).map(\.date) == today + [nov(16, 9, 10), nov(16, 9, 20)])
        #expect(repeating(result).map(\.id) == [weekdayID(2)])
    }

    // Збіг рівно о `editedAt`, який ще й рівно о `now`: повтори плануються.
    @Test func matchExactlyAtRuleEditAndNowKeepsItsRepeats() {
        let edited = nov(9, 9, 0)
        let rule = atTime(.always, 9, 0, on: .monday, repeats: true, editedAt: edited)

        let result = plan([gas([rule])], now: edited)

        #expect(result.map(\.date) == [nov(9, 9, 10), nov(9, 9, 20), nov(16, 9, 0), nov(16, 9, 10), nov(16, 9, 20)])
    }

    // MARK: - Ліміт 64 (переглянуто 2026-11-19)

    // Спершу всі повторювані перші нагадування «у певний час», далі перші нагадування «через певний час»
    // (гнучкі повтори: і пізніші за чужі повтори), решта місць — повторам за датою: так перше нагадування
    // не пропадає через чужі повтори.
    @Test func limitKeepsAllRepeatingRequestsThenEarliestOneShots() {
        // 5 щоденних правил з повтором (09 … 13 год) — 5 повторюваних запитів і 7 днів × 5 × 2 = 70 повторів;
        // правило на неділю 09:30 без повтору — повторюваний запит з датою 15.11 09:30;
        // «через 30 хв» — 08:20, «через 6 днів» — 15.11 07:50. Разом 6 повторюваних, 2 перші разові й 70 повторів.
        let daily = (0..<5).map { atTime(.always, 9 + $0, 0, repeats: true, id: fixedUUID(10 + $0)) }
        let sunday = atTime(.always, 9, 30, on: .sunday, id: fixedUUID(20))
        let rules = [afterDuration(.on, 30, .minutes, id: fixedUUID(1)), afterDuration(.always, 6, .days, id: fixedUUID(2))]
            + daily + [sunday]
        let switchItem = gas(isOn: true, lastToggledAt: .some(nov(9, 7, 50)), rules)

        let result = plan([switchItem], now: nov(9, 8, 0))

        let repeatingDates = (9...13).map { nov(9, $0, 0) } + [nov(15, 9, 30)]
        let repeatDates = (9...15).flatMap { day in (9...13).flatMap { hour in [nov(day, hour, 10), nov(day, hour, 20)] } }
        // Перед гнучкими повторами лишалися 58 найраніших разових — і «через 6 днів» (15.11 07:50) випадало.
        let keptRepeats = Array(repeatDates.sorted().prefix(56))
        let oneShotDates = ([nov(9, 8, 20), nov(15, 7, 50)] + keptRepeats).sorted()
        #expect(result.count == 64)
        #expect(repeating(result).map(\.date) == repeatingDates.sorted())
        #expect(result.contains { $0.id.hasSuffix(".weekday1") }, "Запит на неділю лишається, хоч він пізніший за 64-те місце")
        #expect(oneShots(result).map(\.date) == oneShotDates)
        #expect(keptRepeats.last == nov(14, 11, 20))
        #expect(oneShots(result).last?.date == nov(15, 7, 50), "Перше нагадування «через 6 днів» витіснено повторами")
        #expect(oneShots(result).first?.body == "Увімкнено вже 30 хв")
    }

    // Повторюваних запитів більше за 64 — лишаються 64 найраніші за датою, разовим місць немає.
    @Test func moreThanSixtyFourRepeatingRequestsKeepEarliestByDate() {
        // 11 правил на пн–сб (09 … 19 год), з повтором: 66 повторюваних запитів; «через 30 хв» — 08:20.
        let sixDays: ReminderWeekdays = [.monday, .tuesday, .wednesday, .thursday, .friday, .saturday]
        let atTimeRules = (0..<11).map { atTime(.always, 9 + $0, 0, on: sixDays, repeats: true, id: fixedUUID(10 + $0)) }
        let rules = [afterDuration(.on, 30, .minutes, id: fixedUUID(1))] + atTimeRules
        let switchItem = gas(isOn: true, lastToggledAt: .some(nov(9, 7, 50)), rules)

        let result = plan([switchItem], now: nov(9, 8, 0))

        let all = (9...14).flatMap { day in (9...19).map { nov(day, $0, 0) } }.sorted()
        #expect(all.count == 66)
        #expect(result.count == 64)
        #expect(oneShots(result).isEmpty)
        #expect(result.map(\.date) == Array(all.prefix(64)))
        #expect(result.last?.date == nov(14, 17, 0))
    }
}
