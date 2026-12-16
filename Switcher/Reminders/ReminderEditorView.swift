import SwiftData
import SwiftUI

enum ReminderEditorTarget: Identifiable {
    case new
    case existing(ReminderRule)

    var id: String {
        switch self {
        case .new: "new"
        case .existing(let rule): rule.uuid.uuidString
        }
    }
}

/// Вікно правила. Відкрите з екрана перемикача, редагує збережене правило: «Зберегти» й «Видалити нагадування»
/// одразу пишуть у сховище й переплановують сповіщення. Відкрите з вікна «Новий перемикач», редагує
/// нагадування-чернетку: назва, значок і колір — з форми, перемикач вимкнений (новий завжди такий), «Зберегти»
/// й «Видалити нагадування» міняють лише форму, сховища не чіпають.
struct ReminderEditorView: View {
    private let source: Source
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(ReminderService.self) private var reminders: ReminderService?
    @Environment(NotificationHints.self) private var hints: NotificationHints?
    @Environment(\.openURL) private var openURL
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.calendar) private var calendar
    @Environment(\.timeZone) private var timeZone
    @State private var draft: ReminderRuleDraft
    /// З чого почали: інша чернетка — незбережені зміни.
    @State private var initialDraft: ReminderRuleDraft
    /// Порожнє поле — число 0, тож «Зберегти» неактивна.
    @State private var amountText: String
    @State private var isAmountFocused = false
    @State private var repeatCountText: String
    @State private var isRepeatCountFocused = false
    @State private var repeatIntervalText: String
    @State private var isRepeatIntervalFocused = false
    @State private var isShowingRepeats = false
    @State private var isConfirmingDiscard = false
    /// Ширина полів чисел росте з розміром шрифту, щоб три цифри не обрізалися.
    @ScaledMetric(relativeTo: .title3) private var amountFieldWidth: CGFloat = 76
    @ScaledMetric(relativeTo: .title3) private var amountFieldHeight: CGFloat = 52

    private enum Source {
        /// Правило збереженого перемикача.
        case stored(SwitchItem, ReminderEditorTarget)
        /// Чернетка вікна «Новий перемикач»: `save` додає чи замінює її у формі, `delete` — прибирає.
        case draft(NewSwitchForm, ReminderDraftTarget, save: (ReminderRuleDraft) -> Void, delete: () -> Void)
    }

    init(item: SwitchItem, target: ReminderEditorTarget) {
        let draft = switch target {
        case .new: ReminderRuleDraft()
        case .existing(let rule): ReminderRuleDraft(rule: rule)
        }
        self.init(source: .stored(item, target), draft: draft)
    }

    init(form: NewSwitchForm, target: ReminderDraftTarget, onSave: @escaping (ReminderRuleDraft) -> Void,
         onDelete: @escaping () -> Void) {
        let draft = switch target {
        case .new: ReminderRuleDraft()
        case .existing(let index): form.reminders.indices.contains(index) ? form.reminders[index] : ReminderRuleDraft()
        }
        self.init(source: .draft(form, target, save: onSave, delete: onDelete), draft: draft)
    }

    private init(source: Source, draft: ReminderRuleDraft) {
        self.source = source
        _draft = State(initialValue: draft)
        _initialDraft = State(initialValue: draft)
        _amountText = State(initialValue: String(draft.amount))
        _repeatCountText = State(initialValue: String(draft.repeatCount))
        _repeatIntervalText = State(initialValue: String(draft.repeatIntervalAmount))
    }

    private var existingRule: ReminderRule? {
        if case .stored(_, .existing(let rule)) = source { rule } else { nil }
    }

    private var isNew: Bool {
        switch source {
        case .stored(_, let target): if case .new = target { true } else { false }
        case .draft(_, let target, _, _): target == .new
        }
    }

    private var name: String {
        switch source {
        case .stored(let item, _): item.name
        // Як назву збережуть: без пробілів по краях, з самих пробілів — порожня (у прикладі — заглушка).
        case .draft(let form, _, _, _): form.savedName
        }
    }

    private var icon: SwitchIcon {
        switch source {
        case .stored(let item, _): item.icon
        case .draft(let form, _, _, _): form.icon
        }
    }

    private var tone: SwitchTone {
        switch source {
        case .stored(let item, _): item.tone
        case .draft(let form, _, _, _): form.tone
        }
    }

    /// Незбережені зміни: чернетка вже не та, з якої почало вікно.
    private var hasChanges: Bool {
        draft != initialDraft
    }

    /// Новий перемикач — вимкнений.
    private var isOn: Bool {
        switch source {
        case .stored(let item, _): item.isOn
        case .draft: false
        }
    }

    var body: some View {
        // Головне вікно — зі своєю закріпленою шапкою замість панелі навігації, як інші аркуші; «Скасувати» / «Зберегти»
        // лише тут, а чернетка спільна, тож повернення з «Повторів» нічого не губить. «Повтори» — із системною
        // панеллю: кнопка «назад» і свайп назад — системні.
        NavigationStack {
            mainScreen
                // Не показується (панель схована), але з нього підпис системної кнопки «‹ Нагадування».
                .navigationTitle("Нагадування")
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(isPresented: $isShowingRepeats) {
                    repeatScreen
                        .navigationTitle("Повтори")
                        .navigationBarTitleDisplayMode(.inline)
                }
        }
        .tint(Theme.ink)
        .presentationBackground(Theme.background)
        .presentationDragIndicator(.visible)
        .tracksUnsavedChanges(hasChanges)
        // Змінене правило не губиться від випадкового змаху вниз: аркуш лишається, а змах, як і «Скасувати», показує
        // панель — і з головного вікна, і з «Повторів».
        .blocksSwipeDismiss(hasChanges, onAttempt: askToDiscard)
        .sheet(isPresented: $isConfirmingDiscard) {
            DiscardChangesPanel(message: ReminderRuleDraft.discardMessage(isNew: isNew), idPrefix: "reminder") {
                dismiss()
            }
        }
        .onChange(of: amountText) { _, text in
            draft.amount = Int(text) ?? 0
        }
        .onChange(of: repeatCountText) { _, text in
            draft.repeatCount = Int(text) ?? 0
        }
        .onChange(of: repeatIntervalText) { _, text in
            draft.repeatIntervalAmount = Int(text) ?? 0
        }
    }

    private var mainScreen: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                // Жирне «нагадування» на найбільших розмірах шрифту ширше за екран — заголовок
                // росте лише до розміру, на якому слово ще влазить.
                Text(isNew ? "Нове нагадування" : "Нагадування")
                    .font(.title.bold())
                    .dynamicTypeSize(...DynamicTypeSize.accessibility2)
                    .foregroundStyle(Theme.ink)
                    .padding(.horizontal, 4)
                // Смужка — до того, як людина щось налаштує: зберегти можна, але нагадування не прийде.
                VStack(alignment: .leading, spacing: 12) {
                    if reminders?.permission.showsDisabledNotice == true {
                        disabledStrip
                    }
                    summaryCard(identifier: "reminderSummary")
                }
                OptionRow(
                    options: [ReminderKind.afterDuration, .atTime],
                    selection: $draft.kind,
                    title: \.title,
                    identifier: { "reminderKindOption_\($0.rawValue)" }
                )
                field("Коли") {
                    OptionRow(
                        options: [ReminderCondition.on, .off, .always],
                        selection: $draft.condition,
                        title: \.title,
                        identifier: { "reminderConditionOption_\($0.rawValue)" }
                    )
                }
                switch draft.kind {
                case .afterDuration: durationField
                case .atTime:
                    field("О") { timePicker }
                    field("Дні") {
                        // Двобуквені підписи читаються й так: на найбільших розмірах шрифту кружечки
                        // не ростуть далі, щоб тиждень займав два рядки, а не пів екрана.
                        WeekdayPicker(selection: $draft.weekdays)
                            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                    }
                }
                repeatCard
                if draft.isTimingValid {
                    VStack(alignment: .leading, spacing: 8) {
                        preview
                        // Лише з дозволом: без нього сповіщень, а отже й кнопок, не буде.
                        if reminders?.permission == .allowed {
                            // Назва другої кнопки — з чернетки.
                            ActionsHintLine(text: ReminderFormatting.actionsHintLine(draft.snooze),
                                            identifier: "reminderActionsHint")
                        }
                    }
                }
                if !isNew {
                    Button(role: .destructive, action: deleteRule) {
                        Text("Видалити нагадування")
                            .wrapsWholeWords()
                            .multilineTextAlignment(.center)
                            .font(.body.weight(.semibold))
                            .foregroundStyle(Theme.warning)
                            .frame(maxWidth: .infinity, minHeight: 52)
                            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("reminderDeleteButton")
                }
            }
            .padding([.horizontal, .bottom], 16)
            .padding(.top, 12)
        }
        .scrollDismissesKeyboard(.immediately)
        .pinnedSheetHeader(SheetHeader(
            confirmTitle: "Зберегти",
            isConfirmEnabled: draft.canSave,
            cancelIdentifier: "reminderEditorCancelButton",
            confirmIdentifier: "reminderEditorSaveButton",
            onCancel: cancel,
            onConfirm: save
        ))
        .background(Theme.background)
    }

    private var repeatScreen: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                summaryCard(identifier: "reminderRepeatSummary")
                repeatCountField
                repeatIntervalField
                if draft.kind == .atTime {
                    note("Повтори плануються на тиждень наперед. Якщо тиждень не відкривати застосунок, приходитиме лише перше нагадування.")
                        .accessibilityIdentifier("reminderRepeatWeekNote")
                }
                // Некоректні числа підказують тексти під полями.
                if draft.repeatSettings.isValid {
                    note(ReminderFormatting.repeatExplanation(draft.repeatSettings))
                        .accessibilityIdentifier("reminderRepeatExplanation")
                }
            }
            .padding(16)
        }
        .scrollDismissesKeyboard(.immediately)
        .background(Theme.background)
        .accessibilityIdentifier("reminderRepeatScreen")
    }

    /// Картка кольору перемикача, як увімкнений перемикач: темний текст і значок на світлому кружечку,
    /// однаково в обох темах. Речення читається VoiceOver одним елементом; значок — лише прикраса.
    private func summaryCard(identifier: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            if !typeSize.isAccessibilitySize {
                IconBubble(icon: icon, tone: tone, isOn: true, size: 40)
                    .accessibilityHidden(true)
            }
            Text(draft.summarySentence)
                .wrapsWholeWords()
                .font(.body.weight(.semibold))
                .foregroundStyle(Theme.onTone)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: typeSize.isAccessibilitySize ? nil : 40, alignment: .leading)
        }
        .padding(16)
        .background(tone.color, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(draft.summarySentence)
        .accessibilityIdentifier(identifier)
    }

    private var durationField: some View {
        field("Через") {
            numberWithUnits(ReminderAmountField(text: $amountText, isFocused: $isAmountFocused),
                            isFocused: isAmountFocused) {
                OptionRow(
                    options: [ReminderUnit.minutes, .hours, .days],
                    selection: $draft.unit,
                    title: \.shortTitle,
                    accessibilityTitle: \.title,
                    identifier: { "reminderUnitOption_\($0.rawValue)" }
                )
            }
        }
    }

    private var repeatCountField: some View {
        let length = Binding<RepeatLength>(
            get: { draft.repeatsUntilToggled ? .untilToggled : .count },
            set: { draft.repeatsUntilToggled = $0 == .untilToggled }
        )
        return field("Скільки разів") {
            VStack(alignment: .leading, spacing: 8) {
                OptionRow(
                    options: [RepeatLength.count, .untilToggled],
                    selection: length,
                    title: \.title,
                    identifier: { "reminderRepeatCountOption_\($0.rawValue)" }
                )
                if draft.repeatsUntilToggled {
                    note("iPhone тримає до 64 сповіщень наперед, тож повтори поповнюються, коли ви відкриваєте застосунок.")
                        .accessibilityIdentifier("reminderRepeatUntilToggledNote")
                } else {
                    // На великих розмірах шрифту підпис — під полем: поруч «першого» не влазить і рветься
                    // посеред слова.
                    let layout = typeSize.isAccessibilitySize
                        ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
                        : AnyLayout(HStackLayout(spacing: 10))
                    layout {
                        styledNumberField(
                            ReminderAmountField(text: $repeatCountText, isFocused: $isRepeatCountFocused,
                                                maxDigits: 2, fieldIdentifier: "reminderRepeatCountField",
                                                doneButtonIdentifier: "reminderRepeatCountDoneButton",
                                                fieldLabel: "Скільки разів після першого"),
                            isFocused: isRepeatCountFocused
                        )
                        // Зміст підпису вже в мітці поля («Скільки разів після першого») — VoiceOver не читає його вдруге.
                        Text(ReminderFormatting.repeatCountCaption(draft.repeatCount))
                            .wrapsWholeWords()
                            .font(.body.weight(.medium))
                            .foregroundStyle(Theme.ink)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityHidden(true)
                    }
                    if !ReminderRepeatSettings.countRange.contains(draft.repeatCount) {
                        note("Вкажіть число від 1 до 30")
                    }
                }
            }
        }
    }

    private var repeatIntervalField: some View {
        field("Кожні") {
            VStack(alignment: .leading, spacing: 8) {
                numberWithUnits(
                    ReminderAmountField(text: $repeatIntervalText, isFocused: $isRepeatIntervalFocused,
                                        fieldIdentifier: "reminderRepeatIntervalField",
                                        doneButtonIdentifier: "reminderRepeatIntervalDoneButton",
                                        fieldLabel: "Інтервал повторів"),
                    isFocused: isRepeatIntervalFocused
                ) {
                    OptionRow(
                        options: [ReminderRepeatUnit.minutes, .hours],
                        selection: $draft.repeatIntervalUnit,
                        title: \.shortTitle,
                        accessibilityTitle: \.title,
                        identifier: { "reminderRepeatIntervalUnitOption_\($0.rawValue)" }
                    )
                }
                if !ReminderRepeatSettings.intervalRange.contains(draft.repeatIntervalAmount) {
                    note("Вкажіть число від 1 до 120")
                }
            }
        }
    }

    private func numberWithUnits(_ field: ReminderAmountField, isFocused: Bool,
                                 @ViewBuilder units: () -> some View) -> some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
            : AnyLayout(HStackLayout(spacing: 10))
        return layout {
            styledNumberField(field, isFocused: isFocused)
            units()
        }
    }

    private func styledNumberField(_ field: ReminderAmountField, isFocused: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        return field
            .frame(width: amountFieldWidth, height: amountFieldHeight)
            .background(Theme.surface, in: shape)
            .overlay(shape.strokeBorder(isFocused ? Theme.ink : Theme.fieldBorder, lineWidth: isFocused ? 2 : 1.5))
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .wrapsWholeWords()
            .font(.footnote)
            .foregroundStyle(Theme.muted)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 4)
    }

    /// Коліщатко показує час у поясі `\.timeZone`, а не в поясі `\.calendar`: без цього година на коліщатку й у правилі могли б розійтися.
    private var clockCalendar: Calendar {
        var calendar = calendar
        calendar.timeZone = timeZone
        return calendar
    }

    /// Українська локаль — 24 год без AM/PM, хоч би яка мова телефона.
    private var timePicker: some View {
        let time = Binding(
            get: { draft.time(in: clockCalendar) },
            set: { draft.setTime($0, in: clockCalendar) }
        )
        return DatePicker("О", selection: time, displayedComponents: .hourAndMinute)
            .datePickerStyle(.wheel)
            .labelsHidden()
            .environment(\.locale, Locale(identifier: "uk_UA"))
            .accessibilityIdentifier("reminderTimePicker")
            .frame(maxWidth: .infinity)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    /// На великих розмірах шрифту тумблер — під текстом, щоб «Повторювати» не рвалося.
    private var repeatCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 8) {
                    repeatText
                    repeatToggle
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                HStack(spacing: 12) {
                    repeatText
                    Spacer()
                    repeatToggle
                }
            }
            if draft.repeats {
                Rectangle()
                    .fill(Theme.line)
                    .frame(height: 1)
                repeatSettingsRow
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    /// Якщо значення поруч з назвою не влазить (великий шрифт, «поки не перемкну»), воно переходить під назву.
    private var repeatSettingsRow: some View {
        let value = ReminderFormatting.repeatSettingsValue(draft.repeatSettings)
        let valueColor = draft.repeatSettings.isValid ? Theme.muted : Theme.warning
        let title = Text("Налаштувати повтори")
            .wrapsWholeWords()
            .font(.body.weight(.medium))
            .foregroundStyle(Theme.ink)
        let valueText = Text(value)
            .wrapsWholeWords()
            .font(.subheadline)
            .foregroundStyle(valueColor)
        return Button {
            isShowingRepeats = true
        } label: {
            HStack(spacing: 8) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) {
                        title.lineLimit(1)
                        Spacer(minLength: 8)
                        valueText.lineLimit(1)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        ViewThatFits(in: .horizontal) {
                            title.lineLimit(1)
                            // «Налаштувати» на найбільших розмірах шрифту ширше за рядок: кожне слово
                            // окремим рядком і трохи зменшується, а не рветься.
                            VStack(alignment: .leading, spacing: 0) {
                                titleWord("Налаштувати")
                                titleWord("повтори")
                            }
                        }
                        valueText.fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.muted)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Налаштувати повтори")
        .accessibilityValue(value)
        .accessibilityIdentifier("reminderRepeatSettingsRow")
    }

    private func titleWord(_ word: String) -> some View {
        Text(word)
            .font(.body.weight(.medium))
            .foregroundStyle(Theme.ink)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
    }

    private var repeatText: some View {
        // Одне довге слово: на найбільших розмірах шрифту трохи зменшується, а не рветься.
        Text("Повторювати")
            .font(.body.weight(.medium))
            .foregroundStyle(Theme.ink)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
    }

    /// Доріжка ввімкненого тумблера — колір тексту теми: контрастна до картки і в світлій, і в темній темі.
    private var repeatToggle: some View {
        Toggle("Повторювати", isOn: $draft.repeats)
            .labelsHidden()
            .toggleStyle(LampToggleStyle(onTrack: Theme.ink, knob: Theme.surface))
            .accessibilityIdentifier("reminderRepeatToggle")
    }

    /// Заголовок і текст — як у справжньому сповіщенні; для «у певний час» текст за поточним станом
    /// перемикача. З некоректним часом рядка немає: підказку показує речення-підсумок.
    private var preview: some View {
        let body = draft.previewBody(isOn: isOn)
        return Text(ReminderFormatting.previewLine(name: name, body: body))
            .wrapsWholeWords()
            .font(.footnote)
            .foregroundStyle(Theme.muted)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 4)
            .accessibilityLabel(ReminderFormatting.previewAccessibilityLabel(name: name, body: body))
            .accessibilityIdentifier("reminderNotificationPreview")
    }

    /// Без дозволу на сповіщення: правило збережеться, але не прийде.
    private var disabledStrip: some View {
        HStack(alignment: .top, spacing: 12) {
            if !typeSize.isAccessibilitySize {
                NotificationsDisabledBubble(size: 32)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text("Нагадування збережеться, але не прийде, доки сповіщення для Switcher вимкнено.")
                    .wrapsWholeWords()
                    .font(.subheadline)
                    .foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("reminderEditorDisabledNotice")
                Button {
                    if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
                        openURL(url)
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text("Відкрити Параметри")
                            .wrapsWholeWords()
                            .font(.subheadline.weight(.semibold))
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.bold))
                    }
                    .foregroundStyle(Theme.ink)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Відкрити Параметри")
                .accessibilityIdentifier("reminderEditorSettingsButton")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func field(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .wrapsWholeWords()
                .capsStyle()
                .padding(.horizontal, 4)
            content()
        }
    }

    private func save() {
        guard draft.canSave else { return }
        switch source {
        case .stored(let item, let target):
            switch target {
            case .existing(let rule):
                draft.apply(to: rule, at: .now)
            case .new:
                let rule = draft.makeRule(at: .now)
                modelContext.insert(rule)
                rule.item = item
                // Нове правило повертає на головний картку «Сповіщення вимкнено», відкладену «Не зараз».
                hints?.didSaveNewRule()
            }
            try? modelContext.save()
            dismiss()
            Task {
                // Дозвіл питають при збереженні першого правила; план складається в будь-якому разі.
                await reminders?.requestPermissionIfNeeded()
                await reminders?.reschedule()
            }
        case .draft(_, _, let saveDraft, _):
            // Приховане некоректне число форма лишає як було (`NewSwitchForm.saveDraft`).
            saveDraft(draft)
            dismiss()
            // Дозвіл питають при збереженні першої чернетки, як і першого правила; планувати ще нічого.
            Task { await reminders?.requestPermissionIfNeeded() }
        }
    }

    /// Зі змінами — панель «Не зберігати» / «Продовжити редагування», без змін — закриває одразу.
    private func cancel() {
        if hasChanges {
            askToDiscard()
        } else {
            dismiss()
        }
    }

    /// Панель «Не зберігати» — на «Скасувати» і на змах униз. Поки видно панель, поля чисел без фокуса: інакше
    /// клавіатура закриває її кнопки. Поля «Повторів» — теж: змах униз буває й на екрані «Повтори». Після
    /// «Продовжити редагування» UIKit сам повертає клавіатуру в те саме поле.
    private func askToDiscard() {
        isAmountFocused = false
        isRepeatCountFocused = false
        isRepeatIntervalFocused = false
        isConfirmingDiscard = true
    }

    /// Без підтвердження: правило легко додати знову.
    private func deleteRule() {
        switch source {
        case .stored:
            guard let rule = existingRule else { return }
            modelContext.delete(rule)
            try? modelContext.save()
            dismiss()
            Task { await reminders?.reschedule() }
        case .draft(_, _, _, let deleteDraft):
            deleteDraft()
            dismiss()
        }
    }
}

