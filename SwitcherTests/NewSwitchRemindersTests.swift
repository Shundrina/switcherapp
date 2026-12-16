import Foundation
import SwiftData
import Testing
import UserNotifications
@testable import Switcher

// Етап 3, гілка 3 «Нагадування у вікні створення перемикача» (BACKLOG.md, «План етапу 3», пункт 3,
// «Погоджено 2026-12-11»; макети — розділ «Тексти»).
//
// Логіка вікна «Новий перемикач», винесена з `AddSwitchView`, щоб її можна було перевірити без інтерфейсу:
//
//     /// Вікно «Новий перемикач»: усе введене — лише в пам'яті, доки не натиснуть «Додати».
//     nonisolated struct NewSwitchForm: Equatable {
//         var name = ""
//         var note = ""
//         var icon = SwitchIcon.check
//         var tone = SwitchTone.amber
//         /// Нагадування-чернетки в порядку додавання («Зберегти» у вікні правила додає чи змінює чернетку,
//         /// «Видалити нагадування» — прибирає). Не моделі SwiftData: «Скасувати» нічого не лишає в сховищі.
//         var reminders: [ReminderRuleDraft] = []
//
//         /// Незбережені зміни (`tracksUnsavedChanges`): назва, примітка, значок, колір — як було, плюс чернетки.
//         var hasChanges: Bool { get }
//         /// «Скасувати» і змах униз перепитують панеллю, коли є назва, примітка чи чернетки (рішення 2026-12-14;
//         /// спершу — лише чернетки, варіант 4Б); колір і значок вибрати знову легко.
//         var confirmsCancel: Bool { get }
//         /// «Перемикач і N нагадування/нагадувань не збережуться.» — текст панелі «Скасувати»; без чернеток —
//         /// «Перемикач не збережеться.».
//         static func discardMessage(reminderCount: Int) -> String
//         // Підписи кнопок панелі — у `DiscardChangesText` (`Components/DiscardChangesPanel.swift`):
//         // `discardButton` — «Не зберігати» (червона), `keepEditingButton` — «Продовжити редагування».
//
//         /// «Зберегти» у вікні правила, відкритому з вікна «Новий перемикач» (винесено з `AddSwitchView.saveDraft`):
//         /// `.new` — чернетка додається в кінець, `.existing(i)` — замінює i-ту на тому самому місці (індекс поза
//         /// межами — нічого не змінює). Записується `draft.written(keepingInvalidFrom: початкова)`, де початкова —
//         /// `reminders[i]` для `.existing(i)` і `ReminderRuleDraft()` для `.new` (та сама, з якої почало вікно
//         /// правила): приховане некоректне число лишається як було.
//         mutating func saveDraft(_ draft: ReminderRuleDraft, target: ReminderDraftTarget)
//
//         /// Що робить «Додати»: перемикач і правила з чернеток записуються разом (`editedAt` правил — `date`,
//         /// момент «Додати», а не збереження чернетки; `createdAt` — різні й зростають у порядку чернеток,
//         /// наприклад `date` + i мс); є чернетки — `hints.didSaveNewRule()`; далі —
//         /// перепланування. Дозволу не питає: його питають, коли зберігають першу чернетку у вікні правила.
//         /// Порожня назва (після `SwitchName.forSaving`) — нічого не записує й повертає `nil`.
//         @MainActor @discardableResult
//         func add(to context: ModelContext, at date: Date, reminders: ReminderService?,
//                  hints: NotificationHints?) -> Task<Void, Never>?
//     }
//
//     extension NotificationHints {
//         /// Рядок Н3 під чернетками у вікні «Новий перемикач»: «Затисніть сповіщення, щоб побачити кнопки
//         /// «Перемкнути» і «Нагадати через N».» — лише коли дозвіл є, разову картку-підказку ще не закрили
//         /// (`dismissActionsHint()`) і чернетки є; N — з першої чернетки. Інакше `nil`.
//         func newSwitchActionsHintLine(for reminders: [ReminderRuleDraft], permission: NotificationPermission) -> String?
//     }
//
//     extension ReminderFormatting {
//         /// Рядок прикладу сповіщення у вікні правила: «Сповіщення: <назва> · <текст>». Назва — без змін, як
//         /// `ReminderFormatting.title(name: item.name)` у справжньому сповіщенні (`ReminderPlanner`): пробіли по
//         /// краях не обрізаються, стара назва понад 30 символів — повна. Порожня назва — заглушка «Назва
//         /// перемикача» (як у картці-зразку).
//         static func previewLine(name: String, body: String) -> String
//         /// Мітка цього рядка для VoiceOver: з назвою — той самий текст; з порожньою —
//         /// «Приклад сповіщення: назву ще не вказано, <текст>».
//         static func previewAccessibilityLabel(name: String, body: String) -> String
//     }
//
// Вікно «Новий перемикач» передає у вікно правила вже готову назву — `form.savedName` (`SwitchName.forSaving`):
// назва з самих пробілів стає порожньою, і приклад показує заглушку (рішення на рівні виклику, не в `previewLine`).

