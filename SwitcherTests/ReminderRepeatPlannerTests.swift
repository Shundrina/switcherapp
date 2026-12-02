import Foundation
import Testing
@testable import Switcher

// Гнучкі повтори (беклог «Гнучкі повтори», погоджено 2026-11-19).
//
// Знімок правила `ReminderRuleSnapshot` отримує поля (і параметри ініціалізатора між `repeats:` і `editedAt:`,
// зі значеннями за замовчуванням — як у моделі):
// - `repeatCount: Int = 2` — скільки повторів після першого нагадування;
// - `repeatsUntilToggled: Bool = false` — «Поки не перемкну»: повтори без кінця (кількість не важить);
// - `repeatIntervalAmount: Int = 10` і `repeatIntervalUnit: ReminderRepeatUnit = .minutes` (хв / год).
// `repeats` лишається вмикачем «Повторювати».
//
// «Через певний час»: перше нагадування (id `.0`) і повтори k = 1…repeatCount через k × інтервал після
// першого (id `.k`); текст — прожитий час із додатковими хвилинами (для інтервалу в годинах — k × 60 хв);
// запізніле правило — як в етапі 1. «Поки не перемкну» — найближчі майбутні повтори, скільки влазить
// у ліміт 64 (поповнюються при кожному плануванні).
//
// «У певний час»: повтори збігу T — T + k × інтервал, лише строго раніші за наступний збіг того ж правила;
// гасяться перемиканням о T чи пізніше; збіг до `editedAt` пропускається; повтори минулого збігу, що ще
// після `now`, плануються (для «поки не перемкну» — збіги до 7 днів назад). id — `.<секунди T>.<k>`.
//
// Невалідні значення (кількість поза 1…30 без «поки не перемкну», інтервал поза 1…120 — і для хв, і для год) —
// повторів немає, перше нагадування лишається.
//
// Ліміт 64: (1) повторювані перші нагадування «у певний час», (2) решта перших нагадувань,
// (3) скінченні повтори, (4) повтори «поки не перемкну»; у межах групи — найраніші. Результат — за датою.
//
// Листопад 2026: 9 — понеділок … 15 — неділя, 16 — понеділок. Київ: 29.03 03:00 → 04:00, 25.10 04:00 → 03:00.

private func fixedUUID(_ number: Int) -> UUID {
    UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", number))!
}

/// Мить за київським годинником, 2026 рік.
private func kyiv(_ month: Int, _ day: Int, _ hour: Int, _ minute: Int, _ second: Int = 0) -> Date {
    TestClock.calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour, minute: minute,
                                                 second: second))!
}

/// Мить листопада 2026 за Києвом.
private func nov(_ day: Int, _ hour: Int, _ minute: Int, _ second: Int = 0) -> Date {
    kyiv(11, day, hour, minute, second)
}

private func minutes(_ count: Int) -> TimeInterval { Double(count) * 60 }
private func hours(_ count: Int) -> TimeInterval { Double(count) * 3600 }

private func repeating(_ plan: [PlannedReminder]) -> [PlannedReminder] {
    plan.filter { $0.repeatingClock != nil }
}

private func oneShots(_ plan: [PlannedReminder]) -> [PlannedReminder] {
    plan.filter { $0.repeatingClock == nil }
}

private var flame: SwitchIcon { SwitchIcon(rawValue: "🔥")! }

// MARK: - «Через певний час»

@MainActor
struct ReminderRepeatAfterDurationPlannerTests {
    let calendar = TestClock.calendar
    let gasID = fixedUUID(100)
    /// Останнє перемикання газу: 11 листопада, 08:00.
    let toggledAt = nov(11, 8, 0)

    /// Правило «через певний час», змінене давно; за замовчуванням — «коли увімкнено», 30 хв, з повтором.
    private func rule(_ condition: ReminderCondition = .on, _ amount: Int = 30, _ unit: ReminderUnit = .minutes,
                      repeats: Bool = true, count: Int = 2, untilToggled: Bool = false,
                      every interval: Int = 10, _ intervalUnit: ReminderRepeatUnit = .minutes,
                      id: UUID = fixedUUID(1), editedAt: Date = .distantPast) -> ReminderRuleSnapshot {
        ReminderRuleSnapshot(id: id, condition: condition, amount: amount, unit: unit, repeats: repeats,
                             repeatCount: count, repeatsUntilToggled: untilToggled,
                             repeatIntervalAmount: interval, repeatIntervalUnit: intervalUnit, editedAt: editedAt)
    }

