import SwiftData
import SwiftUI

struct AddSwitchView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(ReminderService.self) private var reminders: ReminderService?
    @Environment(NotificationHints.self) private var hints: NotificationHints?
    @State private var form = NewSwitchForm()
    @State private var previewIsOn = LaunchOptions.current.addPreview.startsOn
    @State private var isNameFocused = false
    @State private var isNoteFocused = false
    @State private var draftTarget: ReminderDraftTarget?
    @State private var isConfirmingDiscard = false

    private var savedName: String {
        form.savedName
    }

    private var permission: NotificationPermission {
        reminders?.permission ?? .notDetermined
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Новий перемикач")
                    .font(.title.bold())
                    .foregroundStyle(Theme.ink)
                    .padding(.horizontal, 4)
                field("Назва") {
                    let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
                    SwitchNameTextField(
                        text: $form.name,
                        isFocused: $isNameFocused,
                        placeholder: "Наприклад, «Вимкнула плиту»",
                        accessibilityIdentifier: "addSwitchNameField"
                    )
                    .padding(.horizontal, 16)
                    .frame(height: 56)
                    .background(Theme.surface, in: shape)
                    .overlay(shape.strokeBorder(Theme.ink, lineWidth: 2).opacity(isNameFocused ? 1 : 0))
                    Text(SwitchName.counterText(for: form.name))
                        .font(.footnote.weight(.medium))
                        .monospacedDigit()
                        .foregroundStyle(SwitchName.isOverLimit(form.name) ? Theme.warning : Theme.muted)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .padding(.horizontal, 4)
                        .accessibilityLabel(SwitchName.counterAccessibilityLabel(for: form.name))
                        .accessibilityIdentifier("addSwitchNameCounter")
                }
                field("Примітка") {
                    let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
                    // Поле займає всю рамку (відступи — всередині нього), тож дотик будь-де в ній дає фокус.
                    SwitchTextView(
                        kind: .note,
                        text: $form.note,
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
                    Text(SwitchNote.counterText(for: form.note))
                        .font(.footnote.weight(.medium))
                        .monospacedDigit()
                        .foregroundStyle(Theme.muted)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .padding(.horizontal, 4)
                        .accessibilityLabel(SwitchNote.counterAccessibilityLabel(for: form.note))
                        .accessibilityIdentifier("addSwitchNoteCounter")
                }
                field("Колір") {
                    TonePicker(selection: $form.tone)
                }
                field("Значок") {
                    IconPicker(selection: $form.icon, tone: form.tone)
                }
                field("Нагадування") {
                    reminderSection
                }
                // На розмірах доступності картка-зразок ламалася й займала пів екрана.
                if !typeSize.isAccessibilitySize {
                    field("Вигляд у списку") {
                        preview
                    }
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier("addSwitchPreview")
                }
            }
            .padding([.horizontal, .bottom], 16)
            .padding(.top, 12)
        }
        .pinnedSheetHeader(SheetHeader(
            confirmTitle: "Додати",
            isConfirmEnabled: !savedName.isEmpty,
            cancelIdentifier: "addSwitchCancelButton",
            confirmIdentifier: "addSwitchSaveButton",
            onCancel: cancel,
            onConfirm: save
        ))
        .background(Theme.background)
        .tint(Theme.ink)
        .presentationBackground(Theme.background)
        .presentationDragIndicator(.visible)
        .tracksUnsavedChanges(form.hasChanges)
        // Введене не губиться від випадкового змаху: аркуш лишається, а змах, як і «Скасувати», показує панель.
        .blocksSwipeDismiss(form.confirmsCancel, onAttempt: askToDiscard)
        .sheet(isPresented: $isConfirmingDiscard) {
            DiscardChangesPanel(message: NewSwitchForm.discardMessage(reminderCount: form.reminders.count),
                                idPrefix: "addSwitch") { dismiss() }
        }
        .sheet(item: $draftTarget) { target in
            ReminderEditorView(form: form, target: target) { draft in
                form.saveDraft(draft, target: target)
            } onDelete: {
                if case .existing(let index) = target, form.reminders.indices.contains(index) {
                    form.reminders.remove(at: index)
                }
            }
        }
        .closesOnNotificationTap { draftTarget = nil }
        .task {
            // Картка-зразок сама вмикається й вимикається, щоб показати обидва стани.
            guard LaunchOptions.current.addPreview.togglesItself(reduceMotion: reduceMotion) else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1.6))
                previewIsOn.toggle()
            }
        }
    }

    /// Той самий вигляд, що розділ «Нагадування» на екрані перемикача, але з чернетками: вони записуються
    /// лише на «Додати». Картки «Нагадування не прийдуть» тут немає — вона з'явиться на головному після «Додати».
    private var reminderSection: some View {
        let isDisabled = permission.showsDisabledNotice
        return VStack(alignment: .leading, spacing: 10) {
            VStack(spacing: 0) {
                ForEach(form.reminders.indices, id: \.self) { index in
                    ReminderRow(rule: form.reminders[index], isDisabled: isDisabled) {
                        draftTarget = .existing(index)
                    }
                    ReminderRow.separator
                }
                AddReminderButton { draftTarget = .new }
            }
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            if form.reminders.isEmpty {
                Text("Необов'язково. Нагадаю, якщо забудете перемкнути.")
                    .wrapsWholeWords()
                    .font(.footnote)
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 4)
                    .accessibilityIdentifier("addSwitchRemindersNote")
            } else if let line = hints?.newSwitchActionsHintLine(for: form.reminders, permission: permission) {
                ActionsHintLine(text: line, identifier: "addSwitchActionsHint")
            }
        }
    }

    private var preview: some View {
        HStack(spacing: 14) {
            SwitchCardLabel(
                name: savedName.isEmpty ? ReminderFormatting.namePlaceholder : savedName,
                status: "Ще не перемикали",
                icon: form.icon,
                tone: form.tone,
                isOn: previewIsOn
            )
            LampSwitch(isOn: previewIsOn)
        }
        .padding(16)
        .switchCard(isOn: previewIsOn, tone: form.tone)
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

    private func cancel() {
        if form.confirmsCancel {
            askToDiscard()
        } else {
            dismiss()
        }
    }

    /// Панель «Не зберігати» — на «Скасувати» і на змах униз. Поки видно панель, поле без фокуса: інакше клавіатура
    /// закриває її кнопки. Після «Продовжити редагування» UIKit сам повертає клавіатуру в те саме поле (так і
    /// задумано: людина повертається туди, де була).
    private func askToDiscard() {
        isNameFocused = false
        isNoteFocused = false
        isConfirmingDiscard = true
    }

    private func save() {
        guard form.add(to: modelContext, at: .now, reminders: reminders, hints: hints) != nil else { return }
        dismiss()
    }
}

#Preview {
    AddSwitchView()
        .modelContainer(for: SwitchItem.self, inMemory: true)
}
