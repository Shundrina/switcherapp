import SwiftUI

/// Разова підказка на екрані перемикача під правилами: сповіщення треба затиснути, щоб побачити кнопки.
/// Назва другої кнопки й приклад сповіщення — з правила `rule`.
struct NotificationActionsHintCard: View {
    let item: SwitchItem
    let rule: ReminderRule
    let onDismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            illustration
                .padding(.bottom, 12)
            Text("Перемикайте просто зі сповіщення")
                .font(.headline)
                .wrapsWholeWords()
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("notificationActionsHintTitle")
            Text(ReminderFormatting.actionsHintCardMessage(rule.snooze))
                .font(.subheadline)
                .wrapsWholeWords()
                .foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 4)
                .accessibilityIdentifier("notificationActionsHintMessage")
            Button(action: onDismiss) {
                CardPillLabel(title: "Зрозуміло")
            }
            .buttonStyle(.plain)
            .padding(.top, 12)
            .accessibilityIdentifier("notificationActionsHintDismissButton")
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        // Найдовші слова («Перемикайте», ««Перемкнути»») на найбільшому розмірі ширші за рядок картки на
        // найвужчому iPhone (375 pt) і рвалися б посеред слова.
        .dynamicTypeSize(...NotificationsDisabledCard.largestTypeSize)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("notificationActionsHintCard")
    }

    /// Мініатюра затиснутого сповіщення з двома кнопками під ним. Лише прикраса: те саме сказано текстом, тож
    /// VoiceOver її не читає. На великих розмірах шрифту не росте далі, щоб не займати пів екрана.
    private var illustration: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                appIcon
                VStack(alignment: .leading, spacing: 1) {
                    Text(ReminderFormatting.title(name: item.name))
                        .fontWeight(.semibold)
                    Text(ReminderRuleDraft(rule: rule).previewBody(isOn: item.isOn))
                }
                .font(.caption)
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .miniNotificationBackground(cornerRadius: 14)
            .overlay(alignment: .trailing) {
                // Палець, що затискає сповіщення.
                Circle()
                    .strokeBorder(Theme.ink.opacity(0.55), lineWidth: 2)
                    .frame(width: 30, height: 30)
                    .padding(.trailing, 28)
            }
            VStack(alignment: .leading, spacing: 0) {
                Text(ReminderNotifications.toggleButtonTitle)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                Rectangle()
                    .fill(Theme.notificationPreviewBorder)
                    .frame(height: 1)
                Text(ReminderFormatting.snoozeButtonTitle(rule.snooze))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(Theme.ink)
            .lineLimit(1)
            .fixedSize()
            .miniNotificationBackground(cornerRadius: 12)
            .padding(.leading, 30)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.background, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityHidden(true)
    }

    /// Значок застосунку: бурштинова доріжка перемикача на темному квадратику.
    private var appIcon: some View {
        Capsule()
            .fill(SwitchTone.amber.color)
            .frame(width: 14, height: 8)
            .frame(width: 22, height: 22)
            .background(Theme.onTone, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
    }
}

private extension View {
    /// Банер і кнопки мініатюри: тонка рамка й легка тінь, щоб вони не зливалися з тлом в обох темах.
    func miniNotificationBackground(cornerRadius: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        return background(Theme.notificationPreviewFill, in: shape)
            .overlay(shape.strokeBorder(Theme.notificationPreviewBorder, lineWidth: 1))
            .shadow(color: .black.opacity(0.12), radius: 1.5, y: 1)
    }
}
