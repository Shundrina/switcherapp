import SwiftUI

struct TonePicker: View {
    @Binding var selection: SwitchTone

    var body: some View {
        HStack(spacing: 10) {
            ForEach(SwitchTone.allCases) { tone in
                let isSelected = tone == selection
                Button {
                    selection = tone
                } label: {
                    ZStack {
                        Circle()
                            .strokeBorder(Theme.ink, lineWidth: 3)
                            .opacity(isSelected ? 1 : 0)
                        Circle()
                            .fill(tone.color)
                            .padding(isSelected ? 7 : 0)
                    }
                    .frame(width: 44, height: 44)
                    .animation(.spring(response: 0.35, dampingFraction: 0.6), value: isSelected)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(tone.title)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
                .accessibilityIdentifier("toneOption_\(tone.rawValue)")
            }
        }
        .sensoryFeedback(.selection, trigger: selection)
    }
}

struct IconPicker: View {
    @Binding var selection: SwitchIcon
    let tone: SwitchTone
    @State private var isShowingAllIcons = false

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 4)

    var body: some View {
        LazyVGrid(columns: columns, spacing: 10) {
            ForEach(SwitchIcon.featured) { icon in
                let isSelected = icon == selection
                Button {
                    selection = icon
                } label: {
                    IconCell(isSelected: isSelected, tone: tone, height: 56) {
                        SwitchIconImage(icon: icon, size: 25)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(icon.title)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
                .accessibilityIdentifier("iconOption_\(icon.rawValue)")
            }
            moreCell
        }
        .sensoryFeedback(.selection, trigger: selection)
        .sheet(isPresented: $isShowingAllIcons) {
            AllIconsView(selection: $selection, tone: tone)
        }
        .closesOnNotificationTap { isShowingAllIcons = false }
    }

    private var moreCell: some View {
        let shown = SwitchIcon.moreCellIcon(for: selection)
        return Button {
            isShowingAllIcons = true
        } label: {
            IconCell(isSelected: shown != nil, tone: tone, height: 56) {
                if let shown {
                    SwitchIconImage(icon: shown, size: 25)
                } else {
                    Image(systemName: "ellipsis")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(Theme.muted)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(shown?.title ?? "Усі значки")
        .accessibilityHint(shown == nil ? "" : "Відкрити всі значки")
        .accessibilityAddTraits(shown != nil ? .isSelected : [])
        .accessibilityIdentifier(shown.map { "iconOption_\($0.rawValue)" } ?? "iconOptionMore")
    }
}

struct AllIconsView: View {
    @Binding var selection: SwitchIcon
    let tone: SwitchTone
    @Environment(\.dismiss) private var dismiss

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 6)

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack {
                    Button("Скасувати") { dismiss() }
                        .font(.body.weight(.medium))
                        .frame(minHeight: 44)
                    Spacer()
                }
                Text("Усі значки")
                    .font(.title.bold())
                    .foregroundStyle(Theme.ink)
                    .padding(.horizontal, 4)
                    .accessibilityAddTraits(.isHeader)
                ForEach(SwitchIcon.sections) { section in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(section.title)
                            .capsStyle()
                            .padding(.horizontal, 4)
                            .accessibilityAddTraits(.isHeader)
                        LazyVGrid(columns: columns, spacing: 8) {
                            ForEach(section.icons) { icon in
                                option(icon)
                            }
                        }
                    }
                }
            }
            .padding(16)
        }
        .background(Theme.background)
        .tint(Theme.ink)
        .presentationBackground(Theme.background)
        .presentationDragIndicator(.visible)
    }

    private func option(_ icon: SwitchIcon) -> some View {
        let isSelected = icon == selection
        return Button {
            selection = icon
            dismiss()
        } label: {
            IconCell(isSelected: isSelected, tone: tone, height: 52) {
                SwitchIconImage(icon: icon, size: 23)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(icon.title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("allIconsOption_\(icon.rawValue)")
    }
}

/// Значок у кольорі перемикача (`SwitchTone.iconCellColors`); вибір видно ще й з тла й рамки.
private struct IconCell<Content: View>: View {
    let isSelected: Bool
    let tone: SwitchTone
    let height: CGFloat
    @ViewBuilder let content: Content

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        let colors = tone.iconCellColors(isSelected: isSelected)
        content
            .foregroundStyle(colors.symbol)
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .background(colors.background, in: shape)
            .overlay(shape.strokeBorder(Theme.ink, lineWidth: 2).opacity(isSelected ? 1 : 0))
            .animation(.easeInOut(duration: 0.2), value: isSelected)
    }
}
