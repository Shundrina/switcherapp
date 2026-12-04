import Foundation
import UserNotifications

final class ReminderScheduler {
    private let center: any ReminderNotificationCenter
    private var isRescheduling = false
    private var waiting: [CheckedContinuation<Void, Never>] = []

    init(center: any ReminderNotificationCenter) {
        self.center = center
    }

    /// Одночасні виклики виконуються по черзі, і кожен бере стан перемикачів на момент, коли настала його
    /// черга, тож останнім у центрі лишається план найновішого стану. Запит, який не вдалося додати,
    /// не зупиняє решту плану; перша помилка кидається в кінці.
    func reschedule(_ items: [SwitchItem], now: Date = .now, calendar: Calendar = .current) async throws {
        await waitForTurn()
        defer { passTurn() }

        // Масив могли взяти до видалення перемикача: видалений (ще не збережений — `isDeleted`,
        // уже збережений — без `modelContext`) у план не потрапляє, і його властивостей не читаємо.
        let snapshots = items
            .filter { !$0.isDeleted && $0.modelContext != nil }
            .map(ReminderSwitchSnapshot.init)
        let plan = ReminderPlanner.plan(for: snapshots, now: now, calendar: calendar)

        // Повторюваний запит, що вже стоїть у центрі таким самим, не чіпаємо: видалити й додати його наново
        // саме в мить спрацювання — загубити сьогоднішнє нагадування. Решту наших запитів прибираємо.
        let ours = await center.pendingNotificationRequests()
            .filter { ReminderPayload(userInfo: $0.content.userInfo) != nil }
        let plannedByID = Dictionary(plan.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let kept = Set(ours.filter { request in
            plannedByID[request.identifier].map { Self.isUnchangedRepeating(request, planned: $0) } ?? false
        }.map(\.identifier))
        let stale = ours.map(\.identifier).filter { !kept.contains($0) }
        await center.removePendingNotificationRequests(withIdentifiers: stale)

        var firstError: (any Error)?
        for reminder in plan where !kept.contains(reminder.id) {
            let trigger: UNNotificationTrigger
            if let clock = reminder.repeatingClock {
                trigger = UNCalendarNotificationTrigger(dateMatching: clock, repeats: true)
            } else {
                let interval = reminder.date.timeIntervalSince(now)
                // Планувальник уже відкинув минуле; тригер з інтервалом ≤ 0 iOS не приймає.
                guard interval > 0 else { continue }
                trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
            }
            do {
                try await center.add(Self.request(for: reminder, trigger: trigger))
            } catch {
                firstError = firstError ?? error
            }
        }
        if let firstError { throw firstError }
    }

    private func waitForTurn() async {
        guard isRescheduling else {
            isRescheduling = true
            return
        }
        await withCheckedContinuation { waiting.append($0) }
    }

    private func passTurn() {
        if waiting.isEmpty {
            isRescheduling = false
        } else {
            waiting.removeFirst().resume()
        }
    }

    func removeDelivered(forSwitch switchID: UUID) async {
        let identifiers = await center.deliveredNotificationRequests()
            .filter { ReminderPayload(userInfo: $0.content.userInfo)?.switchID == switchID }
            .map(\.identifier)
        guard !identifiers.isEmpty else { return }
        await center.removeDeliveredNotifications(withIdentifiers: identifiers)
    }

    private static func isUnchangedRepeating(_ request: UNNotificationRequest, planned: PlannedReminder) -> Bool {
        guard let clock = planned.repeatingClock,
              let trigger = request.trigger as? UNCalendarNotificationTrigger
        else { return false }
        let content = request.content
        return trigger.repeats
            && trigger.dateComponents == clock
            && content.title == planned.title
            && content.body == planned.body
            && content.categoryIdentifier == ReminderNotifications.categoryID
            && ReminderPayload(userInfo: content.userInfo) == planned.payload
    }

    private static func request(for reminder: PlannedReminder, trigger: UNNotificationTrigger) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = reminder.title
        content.body = reminder.body
        content.sound = .default
        content.userInfo = reminder.payload.userInfo
        content.categoryIdentifier = ReminderNotifications.categoryID
        return UNNotificationRequest(identifier: reminder.id, content: content, trigger: trigger)
    }
}
