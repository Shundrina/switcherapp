import Foundation

/// Правило нагадування як просте значення — для планувальника, який не торкається SwiftData.
nonisolated struct ReminderRuleSnapshot: Equatable, Sendable {
    let id: UUID
    let kind: ReminderKind
    let condition: ReminderCondition
    /// Для «через певний час».
    let amount: Int
    let unit: ReminderUnit
    /// Для «у певний час».
    let hour: Int
    let minute: Int
    let weekdays: ReminderWeekdays
    let repeats: Bool
    /// Повтори (див. `ReminderRule.repeatCount` і далі).
    let repeatCount: Int
    let repeatsUntilToggled: Bool
    let repeatIntervalAmount: Int
    let repeatIntervalUnit: ReminderRepeatUnit
    /// Коли правило створили чи востаннє змінили (див. `ReminderRule.editedAt`).
    let editedAt: Date

    /// Поля іншого типу правила мають ті самі значення за замовчуванням, що й у `ReminderRule`, повтори —
    /// `ReminderRepeatSettings.standard`.
    init(id: UUID, kind: ReminderKind = .afterDuration, condition: ReminderCondition, amount: Int = 1,
         unit: ReminderUnit = .hours, hour: Int = 9, minute: Int = 0, weekdays: ReminderWeekdays = .all,
         repeats: Bool, repeatCount: Int = ReminderRepeatSettings.standard.count,
         repeatsUntilToggled: Bool = ReminderRepeatSettings.standard.untilToggled,
         repeatIntervalAmount: Int = ReminderRepeatSettings.standard.intervalAmount,
         repeatIntervalUnit: ReminderRepeatUnit = ReminderRepeatSettings.standard.intervalUnit, editedAt: Date) {
        self.id = id
        self.kind = kind
        self.condition = condition
        self.amount = amount
        self.unit = unit
        self.hour = hour
        self.minute = minute
        self.weekdays = weekdays
        self.repeats = repeats
        self.repeatCount = repeatCount
        self.repeatsUntilToggled = repeatsUntilToggled
        self.repeatIntervalAmount = repeatIntervalAmount
        self.repeatIntervalUnit = repeatIntervalUnit
        self.editedAt = editedAt
    }

    /// Повтори, які планувальник планує: `nil`, якщо «Повторювати» вимкнено чи значення невалідні.
    var plannedRepeats: ReminderRepeatSettings? {
        let settings = ReminderRepeatSettings(count: repeatCount, untilToggled: repeatsUntilToggled,
                                              intervalAmount: repeatIntervalAmount, intervalUnit: repeatIntervalUnit)
        return repeats && settings.isValid ? settings : nil
    }
}

/// Перемикач із правилами як просте значення — для планувальника.
nonisolated struct ReminderSwitchSnapshot: Equatable, Sendable {
    let id: UUID
    let name: String
    let icon: SwitchIcon
    let isOn: Bool
    let createdAt: Date
    let lastToggledAt: Date?
    let rules: [ReminderRuleSnapshot]
}

extension ReminderSwitchSnapshot {
    init(_ item: SwitchItem) {
        self.init(
            id: item.uuid, name: item.name, icon: item.icon, isOn: item.isOn,
            createdAt: item.createdAt, lastToggledAt: item.lastToggledAt,
            // Видалене, але ще не збережене правило може лишатися в `rules` — його не плануємо.
            rules: (item.rules ?? []).filter { !$0.isDeleted }.map { rule in
                ReminderRuleSnapshot(
                    id: rule.uuid, kind: rule.kind, condition: rule.condition, amount: rule.amount,
                    unit: rule.unit, hour: rule.hour, minute: rule.minute, weekdays: rule.weekdays,
                    repeats: rule.repeats, repeatCount: rule.repeatCount,
                    repeatsUntilToggled: rule.repeatsUntilToggled, repeatIntervalAmount: rule.repeatIntervalAmount,
                    repeatIntervalUnit: rule.repeatIntervalUnit, editedAt: rule.editedAt
                )
            }
        )
    }
}