    private func gas(isOn: Bool = true, _ rules: [ReminderRuleSnapshot]) -> ReminderSwitchSnapshot {
        ReminderSwitchSnapshot(id: gasID, name: "Газ горить", icon: flame, isOn: isOn,
                               createdAt: nov(1, 9, 0), lastToggledAt: toggledAt, rules: rules)
    }

    private func plan(_ switches: [ReminderSwitchSnapshot], now: Date) -> [PlannedReminder] {
        ReminderPlanner.plan(for: switches, now: now, calendar: calendar).sorted { ($0.date, $0.id) < ($1.date, $1.id) }
    }

    private func id(_ index: Int, rule: UUID = fixedUUID(1)) -> String {
        "reminder.\(gasID.uuidString).\(rule.uuidString).\(index)"
    }

    // MARK: Кількість і інтервал

    @Test func fiveRepeatsEveryFifteenMinutes() {
        let result = plan([gas([rule(count: 5, every: 15)])], now: nov(11, 8, 5))

        #expect(result.map(\.date) == [nov(11, 8, 30), nov(11, 8, 45), nov(11, 9, 0), nov(11, 9, 15),
                                       nov(11, 9, 30), nov(11, 9, 45)])
        #expect(result.map(\.body) == [
            "Увімкнено вже 30 хв", "Увімкнено вже 45 хв", "Увімкнено вже 1 год", "Увімкнено вже 1 год 15 хв",
            "Увімкнено вже 1 год 30 хв", "Увімкнено вже 1 год 45 хв"
        ])
        #expect(result.map(\.id) == (0...5).map { id($0) })
        #expect(result.allSatisfy { $0.title == "🔥 Газ горить" })
        #expect(result.allSatisfy { $0.payload == ReminderPayload(switchID: gasID, wasOn: true) })
    }

    @Test func singleRepeat() {
        let result = plan([gas([rule(count: 1, every: 10)])], now: nov(11, 8, 5))

        #expect(result.map(\.date) == [nov(11, 8, 30), nov(11, 8, 40)])
        #expect(result.map(\.id) == [id(0), id(1)])
        #expect(result.map(\.body) == ["Увімкнено вже 30 хв", "Увімкнено вже 40 хв"])
    }

    @Test func thirtyRepeatsEveryMinute() {
        let result = plan([gas([rule(count: 30, every: 1)])], now: nov(11, 8, 5))

        #expect(result.map(\.date) == (0...30).map { nov(11, 8, 30).addingTimeInterval(minutes($0)) })
        #expect(result.map(\.id) == (0...30).map { id($0) })
        #expect(result.last?.body == "Увімкнено вже 1 год")
    }

    // Інтервал у годинах: прожитий час росте на години.
    @Test func hourlyRepeatsOfHoursRule() {
        let result = plan([gas(isOn: false, [rule(.off, 2, .hours, count: 3, every: 1, .hours)])], now: nov(11, 8, 5))

        #expect(result.map(\.date) == [nov(11, 10, 0), nov(11, 11, 0), nov(11, 12, 0), nov(11, 13, 0)])
        #expect(result.map(\.body) == ["Вимкнено вже 2 год", "Вимкнено вже 3 год", "Вимкнено вже 4 год", "Вимкнено вже 5 год"])
    }

    @Test func repeatsEveryTwoHoursOfMinutesRule() {
        let result = plan([gas([rule(count: 2, every: 2, .hours)])], now: nov(11, 8, 5))

        #expect(result.map(\.date) == [nov(11, 8, 30), nov(11, 10, 30), nov(11, 12, 30)])
        #expect(result.map(\.body) == ["Увімкнено вже 30 хв", "Увімкнено вже 2 год 30 хв", "Увімкнено вже 4 год 30 хв"])
    }

    // Для днів повтор не змінює тексту.
    @Test func repeatsOfDaysRuleKeepDays() {
        let result = plan([gas([rule(.always, 3, .days, count: 2, every: 3, .hours)])], now: nov(11, 9, 0))

        #expect(result.map(\.date) == [nov(14, 8, 0), nov(14, 11, 0), nov(14, 14, 0)])
        #expect(result.map(\.body) == Array(repeating: "Не перемикали вже 3 дні", count: 3))
    }

    // Найбільший інтервал (120) — ще дозволено, і для хвилин, і для годин.
    @Test func largestIntervalInMinutes() {
        let result = plan([gas([rule(count: 2, every: 120)])], now: nov(11, 8, 5))

        #expect(result.map(\.date) == [nov(11, 8, 30), nov(11, 10, 30), nov(11, 12, 30)])
        #expect(result.map(\.body) == ["Увімкнено вже 30 хв", "Увімкнено вже 2 год 30 хв", "Увімкнено вже 4 год 30 хв"])
    }

    @Test func largestIntervalInHours() {
        let result = plan([gas([rule(count: 1, every: 120, .hours)])], now: nov(11, 8, 5))

        #expect(result.map(\.date) == [nov(11, 8, 30), nov(16, 8, 30)])
        #expect(result.last?.body == "Увімкнено вже 120 год 30 хв")
    }

    // Запізніле правило: повтори — від нагадування через 1 хв після зміни, текст — фактичний прожитий час.
    @Test func lateRuleRepeatsWithItsIntervalFromMinuteAfterEdit() {
        let edited = nov(11, 10, 0)
        let result = plan([gas([rule(.on, 1, .hours, count: 3, every: 20, editedAt: edited)])], now: edited)

        #expect(result.map(\.date) == [nov(11, 10, 1), nov(11, 10, 21), nov(11, 10, 41), nov(11, 11, 1)])
        #expect(result.map(\.body) == [
            "Увімкнено вже 2 год 1 хв", "Увімкнено вже 2 год 21 хв", "Увімкнено вже 2 год 41 хв", "Увімкнено вже 3 год 1 хв"
        ])
        #expect(result.map(\.id) == (0...3).map { id($0) })
    }

    // Минулі повтори відкидаються, решта зберігає свої id.
    @Test func pastRepeatsAreSkippedAndOthersKeepTheirIdentifiers() {
        let result = plan([gas([rule(count: 5, every: 15)])], now: nov(11, 9, 10))

        #expect(result.map(\.date) == [nov(11, 9, 15), nov(11, 9, 30), nov(11, 9, 45)])
        #expect(result.map(\.id) == [id(3), id(4), id(5)])
    }

    // «Повторювати» вимкнено — налаштування повторів не важать.
    @Test func repeatsOffIgnoresRepeatSettings() {
        let counted = plan([gas([rule(repeats: false, count: 5, every: 1)])], now: nov(11, 8, 5))
        let endless = plan([gas([rule(repeats: false, untilToggled: true, every: 1)])], now: nov(11, 8, 5))

        #expect(counted.map(\.id) == [id(0)])
        #expect(endless.map(\.id) == [id(0)])
    }

    // MARK: Межі значень

    nonisolated static let validBoundaries: [(Int, Int, ReminderRepeatUnit)] = [
        (1, 1, .minutes), (30, 1, .minutes), (1, 120, .minutes), (30, 120, .minutes), (1, 1, .hours), (1, 120, .hours),
        (30, 120, .hours)
    ]

    @Test(arguments: validBoundaries)
    func boundaryValuesArePlanned(count: Int, interval: Int, intervalUnit: ReminderRepeatUnit) {
        let result = plan([gas([rule(count: count, every: interval, intervalUnit)])], now: nov(11, 8, 5))

        let step = intervalUnit == .minutes ? minutes(interval) : hours(interval)
        #expect(result.count == count + 1)
        #expect(result.last?.date == nov(11, 8, 30).addingTimeInterval(Double(count) * step))
    }

    nonisolated static let invalidValues: [(Int, Int, ReminderRepeatUnit)] = [
        (0, 10, .minutes), (-1, 10, .minutes), (31, 10, .minutes), (Int.max, 10, .minutes), (Int.min, 10, .minutes),
        (2, 0, .minutes), (2, -5, .minutes), (2, 121, .minutes), (2, 999, .minutes), (2, Int.max, .minutes),
        (2, Int.min, .minutes),
        (2, 0, .hours), (2, 121, .hours), (2, 999, .hours), (2, Int.max, .hours)
    ]

    // Невалідна кількість чи інтервал (перший недозволений інтервал — 121, і для хв, і для год) — без повторів і без падіння; перше нагадування лишається.
    @Test(arguments: invalidValues)
    func invalidRepeatSettingsKeepOnlyFirstReminder(count: Int, interval: Int, intervalUnit: ReminderRepeatUnit) {
        let result = plan([gas([rule(count: count, every: interval, intervalUnit)])], now: nov(11, 8, 5))

        #expect(result.map(\.id) == [id(0)])
        #expect(result.map(\.date) == [nov(11, 8, 30)])
    }

    @Test(arguments: [(0, ReminderRepeatUnit.minutes), (121, .minutes), (999, .minutes), (-1, .hours), (121, .hours),
                      (999, .hours), (Int.max, .hours)])
    func untilToggledWithInvalidIntervalKeepsOnlyFirstReminder(interval: Int, intervalUnit: ReminderRepeatUnit) {
        let result = plan([gas([rule(untilToggled: true, every: interval, intervalUnit)])], now: nov(11, 8, 5))

        #expect(result.map(\.id) == [id(0)])
    }

    @Test func invalidRuleDoesNotAffectOtherRules() {
        let rules = [rule(count: 31, id: fixedUUID(1)), rule(count: 1, every: 5, id: fixedUUID(2))]

        let result = plan([gas(rules)], now: nov(11, 8, 5))

        #expect(result.map(\.id) == [id(0, rule: fixedUUID(1)), id(0, rule: fixedUUID(2)), id(1, rule: fixedUUID(2))])
    }

    // MARK: «Поки не перемкну»

    // Без кінця: заповнює ліміт 64 — перше нагадування й 63 повтори.
    @Test func untilToggledFillsTheLimit() {
        let result = plan([gas([rule(untilToggled: true, every: 10)])], now: nov(11, 8, 5))

        #expect(result.count == 64)
        #expect(result.map(\.date) == (0..<64).map { nov(11, 8, 30).addingTimeInterval(minutes(10 * $0)) })
        #expect(result.map(\.id) == (0..<64).map { id($0) })
        #expect(result.last?.body == "Увімкнено вже 11 год")
    }

    // Кількість для «поки не перемкну» не важить.
    @Test func untilToggledIgnoresRepeatCount() {
        let result = plan([gas([rule(count: 1, untilToggled: true, every: 10)])], now: nov(11, 8, 5))

        #expect(result.count == 64)
    }

    // Відкрили застосунок пізніше — знову 64 найближчі, з тими самими id, що й раніше.
    @Test func untilToggledRefillsWithUpcomingRepeats() {
        let result = plan([gas([rule(untilToggled: true, every: 10)])], now: nov(11, 11, 5))

        #expect(result.count == 64)
        #expect(result.map(\.date) == (16..<80).map { nov(11, 8, 30).addingTimeInterval(minutes(10 * $0)) })
        #expect(result.map(\.id) == (16..<80).map { id($0) })
        #expect(result.first?.body == "Увімкнено вже 3 год 10 хв")
    }

    // Повтор рівно о `now` відкидається, як і решта дат ≤ now.
    @Test func untilToggledSkipsRepeatExactlyAtNow() {
        let result = plan([gas([rule(untilToggled: true, every: 10)])], now: nov(11, 11, 10))

        #expect(result.first?.id == id(17))
        #expect(result.first?.date == nov(11, 11, 20))
        #expect(result.count == 64)
    }

    @Test func untilToggledEveryTwoHours() {
        let result = plan([gas(isOn: false, [rule(.off, 2, .hours, untilToggled: true, every: 2, .hours)])], now: nov(11, 8, 5))

        #expect(result.count == 64)
        #expect(Array(result.map(\.date).prefix(3)) == [nov(11, 10, 0), nov(11, 12, 0), nov(11, 14, 0)])
        #expect(Array(result.map(\.body).prefix(3)) == ["Вимкнено вже 2 год", "Вимкнено вже 4 год", "Вимкнено вже 6 год"])
    }

    @Test func lateUntilToggledRuleRepeatsFromMinuteAfterEdit() {
        let edited = nov(11, 10, 0)
        let result = plan([gas([rule(.on, 1, .hours, untilToggled: true, every: 10, editedAt: edited)])], now: edited)

        #expect(result.count == 64)
        #expect(Array(result.map(\.date).prefix(3)) == [nov(11, 10, 1), nov(11, 10, 11), nov(11, 10, 21)])
        #expect(Array(result.map(\.body).prefix(3)) == [
            "Увімкнено вже 2 год 1 хв", "Увімкнено вже 2 год 11 хв", "Увімкнено вже 2 год 21 хв"
        ])
    }

    @Test func untilToggledStillRespectsCondition() {
        #expect(plan([gas(isOn: false, [rule(.on, untilToggled: true)])], now: nov(11, 8, 5)).isEmpty)
    }
}