/// Нагадування-чернетки у вікні «Новий перемикач»: запис разом із перемикачем на «Додати», «Скасувати».
@MainActor
struct NewSwitchFormAddTests {
    let container: ModelContainer
    var context: ModelContext { container.mainContext }
    let center = FakeNotificationCenter()
    let authorization = FakeNotificationAuthorization(status: .allowed)
    let clock = MutableClock(now: TestClock.date(day: 11, hour: 8, minute: 5))
    /// Свій набір UserDefaults: прапорці підказок не потрапляють у налаштування хоста.
    let storage = TestDefaults()
    let hints: NotificationHints
    let service: ReminderService
    /// Момент натискання «Додати».
    let addedAt = TestClock.date(day: 11, hour: 8, minute: 5)

    init() throws {
        let configuration = ModelConfiguration(isStoredInMemoryOnly: true)
        container = try ModelContainer(for: SwitchItem.self, configurations: configuration)
        hints = NotificationHints(defaults: storage.defaults)
        let testClock = clock
        service = ReminderService(
            container: container, center: center, authorization: authorization, systemEvents: NotificationCenter(),
            now: { testClock.now }, calendar: { testClock.calendar }, hints: hints
        )
    }

    // MARK: - Чернетки

    /// «Через 30 хв, коли вимкнено · 2 рази кожні 10 хв».
    private var offDraft: ReminderRuleDraft {
        var draft = ReminderRuleDraft()
        draft.condition = .off
        return draft
    }

    /// «О 22:00 у будні, коли увімкнено» без повторів.
    private var atTimeDraft: ReminderRuleDraft {
        var draft = ReminderRuleDraft()
        draft.kind = .atTime
        draft.hour = 22
        draft.weekdays = .workdays
        return draft
    }

    private func gasForm(reminders: [ReminderRuleDraft]) -> NewSwitchForm {
        var form = NewSwitchForm()
        form.name = "Газ горить"
        form.note = "На кухні"
        form.icon = SwitchIcon(rawValue: "flame")!
        form.tone = .coral
        form.reminders = reminders
        return form
    }

    private func fetchItems() throws -> [SwitchItem] {
        try context.fetch(FetchDescriptor<SwitchItem>())
    }

    private func fetchRules() throws -> [ReminderRule] {
        try context.fetch(FetchDescriptor<ReminderRule>())
    }

    // MARK: - До «Додати» нічого не записано

    /// Поки вікно відкрите, чернетки живуть лише в пам'яті: у сховищі немає ні перемикача, ні правил. Тож
    /// «Скасувати» («Не зберігати») — це просто закрити вікно, нічого не записавши.
    @Test func draftsWriteNothingBeforeAdd() throws {
        let form = gasForm(reminders: [ReminderRuleDraft(), offDraft])

        #expect(form.reminders.count == 2)
        #expect(try fetchItems().isEmpty)
        #expect(try fetchRules().isEmpty)
    }

    // MARK: - «Додати»

    /// «Додати» записує перемикач (назва, примітка, значок, колір з форми) і всі чернетки як його правила.
    @Test func addWritesSwitchWithRulesFromDrafts() async throws {
        let drafts = [ReminderRuleDraft(), offDraft, atTimeDraft]
        let form = gasForm(reminders: drafts)

        let task = try #require(form.add(to: context, at: addedAt, reminders: service, hints: hints))
        await task.value

        let items = try fetchItems()
        try #require(items.count == 1)
        let item = items[0]
        #expect(item.name == "Газ горить")
        #expect(item.note == "На кухні")
        #expect(item.icon.rawValue == "flame")
        #expect(item.tone == .coral)
        #expect(item.isOn == false)

        let rules = try fetchRules()
        #expect(rules.count == drafts.count)
        #expect(rules.allSatisfy { $0.item === item })
        #expect((item.rules ?? []).count == drafts.count)
        let saved = rules.map(ReminderRuleDraft.init(rule:))
        for draft in drafts {
            #expect(saved.contains(draft), "Чернетку «\(draft.summarySentence)» не записано як правило")
        }
    }

