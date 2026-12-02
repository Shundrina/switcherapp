import Foundation
import SwiftData
import Testing
@testable import Switcher

// Модель гнучких повторів (беклог «Гнучкі повтори»). `ReminderRule` отримує поля зі значеннями
// за замовчуванням (CloudKit-сумісно; старі правила після легкої міграції — 2 повтори кожні 10 хв):
// - `repeatCount: Int = 2` — скільки повторів після першого нагадування (1…30);
// - `repeatsUntilToggled: Bool = false` — «Поки не перемкну»;
// - `repeatIntervalAmount: Int = 10` (1…120 і для хв, і для год);
// - `repeatIntervalUnitRaw: String = "minutes"` і обчислювана `repeatIntervalUnit: ReminderRepeatUnit`
//   (новий тип `nonisolated enum ReminderRepeatUnit: String, Sendable { case minutes, hours }` — лише хв і год,
//   без днів); невідоме збережене значення (зокрема "days") читається як хвилини — значення за замовчуванням.
// `repeats` лишається вмикачем «Повторювати». Знімок `ReminderRuleSnapshot` несе ці поля.

private func fixedUUID(_ number: Int) -> UUID {
    UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", number))!
}

@MainActor
struct ReminderRepeatRuleTests {
    let container: ModelContainer
    var context: ModelContext { container.mainContext }

    init() throws {
        let configuration = ModelConfiguration(isStoredInMemoryOnly: true)
        container = try ModelContainer(for: SwitchItem.self, configurations: configuration)
    }

    // MARK: - Значення за замовчуванням (і для старих правил після міграції)

    @Test func afterDurationRuleDefaultsToTwoRepeatsEveryTenMinutes() {
        let rule = ReminderRule(condition: .on, amount: 30, unit: .minutes)
        context.insert(rule)

        #expect(rule.repeatCount == 2)
        #expect(rule.repeatsUntilToggled == false)
        #expect(rule.repeatIntervalAmount == 10)
        #expect(rule.repeatIntervalUnitRaw == "minutes")
        #expect(rule.repeatIntervalUnit == .minutes)
    }

    @Test func atTimeRuleDefaultsToTwoRepeatsEveryTenMinutes() {
        let rule = ReminderRule(condition: .always, hour: 9, minute: 0, weekdays: .all, repeats: true)
        context.insert(rule)

        #expect(rule.repeatCount == 2)
        #expect(rule.repeatsUntilToggled == false)
        #expect(rule.repeatIntervalAmount == 10)
        #expect(rule.repeatIntervalUnit == .minutes)
    }

    // Старе правило з повтором показує те, що й робить: 2 повтори кожні 10 хв.
    @Test func oldRuleSummaryDescribesTwoRepeatsEveryTenMinutes() {
        let afterDuration = ReminderRule(condition: .on, amount: 30, unit: .minutes, repeats: true)
        let atTime = ReminderRule(condition: .off, hour: 22, minute: 0, weekdays: .all, repeats: true)
        context.insert(afterDuration)
        context.insert(atTime)

        #expect(afterDuration.summary == "Через 30 хв, коли увімкнено · 2 рази кожні 10 хв")
        #expect(atTime.summary == "О 22:00 щодня, коли вимкнено · 2 рази кожні 10 хв")
    }

    // MARK: - Одиниця інтервалу

    @Test func intervalUnitRawValuesAreStableStrings() {
        let rule = ReminderRule(condition: .on, amount: 30, unit: .minutes)
        context.insert(rule)

        rule.repeatIntervalUnit = .hours
        #expect(rule.repeatIntervalUnitRaw == "hours")

        rule.repeatIntervalUnit = .minutes
        #expect(rule.repeatIntervalUnitRaw == "minutes")

        rule.repeatIntervalUnitRaw = "hours"
        #expect(rule.repeatIntervalUnit == .hours)
    }