// MARK: - «У певний час»

@MainActor
struct ReminderRepeatAtTimePlannerTests {
    let calendar = TestClock.calendar
    let gasID = fixedUUID(100)
    let ruleID = fixedUUID(1)
    /// Давнє перемикання: повторів жодного збігу не глушить.
    let longAgo = kyiv(1, 1, 9, 0)

    private func atTime(_ condition: ReminderCondition = .always, _ hour: Int = 9, _ minute: Int = 0,
                        on weekdays: ReminderWeekdays = .all, repeats: Bool = true, count: Int = 2,
                        untilToggled: Bool = false, every interval: Int = 10,
                        _ intervalUnit: ReminderRepeatUnit = .minutes,
                        id: UUID = fixedUUID(1), editedAt: Date = .distantPast) -> ReminderRuleSnapshot {
        ReminderRuleSnapshot(id: id, kind: .atTime, condition: condition, hour: hour, minute: minute,
                             weekdays: weekdays, repeats: repeats, repeatCount: count,
                             repeatsUntilToggled: untilToggled, repeatIntervalAmount: interval,
                             repeatIntervalUnit: intervalUnit, editedAt: editedAt)
    }

    private func gas(lastToggledAt: Date? = nil, _ rules: [ReminderRuleSnapshot]) -> ReminderSwitchSnapshot {
        ReminderSwitchSnapshot(id: gasID, name: "Газ горить", icon: flame, isOn: true,
                               createdAt: kyiv(1, 1, 8, 0), lastToggledAt: lastToggledAt ?? longAgo, rules: rules)
    }