/// Що сповіщення несе в `userInfo`: який перемикач і в якому стані він був при плануванні.
/// Дія «Перемкнути» ставить протилежний стан (див. `ReminderToggle`).
nonisolated struct ReminderPayload: Equatable, Sendable {
    let switchID: UUID
    let wasOn: Bool

    private static let switchIDKey = "switchID"
    private static let wasOnKey = "wasOn"

    init(switchID: UUID, wasOn: Bool) {
        self.switchID = switchID
        self.wasOn = wasOn
    }

    /// `nil` для чужого чи пошкодженого `userInfo`.
    init?(userInfo: [AnyHashable: Any]) {
        guard let idText = userInfo[Self.switchIDKey] as? String,
              let switchID = UUID(uuidString: idText),
              let wasOn = userInfo[Self.wasOnKey] as? Bool
        else { return nil }
        self.init(switchID: switchID, wasOn: wasOn)
    }

    /// Лише типи списку властивостей: UUID записано рядком.
    var userInfo: [AnyHashable: Any] {
        [Self.switchIDKey: switchID.uuidString, Self.wasOnKey: wasOn]
    }
}

/// Одне сповіщення, яке треба запланувати.
nonisolated struct PlannedReminder: Equatable, Sendable {
    /// Детермінований id запиту: перепланування замінює запит, а не дублює.
    let id: String
    let date: Date
    let title: String
    let body: String
    let payload: ReminderPayload
    /// Для першого нагадування «у певний час» — година, хвилина й (для окремих днів) день тижня
    /// повторюваного календарного запиту, без календаря й поясу: iOS спрацьовує за годинником телефона.
    /// Тоді `date` — лише найближче спрацювання (для порядку й ліміту). `nil` — разовий запит на `date`.
    var repeatingClock: DateComponents? = nil
}

