import Foundation
import SwiftData

enum ReminderSnoozeAction {
    /// Записує в правило зі сповіщення мить натискання «Нагадати через N» і N; зберігає одразу, як і
    /// `ReminderToggle`. Застаріле сповіщення (перемикач уже в іншому стані), сповіщення без `ruleID`
    /// і видалене правило нічого не відкладають — тоді `false`.
    static func perform(_ snooze: ReminderSnooze, userInfo: [AnyHashable: Any], in context: ModelContext,
                        at date: Date = .now) throws -> Bool {
        guard let payload = ReminderPayload(userInfo: userInfo), let ruleID = payload.ruleID else { return false }
        var descriptor = FetchDescriptor<ReminderRule>(predicate: #Predicate { $0.uuid == ruleID })
        descriptor.fetchLimit = 1
        guard let rule = try context.fetch(descriptor).first, !rule.isDeleted,
              let item = rule.item, !item.isDeleted,
              item.uuid == payload.switchID, item.isOn == payload.wasOn
        else { return false }

        rule.snoozedAt = date
        rule.snoozeMinutes = snooze.minutes
        try context.save()
        return true
    }
}
