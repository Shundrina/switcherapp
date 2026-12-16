import SwiftUI

/// Вигляд тумблера без поведінки: доріжка й повзунок.
struct LampSwitch: View {
    let isOn: Bool
    var large = false
    /// За замовчуванням — темна, для кольорової картки перемикача.
    var onTrack = Theme.onTone
    var knob = Color.white

    var body: some View {
        let width: CGFloat = large ? 64 : 52
        let height: CGFloat = large ? 40 : 32
        let inset: CGFloat = large ? 4 : 3

        Capsule()
            .fill(isOn ? onTrack : Theme.track)
            .frame(width: width, height: height)
            .overlay(alignment: isOn ? .trailing : .leading) {
                Circle()
                    .fill(knob)
                    .frame(width: height - inset * 2, height: height - inset * 2)
                    .padding(inset)
            }
            .animation(.spring(response: 0.35, dampingFraction: 0.6), value: isOn)
            // Пружина — лише для повзунка й кольору всередині. Без групи вона підхоплювала й переїзд самого тумблера,
            // коли `isOn` змінюється разом із розкладкою (тип правила вмикає й вимикає «Повторювати»): картка
            // перескакувала на нове місце, а тумблер окремо «доїжджав» до неї.
            .geometryGroup()
    }
}

struct LampToggleStyle: ToggleStyle {
    var large = false
    var onTrack = Theme.onTone
    var knob = Color.white

    func makeBody(configuration: Configuration) -> some View {
        Button {
            configuration.isOn.toggle()
        } label: {
            LampSwitch(isOn: configuration.isOn, large: large, onTrack: onTrack, knob: knob)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // Те саме для власного натискання: інакше анімація натискання кнопки підхоплює переїзд тумблера, коли
        // разом із ним зсувається вміст довкола (вимкнули «Повторювати» — прокрутка, що впирається в низ, підтягує картку).
        .geometryGroup()
        .sensoryFeedback(.selection, trigger: configuration.isOn)
        .accessibilityRepresentation {
            Toggle(isOn: configuration.$isOn) { configuration.label }
        }
    }
}