/// Що запланувати: чиста функція від знімків перемикачів, `now` і календаря.
nonisolated enum ReminderPlanner {
    /// Скільки сповіщень iOS тримає запланованими для застосунку.
    static let limit = 64
    /// Найбільша кількість хвилин, годин чи днів у правилі; правило з більшою нічого не планує.
    static let maxAmount = 10_000
    /// Через скільки після зміни правила приходить запізніле нагадування.
    static let lateDelay: TimeInterval = 60

    /// На скільки календарних днів наперед плануються повтори правил «у певний час»; на стільки ж назад
    /// шукаються збіги, повтори яких ще тривають.
    static let atTimeWindowDays = 7

    /// Що лишається, коли нагадувань більше за `limit`: спершу повторювані перші нагадування «у певний час»
    /// (вони не закінчуються, тож без них пропало б саме нагадування), потім решта перших нагадувань, потім
    /// скінченні повтори, і вже на решту місць — повтори «поки не перемкну»: так безкінечне правило
    /// не витісняє чужих нагадувань.
    private enum Priority: Int, Comparable {
        case repeatingFirst
        case first
        case finiteRepeat
        case endlessRepeat

        static func < (lhs: Priority, rhs: Priority) -> Bool {
            lhs.rawValue < rhs.rawValue
        }
    }

    private struct Candidate {
        let reminder: PlannedReminder
        let priority: Priority
    }

    /// Нагадування всіх правил усіх перемикачів, пізніші за `now`; якщо їх більше за `limit` — за `Priority`,
    /// у межах групи — найраніші. Хвилини й години відраховуються абсолютним часом, дні — календарем
    /// (та сама година на годиннику в поясі `calendar`). Якщо перше нагадування настало не пізніше,
    /// ніж правило створили чи змінили, — «запізніле правило»: перше нагадування через 1 хв після
    /// зміни правила, а в тексті — фактичний прожитий час. Правила «у певний час» — див. `atTimeReminders`.
    static func plan(for switches: [ReminderSwitchSnapshot], now: Date = .now,
                     calendar: Calendar = .current) -> [PlannedReminder] {
        let candidates = switches.flatMap { item in
            item.rules.flatMap { rule in
                switch rule.kind {
                case .afterDuration: reminders(for: rule, of: item, now: now, calendar: calendar)
                case .atTime: atTimeReminders(for: rule, of: item, now: now, calendar: calendar)
                }
            }
        }
        return candidates
            .filter { $0.reminder.date > now }
            .sorted { ($0.priority, $0.reminder.date, $0.reminder.id) < ($1.priority, $1.reminder.date, $1.reminder.id) }
            .prefix(limit)
            .map(\.reminder)
            .sorted { ($0.date, $0.id) < ($1.date, $1.id) }
    }

    /// Перше нагадування правила «через певний час» і повтори; дати ≤ `now` відкидає `plan`. Повтор k —
    /// через k інтервалів після першого (id `.k`). «Поки не перемкну» — `limit` найближчих повторів після
    /// `now`: більше в ліміт не влізе, а при наступному плануванні їх знову стільки ж.
    private static func reminders(for rule: ReminderRuleSnapshot, of item: ReminderSwitchSnapshot, now: Date,
                                  calendar: Calendar) -> [Candidate] {
        guard (1...maxAmount).contains(rule.amount), applies(rule.condition, isOn: item.isOn) else { return [] }

        let reference = item.lastToggledAt ?? item.createdAt
        let dueDate: Date? = switch rule.unit {
        case .minutes: reference.addingTimeInterval(Double(rule.amount) * 60)
        case .hours: reference.addingTimeInterval(Double(rule.amount) * 3600)
        case .days: calendar.date(byAdding: .day, value: rule.amount, to: reference)
        }
        guard let dueDate else { return [] }

        // Запізніле правило: відлік від зміни правила, а не від `now`, — тож при наступних відкриттях
        // застосунку нагадування не повторюється.
        let isLate = dueDate <= rule.editedAt
        let firstDate = isLate ? rule.editedAt.addingTimeInterval(lateDelay) : dueDate

        let title = ReminderFormatting.title(icon: item.icon, name: item.name)
        let payload = ReminderPayload(switchID: item.id, wasOn: item.isOn)
        func candidate(_ index: Int, extraMinutes: Int, priority: Priority) -> Candidate {
            let date = firstDate.addingTimeInterval(Double(extraMinutes) * 60)
            // Для днів — цілі календарні дні до самого нагадування: повтор через 999 год чи «поки не перемкну»
            // приходить через кілька днів після першого.
            let elapsed = isLate || rule.unit == .days
                ? ReminderFormatting.elapsed(from: reference, to: date, unit: rule.unit, calendar: calendar)
                : ReminderFormatting.elapsed(amount: rule.amount, unit: rule.unit, extraMinutes: extraMinutes)
            let reminder = PlannedReminder(
                id: "reminder.\(item.id.uuidString).\(rule.id.uuidString).\(index)",
                date: date,
                title: title,
                body: ReminderFormatting.body(condition: rule.condition, elapsed: elapsed),
                payload: payload
            )
            return Candidate(reminder: reminder, priority: priority)
        }

        let first = candidate(0, extraMinutes: 0, priority: .first)
        guard let settings = rule.plannedRepeats else { return [first] }
        let repeats = repeatIndices(settings, of: firstDate, now: now).map { index in
            candidate(index, extraMinutes: index * settings.intervalMinutes, priority: repeatPriority(settings))
        }
        return [first] + repeats
    }

    /// Нагадування правила «у певний час». Перше — повторюваний календарний запит (`repeatingClock`):
    /// щодня — один, інакше — по одному на кожен вибраний день; не залежить від перемикань і зміни правила,
    /// лише від умови. Повтори — разові запити (id `.<секунди T>.<k>`) на збіги T у найближчі 7 календарних
    /// днів: T + k інтервалів, лише строго раніше за наступний збіг того ж правила (далі нагадує вже він).
    /// Повтори вже минулого збігу ще плануються, якщо після нього перемикач не перемикали (для «поки
    /// не перемкну» — збіги до 7 днів назад); збіг, раніший за зміну правила, пропускається разом
    /// із повторами; «запізнілого правила» тут немає. Повтори — лише пізніші за `now` і не більше `limit`.
    private static func atTimeReminders(for rule: ReminderRuleSnapshot, of item: ReminderSwitchSnapshot,
                                        now: Date, calendar: Calendar) -> [Candidate] {
        let weekdays = rule.weekdays.intersection(.all)
        guard (0...23).contains(rule.hour), (0...59).contains(rule.minute), !weekdays.isEmpty,
              applies(rule.condition, isOn: item.isOn),
              let windowEnd = calendar.date(byAdding: .day, value: atTimeWindowDays, to: now),
              let weekAgo = calendar.date(byAdding: .day, value: -atTimeWindowDays, to: now),
              // Наступний збіг після останнього в тижні — не далі, ніж ще через тиждень.
              let lookAheadEnd = calendar.date(byAdding: .day, value: atTimeWindowDays + 1, to: windowEnd)
        else { return [] }

        let settings = rule.plannedRepeats
        // Найраніший збіг, повтор якого ще може бути після `now`. Після збігу понад тиждень тому вже був
        // наступний — його повтори скінчилися.
        let earliest = switch settings {
        case .none: now
        case .some(let settings) where settings.untilToggled: weekAgo
        case .some(let settings):
            max(weekAgo, now.addingTimeInterval(-Double(settings.count * settings.intervalMinutes) * 60))
        }
        let allMatches = matches(of: rule, on: weekdays, from: earliest, through: lookAheadEnd, calendar: calendar)
        let matches = allMatches.filter { $0 <= windowEnd }
        let idPrefix = "reminder.\(item.id.uuidString).\(rule.id.uuidString)"
        func reminder(id: String, date: Date, clock: DateComponents? = nil) -> PlannedReminder {
            PlannedReminder(
                id: id,
                date: date,
                title: ReminderFormatting.title(icon: item.icon, name: item.name),
                body: ReminderFormatting.atTimeBody(condition: rule.condition, isOn: item.isOn),
                payload: ReminderPayload(switchID: item.id, wasOn: item.isOn),
                repeatingClock: clock
            )
        }

        // Перше нагадування: найближче спрацювання строго після `now` — за тиждень воно точно буде.
        let upcoming = matches.filter { $0 > now }
        let firstReminders: [PlannedReminder] = if weekdays == .all {
            upcoming.first.map {
                [reminder(id: "\(idPrefix).daily", date: $0,
                          clock: DateComponents(hour: rule.hour, minute: rule.minute))]
            } ?? []
        } else {
            (1...7).filter { weekdays.contains(ReminderWeekdays(calendarWeekday: $0)) }.compactMap { weekday in
                upcoming.first { calendar.component(.weekday, from: $0) == weekday }.map {
                    reminder(id: "\(idPrefix).weekday\(weekday)", date: $0,
                             clock: DateComponents(hour: rule.hour, minute: rule.minute, weekday: weekday))
                }
            }
        }
        let firsts = firstReminders.map { Candidate(reminder: $0, priority: .repeatingFirst) }
        guard let settings else { return firsts }

        // Дати повторів правила зростають від збігу до збігу, а в ліміт потрапляють найраніші, тож більше
        // за `limit` майбутніх повторів одного правила не знадобиться: «поки не перемкну» на щохвилинне
        // щоденне правило інакше дало б ~500 нагадувань із текстами при кожному плануванні.
        let interval = Double(settings.intervalMinutes) * 60
        var repeats: [Candidate] = []
        collecting: for match in matches {
            // Перемкнули о T чи пізніше — повтори цього збігу вже ні до чого.
            guard match >= rule.editedAt, !(item.lastToggledAt.map { $0 >= match } ?? false) else { continue }
            let nextMatch = allMatches.first { $0 > match } ?? .distantFuture
            for index in repeatIndices(settings, of: match, now: now) {
                let date = match.addingTimeInterval(Double(index) * interval)
                guard date < nextMatch else { break }
                guard date > now else { continue }
                repeats.append(Candidate(
                    reminder: reminder(id: "\(idPrefix).\(Int(match.timeIntervalSince1970)).\(index)", date: date),
                    priority: repeatPriority(settings)
                ))
                if repeats.count == limit { break collecting }
            }
        }
        return firsts + repeats
    }

    /// Номери повторів нагадування о `start`: скінченні — 1…кількість; «поки не перемкну» — `limit`
    /// найближчих, пізніших за `now`.
    private static func repeatIndices(_ settings: ReminderRepeatSettings, of start: Date,
                                      now: Date) -> ClosedRange<Int> {
        guard settings.untilToggled else { return 1...settings.count }
        let passed = now.timeIntervalSince(start) / (Double(settings.intervalMinutes) * 60)
        let first = passed < 0 ? 1 : Int(passed.rounded(.down)) + 1
        return first...(first + limit - 1)
    }

    private static func repeatPriority(_ settings: ReminderRepeatSettings) -> Priority {
        settings.untilToggled ? .endlessRepeat : .finiteRepeat
    }

    /// Збіги правила у вибрані дні від `start` до `end` включно, за порядком. Збіг — мить, коли годинник
    /// у поясі `calendar` показує `hour`:`minute`; якщо такого часу немає (перехід на літній час) — перший
    /// момент після пропуску, якщо він повторюється (перехід на зимовий) — перше входження.
    private static func matches(of rule: ReminderRuleSnapshot, on weekdays: ReminderWeekdays, from start: Date,
                                through end: Date, calendar: Calendar) -> [Date] {
        let time = DateComponents(hour: rule.hour, minute: rule.minute, second: 0)
        var result: [Date] = []
        var day = calendar.startOfDay(for: start)
        while day <= end {
            if weekdays.contains(ReminderWeekdays(calendarWeekday: calendar.component(.weekday, from: day))),
               let match = match(of: rule, on: day, time: time, calendar: calendar),
               match >= start, match <= end {
                result.append(match)
            }
            // Наступна доба — від її початку: додавання дня до початку, зсунутого переведенням годинника,
            // могло б дати не початок доби.
            guard let dayLater = calendar.date(byAdding: .day, value: 1, to: day),
                  calendar.startOfDay(for: dayLater) > day
            else { break }
            day = calendar.startOfDay(for: dayLater)
        }
        return result
    }

    /// Мить, коли годинник у добу, що починається о `day`, показує час правила. `.nextTime` дає кінець
    /// пропуску, `.first` — перше з двох входжень. Пропуск на пів години (острів Лорд-Хау: 02:00 → 02:30)
    /// `nextDate` проскакує на наступну добу — тоді збіг — сам перехід, якщо час правила в цьому пропуску.
    private static func match(of rule: ReminderRuleSnapshot, on day: Date, time: DateComponents,
                              calendar: Calendar) -> Date? {
        if let match = calendar.nextDate(after: day.addingTimeInterval(-1), matching: time,
                                         matchingPolicy: .nextTime, repeatedTimePolicy: .first),
           calendar.isDate(match, inSameDayAs: day) {
            return match
        }
        let zone = calendar.timeZone
        guard let transition = zone.nextDaylightSavingTimeTransition(after: day.addingTimeInterval(-1)),
              calendar.isDate(transition, inSameDayAs: day)
        else { return nil }
        // Пропуск — час на годиннику від переходу за старим зміщенням до переходу за новим.
        let secondsPerDay = 86_400
        func clockSeconds(offset: Int) -> Int {
            ((Int(transition.timeIntervalSince1970) + offset) % secondsPerDay + secondsPerDay) % secondsPerDay
        }
        let gapStart = clockSeconds(offset: zone.secondsFromGMT(for: transition.addingTimeInterval(-1)))
        let gapEnd = clockSeconds(offset: zone.secondsFromGMT(for: transition))
        let ruleSeconds = rule.hour * 3600 + rule.minute * 60
        return gapStart < gapEnd && (gapStart..<gapEnd).contains(ruleSeconds) ? transition : nil
    }

    private static func applies(_ condition: ReminderCondition, isOn: Bool) -> Bool {
        switch condition {
        case .on: isOn
        case .off: !isOn
        case .always: true
        }
    }
}