    /// `editedAt` кожного правила — момент «Додати» (від нього рахуються запізніле правило й пропущені збіги),
    /// а не момент, коли зберегли чернетку у вікні правила.
    @Test func addSetsRuleEditedAtToAddMoment() async throws {
        let form = gasForm(reminders: [ReminderRuleDraft(), atTimeDraft])

        let task = try #require(form.add(to: context, at: addedAt, reminders: service, hints: hints))
        await task.value

        let rules = try fetchRules()
        try #require(rules.count == 2)
        #expect(rules.map(\.editedAt) == [addedAt, addedAt])
    }

    /// Порядок правил — порядок чернеток: `createdAt` різні й зростають у порядку чернеток (наприклад, `date` + i мс),
    /// `editedAt` у всіх — `date`. Тоді розділ «Нагадування» (сортує за `createdAt`) показує їх так само, як у вікні
    /// створення, а N для рядка «Затисніть…» і разової картки береться з того самого першого правила.
    @Test func addKeepsDraftOrderByCreatedAt() async throws {
        var tenMinutes = ReminderRuleDraft()
        tenMinutes.repeatIntervalAmount = 10
        var twoHours = offDraft
        twoHours.repeatIntervalAmount = 2
        twoHours.repeatIntervalUnit = .hours
        var noRepeats = ReminderRuleDraft()
        noRepeats.condition = .always
        noRepeats.repeats = false
        let drafts = [twoHours, noRepeats, tenMinutes]
        let form = gasForm(reminders: drafts)

        let task = try #require(form.add(to: context, at: addedAt, reminders: service, hints: hints))
        await task.value

        let item = try #require(try fetchItems().first)
        // Так сортує `ReminderSection`.
        let ordered = (item.rules ?? []).sorted { $0.createdAt < $1.createdAt }
        try #require(ordered.count == drafts.count)
        #expect(ordered.map(ReminderRuleDraft.init(rule:)) == drafts)
        #expect(zip(ordered, ordered.dropFirst()).allSatisfy { $0.createdAt < $1.createdAt },
                "createdAt правил не зростають строго: \(ordered.map(\.createdAt))")
        #expect(ordered.allSatisfy { $0.editedAt == addedAt })
        let first = ordered[0]
        #expect(first.snooze == drafts[0].snooze)
        #expect(first.snooze == ReminderSnooze(amount: 2, unit: .hours))
        #expect(hints.newSwitchActionsHintLine(for: drafts, permission: .allowed)
            == ReminderFormatting.actionsHintLine(first.snooze))
    }

    /// Без чернеток — як раніше: лише перемикач, без правил.
    @Test func addWithoutDraftsWritesSwitchOnly() async throws {
        let form = gasForm(reminders: [])

        await form.add(to: context, at: addedAt, reminders: service, hints: hints)?.value

        #expect(try fetchItems().map(\.name) == ["Газ горить"])
        #expect(try fetchRules().isEmpty)
    }

    /// Порожня назва (лише пробіли) — «Додати» неактивна; навіть викликана, нічого не записує, чернетки теж.
    @Test func addWithBlankNameWritesNothing() throws {
        var form = gasForm(reminders: [ReminderRuleDraft()])
        form.name = "   "

        let task = form.add(to: context, at: addedAt, reminders: service, hints: hints)

        #expect(task == nil)
        #expect(try fetchItems().isEmpty)
        #expect(try fetchRules().isEmpty)
    }

    /// Після «Додати» нагадування нового перемикача заплановано (новий перемикач вимкнений, тож правило «коли
    /// вимкнено» планує перше нагадування й два повтори).
    @Test func addReschedulesReminders() async throws {
        let form = gasForm(reminders: [offDraft])

        let task = try #require(form.add(to: context, at: addedAt, reminders: service, hints: hints))
        await task.value

        #expect(center.pending.map(\.content.title) == ["Газ горить", "Газ горить", "Газ горить"])
        #expect(center.pending.map(\.content.body).sorted()
            == ["Вимкнено вже 30 хв", "Вимкнено вже 40 хв", "Вимкнено вже 50 хв"])
    }

    /// Дозвіл питають, коли зберігають першу чернетку (варіант 1А), а не на «Додати».
    @Test func addDoesNotAskPermission() async throws {
        authorization.status = .notDetermined
        let form = gasForm(reminders: [offDraft])

        let task = try #require(form.add(to: context, at: addedAt, reminders: service, hints: hints))
        await task.value

        #expect(authorization.requestCount == 0)
    }

    // MARK: - Картка «Сповіщення вимкнено» на головному

    /// «Праска» з правилом, картку на головному відкладено «Не зараз».
    private func ironWithRuleAndCardDismissed() throws {
        let iron = SwitchItem(name: "Праска", createdAt: TestClock.date(day: 1, hour: 9, minute: 0))
        context.insert(iron)
        let rule = ReminderRule(condition: .on, amount: 30, unit: .minutes, repeats: true,
                                editedAt: TestClock.date(day: 1, hour: 9, minute: 0))
        context.insert(rule)
        rule.item = iron
        try context.save()
        hints.dismissDisabledCard()
        let items = try fetchItems()
        try #require(!hints.showsDisabledCardOnMainScreen(permission: .denied, items: items))
    }

    /// Новий перемикач з нагадуваннями — це нові правила: на «Додати» картка повертається на головний
    /// (`didSaveNewRule()`), як після нового правила на екрані перемикача.
    @Test func addWithDraftsBringsBackDismissedMainCard() async throws {
        try ironWithRuleAndCardDismissed()
        let form = gasForm(reminders: [ReminderRuleDraft()])

        let task = try #require(form.add(to: context, at: addedAt, reminders: service, hints: hints))
        await task.value

        let items = try fetchItems()
        #expect(items.count == 2)
        #expect(hints.showsDisabledCardOnMainScreen(permission: .denied, items: items))
    }

    /// Перемикач без нагадувань нових правил не додає — «Не зараз» діє далі.
    @Test func addWithoutDraftsKeepsMainCardDismissed() async throws {
        try ironWithRuleAndCardDismissed()
        let form = gasForm(reminders: [])

        await form.add(to: context, at: addedAt, reminders: service, hints: hints)?.value

        let items = try fetchItems()
        #expect(items.count == 2)
        #expect(!hints.showsDisabledCardOnMainScreen(permission: .denied, items: items))
    }
}

