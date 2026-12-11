import SwiftUI

/// «Нагадування не прийдуть»: на головному — першим рядком списку (з «Не зараз»), на екрані перемикача — над
/// правилами (без «Не зараз»). Спокійний бурштиновий перекреслений дзвіночок і заголовок кольору `ink`, а не
/// червоне попередження: це стан, а не помилка.
struct NotificationsDisabledCard: View {
    /// `nil` — без «Не зараз».
    var onNotNow: (() -> Void)?
    @Environment(\.openURL) private var openURL
    @Environment(\.dynamicTypeSize) private var typeSize

    /// Ширина кружечка й проміжку після нього: кнопки стоять під текстом, а не під кружечком.
    private let bubbleColumn: CGFloat = 52
    /// Найбільший розмір шрифту карток-підказок: на більшому найдовші слова («Нагадування», «Перемикайте»)
    /// ширші за рядок картки на найвужчому iPhone (375 pt) і рвалися б посеред слова.
    static let largestTypeSize = DynamicTypeSize.accessibility4

    var body: some View {
        let isLarge = typeSize.isAccessibilitySize
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                // На великих розмірах шрифту — без кружечка: уся ширина картки для тексту.
                if !isLarge {
                    NotificationsDisabledBubble(size: 40)
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text("Нагадування не прийдуть")
                        .font(.headline)
                        .wrapsWholeWords()
                        .foregroundStyle(Theme.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("notificationsDisabledCardTitle")
                    Text("Сповіщення для Switcher вимкнено в Параметрах.")
                        .font(.subheadline)
                        .wrapsWholeWords()
                        .foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("notificationsDisabledCardMessage")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            // Якщо кнопки разом в один рядок не влазять (великий шрифт), кожна стає на власний рядок.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 4) {
                    buttons(isStacked: false)
                }
                VStack(alignment: .leading, spacing: 8) {
                    buttons(isStacked: true)
                }
            }
            .padding(.leading, isLarge ? 0 : bubbleColumn)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .dynamicTypeSize(...Self.largestTypeSize)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("notificationsDisabledCard")
    }

    /// «Не зараз» — пласка текстова кнопка: під пігулкою її текст стоїть по лівому краю тексту картки, а поруч
    /// із пігулкою відступає від неї.
    @ViewBuilder
    private func buttons(isStacked: Bool) -> some View {
        Button {
            if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
                openURL(url)
            }
        } label: {
            CardPillLabel(title: "Відкрити Параметри")
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("notificationsDisabledCardSettingsButton")
        if let onNotNow {
            Button(action: onNotNow) {
                Text("Не зараз")
                    .font(.subheadline.weight(.semibold))
                    .wrapsWholeWords()
                    .foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.leading, isStacked ? 0 : 12)
                    .padding(.trailing, 12)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("notificationsDisabledCardNotNowButton")
        }
    }
}

/// Перекреслений дзвіночок: темний бурштин на блідому бурштиновому кружечку, як значки вимкнених перемикачів.
/// Лише прикраса — VoiceOver читає текст поруч.
struct NotificationsDisabledBubble: View {
    let size: CGFloat

    var body: some View {
        let colors = SwitchTone.amber.iconColors(isOn: false)
        Image(systemName: "bell.slash")
            .font(.system(size: size * 0.45, weight: .medium))
            .foregroundStyle(colors.symbol)
            .frame(width: size, height: size)
            .background(colors.background, in: Circle())
            .accessibilityHidden(true)
    }
}

/// Основна кнопка картки: текст кольору тла на пігулці кольору `ink`.
struct CardPillLabel: View {
    let title: String

    var body: some View {
        Text(title)
            .font(.subheadline.weight(.semibold))
            .wrapsWholeWords()
            .multilineTextAlignment(.center)
            .foregroundStyle(Theme.background)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .frame(minHeight: 44)
            .background(Theme.ink, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .contentShape(Rectangle())
    }
}
