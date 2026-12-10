import Foundation
import SwiftData
import Testing
@testable import Switcher

// Поле «Через» — від 1 до 120 для хв, год і днів (беклог «Переробити дизайн вікна нагадування», «Доповнення
// 2026-12-05»). Межі чернетки й підказку перевіряють `ReminderRuleDraftTests.amountMustBeFromOneTo120` і
// `ReminderSummarySentenceTests`; тут — правила, збережені до зміни межі, з числом понад 120 (наприклад, 500 хв):
// - планувальник планує їх як раніше (і перше нагадування, і повтори), рядок правила показує число як є;
// - у вікні правила число показується як є (не обрізається до 120), замість речення — підказка
//   «Вкажіть число від 1 до 120», «Зберегти» неактивна (`canSave == false` — та сама поведінка, що й для
//   будь-якого некоректного «Через», напр. порожнього поля); виправили число — зберегти можна.

/// Правила, збережені до зміни межі: число понад 120.
private let legacyAmounts: [(Int, ReminderUnit)] = [(500, .minutes), (999, .minutes), (121, .hours), (500, .days)]

@MainActor
struct ReminderLegacyAmountEditorTests {
    let container: ModelContainer
    var context: ModelContext { container.mainContext }
    let createdAt = TestClock.date(day: 1, hour: 9, minute: 0)
    let savedAt = TestClock.date(day: 11, hour: 14, minute: 0)

    init() throws {
        let configuration = ModelConfiguration(isStoredInMemoryOnly: true)
        container = try ModelContainer(for: SwitchItem.self, configurations: configuration)
    }

    private func storedRule(_ amount: Int, _ unit: ReminderUnit) -> ReminderRule {
        let rule = ReminderRule(condition: .on, amount: amount, unit: unit, repeats: true, editedAt: createdAt)
        context.insert(rule)
        return rule
    }

    @Test(arguments: legacyAmounts)
    func storedAmountAbove120OpensAsIsWithHintAndCannotBeSaved(amount: Int, unit: ReminderUnit) {
        let draft = ReminderRuleDraft(rule: storedRule(amount, unit))

        #expect(draft.amount == amount)
        #expect(draft.unit == unit)
        #expect(draft.isTimingValid == false)
        #expect(draft.canSave == false)
        #expect(draft.summarySentence == "Вкажіть число від 1 до 120")
    }

    // Виправили число на 120 — речення повертається, зберегти можна, правило отримує нове число.
    @Test(arguments: legacyAmounts)
    func fixingStoredAmountAllowsSave(amount: Int, unit: ReminderUnit) {
        let rule = storedRule(amount, unit)
        var draft = ReminderRuleDraft(rule: rule)

        draft.amount = 120

        #expect(draft.canSave)
        #expect(draft.summarySentence != "Вкажіть число від 1 до 120")
        draft.apply(to: rule, at: savedAt)
        #expect(rule.amount == 120)
        #expect(rule.unit == unit)
        #expect(rule.editedAt == savedAt)
    }
}

@MainActor
struct ReminderLegacyAmountPlannerTests {
    let container: ModelContainer
    var context: ModelContext { container.mainContext }
    let calendar = TestClock.calendar
    let createdAt = TestClock.date(day: 1, hour: 9, minute: 0)
    /// Газ увімкнули 11 листопада о 08:00 за Києвом.
    let toggledAt = TestClock.date(day: 11, hour: 8, minute: 0)

    init() throws {
        let configuration = ModelConfiguration(isStoredInMemoryOnly: true)
        container = try ModelContainer(for: SwitchItem.self, configurations: configuration)
    }

    /// Увімкнений перемикач із правилом «Завжди» на `amount` `unit` з повтором за замовчуванням (2 рази кожні 10 хв);
    /// правило змінено давно, тож «запізніле правило» не діє.
    private func gas(withRule amount: Int, _ unit: ReminderUnit) -> SwitchItem {
        let item = SwitchItem(name: "Газ горить", icon: SwitchIcon(rawValue: "flame")!, createdAt: createdAt)
        context.insert(item)
        item.setOn(true, at: toggledAt)
        let rule = ReminderRule(condition: .always, amount: amount, unit: unit, repeats: true, editedAt: createdAt)
        context.insert(rule)
        rule.item = item
        return item
    }

    // Те, що вже працювало, працює й далі: перше нагадування через збережене число й два повтори.
    @Test(arguments: [
        (500, ReminderUnit.minutes, "Не перемикали вже 8 год 20 хв"),
        (999, ReminderUnit.minutes, "Не перемикали вже 16 год 39 хв"),
        (121, ReminderUnit.hours, "Не перемикали вже 121 год"),
        (500, ReminderUnit.days, "Не перемикали вже 500 днів")
    ])
    func storedAmountAbove120IsStillPlanned(amount: Int, unit: ReminderUnit, firstBody: String) throws {
        let item = gas(withRule: amount, unit)
        let first: Date = switch unit {
        case .minutes: toggledAt.addingTimeInterval(Double(amount) * 60)
        case .hours: toggledAt.addingTimeInterval(Double(amount) * 3600)
        case .days: try #require(calendar.date(byAdding: .day, value: amount, to: toggledAt))
        }

        let result = ReminderPlanner.plan(for: [ReminderSwitchSnapshot(item)], now: toggledAt, calendar: calendar)
            .sorted { $0.date < $1.date }

        try #require(result.count == 3)
        #expect(result.map(\.date) == [first, first.addingTimeInterval(10 * 60), first.addingTimeInterval(20 * 60)])
        #expect(result[0].body == firstBody)
    }

    // Рядок правила на екрані перемикача — з тим самим числом, без обрізання до 120.
    @Test func storedAmountAbove120KeepsItsRow() throws {
        let item = gas(withRule: 500, .minutes)
        let rule = try #require(item.rules?.first)

        #expect(rule.summary == "Через 500 хв без перемикань · 2 рази кожні 10 хв")
    }
}