    private func plan(_ switches: [ReminderSwitchSnapshot], now: Date) -> [PlannedReminder] {
        ReminderPlanner.plan(for: switches, now: now, calendar: calendar).sorted { ($0.date, $0.id) < ($1.date, $1.id) }
    }

    private var idPrefix: String { "reminder.\(gasID.uuidString).\(ruleID.uuidString)" }
    private func weekdayID(_ calendarWeekday: Int) -> String { "\(idPrefix).weekday\(calendarWeekday)" }
    private var dailyID: String { "\(idPrefix).daily" }
    private func repeatID(match: Date, _ index: Int) -> String {
        "\(idPrefix).\(Int(match.timeIntervalSince1970)).\(index)"
    }

    // MARK: Кількість і інтервал

    @Test func fiveRepeatsEveryFifteenMinutes() {
        let result = plan([gas([atTime(on: .monday, count: 5, every: 15)])], now: nov(9, 8, 0))

        #expect(result.map(\.id) == [weekdayID(2)] + (1...5).map { repeatID(match: nov(9, 9, 0), $0) })
        #expect(result.map(\.date) == [nov(9, 9, 0), nov(9, 9, 15), nov(9, 9, 30), nov(9, 9, 45), nov(9, 10, 0), nov(9, 10, 15)])
        #expect(result.allSatisfy { $0.body == "Зараз увімкнено" })
    }

