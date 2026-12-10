import Foundation
import Observation
import SwiftUI

/// Натискання на сповіщення нагадування: делегат кладе сюди перемикач, `ContentView` відкриває його екран
/// (див. `NotificationNavigation`) і скидає `pendingSwitchID` у `nil`.
@MainActor
@Observable
final class NotificationRouter {
    var pendingSwitchID: UUID?
    /// Збільшується, коли натискання відкриває екран перемикача: відкриті вікна закриваються
    /// (`closesOnNotificationTap`).
    private(set) var closeRequest = 0
    /// Вікна й поля з незбереженими змінами (`tracksUnsavedChanges`).
    @ObservationIgnored private var unsavedEditors: Set<UUID> = []

    init() {}

    func open(switchID: UUID) {
        pendingSwitchID = switchID
    }

    var hasUnsavedChanges: Bool {
        !unsavedEditors.isEmpty
    }

    func setUnsavedChanges(_ hasChanges: Bool, for editor: UUID) {
        if hasChanges {
            unsavedEditors.insert(editor)
        } else {
            unsavedEditors.remove(editor)
        }
    }

    func closeWindows() {
        closeRequest += 1
    }
}

nonisolated enum NotificationNavigation: Equatable {
    /// Незбережені зміни важливіші за перехід: застосунок лишається, де був.
    case stay
    /// Відкриті вікна закриваються, відкривається екран перемикача.
    case showSwitch(UUID)
    /// Перемикач уже видалено.
    case showList

    static func resolve(switchID: UUID, switchExists: Bool, hasUnsavedChanges: Bool) -> Self {
        if hasUnsavedChanges { return .stay }
        return switchExists ? .showSwitch(switchID) : .showList
    }
}

extension View {
    /// Поки `hasChanges`, натискання сповіщення нічого не закриває й нікуди не веде.
    func tracksUnsavedChanges(_ hasChanges: Bool) -> some View {
        modifier(UnsavedChangesTracking(hasChanges: hasChanges))
    }

    /// `close` закриває вікно, відкрите з цього view, коли натискання сповіщення веде на інший екран.
    func closesOnNotificationTap(_ close: @escaping () -> Void) -> some View {
        modifier(NotificationTapClosing(close: close))
    }
}

private struct UnsavedChangesTracking: ViewModifier {
    let hasChanges: Bool
    @Environment(NotificationRouter.self) private var router: NotificationRouter?
    @State private var id = UUID()

    func body(content: Content) -> some View {
        content
            .onAppear {
                router?.setUnsavedChanges(hasChanges, for: id)
            }
            .onChange(of: hasChanges) { _, hasChanges in
                router?.setUnsavedChanges(hasChanges, for: id)
            }
            .onDisappear {
                router?.setUnsavedChanges(false, for: id)
            }
    }
}

private struct NotificationTapClosing: ViewModifier {
    let close: () -> Void
    @Environment(NotificationRouter.self) private var router: NotificationRouter?

    func body(content: Content) -> some View {
        content.onChange(of: router?.closeRequest) {
            close()
        }
    }
}
