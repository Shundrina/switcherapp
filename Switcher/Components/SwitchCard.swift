import SwiftUI

struct FloodBackground: View {
    let isOn: Bool
    let color: Color
    var origin = UnitPoint(x: 0.88, y: 0.5)
    var base = Theme.surface

    var body: some View {
        GeometryReader { geometry in
            // Діаметр, якого вистачає, щоб коло накрило найдальший кут картки.
            let diameter = 2 * hypot(geometry.size.width, geometry.size.height)
            Circle()
                .fill(color)
                .frame(width: diameter, height: diameter)
                .scaleEffect(isOn ? 1 : 0.001)
                .position(x: geometry.size.width * origin.x, y: geometry.size.height * origin.y)
        }
        .background(base)
        .animation(.easeInOut(duration: 0.55), value: isOn)
    }
}

/// Символ значка розміром `size` з урахуванням оптичного вирівнювання; колір — від `foregroundStyle`.
/// Для VoiceOver схований: назву значка дає кнопка чи кружечок довкола. Інакше SwiftUI сам читає назву
/// символу, а `checkmark` ще й позначає кнопку вибраною.
struct SwitchIconImage: View {
    let icon: SwitchIcon
    let size: CGFloat

    var body: some View {
        icon.image
            .font(.system(size: size * icon.opticalScale))
            .accessibilityHidden(true)
    }
}

/// Значок у кольорі перемикача на кружечку (`SwitchTone.iconColors`).
struct IconBubble: View {
    let icon: SwitchIcon
    let tone: SwitchTone
    let isOn: Bool
    var size: CGFloat = 48

    var body: some View {
        let colors = tone.iconColors(isOn: isOn)
        SwitchIconImage(icon: icon, size: size * 0.46)
            .foregroundStyle(colors.symbol)
            .frame(width: size, height: size)
            .background(colors.background, in: Circle())
            .animation(.easeInOut(duration: 0.3), value: isOn)
            .animation(.easeInOut(duration: 0.2), value: tone)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(icon.title)
    }
}

struct SwitchCardLabel: View {
    let name: String
    let status: String
    let icon: SwitchIcon
    let tone: SwitchTone
    let isOn: Bool

    var body: some View {
        HStack(spacing: 14) {
            IconBubble(icon: icon, tone: tone, isOn: isOn)
            SwitchCardText(name: name, status: status, isOn: isOn)
            Spacer(minLength: 0)
        }
        .animation(.easeInOut(duration: 0.3), value: isOn)
    }
}

/// Назва й стан перемикача на картці.
struct SwitchCardText: View {
    let name: String
    let status: String
    let isOn: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(name)
                .font(.headline)
                .wrapsWholeWords()
                .foregroundStyle(isOn ? Theme.onTone : Theme.ink)
            Text(status)
                .font(.footnote.weight(.medium))
                .monospacedDigit()
                .wrapsWholeWords()
                .foregroundStyle(isOn ? Theme.onTone.opacity(0.8) : Theme.muted)
        }
        .animation(.easeInOut(duration: 0.3), value: isOn)
    }
}

extension View {
    func switchCard(isOn: Bool, tone: SwitchTone, cornerRadius: CGFloat = 24, origin: UnitPoint = UnitPoint(x: 0.88, y: 0.5)) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        // `clipShape` обрізає лише малювання: коло тла, що розтікається далеко за картку, і далі
        // перехоплювало б натискання на сусідні елементи. Зону натискання обмежує `contentShape`.
        return background(FloodBackground(isOn: isOn, color: tone.color, origin: origin))
            .clipShape(shape)
            .contentShape(shape)
    }
}