    @Test func hourlyRepeatsOfDailyRule() {
        let result = plan([gas([atTime(count: 3, every: 1, .hours)])], now: nov(9, 8, 0))

        #expect(repeating(result).map(\.id) == [dailyID])
        #expect(oneShots(result).map(\.date) == (9...15).flatMap { day in [10, 11, 12].map { nov(day, $0, 0) } })
        #expect(Array(oneShots(result).map(\.id).prefix(3)) == (1...3).map { repeatID(match: nov(9, 9, 0), $0) })
    }

    // MARK: Межа наступного збігу

    // Повтор рівно о наступному збігу не планується: далі нагадує вже він.
    @Test func repeatAtNextMatchIsDropped() {
        let result = plan([gas([atTime(count: 2, every: 12, .hours)])], now: nov(9, 8, 0))

        #expect(oneShots(result).map(\.date) == (9...15).map { nov($0, 21, 0) })
        #expect(oneShots(result).map(\.id) == (9...15).map { repeatID(match: nov($0, 9, 0), 1) })
    }

    // Повтор може перейти через північ, але не далі наступного збігу (зокрема й збігу поза тижнем):
    // кожні 16 год — перший повтор о 01:00 наступної доби, другий (17:00) уже після наступного збігу.
    @Test func repeatsCrossMidnightButStopBeforeNextMatch() {
        let result = plan([gas([atTime(count: 3, every: 16, .hours)])], now: nov(9, 8, 0))

        #expect(oneShots(result).map(\.date) == (10...16).map { nov($0, 1, 0) })
        #expect(oneShots(result).map(\.id) == (9...15).map { repeatID(match: nov($0, 9, 0), 1) })
    }

