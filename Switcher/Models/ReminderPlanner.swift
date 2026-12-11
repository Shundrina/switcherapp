import Foundation

/// Знімки — прості значення: планувальник не торкається SwiftData.
nonisolated struct ReminderRuleSnapshot: Equatable, Sendable {
    let id: UUID
    let kind: ReminderKind
    let condition: ReminderCondition
    let amount: Int
    let unit: ReminderUnit
    let hour: Int
    let minute: Int
    let weekdays: ReminderWeekdays
    let repeats: Bool
    let repeatCount: Int
    let repeatsUntilToggled: Bool
    let repeatIntervalAmount: Int
    let repeatIntervalUnit: ReminderRepeatUnit
    /// Див. `ReminderRule.snoozedAt`.
    let snoozedAt: Date?
    let snoozeMinutes: Int
    let editedAt: Date

    /// Значення за замовчуванням — ті самі, що в `ReminderRule`.
    init(id: UUID, kind: ReminderKind = .afterDuration, condition: ReminderCondition, amount: Int = 1,
         unit: ReminderUnit = .hours, hour: Int = 9, minute: Int = 0, weekdays: ReminderWeekdays = .all,
         repeats: Bool, repeatCount: Int = ReminderRepeatSettings.standard.count,
         repeatsUntilToggled: Bool = ReminderRepeatSettings.standard.untilToggled,
         repeatIntervalAmount: Int = ReminderRepeatSettings.standard.intervalAmount,
         repeatIntervalUnit: ReminderRepeatUnit = ReminderRepeatSettings.standard.intervalUnit,
         snoozedAt: Date? = nil, snoozeMinutes: Int = 0, editedAt: Date) {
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
        self.snoozedAt = snoozedAt
        self.snoozeMinutes = snoozeMinutes
        self.editedAt = editedAt
    }

    var plannedRepeats: ReminderRepeatSettings? {
        let settings = ReminderRepeatSettings(count: repeatCount, untilToggled: repeatsUntilToggled,
                                              intervalAmount: repeatIntervalAmount, intervalUnit: repeatIntervalUnit)
        return .planned(repeats: repeats, settings: settings)
    }

    /// Кнопка «Нагадати через N» у сповіщеннях правила.
    var snooze: ReminderSnooze {
        ReminderSnooze(repeats: plannedRepeats)
    }
}

nonisolated struct ReminderSwitchSnapshot: Equatable, Sendable {
    let id: UUID
    let name: String
    let isOn: Bool
    let createdAt: Date
    let lastToggledAt: Date?
    let rules: [ReminderRuleSnapshot]
}

extension ReminderSwitchSnapshot {
    init(_ item: SwitchItem) {
        self.init(
            id: item.uuid, name: item.name, isOn: item.isOn,
            createdAt: item.createdAt, lastToggledAt: item.lastToggledAt,
            // Видалене, але ще не збережене правило може лишатися в `rules` — його не плануємо.
            rules: (item.rules ?? []).filter { !$0.isDeleted }.map { rule in
                ReminderRuleSnapshot(
                    id: rule.uuid, kind: rule.kind, condition: rule.condition, amount: rule.amount,
                    unit: rule.unit, hour: rule.hour, minute: rule.minute, weekdays: rule.weekdays,
                    repeats: rule.repeats, repeatCount: rule.repeatCount,
                    repeatsUntilToggled: rule.repeatsUntilToggled, repeatIntervalAmount: rule.repeatIntervalAmount,
                    repeatIntervalUnit: rule.repeatIntervalUnit, snoozedAt: rule.snoozedAt,
                    snoozeMinutes: rule.snoozeMinutes, editedAt: rule.editedAt
                )
            }
        )
    }
}

/// Стан перемикача на момент планування: дія «Перемкнути» ставить протилежний (див. `ReminderToggle`).
/// `ruleID` — яке правило відкладає «Нагадати»; у сповіщень, запланованих до цієї кнопки, його немає.
nonisolated struct ReminderPayload: Equatable, Sendable {
    let switchID: UUID
    let ruleID: UUID?
    let wasOn: Bool

    private static let switchIDKey = "switchID"
    private static let ruleIDKey = "ruleID"
    private static let wasOnKey = "wasOn"

    init(switchID: UUID, ruleID: UUID? = nil, wasOn: Bool) {
        self.switchID = switchID
        self.ruleID = ruleID
        self.wasOn = wasOn
    }

    init?(userInfo: [AnyHashable: Any]) {
        guard let idText = userInfo[Self.switchIDKey] as? String,
              let switchID = UUID(uuidString: idText),
              let wasOn = userInfo[Self.wasOnKey] as? Bool
        else { return nil }
        let ruleID = (userInfo[Self.ruleIDKey] as? String).flatMap(UUID.init(uuidString:))
        self.init(switchID: switchID, ruleID: ruleID, wasOn: wasOn)
    }

    /// Лише типи списку властивостей: UUID записано рядком.
    var userInfo: [AnyHashable: Any] {
        var userInfo: [AnyHashable: Any] = [Self.switchIDKey: switchID.uuidString, Self.wasOnKey: wasOn]
        userInfo[Self.ruleIDKey] = ruleID?.uuidString
        return userInfo
    }
}