/// Кожен сегмент — окрема кнопка на всю свою частину доріжки. На великих розмірах шрифту доріжка
/// вертикальна, щоб слова не рвалися.
private struct OptionRow<Value: Hashable>: View {
    let options: [Value]
    @Binding var selection: Value
    let title: KeyPath<Value, String>
    var accessibilityTitle: KeyPath<Value, String>?
    let identifier: (Value) -> String
    @Environment(\.dynamicTypeSize) private var typeSize
    @Namespace private var thumb

    /// Відступ плашки від країв доріжки; заокруглення плашки — менше на стільки ж, щоб краї йшли рівно.
    private let inset: CGFloat = 4
    private let cornerRadius: CGFloat = 14

    var body: some View {
        let isLarge = typeSize.isAccessibilitySize
        let layout = isLarge ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(spacing: 0))
        layout {
            ForEach(options, id: \.self) { option in
                let isSelected = option == selection
                Button {
                    selection = option
                } label: {
                    Text(option[keyPath: title])
                        .wrapsWholeWords()
                        .font(.subheadline.weight(.semibold))
                        .multilineTextAlignment(.center)
                        .lineLimit(isLarge ? nil : 2)
                        .minimumScaleFactor(isLarge ? 1 : 0.8)
                        .foregroundStyle(isSelected ? Theme.background : Theme.ink)
                        .padding(.horizontal, (isLarge ? 16 : 6) + inset)
                        // `inset` — завжди: інакше дворядковий текст на великому шрифті вилазить за плашку.
                        .padding(.vertical, (isLarge ? 8 : 0) + inset)
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .background {
                            if isSelected {
                                RoundedRectangle(cornerRadius: cornerRadius - inset, style: .continuous)
                                    .fill(Theme.ink)
                                    .padding(inset)
                                    .matchedGeometryEffect(id: "thumb", in: thumb)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(option[keyPath: accessibilityTitle ?? title])
                .accessibilityAddTraits(isSelected ? .isSelected : [])
                .accessibilityIdentifier(identifier(option))
            }
        }
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .animation(.snappy(duration: 0.12), value: selection)
        .sensoryFeedback(.selection, trigger: selection)
    }
}

private struct WeekdayPicker: View {
    @Binding var selection: ReminderWeekdays
    /// Не менше 44 pt — найменша зручна ціль для пальця.
    @ScaledMetric(relativeTo: .subheadline) private var size: CGFloat = 44

    private static let days: [(day: ReminderWeekdays, title: String, name: String, id: String)] = [
        (.monday, "Пн", "понеділок", "mon"), (.tuesday, "Вт", "вівторок", "tue"),
        (.wednesday, "Ср", "середа", "wed"), (.thursday, "Чт", "четвер", "thu"),
        (.friday, "Пт", "п'ятниця", "fri"), (.saturday, "Сб", "субота", "sat"),
        (.sunday, "Нд", "неділя", "sun")
    ]

    var body: some View {
        // Не `LazyVGrid`: лінива сітка не створює кружечків поза екраном, і VoiceOver їх не бачить.
        WrappingRowsLayout(spacing: 8) {
            ForEach(Self.days, id: \.id) { day in
                let isSelected = selection.contains(day.day)
                Button {
                    if isSelected {
                        selection.remove(day.day)
                    } else {
                        selection.insert(day.day)
                    }
                } label: {
                    Text(day.title)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .foregroundStyle(isSelected ? Theme.background : Theme.ink)
                        .frame(width: size, height: size)
                        .background(isSelected ? Theme.ink : Theme.surface, in: Circle())
                        // Невибраний кружечок у темній темі майже зливається з тлом — тонка обвідка.
                        .overlay(Circle().strokeBorder(Theme.muted.opacity(isSelected ? 0 : 0.35), lineWidth: 1))
                        .contentShape(Circle())
                        .animation(.easeInOut(duration: 0.2), value: isSelected)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(day.name)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
                .accessibilityIdentifier("reminderWeekday_\(day.id)")
            }
        }
        .sensoryFeedback(.selection, trigger: selection)
    }
}

/// Однакові за розміром елементи рядками на всю ширину: скільки влазить у рядок, з рівними проміжками
/// (не менше `spacing`); решта — у наступних рядках тими самими колонками.
private struct WrappingRowsLayout: Layout {
    let spacing: CGFloat

    private func metrics(width: CGFloat?, subviews: Subviews) -> (item: CGSize, columns: Int, gap: CGFloat) {
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        let item = CGSize(width: sizes.map(\.width).max() ?? 0, height: sizes.map(\.height).max() ?? 0)
        guard let width, width.isFinite, item.width > 0 else { return (item, max(subviews.count, 1), spacing) }
        let fitting = Int((width + spacing) / (item.width + spacing))
        let columns = max(1, min(subviews.count, fitting))
        let gap = columns > 1 ? (width - CGFloat(columns) * item.width) / CGFloat(columns - 1) : 0
        return (item, columns, max(gap, spacing))
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let (item, columns, gap) = metrics(width: proposal.width, subviews: subviews)
        let rows = (subviews.count + columns - 1) / columns
        // Без скінченної ширини — ідеальна: усі в один рядок з найменшими проміжками.
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil }
            ?? (CGFloat(columns) * item.width + CGFloat(columns - 1) * gap)
        return CGSize(width: width, height: CGFloat(rows) * item.height + CGFloat(max(rows - 1, 0)) * spacing)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let (item, columns, gap) = metrics(width: bounds.width, subviews: subviews)
        for (index, subview) in subviews.enumerated() {
            let x = bounds.minX + CGFloat(index % columns) * (item.width + gap)
            let y = bounds.minY + CGFloat(index / columns) * (item.height + spacing)
            subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(item))
        }
    }
}

private enum RepeatLength: String {
    case count
    case untilToggled

    var title: String {
        switch self {
        case .count: "Кількість"
        case .untilToggled: "Поки не перемкну"
        }
    }
}

private extension ReminderRepeatUnit {
    var shortTitle: String {
        switch self {
        case .minutes: "хв"
        case .hours: "год"
        }
    }

    /// Для VoiceOver.
    var title: String {
        switch self {
        case .minutes: "хвилини"
        case .hours: "години"
        }
    }
}

private extension ReminderKind {
    var title: String {
        switch self {
        case .afterDuration: "Через певний час"
        case .atTime: "У певний час"
        }
    }
}

private extension ReminderCondition {
    var title: String {
        switch self {
        case .on: "Коли увімкнено"
        case .off: "Коли вимкнено"
        case .always: "Завжди"
        }
    }
}

private extension ReminderUnit {
    var shortTitle: String {
        switch self {
        case .minutes: "хв"
        case .hours: "год"
        case .days: "дні"
        }
    }

    /// Для VoiceOver.
    var title: String {
        switch self {
        case .minutes: "хвилини"
        case .hours: "години"
        case .days: "дні"
        }
    }
}
