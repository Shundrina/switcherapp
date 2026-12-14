import SwiftUI

/// «Скасувати» у вікні «Новий перемикач», коли є нагадування-чернетки: невеликий аркуш знизу поверх вікна.
/// Своя панель, а не `confirmationDialog`: на iOS 26 системне меню спливало посеред екрана, рвало слова, а на
/// найвужчому iPhone з найбільшим шрифтом обрізало «Продовжити редагування». Головна кнопка — «Продовжити
/// редагування», пігулка `ink`, як у карток-підказок; «Не зберігати» — червоний текст без заливки, як «Видалити
/// перемикач». Свайп униз — як «Продовжити редагування».
struct AddSwitchDiscardPanel: View {
    let reminderCount: Int
    /// «Не зберігати»: закриває вікно «Новий перемикач» разом із панеллю.
    let onDiscard: () -> Void
    @Environment(\.dismiss) private var dismiss
    /// Аркуш — за висотою вмісту. Якщо вміст вищий за екран (великий шрифт), аркуш найвищий і прокручується.
    @State private var contentHeight: CGFloat = 200
    /// Нижня безпечна зона: аркуш висотою `contentHeight` стоїть над нею, тож на iPhone без кнопки «Додому» під
    /// кнопками вже є місце, а на iPhone з кнопкою — ні.
    @State private var bottomSafeArea: CGFloat = 0

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(NewSwitchForm.discardMessage(reminderCount: reminderCount))
                    .font(.body)
                    .wrapsWholeWords()
                    .foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("addSwitchDiscardMessage")
                // Якщо кнопки разом в один рядок не влазять, кожна стає на власний рядок.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 4) {
                        buttons
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        buttons
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 28)
            // Не менше 20 pt від тексту останньої кнопки до краю екрана разом із безпечною зоною.
            .padding(.bottom, max(12, 20 - bottomSafeArea))
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("addSwitchDiscardPanel")
            .onGeometryChange(for: CGFloat.self) { proxy in
                proxy.size.height
            } action: { height in
                contentHeight = height
            }
        }
        .scrollBounceBehavior(.basedOnSize)
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.safeAreaInsets.bottom
        } action: { inset in
            bottomSafeArea = inset
        }
        .background(Theme.background)
        // Як у карток-підказок: на більшому шрифті «нагадування» на найвужчому iPhone рвалося б посеред слова.
        .dynamicTypeSize(...NotificationsDisabledCard.largestTypeSize)
        .presentationDetents([.height(contentHeight)])
        .presentationDragIndicator(.visible)
        .presentationBackground(Theme.background)
    }

    /// «Продовжити редагування» — головна, першою; «Не зберігати» — червоний текст без заливки. Відступ з обох боків
    /// — як у тексту пігулки, тож під пігулкою текст «Не зберігати» стоїть урівень із її текстом.
    @ViewBuilder
    private var buttons: some View {
        Button {
            dismiss()
        } label: {
            CardPillLabel(title: NewSwitchForm.keepEditingButtonTitle)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("addSwitchKeepEditingButton")
        Button(action: onDiscard) {
            Text(NewSwitchForm.discardButtonTitle)
                .font(.subheadline.weight(.semibold))
                .wrapsWholeWords()
                .foregroundStyle(Theme.warning)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 16)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("addSwitchDiscardButton")
    }
}