    // Наступний збіг — того самого правила, а не наступна доба: у понеділок повтори до вівторка 09:00,
    // у вівторок — усі 30 (наступний збіг аж у понеділок).
    @Test func nextMatchIsOfTheSameRule() {
        let result = plan([gas([atTime(on: [.monday, .tuesday], count: 30, every: 1, .hours)])], now: nov(9, 8, 0))

        let monday = nov(9, 9, 0)
        let tuesday = nov(10, 9, 0)
        #expect(repeating(result).map(\.id) == [weekdayID(2), weekdayID(3)])
        #expect(oneShots(result).map(\.id) == (1...23).map { repeatID(match: monday, $0) }
            + (1...30).map { repeatID(match: tuesday, $0) })
        #expect(oneShots(result).map(\.date) == (1...23).map { monday.addingTimeInterval(hours($0)) }
            + (1...30).map { tuesday.addingTimeInterval(hours($0)) })
    }

    // Перехід на зимовий час: між збігами 24.10 09:00 і 25.10 09:00 — 25 год, тож щогодинних повторів 24.
    @Test func nextMatchBoundaryAcrossFallBack() {
        let result = plan([gas([atTime(untilToggled: true, every: 1, .hours)])], now: kyiv(10, 24, 8, 0))

        let match = kyiv(10, 24, 9, 0)
        let repeats = oneShots(result)
        #expect(Array(repeats.map(\.id).prefix(24)) == (1...24).map { repeatID(match: match, $0) })
        #expect(Array(repeats.map(\.date).prefix(24)) == (1...24).map { match.addingTimeInterval(hours($0)) })
        #expect(repeats.dropFirst(24).first?.id == repeatID(match: kyiv(10, 25, 9, 0), 1))
        #expect(repeats.dropFirst(24).first?.date == kyiv(10, 25, 10, 0))
    }

    // Перехід на літній час: між збігами 28.03 09:00 і 29.03 09:00 — 23 год, тож щогодинних повторів 22.
    @Test func nextMatchBoundaryAcrossSpringForward() {
        let result = plan([gas([atTime(untilToggled: true, every: 1, .hours)])], now: kyiv(3, 28, 8, 0))

        let match = kyiv(3, 28, 9, 0)
        let repeats = oneShots(result)
        #expect(Array(repeats.map(\.id).prefix(22)) == (1...22).map { repeatID(match: match, $0) })
        #expect(repeats.dropFirst(22).first?.id == repeatID(match: kyiv(3, 29, 9, 0), 1))
        #expect(repeats.dropFirst(22).first?.date == kyiv(3, 29, 10, 0))
    }

    // Найбільший інтервал (120 год) ще дозволено: збіг у понеділок 09:00 — повтор у суботу 09:00.
    @Test func largestIntervalInHours() {
        let result = plan([gas([atTime(on: .monday, count: 1, every: 120, .hours)])], now: nov(9, 8, 0))

        #expect(oneShots(result).map(\.date) == [nov(14, 9, 0)])
        #expect(oneShots(result).map(\.id) == [repeatID(match: nov(9, 9, 0), 1)])
    }

    // MARK: Повтори минулого збігу

    // Збіг о 09:00 минув, застосунок відкрили о 12:30 — повтори о 13:00 і 15:00 ще плануються.
    @Test func finiteRepeatsOfEarlierMatchStillAheadArePlanned() {
        let result = plan([gas([atTime(count: 3, every: 2, .hours)])], now: nov(9, 12, 30))

        let today = [nov(9, 13, 0), nov(9, 15, 0)]
        #expect(oneShots(result).map(\.date) == today + (10...16).flatMap { day in [11, 13, 15].map { nov(day, $0, 0) } })
        #expect(Array(oneShots(result).map(\.id).prefix(2)) == [repeatID(match: nov(9, 9, 0), 2), repeatID(match: nov(9, 9, 0), 3)])
    }

    @Test(arguments: [(nov(9, 8, 59), true), (nov(9, 9, 0), false), (nov(9, 12, 0), false)])
    func toggleAtOrAfterMatchSilencesItsLaterRepeats(toggledAt: Date, kept: Bool) {
        let result = plan([gas(lastToggledAt: toggledAt, [atTime(count: 3, every: 2, .hours)])], now: nov(9, 12, 30))

        #expect(oneShots(result).first?.date == (kept ? nov(9, 13, 0) : nov(10, 11, 0)))
    }

    @Test func matchBeforeRuleEditIsSkippedWithItsLaterRepeats() {
        let result = plan([gas([atTime(count: 3, every: 2, .hours, editedAt: nov(9, 9, 30))])], now: nov(9, 12, 30))

        #expect(oneShots(result).first?.date == nov(10, 11, 0))
    }

    // MARK: «Поки не перемкну»

    // Щодня о 09:00, щогодини: повтори кожного збігу до наступного; разом — ліміт 64.
    @Test func untilToggledRepeatsUntilNextMatch() {
        let result = plan([gas([atTime(untilToggled: true, every: 1, .hours)])], now: nov(9, 8, 0))

        var expected: [Date] = []
        var moment = nov(9, 10, 0)
        while expected.count < 63 {
            if calendar.component(.hour, from: moment) != 9 { expected.append(moment) }
            moment = moment.addingTimeInterval(hours(1))
        }
        #expect(result.count == 64)
        #expect(repeating(result).map(\.id) == [dailyID])
        #expect(oneShots(result).map(\.date) == expected)
        #expect(Array(oneShots(result).map(\.id).prefix(24)) == (1...23).map { repeatID(match: nov(9, 9, 0), $0) }
            + [repeatID(match: nov(10, 9, 0), 1)])
    }

    // Збіг у понеділок, застосунок відкрили в середу, не перемикали — повтори ще йдуть.
    @Test func untilToggledContinuesRepeatsOfPastMatch() {
        let result = plan([gas([atTime(on: .monday, untilToggled: true, every: 1, .hours)])], now: nov(11, 12, 30))

        #expect(result.count == 64)
        #expect(repeating(result).map(\.id) == [weekdayID(2)])
        #expect(repeating(result).map(\.date) == [nov(16, 9, 0)])
        #expect(oneShots(result).map(\.date) == (0..<63).map { nov(11, 13, 0).addingTimeInterval(hours($0)) })
        #expect(oneShots(result).first?.id == repeatID(match: nov(9, 9, 0), 52))
    }

    // Збіг 6,5 доби тому ще враховується; його повтори — до наступного збігу (16.11 09:00).
    @Test func untilToggledLooksBackUpToSevenDays() {
        let result = plan([gas([atTime(on: .monday, untilToggled: true, every: 1, .hours)])], now: nov(15, 20, 0))

        let repeats = oneShots(result)
        #expect(Array(repeats.map(\.date).prefix(12)) == (0..<12).map { nov(15, 21, 0).addingTimeInterval(hours($0)) })
        #expect(repeats.first?.id == repeatID(match: nov(9, 9, 0), 156))
        #expect(repeats.dropFirst(12).first?.id == repeatID(match: nov(16, 9, 0), 1))
        #expect(!repeats.contains { $0.date == nov(16, 9, 0) })
    }

    @Test(arguments: [(nov(9, 8, 59), true), (nov(9, 9, 0), false), (nov(9, 9, 30), false)])
    func untilToggledIsSilencedByToggleAtOrAfterMatch(toggledAt: Date, kept: Bool) {
        let rule = atTime(on: .monday, untilToggled: true, every: 1, .hours)

        let result = plan([gas(lastToggledAt: toggledAt, [rule])], now: nov(11, 12, 30))

        #expect(oneShots(result).first?.date == (kept ? nov(11, 13, 0) : nov(16, 10, 0)))
    }

    @Test func untilToggledSkipsMatchBeforeRuleEdit() {
        let rule = atTime(on: .monday, untilToggled: true, every: 1, .hours, editedAt: nov(9, 9, 30))

        let result = plan([gas([rule])], now: nov(11, 12, 30))

        #expect(oneShots(result).first?.date == nov(16, 10, 0))
    }

    @Test func untilToggledIgnoresRepeatCount() {
        let result = plan([gas([atTime(on: .monday, count: 1, untilToggled: true, every: 1, .hours)])], now: nov(9, 8, 0))

        #expect(oneShots(result).count == 63)
    }

    // MARK: Невалідні значення

    @Test(arguments: [(0, false, 10), (31, false, 10), (-1, false, 10), (2, false, 0), (2, false, 121),
                      (2, false, 999), (2, true, 0), (2, true, 121), (2, true, 999)])
    func invalidRepeatSettingsKeepOnlyFirstReminder(count: Int, untilToggled: Bool, interval: Int) {
        let rule = atTime(on: .monday, count: count, untilToggled: untilToggled, every: interval)

        let result = plan([gas([rule])], now: nov(9, 8, 0))

        #expect(result.map(\.id) == [weekdayID(2)])
    }

    // Інтервал 121 год — так само невалідний: повторів немає.
    @Test(arguments: [false, true])
    func intervalAboveLimitInHoursKeepsOnlyFirstReminder(untilToggled: Bool) {
        let rule = atTime(on: .monday, count: 1, untilToggled: untilToggled, every: 121, .hours)

        let result = plan([gas([rule])], now: nov(9, 8, 0))

        #expect(result.map(\.id) == [weekdayID(2)])
    }
}

