import SwiftUI

/// Якщо кнопки разом в один рядок не влазять (великий шрифт), кожна стає на власний рядок — слова
/// не рвуться й не обрізаються.
struct SheetHeader: View {
    let confirmTitle: String
    let isConfirmEnabled: Bool
    let cancelIdentifier: String
    let confirmIdentifier: String
    let onCancel: () -> Void
    let onConfirm: () -> Void

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack {
                cancelButton
                Spacer()
                confirmButton
            }
            VStack(alignment: .leading, spacing: 8) {
                cancelButton
                confirmButton
            }
        }
    }

    private var cancelButton: some View {
        Button("Скасувати", action: onCancel)
            .font(.body.weight(.medium))
            .frame(minHeight: 44)
            .accessibilityIdentifier(cancelIdentifier)
    }

    private var confirmButton: some View {
        Button(action: onConfirm) {
            Text(confirmTitle)
                .font(.headline)
                .foregroundStyle(Theme.background)
                .padding(.horizontal, 20)
                .padding(.vertical, 6)
                .frame(minHeight: 44)
                .background(Theme.ink, in: Capsule())
        }
        .opacity(isConfirmEnabled ? 1 : 0.4)
        .disabled(!isConfirmEnabled)
        .accessibilityIdentifier(confirmIdentifier)
    }
}

extension View {
    /// Шапка аркуша закріплена над прокруткою (рішення 2026-12-16): «Скасувати» й кнопка підтвердження стоять на місці,
    /// хоч би що прокручувалося нижче, зокрема коли аркуш підтягує поле над клавіатурою. Ставити на `ScrollView`.
    func pinnedSheetHeader(_ header: SheetHeader) -> some View {
        modifier(PinnedSheetHeader(header: header))
    }
}

/// Шапка — над прокруткою, а не поверх неї: вміст під шапку не заїжджає, а обрізається по її нижньому краю, тож не
/// просвічує й не перекриває кнопки для натискання (вміст під `safeAreaInset` перехоплював їх у доступності). Ледь
/// помітна лінія знизу — лише коли вміст прокручено, як у системних аркушах. Відступи разом із верхнім відступом вмісту
/// (12) дають ті самі 16 над шапкою й 20 до заголовка, що й раніше.
private struct PinnedSheetHeader: ViewModifier {
    let header: SheetHeader
    @State private var isScrolled = false
    @Environment(\.displayScale) private var displayScale

    func body(content: Content) -> some View {
        VStack(spacing: 0) {
            header
                // Шапка не прокручується, тож на найбільших розмірах шрифту зайняла б пів екрана (дві кнопки одна під
                // одною, кожна на два рядки висоти) — росте лише до accessibility2, як і заголовок вікна правила.
                .dynamicTypeSize(...DynamicTypeSize.accessibility2)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16)
                .padding(.top, 16)
                .padding(.bottom, 8)
                .background(Theme.background)
                .overlay(alignment: .bottom) {
                    Rectangle()
                        .fill(Theme.line)
                        .frame(height: 1 / displayScale)
                        .opacity(isScrolled ? 1 : 0)
                }
                .zIndex(1)
            content
                .onScrollGeometryChange(for: Bool.self) { geometry in
                    geometry.contentOffset.y + geometry.contentInsets.top > 0.5
                } action: { _, scrolled in
                    isScrolled = scrolled
                }
        }
    }
}
