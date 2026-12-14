import Foundation
import Observation

/// Де показувати картку «Сповіщення вимкнено» й разову підказку про кнопки сповіщення. «Не зараз» і «Зрозуміло»
/// запам'ятовуються в UserDefaults (у застосунку — `LaunchOptions.userDefaults`).
@MainActor
@Observable
final class NotificationHints {
    private static let disabledCardDismissedKey = "notificationsDisabledCardDismissed"
    private static let actionsHintDismissedKey = "notificationActionsHintDismissed"

    @ObservationIgnored private let defaults: UserDefaults
    private var isDisabledCardDismissed: Bool {
        didSet { defaults.set(isDisabledCardDismissed, forKey: Self.disabledCardDismissedKey) }
    }
    private var isActionsHintDismissed: Bool {
        didSet { defaults.set(isActionsHintDismissed, forKey: Self.actionsHintDismissedKey) }
    }

    init(defaults: UserDefaults) {
        self.defaults = defaults
        isDisabledCardDismissed = defaults.bool(forKey: Self.disabledCardDismissedKey)
        isActionsHintDismissed = defaults.bool(forKey: Self.actionsHintDismissedKey)
    }

    /// «Не зараз» на головному: картка зникає лише з головного, доки не збережуть нове правило.
    func dismissDisabledCard() {
        isDisabledCardDismissed = true
    }

    /// Збережено нове правило (не зміну наявного): картка повертається на головний.
    func didSaveNewRule() {
        isDisabledCardDismissed = false
    }

    /// «Зрозуміло» на підказці або перше натискання кнопки в сповіщенні — назавжди.
    func dismissActionsHint() {
        isActionsHintDismissed = true
    }

    /// Тестовий режим: кожен екранний тест починає без відкладених карток.
    func reset() {
        isDisabledCardDismissed = false
        isActionsHintDismissed = false
    }

    func showsDisabledCardOnMainScreen(permission: NotificationPermission, items: [SwitchItem]) -> Bool {
        permission.showsDisabledNotice && !isDisabledCardDismissed && items.contains(where: Self.hasRules)
    }

    /// «Не зараз» тут не діє.
    func showsDisabledCardOnSwitchScreen(for item: SwitchItem, permission: NotificationPermission) -> Bool {
        permission.showsDisabledNotice && Self.hasRules(item)
    }

    /// Без дозволу підказка ні до чого.
    func showsActionsHint(for item: SwitchItem, permission: NotificationPermission) -> Bool {
        permission == .allowed && !isActionsHintDismissed && Self.hasRules(item)
    }

    /// Рядок під нагадуваннями-чернетками у вікні «Новий перемикач» — поки разову картку-підказку не закрили;
    /// назва другої кнопки — з першої чернетки (з неї ж і картка на екрані перемикача після «Додати»).
    func newSwitchActionsHintLine(for reminders: [ReminderRuleDraft], permission: NotificationPermission) -> String? {
        guard permission == .allowed, !isActionsHintDismissed, let first = reminders.first else { return nil }
        return ReminderFormatting.actionsHintLine(first.snooze)
    }

    /// Видалене, але ще не збережене правило не рахується.
    private static func hasRules(_ item: SwitchItem) -> Bool {
        (item.rules ?? []).contains { !$0.isDeleted }
    }
}