// MARK: - Ліміт 64

@MainActor
struct ReminderRepeatLimitTests {
    let calendar = TestClock.calendar
    let gasID = fixedUUID(100)
    let toggledAt = nov(11, 8, 0)

    private func afterDuration(_ condition: ReminderCondition, _ amount: Int, _ unit: ReminderUnit,
                               repeats: Bool = true, count: Int = 2, untilToggled: Bool = false,
                               every interval: Int = 10, _ intervalUnit: ReminderRepeatUnit = .minutes,
                               id: UUID) -> ReminderRuleSnapshot {
        ReminderRuleSnapshot(id: id, condition: condition, amount: amount, unit: unit, repeats: repeats,
                             repeatCount: count, repeatsUntilToggled: untilToggled,
                             repeatIntervalAmount: interval, repeatIntervalUnit: intervalUnit, editedAt: .distantPast)
    }

    private func gas(_ rules: [ReminderRuleSnapshot]) -> ReminderSwitchSnapshot {
        ReminderSwitchSnapshot(id: gasID, name: "Газ горить", icon: flame, isOn: true,
                               createdAt: nov(1, 9, 0), lastToggledAt: toggledAt, rules: rules)
    }

    private func id(rule: UUID, _ index: Int) -> String {
        "reminder.\(gasID.uuidString).\(rule.uuidString).\(index)"
    }

