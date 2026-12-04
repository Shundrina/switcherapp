import Foundation
import SwiftData

nonisolated enum SwitchDeletion {
    static let confirmationMessage = "Історію перемикань теж буде видалено. Цю дію не можна скасувати."
    static let confirmButtonTitle = "Видалити"
    static let cancelButtonTitle = "Скасувати"

    static func confirmationTitle(for name: String) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Видалити перемикач?" : "Видалити «\(trimmed)»?"
    }

    /// Історія видаляється каскадно; зберігає автозбереження контексту.
    static func delete(_ item: SwitchItem, from context: ModelContext) {
        context.delete(item)
    }

    /// Те, що робить «Видалити» в підтвердженні — і в списку, і на екрані перемикача.
    @MainActor
    @discardableResult
    static func delete(_ item: SwitchItem, from context: ModelContext, reminders: ReminderService?) -> Task<Void, Never> {
        let switchID = item.uuid
        delete(item, from: context)
        return Task { await reminders?.didDelete(switchID: switchID) }
    }
}
