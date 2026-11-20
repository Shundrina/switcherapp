import Foundation
import SwiftData
import Testing
@testable import Switcher

// Повтори за замовчуванням мають одне джерело — `ReminderRepeatSettings.standard` (2 рази кожні 10 хв,
// беклог «Гнучкі повтори»). Поля `ReminderRule` тримають ті самі значення літералами (як і решта полів моделі),
// тож тест стежить, щоб вони не розійшлися з чернеткою, знімком і рядком правила.

@MainActor
struct ReminderRepeatDefaultsTests {
    let container: ModelContainer
    var context: ModelContext { container.mainContext }

    init() throws {
        let configuration = ModelConfiguration(isStoredInMemoryOnly: true)
        container = try ModelContainer(for: SwitchItem.self, configurations: configuration)
    }

    @Test func standardIsTwoRepeatsEveryTenMinutes() {
        #expect(ReminderRepeatSettings.standard
            == ReminderRepeatSettings(count: 2, untilToggled: false, intervalAmount: 10, intervalUnit: .minutes))
    }

    @Test func modelDraftAndSnapshotStartFromStandard() {
        let afterDuration = ReminderRule(condition: .on, amount: 30, unit: .minutes)
        let atTime = ReminderRule(condition: .on, hour: 9, minute: 0, weekdays: .all)
        context.insert(afterDuration)
        context.insert(atTime)
        let snapshot = ReminderRuleSnapshot(id: UUID(), condition: .on, repeats: true, editedAt: .distantPast)

        #expect(afterDuration.repeatSettings == .standard)
        #expect(atTime.repeatSettings == .standard)
        #expect(ReminderRuleDraft().repeatSettings == .standard)
        #expect(snapshot.plannedRepeats == .standard)
    }

    // Рядок правила зі значеннями за замовчуванням — той самий, що з `standard` одним параметром.
    @Test func summaryDefaultsMatchStandard() {
        #expect(ReminderFormatting.ruleSummary(condition: .on, amount: 30, unit: .minutes, repeats: true)
            == ReminderFormatting.ruleSummary(condition: .on, amount: 30, unit: .minutes, repeats: true,
                                              settings: .standard))
        #expect(ReminderFormatting.ruleSummaryForDisplay(condition: .off, hour: 22, minute: 0, weekdays: .all,
                                                         repeats: true)
            == ReminderFormatting.ruleSummaryForDisplay(condition: .off, hour: 22, minute: 0, weekdays: .all,
                                                        repeats: true, settings: .standard))
    }
}