    // Перші нагадування важливіші за скінченні повтори: 31 нагадування правила з 30 повторами
    // й 40 правил без повтору — лишаються всі 41 перших і 23 найраніші повтори.
    @Test func firstRemindersOutrankFiniteRepeats() {
        let busy = fixedUUID(1)
        let plain = (0..<40).map { fixedUUID(1_000 + $0) }
        let rules = [afterDuration(.on, 30, .minutes, count: 30, every: 1, id: busy)]
            + plain.enumerated().map { afterDuration(.on, $0.offset + 2, .hours, repeats: false, id: $0.element) }

        let result = ReminderPlanner.plan(for: [gas(rules)], now: toggledAt, calendar: calendar)

        let expected = Set([id(rule: busy, 0)] + (1...23).map { id(rule: busy, $0) } + plain.map { id(rule: $0, 0) })
        #expect(result.count == 64)
        #expect(Set(result.map(\.id)) == expected)
    }

    // Скінченні повтори важливіші за «поки не перемкну»: повтори без кінця займають лише місця,
    // що лишилися, — найраніші.
    @Test func finiteRepeatsOutrankUntilToggledRepeats() {
        let endless = fixedUUID(1)
        let finite = fixedUUID(2)
        let rules = [
            afterDuration(.on, 30, .minutes, untilToggled: true, every: 1, id: endless),
            afterDuration(.on, 10, .hours, count: 30, every: 10, id: finite)
        ]

        let result = ReminderPlanner.plan(for: [gas(rules)], now: toggledAt, calendar: calendar)

        let expected = Set((0...30).map { id(rule: finite, $0) } + (0...32).map { id(rule: endless, $0) })
        #expect(result.count == 64)
        #expect(Set(result.map(\.id)) == expected)
        #expect(zip(result, result.dropFirst()).allSatisfy { $0.date <= $1.date }, "Результат не відсортовано за датою")
    }

    // Повтори «поки не перемкну» правила «у певний час» — найменш важливі: поступаються першим
    // нагадуванням і скінченним повторам «через певний час», навіть пізнішим.
    @Test func atTimeUntilToggledRepeatsComeLast() {
        let atTimeID = fixedUUID(10)
        let sixDaysID = fixedUUID(2)
        let threeDaysID = fixedUUID(3)
        let atTimeRule = ReminderRuleSnapshot(id: atTimeID, kind: .atTime, condition: .always, hour: 9, minute: 0,
                                              weekdays: .all, repeats: true, repeatCount: 2, repeatsUntilToggled: true,
                                              repeatIntervalAmount: 1, repeatIntervalUnit: .minutes, editedAt: .distantPast)
        let rules = [
            atTimeRule,
            afterDuration(.always, 6, .days, repeats: false, id: sixDaysID),
            afterDuration(.on, 3, .days, count: 30, every: 1, .hours, id: threeDaysID)
        ]

        let result = ReminderPlanner.plan(for: [gas(rules)], now: nov(11, 8, 30), calendar: calendar)

        let atTimePrefix = "reminder.\(gasID.uuidString).\(atTimeID.uuidString)."
        let match = Int(nov(11, 9, 0).timeIntervalSince1970)
        let atTimeRepeats = result.filter { $0.id.hasPrefix(atTimePrefix) && $0.repeatingClock == nil }
        #expect(result.count == 64)
        #expect(result.filter { $0.repeatingClock != nil }.map(\.id) == ["\(atTimePrefix)daily"])
        #expect(result.contains { $0.id == id(rule: sixDaysID, 0) }, "Перше нагадування «через 6 днів» витіснено")
        let threeDaysPrefix = "reminder.\(gasID.uuidString).\(threeDaysID.uuidString)."
        #expect(Set(result.filter { $0.id.hasPrefix(threeDaysPrefix) }.map(\.id)) == Set((0...30).map { id(rule: threeDaysID, $0) }))
        #expect(atTimeRepeats.map(\.id) == (1...31).map { "\(atTimePrefix)\(match).\($0)" })
        #expect(atTimeRepeats.map(\.date) == (1...31).map { nov(11, 9, 0).addingTimeInterval(minutes($0)) })
    }
}