/// «Скасувати» з чернетками (варіант 4Б) і незбережені зміни.
@MainActor
struct NewSwitchFormCancelTests {
    private let nbsp = "\u{00A0}"

    /// Щойно відкрите вікно — без змін; самі лише чернетки (назви, кольору, значка не чіпали) — уже зміни:
    /// натискання сповіщення не закриває вікно з ними.
    @Test func draftsAreUnsavedChanges() {
        var form = NewSwitchForm()
        #expect(form.hasChanges == false)

        form.reminders = [ReminderRuleDraft()]

        #expect(form.hasChanges)
    }

    /// Перепитує (панель «Не зберігати» на «Скасувати» й на змах униз) лише коли є що втратити: назва, примітка чи
    /// чернетки нагадувань (рішення 2026-12-14; раніше — лише чернетки). Колір і значок — ні: їх вибрати знову легко.
    @Test func confirmsCancelWithNameNoteOrDrafts() {
        var form = NewSwitchForm()
        #expect(form.confirmsCancel == false)

        form.icon = SwitchIcon(rawValue: "flame")!
        form.tone = .coral
        #expect(form.confirmsCancel == false)

        var named = NewSwitchForm()
        named.name = "Газ горить"
        #expect(named.confirmsCancel)
        named.name = ""
        #expect(named.confirmsCancel == false)

        var noted = NewSwitchForm()
        noted.note = "На кухні"
        #expect(noted.confirmsCancel)
        noted.note = ""
        #expect(noted.confirmsCancel == false)

        var drafted = NewSwitchForm()
        drafted.reminders = [ReminderRuleDraft()]
        #expect(drafted.confirmsCancel)
        drafted.reminders = []
        #expect(drafted.confirmsCancel == false)
    }

    /// Без чернеток (є лише назва чи примітка) — «Перемикач не збережеться.».
    @Test func discardMessageWithoutReminders() {
        #expect(NewSwitchForm.discardMessage(reminderCount: 0) == "Перемикач не збережеться.")
    }

