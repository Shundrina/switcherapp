import SwiftData
import SwiftUI

struct ReminderSection: View {
    let item: SwitchItem
    @Environment(ReminderService.self) private var reminders: ReminderService?
    @Environment(NotificationHints.self) private var hints: NotificationHints?
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var editorTarget: ReminderEditorTarget?

    private static let notDelivered = "Не прийде"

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
                    ruleRow(rule, isDisabled: isDisabled)
                    Rectangle()
                        .fill(Theme.line)
                        .frame(height: 1)
                        .padding(.leading, 16)
                }
                addButton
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

    /// На великих розмірах шрифту — без дзвіночка й шеврона: уся ширина рядка для тексту, а опис повторів
    /// може почати новий рядок (`ReminderRule.summaryForLargeText`). Без дозволу на сповіщення дзвіночок
    /// перекреслений, а під текстом правила — «Не прийде» (на великих розмірах дзвіночка немає, тож лише текст).
    private func ruleRow(_ rule: ReminderRule, isDisabled: Bool) -> some View {
        let summary = rule.summary
        let isLarge = typeSize.isAccessibilitySize
        let visibleSummary = isLarge ? rule.summaryForLargeText : rule.summaryForDisplay
        let disabledColor = SwitchTone.amber.iconColors(isOn: false).symbol
        return Button {
            editorTarget = .existing(rule)
        } label: {
            HStack(spacing: 12) {
                if !isLarge {
                    Image(systemName: isDisabled ? "bell.slash" : "bell")
                        .font(.body.weight(.medium))
                        .foregroundStyle(isDisabled ? disabledColor : Theme.muted)
                        .frame(width: 24)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(visibleSummary)
                        .font(.body.weight(.medium))
                        .wrapsWholeWords()
                        .foregroundStyle(Theme.ink)
                        .multilineTextAlignment(.leading)
                    if isDisabled {
                        Text(Self.notDelivered)
                            .font(.footnote.weight(.medium))
                            .wrapsWholeWords()
                            .foregroundStyle(disabledColor)
                    }
                }
                Spacer(minLength: isLarge ? 0 : 8)
                if !isLarge {
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Theme.muted)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(minHeight: 52)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isDisabled ? summary + ", " + Self.notDelivered : summary)
        .accessibilityHint("Змінити нагадування")
        .accessibilityIdentifier("reminderRow")
    }

    private var addButton: some View {
        Button {
            editorTarget = .new
        } label: {
            HStack(spacing: 12) {
                if typeSize.isAccessibilitySize {
                    // Плюс — у рядку тексту, а не окремою колонкою, що забирала б ширину.
                    Text("\(Image(systemName: "plus")) Додати нагадування")
                        .font(.body.weight(.medium))
                } else {
                    Image(systemName: "plus")
                        .font(.body.weight(.semibold))
                        .frame(width: 24)
                    Text("Додати нагадування")
                        .font(.body.weight(.medium))
                }
                Spacer(minLength: 0)
            }
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(minHeight: 52)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Додати нагадування")
        .accessibilityIdentifier("addReminderButton")
    }
}
