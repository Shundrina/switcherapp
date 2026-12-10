import Foundation
import SwiftData

@Model
final class SwitchItem {
    /// Легка міграція може дати наявним записам однакове значення — їх лагодить
    /// `SwitchIdentity.repairDuplicates(in:)`.
    var uuid: UUID = UUID()
    var name: String = ""
    var isOn: Bool = false
    var createdAt: Date = Date.now
    var lastToggledAt: Date?
    var iconRaw: String = "checkmark"
    var toneRaw: String = "amber"
    var note: String = ""

    @Relationship(deleteRule: .cascade, inverse: \SwitchEvent.item)
    var events: [SwitchEvent]? = []

    @Relationship(deleteRule: .cascade, inverse: \ReminderRule.item)
    var rules: [ReminderRule]? = []

    init(name: String, icon: SwitchIcon = .check, tone: SwitchTone = .amber, createdAt: Date = .now) {
        self.name = name
        self.iconRaw = icon.rawValue
        self.toneRaw = tone.rawValue
        self.createdAt = createdAt
    }

    /// Старі записи (емодзі й назви case першого enum) читаються як відповідні символи; невідоме — «Позначка».
    var icon: SwitchIcon {
        get { SwitchIcon(rawValue: iconRaw) ?? SwitchIcon(legacyName: iconRaw) ?? .check }
        set { iconRaw = newValue.rawValue }
    }

    var tone: SwitchTone {
        get { SwitchTone(rawValue: toneRaw) ?? .amber }
        set { toneRaw = newValue.rawValue }
    }

    var sortedEvents: [SwitchEvent] {
        (events ?? []).sorted { $0.timestamp > $1.timestamp }
    }

    func historyDays(calendar: Calendar = .current) -> [HistoryDay] {
        var days: [HistoryDay] = []
        for event in sortedEvents {
            let day = calendar.startOfDay(for: event.timestamp)
            if let last = days.last, last.date == day {
                days[days.count - 1].events.append(event)
            } else {
                days.append(HistoryDay(date: day, events: [event]))
            }
        }
        return days
    }

    func statusText(now: Date = .now, calendar: Calendar = .current) -> String {
        SwitchFormatting.status(isOn: isOn, lastToggledAt: lastToggledAt, now: now, calendar: calendar)
    }

    /// Незмінений текст не чіпає назви — стара довга назва лишається повною. Ту саму назву не присвоює
    /// повторно, щоб модель не позначалася зміненою.
    func rename(to text: String) {
        guard text != name else { return }
        let saved = SwitchName.forSaving(text)
        guard !saved.isEmpty, saved != name else { return }
        name = saved
    }

    /// Ту саму примітку не присвоює повторно, щоб модель не позначалася зміненою.
    func updateNote(to text: String) {
        let saved = SwitchNote.forSaving(text)
        guard saved != note else { return }
        note = saved
    }

    func setOn(_ newValue: Bool, at date: Date = .now) {
        guard newValue != isOn else { return }
        isOn = newValue
        lastToggledAt = date

        let event = SwitchEvent(timestamp: date, isOn: newValue)
        event.item = self
        modelContext?.insert(event)
    }
}

nonisolated struct HistoryDay: Identifiable {
    /// Початок дня.
    let date: Date
    var events: [SwitchEvent]

    var id: Date { date }
}
