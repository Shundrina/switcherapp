import SwiftUI

/// Рядок правила в розділі «Нагадування»: на екрані перемикача і (для чернетки) у вікні «Новий перемикач».
/// На великих розмірах шрифту — без дзвіночка й шеврона: уся ширина рядка для тексту, а опис повторів
/// може почати новий рядок (`ReminderFormatting.largeTextSummary`). Без дозволу на сповіщення дзвіночок
/// перекреслений, а під текстом правила — «Не прийде» (на великих розмірах дзвіночка немає, тож лише текст).
struct ReminderRow: View {
    let rule: ReminderRuleDraft
    /// Сповіщення вимкнено: нагадування не прийде.
    let isDisabled: Bool
    let action: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    private static let notDelivered = "Не прийде"

    var body: some View {
        let summary = rule.summary
        let isLarge = typeSize.isAccessibilitySize
        let visibleSummary = isLarge ? rule.summaryForLargeText : rule.summaryForDisplay
        let disabledColor = SwitchTone.amber.iconColors(isOn: false).symbol
        Button(action: action) {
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

    /// Лінія під рядком, до кнопки «Додати нагадування».
    static var separator: some View {
        Rectangle()
            .fill(Theme.line)
            .frame(height: 1)
            .padding(.leading, 16)
    }
}

/// Остання кнопка розділу «Нагадування».
struct AddReminderButton: View {
    let action: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    /// На більшому розмірі «нагадування» ширше за рядок кнопки на найвужчому iPhone (375 pt) і рвалося б
    /// посеред слова.
    private static let largestTypeSize = DynamicTypeSize.accessibility4

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                if typeSize.isAccessibilitySize {
                    // Плюс — у рядку тексту, а не окремою колонкою, що забирала б ширину.
                    Text("\(Image(systemName: "plus")) Додати нагадування")
                        .font(.body.weight(.medium))
                        .wrapsWholeWords()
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
        .dynamicTypeSize(...Self.largestTypeSize)
        .accessibilityLabel("Додати нагадування")
        .accessibilityIdentifier("addReminderButton")
    }
}

/// Постійна підказка «Затисніть сповіщення, щоб побачити кнопки…»: під прикладом сповіщення у вікні правила й під
/// чернетками у вікні «Новий перемикач».
struct ActionsHintLine: View {
    let text: String
    let identifier: String
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            // На великих розмірах шрифту — без значка: уся ширина для тексту, щоб ««Перемкнути»» не рвалося.
            if !typeSize.isAccessibilitySize {
                Image(systemName: "hand.tap")
                    .accessibilityHidden(true)
            }
            Text(text)
                .wrapsWholeWords()
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier(identifier)
        }
        .font(.footnote)
        .foregroundStyle(Theme.muted)
        .padding(.horizontal, 4)
    }
}
