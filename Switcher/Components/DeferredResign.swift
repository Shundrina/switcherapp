import UIKit

/// Знімає фокус з UIKit-поля наступним проходом головного циклу, а не одразу. `resignFirstResponder()` просто з
/// `updateUIView`, коли та сама дія показує аркуш чи панель («Скасувати» зі змінами), підвішує застосунок (BACKLOG,
/// «Зняття фокуса разом із показом аркуша підвішує застосунок»; ловлять `AddSwitchDiscardPanelKeyboardUITests` і
/// `ReminderEditorDiscardPanelUITests`) — не повертати синхронний виклик.
///
/// `updateUIView` просить зняти фокус щоразу, тож блок стає в чергу лише раз. До того часу прапорець фокуса міг
/// повернутися — тож `stillUnwanted` перевіряє поточний стан, а не той, що був під час запиту.
final class DeferredResign {
    private var isScheduled = false

    func schedule(for field: UIView, stillUnwanted: @escaping () -> Bool) {
        guard !isScheduled else { return }
        isScheduled = true
        DispatchQueue.main.async { [weak self, weak field] in
            self?.isScheduled = false
            guard let field, stillUnwanted(), field.isFirstResponder, field.window != nil else { return }
            field.resignFirstResponder()
        }
    }
}
