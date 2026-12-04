import SwiftUI

/// Картинка-перемикач у порожньому стані списку: великий тумблер-приклад, який лише перемикається.
/// Стан — у UserDefaults, а не в сховищі: перемикача не створює й нічого не пише в історію.
struct EmptyStateToggle: View {
    /// Ключ стану в UserDefaults (`.defaultAppStorage`: у тестовому режимі — окремий набір, який екранні
    /// тести стирають аргументом `-UITestingResetEmptyStateToggle`).
    static let storageKey = "emptyStateToggleIsOn"

    @AppStorage(storageKey) private var isOn = true

    var body: some View {
        Toggle("Приклад перемикача", isOn: $isOn)
            .labelsHidden()
            .toggleStyle(EmptyStateToggleStyle())
            .accessibilityIdentifier("emptyStateToggle")
    }
}

/// Увімкнений — жовта доріжка з темним повзунком, як картка ввімкненого перемикача;
/// вимкнений — сіра доріжка з білим повзунком, як тумблер вимкненого перемикача в списку.
private struct EmptyStateToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        let isOn = configuration.isOn

        Button {
            configuration.isOn.toggle()
        } label: {
            Capsule()
                .fill(isOn ? SwitchTone.amber.color : Theme.track)
                .frame(width: 120, height: 72)
                .overlay(alignment: isOn ? .trailing : .leading) {
                    Circle()
                        .fill(isOn ? Theme.onTone : Color.white)
                        .frame(width: 60, height: 60)
                        .padding(6)
                }
                .animation(.spring(response: 0.35, dampingFraction: 0.6), value: isOn)
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: isOn)
        // Для VoiceOver це звичайний перемикач із назвою.
        .accessibilityRepresentation {
            Toggle(isOn: configuration.$isOn) { configuration.label }
        }
    }
}
