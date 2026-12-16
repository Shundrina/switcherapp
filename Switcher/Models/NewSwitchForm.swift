import Foundation
import SwiftData

/// Вікно «Новий перемикач»: усе введене — лише в пам'яті, доки не натиснуть «Додати».
nonisolated struct NewSwitchForm: Equatable {
    private static let initialIcon = SwitchIcon.check
    private static let initialTone = SwitchTone.amber

    var name = ""
    var note = ""
    var icon = Self.initialIcon
    var tone = Self.initialTone
    /// Нагадування-чернетки в порядку додавання. Не моделі SwiftData: «Скасувати» нічого не лишає в сховищі.
    var reminders: [ReminderRuleDraft] = []

    /// Щойно відкрите вікно — без змін: натискання сповіщення його закриває.
    var hasChanges: Bool {
        !name.isEmpty || !note.isEmpty || icon != Self.initialIcon || tone != Self.initialTone || !reminders.isEmpty
    }

    /// «Скасувати» і змах униз перепитують панеллю, коли є що втратити: назва, примітка чи чернетки нагадувань. Назва
    /// чи примітка з самих пробілів — не зміна (так їх і не збережуть); колір і значок вибрати знову легко.
    var confirmsCancel: Bool {
        !savedName.isEmpty || !SwitchNote.forSaving(note).isEmpty || !reminders.isEmpty
    }

    var savedName: String {
        SwitchName.forSaving(name)
    }

    static func discardMessage(reminderCount: Int) -> String {
        guard reminderCount > 0 else { return "Перемикач не збережеться." }
        let word = ReminderFormatting.plural(reminderCount, one: "нагадування", few: "нагадування", many: "нагадувань")
        return "Перемикач і \(reminderCount) \(word) не збережуться."
    }

    /// «Зберегти» у вікні правила: `.new` — чернетка в кінець, `.existing(i)` — на місце i-ї (поза межами — нічого
    /// не змінює). Як і правило, записується без прихованих некоректних чисел: замість них — значення з чернетки,
    /// з якої почало вікно правила.
    mutating func saveDraft(_ draft: ReminderRuleDraft, target: ReminderDraftTarget) {
        switch target {
        case .new:
            reminders.append(draft.written(keepingInvalidFrom: ReminderRuleDraft()))
        case .existing(let index):
            guard reminders.indices.contains(index) else { return }
            reminders[index] = draft.written(keepingInvalidFrom: reminders[index])
        }
    }

    /// «Додати»: перемикач і правила з чернеток записуються разом. `editedAt` правил — `date` (від нього
    /// рахуються запізніле правило й пропущені збіги), `createdAt` — на мілісекунду більше для кожної наступної
    /// чернетки, щоб розділ «Нагадування» показав їх у тому самому порядку. Дозволу не питає: його питають, коли
    /// зберігають першу чернетку. Порожня назва — нічого не записує й повертає `nil`.
    @MainActor @discardableResult
    func add(to context: ModelContext, at date: Date, reminders service: ReminderService?,
             hints: NotificationHints?) -> Task<Void, Never>? {
        guard !savedName.isEmpty else { return nil }
        let item = SwitchItem(name: savedName, icon: icon, tone: tone, createdAt: date)
        item.updateNote(to: note)
        context.insert(item)
        for (index, draft) in reminders.enumerated() {
            let rule = draft.makeRule(at: date)
            rule.createdAt = date.addingTimeInterval(Double(index) / 1000)
            context.insert(rule)
            rule.item = item
        }
        if !reminders.isEmpty {
            // Нові правила повертають на головний картку «Сповіщення вимкнено», відкладену «Не зараз».
            hints?.didSaveNewRule()
        }
        try? context.save()
        return Task { await service?.reschedule() }
    }
}

/// Нагадування-чернетка, відкрита у вікні правила з вікна «Новий перемикач».
enum ReminderDraftTarget: Identifiable, Equatable {
    case new
    /// Індекс у `NewSwitchForm.reminders`.
    case existing(Int)

    var id: String {
        switch self {
        case .new: "new"
        case .existing(let index): "draft\(index)"
        }
    }
}