nonisolated struct PlannedReminder: Equatable, Sendable {
    /// Детермінований: перепланування замінює запит, а не дублює.
    let id: String
    let date: Date
    let title: String
    let body: String
    let payload: ReminderPayload
    /// Кнопка «Нагадати через N» сповіщення.
    let snooze: ReminderSnooze
    /// Повторюваний календарний запит без календаря й поясу — iOS спрацьовує за годинником телефона.
    /// Тоді `date` — лише найближче спрацювання (для порядку й ліміту). `nil` — разовий запит на `date`.
    var repeatingClock: DateComponents? = nil
}

nonisolated enum ReminderPlanner {
    /// Більше запланованих сповіщень iOS для застосунку не тримає.
    static let limit = 64
    static let maxAmount = 10_000
    static let lateDelay: TimeInterval = 60

    /// На скільки календарних днів наперед плануються повтори правил «у певний час»; на стільки ж назад
    /// шукаються збіги, повтори яких ще тривають.
    static let atTimeWindowDays = 7

    /// Що лишається, коли нагадувань більше за `limit`: спершу відкладені («Нагадати через N» натиснули
    /// навмисно), потім повторювані перші нагадування «у певний час» (вони не закінчуються, тож без них
    /// пропало б саме нагадування), потім решта перших нагадувань, потім скінченні повтори, і вже на решту
    /// місць — повтори «поки не перемкну»: так безкінечне правило не витісняє чужих нагадувань.
    private enum Priority: Int, Comparable {
        case snoozed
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

    /// Понад `limit` — відбір за `Priority`, у межах групи найраніші. Хвилини й години — абсолютний час,
    /// дні — календар (та сама година на годиннику). Якщо перше нагадування настало не пізніше за `editedAt`,
    /// це «запізніле правило»: нагадування через `lateDelay` після зміни, у тексті — фактичний прожитий час.
    /// Натиснуте «Нагадати через N» дає одне відкладене нагадування `….snooze` замість решти повторів.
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

    /// Дати ≤ `now` відкидає `plan`.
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

        let title = ReminderFormatting.title(name: item.name)
        let payload = ReminderPayload(switchID: item.id, ruleID: rule.id, wasOn: item.isOn)
        let idPrefix = "reminder.\(item.id.uuidString).\(rule.id.uuidString)"
        func candidate(id: String, date: Date, elapsed: String, priority: Priority) -> Candidate {
            let reminder = PlannedReminder(
                id: id,
                date: date,
                title: title,
                body: ReminderFormatting.body(condition: rule.condition, elapsed: elapsed),
                payload: payload,
                snooze: rule.snooze
            )
            return Candidate(reminder: reminder, priority: priority)
        }
        func candidate(_ index: Int, extraMinutes: Int, priority: Priority) -> Candidate {
            let date = firstDate.addingTimeInterval(Double(extraMinutes) * 60)
            // Для днів — цілі календарні дні до самого нагадування: повтор через 120 год чи «поки не перемкну»
            // приходить через кілька днів після першого.
            let elapsed = isLate || rule.unit == .days
                ? ReminderFormatting.elapsed(from: reference, to: date, unit: rule.unit, calendar: calendar)
                : ReminderFormatting.elapsed(amount: rule.amount, unit: rule.unit, extraMinutes: extraMinutes)
            return candidate(id: "\(idPrefix).\(index)", date: date, elapsed: elapsed, priority: priority)
        }

        // Відкладене замінює перше нагадування з повторами: після нього тиша до перемикання, а «поки не
        // перемкну» йде далі від нього. Текст — прожитий час на момент спрацювання. «Нагадати» раніше за перше
        // нагадування циклу натиснули на сповіщенні минулого циклу (`wasOn` випадково збігся) — його не враховуємо.
        if let snooze = activeSnooze(of: rule, item: item), snooze.at >= firstDate {
            func snoozed(_ id: String, date: Date, priority: Priority) -> Candidate {
                candidate(id: id, date: date,
                          elapsed: ReminderFormatting.elapsed(from: reference, to: date, unit: rule.unit,
                                                              calendar: calendar),
                          priority: priority)
            }
            let first = snoozed("\(idPrefix).snooze", date: snooze.until, priority: .snoozed)
            guard let settings = rule.plannedRepeats, settings.untilToggled else { return [first] }
            let chain = repeatIndices(settings, of: snooze.until, now: now).map { index in
                snoozed("\(idPrefix).snooze.\(index)",
                        date: snooze.until.addingTimeInterval(Double(index * settings.intervalMinutes) * 60),
                        priority: .endlessRepeat)
            }
            return [first] + chain
        }

        let first = candidate(0, extraMinutes: 0, priority: .first)
        guard let settings = rule.plannedRepeats else { return [first] }
        let repeats = repeatIndices(settings, of: firstDate, now: now).map { index in
            candidate(index, extraMinutes: index * settings.intervalMinutes, priority: repeatPriority(settings))
        }
        return [first] + repeats
    }

    /// Перше нагадування — повторюваний календарний запит (щодня — один, інакше по одному на день тижня);
    /// залежить лише від умови, не від перемикань і зміни правила. Повтори — разові запити на збіги T
    /// у найближчі 7 днів: T + k інтервалів, строго раніше за наступний збіг (далі нагадує вже він).
    /// Повтори минулого збігу ще плануються, якщо після нього не перемикали (для «поки не перемкну» —
    /// до 7 днів назад); збіг, раніший за `editedAt`, пропускається з повторами; «запізнілого правила» немає.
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
                title: ReminderFormatting.title(name: item.name),
                body: ReminderFormatting.atTimeBody(condition: rule.condition, isOn: item.isOn),
                payload: ReminderPayload(switchID: item.id, ruleID: rule.id, wasOn: item.isOn),
                snooze: rule.snooze,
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

        // Відкладене гасить повтори свого збігу (останнього не пізніше за натискання «Нагадати»); після нього —
        // тиша до наступного збігу, а «поки не перемкну» йде від нього далі, теж строго до наступного збігу.
        // Відкладене, що припало б на наступний збіг чи пізніше, не ставиться: нагадає сам збіг.
        var snoozedMatch: Date?
        var snoozed: [Candidate] = []
        if let snooze = activeSnooze(of: rule, item: item),
           let aroundStart = calendar.date(byAdding: .day, value: -(atTimeWindowDays + 1), to: snooze.at),
           let aroundEnd = calendar.date(byAdding: .day, value: atTimeWindowDays + 1, to: snooze.at) {
            let around = Self.matches(of: rule, on: weekdays, from: aroundStart, through: aroundEnd, calendar: calendar)
            snoozedMatch = around.last { $0 <= snooze.at }
            let nextMatch = around.first { $0 > (snoozedMatch ?? snooze.at) } ?? .distantFuture
            if snooze.until < nextMatch {
                snoozed.append(Candidate(reminder: reminder(id: "\(idPrefix).snooze", date: snooze.until),
                                         priority: .snoozed))
                if let settings, settings.untilToggled {
                    for index in repeatIndices(settings, of: snooze.until, now: now) {
                        let date = snooze.until.addingTimeInterval(Double(index * settings.intervalMinutes) * 60)
                        guard date < nextMatch else { break }
                        snoozed.append(Candidate(reminder: reminder(id: "\(idPrefix).snooze.\(index)", date: date),
                                                 priority: .endlessRepeat))
                    }
                }
            }
        }
        guard let settings else { return firsts + snoozed }

        // Дати повторів правила зростають від збігу до збігу, а в ліміт потрапляють найраніші, тож більше
        // за `limit` майбутніх повторів одного правила не знадобиться: «поки не перемкну» на щохвилинне
        // щоденне правило інакше дало б ~500 нагадувань із текстами при кожному плануванні.
        let interval = Double(settings.intervalMinutes) * 60
        var repeats: [Candidate] = []
        collecting: for match in matches where match != snoozedMatch {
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
        return firsts + snoozed + repeats
    }

    /// Відкладене нагадування правила: натискання «Нагадати» (`at`) і мить спрацювання (`until`). Перемикання
    /// чи зміна правила після натискання його скасовують.
    private static func activeSnooze(of rule: ReminderRuleSnapshot,
                                     item: ReminderSwitchSnapshot) -> (at: Date, until: Date)? {
        guard let snoozedAt = rule.snoozedAt, rule.snoozeMinutes > 0, rule.editedAt <= snoozedAt,
              !(item.lastToggledAt.map { $0 > snoozedAt } ?? false)
        else { return nil }
        return (snoozedAt, snoozedAt.addingTimeInterval(Double(rule.snoozeMinutes) * 60))
    }

    /// «Поки не перемкну» — `limit` найближчих після `now`: більше в ліміт не влізе, а наступне
    /// планування знову дасть стільки ж.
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
