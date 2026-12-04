import SwiftData
import SwiftUI

/// Що відкрито у вікні правила: нове правило чи наявне.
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

/// Вікно правила (аркуш знизу): тип («Через певний час» / «У певний час»), «Коли», для першого — «Через»,
/// для другого — «О» (коліщатко годин і хвилин) і «Дні»; «Повторювати», з повтором — «Скільки разів»
/// і «Кожні»; приклад сповіщення; для наявного правила — «Видалити нагадування».
struct ReminderEditorView: View {
    let item: SwitchItem
    let target: ReminderEditorTarget
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(ReminderService.self) private var reminders: ReminderService?
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.calendar) private var calendar
    @Environment(\.timeZone) private var timeZone
    @State private var draft: ReminderRuleDraft
    /// Текст поля числа; порожнє поле — число 0, і «Зберегти» неактивна.
    @State private var amountText: String
    @State private var isAmountFocused = false
    /// Тексти полів повторів; порожнє поле — число 0, і з повтором «Зберегти» неактивна.
    @State private var repeatCountText: String
    @State private var isRepeatCountFocused = false
    @State private var repeatIntervalText: String
    @State private var isRepeatIntervalFocused = false
    /// Ширина полів чисел росте з розміром шрифту, щоб три цифри не обрізалися.
    @ScaledMetric(relativeTo: .title3) private var amountFieldWidth: CGFloat = 76
    @ScaledMetric(relativeTo: .title3) private var amountFieldHeight: CGFloat = 52

    init(item: SwitchItem, target: ReminderEditorTarget) {
        self.item = item
        self.target = target
        let draft = switch target {
        case .new: ReminderRuleDraft()
        case .existing(let rule): ReminderRuleDraft(rule: rule)
        }
        _draft = State(initialValue: draft)
        _amountText = State(initialValue: String(draft.amount))
        _repeatCountText = State(initialValue: String(draft.repeatCount))
        _repeatIntervalText = State(initialValue: String(draft.repeatIntervalAmount))
    }

    private var existingRule: ReminderRule? {
        if case .existing(let rule) = target { rule } else { nil }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                SheetHeader(
                    confirmTitle: "Зберегти",
                    isConfirmEnabled: draft.canSave,
                    cancelIdentifier: "reminderEditorCancelButton",
                    confirmIdentifier: "reminderEditorSaveButton",
                    onCancel: { dismiss() },
                    onConfirm: save
                )
                // Жирне «нагадування» на найбільших розмірах шрифту ширше за екран — заголовок
                // росте лише до розміру, на якому слово ще влазить.
                Text(existingRule == nil ? "Нове нагадування" : "Нагадування")
                    .font(.title.bold())
                    .dynamicTypeSize(...DynamicTypeSize.accessibility2)
                    .foregroundStyle(Theme.ink)
                    .padding(.horizontal, 4)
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
                repeatRow
                if draft.repeats {
                    repeatCountField
                    repeatIntervalField
                }
                field("Приклад сповіщення") {
                    preview
                }
                if existingRule != nil {
                    Button(role: .destructive, action: deleteRule) {
                        Text("Видалити нагадування")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(Theme.warning)
                            .frame(maxWidth: .infinity, minHeight: 52)
                            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("reminderDeleteButton")
                }
            }
            .padding(16)
        }
        .scrollDismissesKeyboard(.immediately)
        .background(Theme.background)
        .tint(Theme.ink)
        .presentationBackground(Theme.background)
        .presentationDragIndicator(.visible)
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

    /// «Через»: поле числа й одиниці.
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

    /// «Скільки разів»: задане число повторів або «Поки не перемкну». Під варіантом — поле числа
    /// зі словом «рази» чи рядок про ліміт iOS.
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
                    note("iPhone тримає до 64 сповіщень наперед, тож повтори поповнюються, коли відкриваєш застосунок.")
                        .accessibilityIdentifier("reminderRepeatUntilToggledNote")
                } else {
                    HStack(spacing: 10) {
                        styledNumberField(
                            ReminderAmountField(text: $repeatCountText, isFocused: $isRepeatCountFocused,
                                                maxDigits: 2, fieldIdentifier: "reminderRepeatCountField",
                                                doneButtonIdentifier: "reminderRepeatCountDoneButton",
                                                fieldLabel: "Скільки разів"),
                            isFocused: isRepeatCountFocused
                        )
                        // Для VoiceOver досить підпису поля.
                        Text(ReminderFormatting.timesWord(draft.repeatCount))
                            .font(.body.weight(.medium))
                            .foregroundStyle(Theme.ink)
                            .accessibilityHidden(true)
                    }
                    if !ReminderRepeatSettings.countRange.contains(draft.repeatCount) {
                        note("Вкажіть число від 1 до 30")
                    }
                }
            }
        }
    }

    /// «Кожні»: поле інтервалу повторів і одиниці.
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

    /// Поле числа й одиниці поруч; на великих розмірах шрифту поле — окремим рядком над одиницями.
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

    /// Поле числа на картці з тонкою обвідкою, щоб не зливалося з кнопками-варіантами; поки в ньому
    /// курсор — обвідка товща й темніша.
    private func styledNumberField(_ field: ReminderAmountField, isFocused: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        return field
            .frame(width: amountFieldWidth, height: amountFieldHeight)
            .background(Theme.surface, in: shape)
            .overlay(shape.strokeBorder(isFocused ? Theme.ink : Theme.fieldBorder, lineWidth: isFocused ? 2 : 1.5))
    }

    /// Дрібний сірий текст під полем.
    private func note(_ text: String) -> some View {
        Text(text)
            .font(.footnote)
            .foregroundStyle(Theme.muted)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 4)
    }

    /// Календар у поясі, в якому коліщатко показує час.
    private var clockCalendar: Calendar {
        var calendar = calendar
        calendar.timeZone = timeZone
        return calendar
    }

    /// «О»: системне коліщатко годин і хвилин. Українська локаль — 24 год без AM/PM, хоч би яка мова
    /// телефона.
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

    /// На великих розмірах шрифту тумблер — під текстом, щоб «Повторювати» не рвалося. Для «у певний час»
    /// з повтором — примітка, що повтори плануються лише на тиждень. Як саме повторювати — нижче,
    /// у «Скільки разів» і «Кожні».
    private var repeatRow: some View {
        VStack(alignment: .leading, spacing: 8) {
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
            if draft.kind == .atTime && draft.repeats {
                Text("Повтори плануються на тиждень наперед. Якщо тиждень не відкривати застосунок, приходитиме лише перше нагадування.")
                    .font(.footnote)
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("reminderRepeatWeekNote")
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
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

    /// Як виглядатиме перше сповіщення.
    private var preview: some View {
        HStack(alignment: .top, spacing: 12) {
            // На великих розмірах шрифту значок уже є в заголовку, а місця для тексту мало.
            if !typeSize.isAccessibilitySize {
                IconBubble(icon: item.icon, isOn: false, size: 40)
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(ReminderFormatting.title(icon: item.icon, name: item.name))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.ink)
                    .accessibilityIdentifier("reminderPreviewTitle")
                Text(previewBody)
                    .font(.subheadline)
                    .foregroundStyle(draft.isTimingValid ? Theme.ink : Theme.muted)
                    .accessibilityIdentifier("reminderPreviewBody")
                Text("Кнопка «Перемкнути» в сповіщенні перемикає, не відкриваючи застосунок.")
                    .font(.footnote)
                    .foregroundStyle(Theme.muted)
                    .padding(.top, 6)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    /// Для «у певний час» — за поточним станом перемикача, як і в запланованому сповіщенні. Від повторів
    /// не залежить: некоректні числа в них підказує текст під полем.
    private var previewBody: String {
        guard draft.isTimingValid else {
            return draft.kind == .atTime ? "Виберіть хоча б один день" : "Вкажіть число від 1 до 999"
        }
        return draft.previewBody(isOn: item.isOn)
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
        guard draft.canSave else { return }
        if let rule = existingRule {
            draft.apply(to: rule, at: .now)
        } else {
            let rule = draft.makeRule(at: .now)
            modelContext.insert(rule)
            rule.item = item
        }
        try? modelContext.save()
        dismiss()
        Task {
            // Дозвіл питають при збереженні першого правила; план складається в будь-якому разі.
            await reminders?.requestPermissionIfNeeded()
            await reminders?.reschedule()
        }
    }

    /// Без підтвердження: правило легко додати знову.
    private func deleteRule() {
        guard let rule = existingRule else { return }
        modelContext.delete(rule)
        try? modelContext.save()
        dismiss()
        Task { await reminders?.reschedule() }
    }
}

/// Сегментований вибір: варіанти однакової ширини в одній світлій доріжці, вибраний — темна плашка,
/// що переїжджає між сегментами. Кожен сегмент — окрема кнопка на всю свою частину доріжки.
/// На великих розмірах шрифту доріжка вертикальна на всю ширину, щоб слова не рвалися.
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
        .animation(.easeInOut(duration: 0.2), value: selection)
        .sensoryFeedback(.selection, trigger: selection)
    }
}

/// «Дні»: сім кружечків з понеділка; вибраний — темний. Кружечки ростуть із розміром шрифту
/// й переносяться в кілька рядків, якщо в один не влазять.
private struct WeekdayPicker: View {
    @Binding var selection: ReminderWeekdays
    /// Не менше 44 pt — найменша зручна ціль для пальця.
    @ScaledMetric(relativeTo: .subheadline) private var size: CGFloat = 44

    private static let days: [(day: ReminderWeekdays, title: String, name: String, id: String)] = [
        (.monday, "Пн", "понеділок", "mon"), (.tuesday, "Вт", "вівторок", "tue"),
        (.wednesday, "Ср", "середа", "wed"), (.thursday, "Чт", "четвер", "thu"),
        (.friday, "Пт", "пʼятниця", "fri"), (.saturday, "Сб", "субота", "sat"),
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

/// «Скільки разів»: задане число повторів чи «Поки не перемкну» (`ReminderRuleDraft.repeatsUntilToggled`).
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
    /// Підпис кнопки: «хв», «год».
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
    /// Підпис кнопки: «хв», «год», «дні».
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
