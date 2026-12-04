import Combine
import SwiftUI
import UIKit

extension EnvironmentValues {
    /// View, що форматує дату чи час, має читати `\.now` або отримувати готовий текст від батьківського
    /// view, який його читає (як `EventRow`), — інакше текст не перерахується після півночі чи зміни поясу.
    @Entry var now: Date = .now
}

extension View {
    /// Оновлює `\.now` на новий день, зміну поясу чи часу й повернення з фону, а не щосекунди.
    func tracksCurrentDate() -> some View {
        modifier(CurrentDateModifier())
    }
}

/// Системні сповіщення приходять і з фонових потоків, тож перетворення до `receive(on:)` не мають
/// бути прив'язані до головного актора.
nonisolated enum CurrentDateRefresh {
    static let notificationNames: [Notification.Name] = [
        .NSCalendarDayChanged,
        .NSSystemTimeZoneDidChange,
        UIApplication.significantTimeChangeNotification
    ]

    /// Сповіщення може прийти не з головного потоку, тому доставка — через головну чергу.
    static func publisher(center: NotificationCenter = .default) -> AnyPublisher<Void, Never> {
        Publishers.MergeMany(notificationNames.map { center.publisher(for: $0) })
            .map { _ in }
            .receive(on: DispatchQueue.main)
            .eraseToAnyPublisher()
    }
}

private struct CurrentDateModifier: ViewModifier {
    @Environment(\.scenePhase) private var scenePhase
    @State private var now = Date.now
    /// Один видавець на весь час життя модифікатора: новий при кожному перерахунку тіла змусив би
    /// SwiftUI перепідписуватися, і сповіщення, що прийшло в цей момент, могло б загубитися.
    @State private var refreshes = CurrentDateRefresh.publisher()

    func body(content: Content) -> some View {
        content
            .environment(\.now, now)
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { refresh() }
            }
            .onReceive(refreshes) { _ in
                refresh()
            }
    }

    /// Системний пояс кешується до скидання: без нього `TimeZone.current` і `Calendar.current`
    /// після зміни поясу лишаються старими, і тексти перерахувалися б за попереднім поясом.
    private func refresh() {
        NSTimeZone.resetSystemTimeZone()
        now = .now
    }
}
