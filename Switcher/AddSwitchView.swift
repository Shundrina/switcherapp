import SwiftData
import SwiftUI

struct AddSwitchView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var name = ""
    @State private var icon = Self.initialIcon
    @State private var tone = Self.initialTone
    @State private var previewIsOn = LaunchOptions.current.addPreview.startsOn
    @State private var isNameFocused = false
    @State private var note = ""
    @State private var isNoteFocused = false

    private var savedName: String {
        SwitchName.forSaving(name)
    }

    private static let initialIcon = SwitchIcon.check
    private static let initialTone = SwitchTone.amber

    /// Щойно відкрите вікно — без змін: натискання сповіщення його закриває.
    private var hasChanges: Bool {
        !name.isEmpty || !note.isEmpty || icon != Self.initialIcon || tone != Self.initialTone
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                SheetHeader(
                    confirmTitle: "Додати",
                    isConfirmEnabled: !savedName.isEmpty,
                    cancelIdentifier: "addSwitchCancelButton",
                    confirmIdentifier: "addSwitchSaveButton",
                    onCancel: { dismiss() },
                    onConfirm: save
                )
                Text("Новий перемикач")
                    .font(.title.bold())
                    .foregroundStyle(Theme.ink)
                    .padding(.horizontal, 4)
                field("Назва") {
                    let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
                    SwitchNameTextField(
                        text: $name,
                        isFocused: $isNameFocused,
                        placeholder: "Наприклад, «Вимкнула плиту»",
                        accessibilityIdentifier: "addSwitchNameField"
                    )
                    .padding(.horizontal, 16)
                    .frame(height: 56)
                    .background(Theme.surface, in: shape)
                    .overlay(shape.strokeBorder(Theme.ink, lineWidth: 2).opacity(isNameFocused ? 1 : 0))
                    Text(SwitchName.counterText(for: name))
                        .font(.footnote.weight(.medium))
                        .monospacedDigit()
                        .foregroundStyle(SwitchName.isOverLimit(name) ? Theme.warning : Theme.muted)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .padding(.horizontal, 4)
                        .accessibilityLabel(SwitchName.counterAccessibilityLabel(for: name))
                        .accessibilityIdentifier("addSwitchNameCounter")
                }
                field("Примітка") {
                    let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
                    // Поле займає всю рамку (відступи — всередині нього), тож дотик будь-де в ній дає фокус.
                    SwitchTextView(
                        kind: .note,
                        text: $note,
                        isFocused: $isNoteFocused,
                        placeholder: "Необов'язково",
                        textStyle: .body,
                        fontWeight: .regular,
                        textColor: Theme.ink,
                        placeholderColor: Color(uiColor: .placeholderText),
                        accessibilityIdentifier: "addSwitchNoteField",
                        insets: UIEdgeInsets(top: 18, left: 16, bottom: 18, right: 16),
                        minHeight: 56
                    )
                    .background(Theme.surface, in: shape)
                    .overlay(shape.strokeBorder(Theme.ink, lineWidth: 2).opacity(isNoteFocused ? 1 : 0))
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier("addSwitchNoteFrame")
                    Text(SwitchNote.counterText(for: note))
                        .font(.footnote.weight(.medium))
                        .monospacedDigit()
                        .foregroundStyle(Theme.muted)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .padding(.horizontal, 4)
                        .accessibilityLabel(SwitchNote.counterAccessibilityLabel(for: note))
                        .accessibilityIdentifier("addSwitchNoteCounter")
                }
                field("Колір") {
                    TonePicker(selection: $tone)
                }
                field("Значок") {
                    IconPicker(selection: $icon, tone: tone)
                }
                field("Вигляд у списку") {
                    preview
                }
            }
            .padding(16)
        }
        .background(Theme.background)
        .tint(Theme.ink)
        .presentationBackground(Theme.background)
        .presentationDragIndicator(.visible)
        .tracksUnsavedChanges(hasChanges)
        .task {
            // Картка-зразок сама вмикається й вимикається, щоб показати обидва стани.
            guard LaunchOptions.current.addPreview.togglesItself(reduceMotion: reduceMotion) else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1.6))
                previewIsOn.toggle()
            }
        }
    }

    private var preview: some View {
        HStack(spacing: 14) {
            SwitchCardLabel(
                name: savedName.isEmpty ? "Назва перемикача" : savedName,
                status: "Ще не перемикали",
                icon: icon,
                tone: tone,
                isOn: previewIsOn
            )
            LampSwitch(isOn: previewIsOn)
        }
        .padding(16)
        .switchCard(isOn: previewIsOn, tone: tone)
        .accessibilityHidden(true)
    }

    private func field(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .capsStyle()
                .padding(.horizontal, 4)
            content()
        }
    }

    private func save() {
        guard !savedName.isEmpty else { return }
        let item = SwitchItem(name: savedName, icon: icon, tone: tone)
        item.updateNote(to: note)
        modelContext.insert(item)
        dismiss()
    }
}

#Preview {
    AddSwitchView()
        .modelContainer(for: SwitchItem.self, inMemory: true)
}