    /// Множина — за правилами української: 1, 21 — «нагадування»; 2–4, 22–24 — «нагадування»; 5–20, 25… і 11–14 —
    /// «нагадувань». Нерозривний пробіл між числом і словом допустимий.
    @Test(arguments: [
        (1, "Перемикач і 1 нагадування не збережуться."),
        (2, "Перемикач і 2 нагадування не збережуться."),
        (3, "Перемикач і 3 нагадування не збережуться."),
        (4, "Перемикач і 4 нагадування не збережуться."),
        (5, "Перемикач і 5 нагадувань не збережуться."),
        (10, "Перемикач і 10 нагадувань не збережуться."),
        (11, "Перемикач і 11 нагадувань не збережуться."),
        (12, "Перемикач і 12 нагадувань не збережуться."),
        (14, "Перемикач і 14 нагадувань не збережуться."),
        (21, "Перемикач і 21 нагадування не збережуться."),
        (22, "Перемикач і 22 нагадування не збережуться."),
        (25, "Перемикач і 25 нагадувань не збережуться."),
    ])
    func discardMessagePluralizesReminders(count: Int, expected: String) {
        let message = NewSwitchForm.discardMessage(reminderCount: count)

        #expect(message.replacingOccurrences(of: nbsp, with: " ") == expected)
    }

    /// Друга кнопка — не «Скасувати»: людина щойно натиснула «Скасувати».
    @Test func discardButtonTitles() {
        #expect(DiscardChangesText.discardButton == "Не зберігати")
        #expect(DiscardChangesText.keepEditingButton == "Продовжити редагування")
    }
}

/// Рядок Н3 «Затисніть сповіщення…» під чернетками у вікні «Новий перемикач».
@MainActor
struct NewSwitchActionsHintLineTests {
    let storage = TestDefaults()
    let hints: NotificationHints

    init() {
        hints = NotificationHints(defaults: storage.defaults)
    }

    private func draft(repeats: Bool, every amount: Int = 10, _ unit: ReminderRepeatUnit = .minutes) -> ReminderRuleDraft {
        var draft = ReminderRuleDraft()
        draft.repeats = repeats
        draft.repeatIntervalAmount = amount
        draft.repeatIntervalUnit = unit
        return draft
    }

    private func plain(_ text: String?) -> String? {
        text?.replacingOccurrences(of: "\u{00A0}", with: " ")
    }

    /// Дозвіл є, картку не закривали: той самий текст, що рядок у вікні правила, з N першої чернетки.
    @Test func shownWithPermissionUsingFirstDraftSnooze() {
        let first = draft(repeats: true, every: 10)
        let line = hints.newSwitchActionsHintLine(for: [first, draft(repeats: true, every: 2, .hours)], permission: .allowed)

        #expect(line == ReminderFormatting.actionsHintLine(first.snooze))
        #expect(plain(line) == "Затисніть сповіщення, щоб побачити кнопки «Перемкнути» і «Нагадати через 10 хв».")
    }

    /// Перша чернетка без повторів — «Нагадати через 15 хв», навіть якщо в другої повтори є.
    @Test func firstDraftWithoutRepeatsGivesStandardSnooze() {
        let line = hints.newSwitchActionsHintLine(for: [draft(repeats: false), draft(repeats: true, every: 1, .hours)],
                                                  permission: .allowed)

        #expect(plain(line) == "Затисніть сповіщення, щоб побачити кнопки «Перемкнути» і «Нагадати через 15 хв».")
    }

    @Test func firstDraftRepeatingHourlyGivesHours() {
        let line = hints.newSwitchActionsHintLine(for: [draft(repeats: true, every: 1, .hours)], permission: .allowed)

        #expect(plain(line) == "Затисніть сповіщення, щоб побачити кнопки «Перемкнути» і «Нагадати через 1 год».")
    }

    /// Без дозволу (відмовлено чи ще не питали) сповіщень, а отже й кнопок, не буде.
    @Test(arguments: [NotificationPermission.denied, .notDetermined])
    func hiddenWithoutPermission(permission: NotificationPermission) {
        #expect(hints.newSwitchActionsHintLine(for: [draft(repeats: true)], permission: permission) == nil)
    }

    /// Разову картку закрили («Зрозуміло» чи кнопка в сповіщенні) — людина вже знає, де кнопки.
    @Test func hiddenAfterActionsHintDismissed() {
        hints.dismissActionsHint()

        #expect(hints.newSwitchActionsHintLine(for: [draft(repeats: true)], permission: .allowed) == nil)
    }

    @Test func hiddenWithoutDrafts() {
        #expect(hints.newSwitchActionsHintLine(for: [], permission: .allowed) == nil)
    }
}

/// Приклад сповіщення у вікні правила, відкритому з вікна «Новий перемикач» (варіант 3А).
@MainActor
struct NewSwitchNotificationPreviewTests {
    private func plain(_ text: String) -> String {
        text.replacingOccurrences(of: "\u{00A0}", with: " ")
    }

