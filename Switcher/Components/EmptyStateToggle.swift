import SwiftUI

/// Стан — у UserDefaults, а не в сховищі: перемикача не створює й нічого не пише в історію.
struct EmptyStateToggle: View {
    static let storageKey = "emptyStateToggleIsOn"

    @AppStorage(storageKey) private var isOn = true

    var body: some View {
        Toggle("Приклад перемикача", isOn: $isOn)
            .labelsHidden()
            .toggleStyle(EmptyStateToggleStyle())
            .accessibilityIdentifier("emptyStateToggle")
    }
}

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
        .accessibilityRepresentation {
            Toggle(isOn: configuration.$isOn) { configuration.label }
        }
    }
}