    // Дні в інтервалі повторів не передбачено: "days", як і будь-яке невідоме значення, — хвилини.
    @Test(arguments: ["days", "weeks", ""])
    func unknownIntervalUnitReadsAsMinutes(raw: String) {
        let rule = ReminderRule(condition: .on, amount: 30, unit: .minutes)
        context.insert(rule)

        rule.repeatIntervalUnitRaw = raw

        #expect(rule.repeatIntervalUnit == .minutes)
    }

    // MARK: - Збереження

    @Test func repeatSettingsSurviveSaving() throws {
        let item = SwitchItem(name: "Газ горить")
        context.insert(item)
        let rule = ReminderRule(condition: .on, amount: 30, unit: .minutes, repeats: true)
        context.insert(rule)
        rule.item = item
        rule.repeatCount = 7
        rule.repeatsUntilToggled = true
        rule.repeatIntervalAmount = 3
        rule.repeatIntervalUnit = .hours
        try context.save()

        let fetched = try #require(try context.fetch(FetchDescriptor<ReminderRule>()).first)

        #expect(fetched.repeatCount == 7)
        #expect(fetched.repeatsUntilToggled == true)
        #expect(fetched.repeatIntervalAmount == 3)
        #expect(fetched.repeatIntervalUnit == .hours)
    }

    // MARK: - Рядок правила з моделі

    @Test func summaryUsesRuleRepeatSettings() {
        let afterDuration = ReminderRule(condition: .on, amount: 30, unit: .minutes, repeats: true)
        afterDuration.repeatCount = 5
        afterDuration.repeatIntervalAmount = 15
        let atTime = ReminderRule(condition: .always, hour: 9, minute: 0, weekdays: [.monday, .wednesday, .friday],
                                  repeats: true)
        atTime.repeatsUntilToggled = true
        atTime.repeatIntervalAmount = 2
        atTime.repeatIntervalUnit = .hours
        context.insert(afterDuration)
        context.insert(atTime)

        #expect(afterDuration.summary == "Через 30 хв, коли увімкнено · 5 разів кожні 15 хв")
        #expect(atTime.summary == "О 09:00 у пн, ср, пт · кожні 2 год, поки не перемкну")
        #expect(afterDuration.summaryForDisplay.replacingOccurrences(of: "\u{00A0}", with: " ") == afterDuration.summary)
        #expect(atTime.summaryForDisplay.replacingOccurrences(of: "\u{00A0}", with: " ") == atTime.summary)
        #expect(afterDuration.summaryForDisplay.contains("5\u{00A0}разів"))
        #expect(atTime.summaryForDisplay.contains("2\u{00A0}год"))
    }

    // MARK: - Знімок для планувальника

    @Test func snapshotCarriesRepeatSettings() throws {
        let item = SwitchItem(name: "Газ горить")
        context.insert(item)
        let rule = ReminderRule(condition: .on, amount: 30, unit: .minutes, repeats: true)
        context.insert(rule)
        rule.item = item
        rule.repeatCount = 12
        rule.repeatsUntilToggled = true
        rule.repeatIntervalAmount = 4
        rule.repeatIntervalUnit = .hours

        let snapshot = ReminderSwitchSnapshot(item)

        try #require(snapshot.rules.count == 1)
        #expect(snapshot.rules[0].repeats == true)
        #expect(snapshot.rules[0].repeatCount == 12)
        #expect(snapshot.rules[0].repeatsUntilToggled == true)
        #expect(snapshot.rules[0].repeatIntervalAmount == 4)
        #expect(snapshot.rules[0].repeatIntervalUnit == .hours)
    }

    // Ініціалізатор знімка без нових параметрів — значення за замовчуванням моделі.
    @Test func snapshotInitializerDefaultsToTwoRepeatsEveryTenMinutes() {
        let snapshot = ReminderRuleSnapshot(id: fixedUUID(1), condition: .on, amount: 30, unit: .minutes,
                                            repeats: true, editedAt: .distantPast)

        #expect(snapshot.repeatCount == 2)
        #expect(snapshot.repeatsUntilToggled == false)
        #expect(snapshot.repeatIntervalAmount == 10)
        #expect(snapshot.repeatIntervalUnit == .minutes)
    }
}