    @Test func previewLineWithName() {
        #expect(plain(ReminderFormatting.previewLine(name: "Газ горить", body: "Увімкнено вже 30 хв"))
            == "Сповіщення: Газ горить · Увімкнено вже 30 хв")
    }

    /// Назва — без змін, як у заголовку справжнього сповіщення (`ReminderPlanner` бере `item.name` як є): на екрані
    /// збереженого перемикача приклад не має розходитися зі сповіщенням. Пробіли по краях не обрізаються, стара
    /// назва довша за межу 30 символів (збережена до появи межі) — повна.
    @Test(arguments: ["  Газ горить ", "Перевірила, чи вимкнена плита вдома", "Газ горить"])
    func previewLineKeepsNameAsInNotification(name: String) {
        let body = "Увімкнено вже 30 хв"

        #expect(ReminderFormatting.previewLine(name: name, body: body)
            == "Сповіщення: " + ReminderFormatting.title(name: name) + " · " + body)
    }

    /// Порожня назва — заглушка картки-зразка «Назва перемикача».
    @Test func previewLineWithoutNameUsesPlaceholder() {
        #expect(plain(ReminderFormatting.previewLine(name: "", body: "Увімкнено вже 30 хв"))
            == "Сповіщення: Назва перемикача · Увімкнено вже 30 хв")
    }

    /// VoiceOver не читає заглушку як справжній заголовок.
    @Test func accessibilityLabelWithoutNameSaysNameNotSet() {
        #expect(plain(ReminderFormatting.previewAccessibilityLabel(name: "", body: "Увімкнено вже 30 хв"))
            == "Приклад сповіщення: назву ще не вказано, Увімкнено вже 30 хв")
    }

    /// З назвою мітка — той самий текст, що на екрані (як і раніше на екрані перемикача).
    @Test func accessibilityLabelWithNameMatchesLine() {
        #expect(plain(ReminderFormatting.previewAccessibilityLabel(name: "Газ горить", body: "Досі вимкнено"))
            == "Сповіщення: Газ горить · Досі вимкнено")
    }

    /// Мітка теж бере назву без змін: той самий текст, що рядок на екрані.
    @Test func accessibilityLabelKeepsNameAsIs() {
        let name = "  Газ горить "

        #expect(ReminderFormatting.previewAccessibilityLabel(name: name, body: "Досі вимкнено")
            == ReminderFormatting.previewLine(name: name, body: "Досі вимкнено"))
        #expect(ReminderFormatting.previewAccessibilityLabel(name: name, body: "Досі вимкнено")
            == "Сповіщення: " + ReminderFormatting.title(name: name) + " · Досі вимкнено")
    }

    /// Вікно «Новий перемикач» передає у вікно правила назву, як її збережуть (`form.savedName`): пробіли по краях
    /// зникають, а назва з самих пробілів стає порожньою — і приклад показує заглушку, а VoiceOver — «назву ще не
    /// вказано». Що вікно справді передає `savedName`, перевіряють екранні
    /// `AddSwitchRemindersUITests.testRuleEditorPreviewTrimsFormName` і `…WithSpaceOnlyNameUsesPlaceholder`.
    @Test(arguments: [(" ", "Сповіщення: Назва перемикача · Увімкнено вже 30 хв",
                       "Приклад сповіщення: назву ще не вказано, Увімкнено вже 30 хв"),
                      ("   ", "Сповіщення: Назва перемикача · Увімкнено вже 30 хв",
                       "Приклад сповіщення: назву ще не вказано, Увімкнено вже 30 хв"),
                      ("  Газ горить ", "Сповіщення: Газ горить · Увімкнено вже 30 хв",
                       "Сповіщення: Газ горить · Увімкнено вже 30 хв")])
    func formPassesSavedName(typed: String, line: String, label: String) {
        var form = NewSwitchForm()
        form.name = typed

        #expect(plain(ReminderFormatting.previewLine(name: form.savedName, body: "Увімкнено вже 30 хв")) == line)
        #expect(plain(ReminderFormatting.previewAccessibilityLabel(name: form.savedName, body: "Увімкнено вже 30 хв")) == label)
    }
}

/// «Зберегти» у вікні правила, відкритому з вікна «Новий перемикач»: чернетка додається чи замінюється у формі
/// (`NewSwitchForm.saveDraft(_:target:)`, винесено з `AddSwitchView`).
@MainActor
struct NewSwitchFormSaveDraftTests {
    /// «Через 30 хв, коли увімкнено · 2 рази кожні 10 хв».
    private let onDraft = ReminderRuleDraft()

