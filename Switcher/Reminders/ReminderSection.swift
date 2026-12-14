import SwiftData
import SwiftUI

struct ReminderSection: View {
    let item: SwitchItem
    @Environment(ReminderService.self) private var reminders: ReminderService?
    @Environment(NotificationHints.self) private var hints: NotificationHints?
    @State private var editorTarget: ReminderEditorTarget?

    /// Видалене, але ще не збережене правило не показується.
    private var rules: [ReminderRule] {
        (item.rules ?? []).filter { !$0.isDeleted }.sorted { $0.createdAt < $1.createdAt }
    }

    private var permission: NotificationPermission {
        reminders?.permission ?? .notDetermined
    }

    var body: some View {
        let rules = rules
        let isDisabled = permission.showsDisabledNotice
        VStack(alignment: .leading, spacing: 10) {
            if hints?.showsDisabledCardOnSwitchScreen(for: item, permission: permission) == true {
                NotificationsDisabledCard()
            }
            VStack(spacing: 0) {
                ForEach(rules) { rule in
                    ReminderRow(rule: ReminderRuleDraft(rule: rule), isDisabled: isDisabled) {
                        editorTarget = .existing(rule)
                    }
                    ReminderRow.separator
                }
                AddReminderButton { editorTarget = .new }
            }
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            // Назва кнопки «Нагадати через N» — з правила, створеного першим.
            if let hints, let first = rules.first, hints.showsActionsHint(for: item, permission: permission) {
                NotificationActionsHintCard(item: item, rule: first) {
                    withAnimation { hints.dismissActionsHint() }
                }
            }
        }
        .sheet(item: $editorTarget) { target in
            ReminderEditorView(item: item, target: target)
        }
        // Вікно зі змінами тут не закриється: тоді натискання сповіщення нікуди не веде.
        .closesOnNotificationTap { editorTarget = nil }
    }
}
