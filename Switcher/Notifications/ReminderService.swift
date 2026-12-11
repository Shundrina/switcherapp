import Combine
import Foundation
import Observation
import SwiftData
import UserNotifications

@MainActor
@Observable
final class ReminderService {
    private(set) var permission = NotificationPermission.notDetermined
    /// Кнопка в сповіщенні ховає підказку про кнопки.
    @ObservationIgnored let hints: NotificationHints

    @ObservationIgnored private let context: ModelContext
    @ObservationIgnored private let authorization: any NotificationAuthorizing
    @ObservationIgnored private let scheduler: ReminderScheduler
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private let calendar: () -> Calendar
    @ObservationIgnored private var timeChanges: AnyCancellable?
    @ObservationIgnored private var hasRepairedIdentities = false

    init(
        container: ModelContainer,
        center: any ReminderNotificationCenter,
        authorization: any NotificationAuthorizing,
        systemEvents: NotificationCenter = .default,
        now: @escaping () -> Date = { .now },
        calendar: @escaping () -> Calendar = { .current },
        hints: NotificationHints
    ) {
        context = container.mainContext
        self.hints = hints
        self.authorization = authorization
        scheduler = ReminderScheduler(center: center)
        self.now = now
        self.calendar = calendar
        timeChanges = CurrentDateRefresh.publisher(center: systemEvents).sink { [weak self] in
            Task { await self?.timeDidChange() }
        }
    }

    func start() async {
        repairIdentitiesIfNeeded()
        permission = await authorization.permission()
        await reschedule()
    }

    /// Дозвіл могли змінити в Параметрах, а час — піти вперед.
    func refresh() async {
        permission = await authorization.permission()
        await reschedule()
    }

    /// Показані сповіщення цього перемикача вже неактуальні.
    func didToggle(_ item: SwitchItem) async {
        repairIdentitiesIfNeeded()
        let switchID = item.uuid
        await scheduler.removeDelivered(forSwitch: switchID)
        await reschedule()
    }

    /// Кнопки «Перемкнути» й «Нагадати через N»; решту відповідей (натискання на сповіщення, закриття)
    /// тут не обробляють. Натиснута кнопка ховає підказку про кнопки, навіть якщо сповіщення застаріле
    /// й саму дію проігноровано: людина вже знає, де кнопки.
    func handleNotificationResponse(actionIdentifier: String, userInfo: [AnyHashable: Any]) async {
        guard let payload = ReminderPayload(userInfo: userInfo) else { return }
        if actionIdentifier == ReminderNotifications.toggleActionID {
            hints.dismissActionsHint()
            repairIdentitiesIfNeeded()
            // Не вдалося зберегти — перемикання лишається в контексті й збережеться автозбереженням.
            try? ReminderToggle.perform(userInfo: userInfo, in: context, at: now())
            await scheduler.removeDelivered(forSwitch: payload.switchID)
            await reschedule()
        } else if let snooze = ReminderSnooze(actionID: actionIdentifier) {
            hints.dismissActionsHint()
            repairIdentitiesIfNeeded()
            do {
                guard try ReminderSnoozeAction.perform(snooze, userInfo: userInfo, in: context, at: now())
                else { return }
            } catch {
                // Не вдалося зберегти — відкладення лишається в контексті й збережеться автозбереженням.
            }
            await reschedule()
        }
    }

    func didDelete(switchID: UUID) async {
        await scheduler.removeDelivered(forSwitch: switchID)
        await reschedule()
    }

    func requestPermissionIfNeeded() async {
        permission = await authorization.permission()
        guard permission == .notDetermined else { return }
        permission = await authorization.requestPermission()
    }

    func reschedule() async {
        repairIdentitiesIfNeeded()
        // Не вдалося прочитати сховище — старий план лишається: порожній список прибрав би всі нагадування.
        guard let items = try? context.fetch(FetchDescriptor<SwitchItem>()) else { return }
        // Запит, який центр не прийняв, наступне перепланування спробує додати знову.
        try? await scheduler.reschedule(items, now: now(), calendar: calendar())
    }

    private func timeDidChange() async {
        // Без скидання `Calendar.current` лишився б зі старим поясом (див. `CurrentDateModifier`).
        NSTimeZone.resetSystemTimeZone()
        await reschedule()
    }

    /// Після легкої міграції всі старі перемикачі мають однаковий UUID: найстаріший його зберігає, решта
    /// отримують нові — до першого планування й до першої дії зі сповіщення.
    private func repairIdentitiesIfNeeded() {
        guard !hasRepairedIdentities else { return }
        // Не вдалося прочитати — спробуємо знову при наступному виклику.
        let descriptor = FetchDescriptor<SwitchItem>(sortBy: [SortDescriptor(\.createdAt)])
        guard let items = try? context.fetch(descriptor) else { return }
        let before = items.map(\.uuid)
        SwitchIdentity.repairDuplicates(in: items)
        hasRepairedIdentities = true
        // Не вдалося зберегти — нові UUID лишаються в контексті й збережуться автозбереженням.
        if items.map(\.uuid) != before {
            try? context.save()
        }
    }
}