    /// «Через 45 хв, коли вимкнено · …».
    private var offDraft: ReminderRuleDraft {
        var draft = ReminderRuleDraft()
        draft.condition = .off
        draft.amount = 45
        return draft
    }

    /// «О 22:00 у будні, коли увімкнено».
    private var atTimeDraft: ReminderRuleDraft {
        var draft = ReminderRuleDraft()
        draft.kind = .atTime
        draft.hour = 22
        draft.weekdays = .workdays
        return draft
    }

    private func form(with reminders: [ReminderRuleDraft]) -> NewSwitchForm {
        var form = NewSwitchForm()
        form.name = "Газ горить"
        form.reminders = reminders
        return form
    }

    /// Нова чернетка («Додати нагадування» → «Зберегти») — у кінець, наявні не зсуваються.
    @Test func newDraftIsAppendedAtEnd() {
        var form = form(with: [onDraft, offDraft])

        form.saveDraft(atTimeDraft, target: .new)

        #expect(form.reminders == [onDraft, offDraft, atTimeDraft])
    }

    /// Змінена НЕ перша чернетка лишається на своєму місці: рядок не переїжджає ні на початок, ні в кінець, а
    /// сусіди не змінюються. Перша теж — на місці.
    @Test(arguments: [0, 1, 2])
    func editedDraftStaysInPlace(index: Int) throws {
        let drafts = [onDraft, offDraft, atTimeDraft]
        var form = form(with: drafts)
        var edited = drafts[index]
        edited.repeatIntervalAmount = 25
        try #require(edited != drafts[index])

        form.saveDraft(edited, target: .existing(index))

        var expected = drafts
        expected[index] = edited
        #expect(form.reminders == expected)
    }

    /// Чернетку, відкриту у вікні правила, тим часом прибрано (індекс поза межами) — нічого не змінюється.
    @Test(arguments: [3, 7])
    func outOfRangeTargetChangesNothing(index: Int) {
        let drafts = [onDraft, offDraft, atTimeDraft]
        var form = form(with: drafts)

        form.saveDraft(ReminderRuleDraft(), target: .existing(index))

        #expect(form.reminders == drafts)
    }

    /// Чернетка «Через 45 хв» → у вікні правила «Через» 999 (більше за межу 120) → тип «У певний час» (поле «Через»
    /// сховане, «Зберегти» активна) → «Зберегти»: у формі — «О 22:00…», а приховане число — 45 хв з початкової
    /// чернетки, а не 999. Сусідні чернетки не змінюються.
    @Test func hiddenInvalidAmountKeepsValueFromInitialDraft() throws {
        let drafts = [onDraft, offDraft, atTimeDraft]
        var form = form(with: drafts)
        var edited = drafts[1]
        edited.amount = 999
        edited.kind = .atTime
        edited.hour = 22
        try #require(edited.canSave)

        form.saveDraft(edited, target: .existing(1))

        try #require(form.reminders.count == 3)
        let saved = form.reminders[1]
        #expect(saved.kind == .atTime)
        #expect(saved.hour == 22)
        #expect(saved.condition == .off)
        #expect(saved.amount == 45, "Приховане некоректне число записано: \(saved.amount)")
        #expect(saved.unit == .minutes)
        // Тип змінили — повтор вимкнувся (`kind.didSet`); відновлення одиниці його не вмикає.
        #expect(saved.repeats == edited.repeats)
        #expect(form.reminders[0] == drafts[0])
        #expect(form.reminders[2] == drafts[2])
    }

    /// Нова чернетка: «Через» 999 → «У певний час» → «Зберегти» — приховане число — 30 хв, як у вікні правила,
    /// відкритому «Додати нагадування».
    @Test func hiddenInvalidAmountInNewDraftKeepsDefault() throws {
        var form = form(with: [])
        var edited = ReminderRuleDraft()
        edited.amount = 999
        edited.kind = .atTime
        try #require(edited.canSave)

        form.saveDraft(edited, target: .new)

        try #require(form.reminders.count == 1)
        #expect(form.reminders[0].kind == .atTime)
        #expect(form.reminders[0].amount == ReminderRuleDraft().amount)
        #expect(form.reminders[0].unit == ReminderRuleDraft().unit)
    }

