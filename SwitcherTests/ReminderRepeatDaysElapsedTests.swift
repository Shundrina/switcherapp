import Foundation
import Testing
@testable import Switcher

// Повтори правила «через N днів» (знахідка рецензента до гнучких повторів): текст повтору — цілі календарні дні
// від останнього перемикання до повтору, як у запізнілого правила. Інтервал повторів може бути до 999 год
// або «поки не перемкну», тож повтор може прийти через кілька днів після першого нагадування — і текст
// має це показати, а не лишатися «1 день». Повтор у межах тих самих днів («3 дні» + 3 год) — той самий текст
// (`ReminderRepeatAfterDurationPlannerTests.repeatsOfDaysRuleKeepDays`).
//
// Листопад 2026 за Києвом (без переведення годинника).

private func fixedUUID(_ number: Int) -> UUID {
    UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", number))!
}

/// Мить листопада 2026 за Києвом.
private func nov(_ day: Int, _ hour: Int, _ minute: Int) -> Date {
    TestClock.date(day: day, hour: hour, minute: minute)
}

@MainActor
struct ReminderRepeatDaysElapsedTests {
    let calendar = TestClock.calendar
    let gasID = fixedUUID(100)

    /// Правило «через 1 день без перемикань», змінене давно.
    private func daysRule(count: Int = 2, untilToggled: Bool = false, every interval: Int,
                          _ intervalUnit: ReminderRepeatUnit = .hours) -> ReminderRuleSnapshot {
        ReminderRuleSnapshot(id: fixedUUID(1), condition: .always, amount: 1, unit: .days, repeats: true,
                             repeatCount: count, repeatsUntilToggled: untilToggled,
                             repeatIntervalAmount: interval, repeatIntervalUnit: intervalUnit,
                             editedAt: .distantPast)
    }

    /// Газ, востаннє перемкнутий 11 листопада о 08:00.
    private func gas(_ rule: ReminderRuleSnapshot) -> ReminderSwitchSnapshot {
        ReminderSwitchSnapshot(id: gasID, name: "Газ горить", icon: SwitchIcon(rawValue: "🔥")!, isOn: true,
                               createdAt: nov(1, 9, 0), lastToggledAt: nov(11, 8, 0), rules: [rule])
    }

    private func plan(_ rule: ReminderRuleSnapshot, now: Date) -> [PlannedReminder] {
        ReminderPlanner.plan(for: [gas(rule)], now: now, calendar: calendar)
    }

    // 1 день, 2 рази кожні 24 год: повтори — на другу й третю добу.
    @Test func dailyRepeatsOfOneDayRuleCountDays() {
        let result = plan(daysRule(count: 2, every: 24), now: nov(11, 9, 0))

        #expect(result.map(\.date) == [nov(12, 8, 0), nov(13, 8, 0), nov(14, 8, 0)])
        #expect(result.map(\.body) == ["Не перемикали вже 1 день", "Не перемикали вже 2 дні", "Не перемикали вже 3 дні"])
    }

    // «Поки не перемкну» кожні 12 год: цілі дні — повтор через 36 год ще «1 день», через 48 — «2 дні».
    @Test func untilToggledRepeatsOfOneDayRuleCountWholeDays() {
        let result = plan(daysRule(untilToggled: true, every: 12), now: nov(11, 9, 0))

        #expect(result.prefix(6).map(\.date) == [nov(12, 8, 0), nov(12, 20, 0), nov(13, 8, 0), nov(13, 20, 0),
                                                 nov(14, 8, 0), nov(14, 20, 0)])
        #expect(result.prefix(6).map(\.body) == [
            "Не перемикали вже 1 день", "Не перемикали вже 1 день", "Не перемикали вже 2 дні",
            "Не перемикали вже 2 дні", "Не перемикали вже 3 дні", "Не перемикали вже 3 дні"
        ])
    }

    // «Поки не перемкну», коли перше нагадування давно минуло: найближчий повтор — через 9 днів після перемикання.
    @Test func untilToggledRepeatLongAfterFirstReminderShowsDaysSinceToggle() {
        let result = plan(daysRule(untilToggled: true, every: 24), now: nov(20, 7, 0))

        #expect(result.first?.date == nov(20, 8, 0))
        #expect(result.first?.body == "Не перемикали вже 9 днів")
    }
}