    /// Без повторів поле «Кількість» сховане: некоректна кількість (0) не записується — лишається з початкової.
    @Test func hiddenInvalidRepeatCountKeepsValueFromInitialDraft() throws {
        var initial = offDraft
        initial.repeatCount = 5
        var form = form(with: [onDraft, initial])
        var edited = initial
        edited.repeatCount = 0
        edited.repeats = false
        try #require(edited.canSave)

        form.saveDraft(edited, target: .existing(1))

        try #require(form.reminders.count == 2)
        #expect(form.reminders[1].repeats == false)
        #expect(form.reminders[1].repeatCount == 5, "Приховану некоректну кількість записано: \(form.reminders[1].repeatCount)")
    }
}

/// `ReminderRuleDraft.written(keepingInvalidFrom:)` — так вікно правила записує чернетку вікна «Новий перемикач».
@MainActor
struct ReminderDraftWrittenTests {
    /// «Через» 999 → «У певний час»: число й одиниця — з початкової чернетки, решта — з редагованої.
    @Test func hiddenInvalidAmountTakesInitialAmountAndUnit() throws {
        var initial = ReminderRuleDraft()
        initial.amount = 2
        initial.unit = .hours
        var edited = initial
        edited.amount = 999
        edited.kind = .atTime
        edited.hour = 22
        edited.minute = 15
        try #require(edited.canSave)

        let written = edited.written(keepingInvalidFrom: initial)

        #expect(written.amount == 2)
        #expect(written.unit == .hours)
        #expect(written.kind == .atTime)
        #expect(written.hour == 22)
        #expect(written.minute == 15)
        #expect(written.repeats == edited.repeats)
    }

    /// Коректне число не підміняється, навіть сховане.
    @Test func validHiddenAmountIsKept() {
        var edited = ReminderRuleDraft()
        edited.amount = 90
        edited.kind = .atTime

        #expect(edited.written(keepingInvalidFrom: ReminderRuleDraft()) == edited)
    }
}

/// Тестовий режим «дозволу ще не питали»: екранні тести перевіряють, у який момент його питають.
/// `-UITestingNotificationsAskAllows` / `-UITestingNotificationsAskDenies` (лише разом з `-UITesting`) — центр
/// у пам'яті, дозвіл спершу `.notDetermined`, перший запит «відповідає» дозволом / відмовою без системного вікна:
///
///     extension LaunchOptions.Notifications { case inMemoryAsking(answer: NotificationPermission) }
///     static let notificationsAskAllowsArgument = "-UITestingNotificationsAskAllows"
///     static let notificationsAskDeniesArgument = "-UITestingNotificationsAskDenies"
///
///     /// Тестовий режим: дозволу ще не питали; запит «відповідає» `answer`, далі дозвіл — `answer`.
///     final class AskingNotificationAuthorization: NotificationAuthorizing { init(answer: NotificationPermission) }
@MainActor
struct LaunchOptionsAskingNotificationsTests {
    private let executable = "/private/var/containers/Bundle/Application/X/Switcher.app/Switcher"

    @Test func argumentNames() {
        #expect(LaunchOptions.notificationsAskAllowsArgument == "-UITestingNotificationsAskAllows")
        #expect(LaunchOptions.notificationsAskDeniesArgument == "-UITestingNotificationsAskDenies")
    }

    @Test func askAllowsArgument() {
        let options = LaunchOptions(arguments: [executable, "-UITesting", "-UITestingNotificationsAskAllows"])

        #expect(options.notifications == .inMemoryAsking(answer: .allowed))
        #expect(options.isStoredInMemoryOnly)
    }

    @Test func askDeniesArgument() {
        let options = LaunchOptions(arguments: [executable, "-UITestingNotificationsAskDenies", "-UITesting"])

        #expect(options.notifications == .inMemoryAsking(answer: .denied))
    }

    @Test(arguments: ["-UITestingNotificationsAskAllows", "-UITestingNotificationsAskDenies"])
    func askArgumentsWithoutUITestingAreIgnored(argument: String) {
        #expect(LaunchOptions(arguments: [executable, argument]).notifications == .system)
    }

    /// До запиту — «ще не питали»; запит повертає відповідь, і далі дозвіл — вона ж.
    @Test(arguments: [NotificationPermission.allowed, .denied])
    func askingAuthorizationAnswersFirstRequest(answer: NotificationPermission) async {
        let authorization: any NotificationAuthorizing = AskingNotificationAuthorization(answer: answer)

        #expect(await authorization.permission() == .notDetermined)
        #expect(await authorization.requestPermission() == answer)
        #expect(await authorization.permission() == answer)
    }
}
