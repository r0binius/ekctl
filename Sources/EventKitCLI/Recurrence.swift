import ArgumentParser
import EventKit
import Foundation

package enum Frequency: String, CaseIterable, ExpressibleByArgument {
    case daily, weekly, monthly, yearly

    var ek: EKRecurrenceFrequency {
        switch self {
        case .daily: .daily
        case .weekly: .weekly
        case .monthly: .monthly
        case .yearly: .yearly
        }
    }
}

/// One `--on` entry: a weekday (`mon`), a numbered weekday (`2tue`, `lastfri`), a day of the month (`15`) or `last`.
package enum RepeatDay: Equatable {
    case weekday(EKWeekday, week: Int)  // week 0 = every one, 1…5 = that one, -1 = the last
    case monthDay(Int)  // 1…31, -1 = the last

    static let weekdays: [String: EKWeekday] = [
        "mon": .monday, "tue": .tuesday, "wed": .wednesday, "thu": .thursday, "fri": .friday, "sat": .saturday, "sun": .sunday,
    ]
    static let names = Dictionary(uniqueKeysWithValues: weekdays.map { ($1, $0) })

    package init?(_ text: String) {
        let t = text.lowercased()
        if t == "last" { self = .monthDay(-1); return }
        if let n = Int(t) {
            guard (1...31).contains(n) else { return nil }
            self = .monthDay(n)
            return
        }
        guard let day = Self.weekdays[String(t.suffix(3))] else { return nil }
        switch t.dropLast(3) {
        case "": self = .weekday(day, week: 0)
        case "last": self = .weekday(day, week: -1)
        case let p: guard let n = Int(p), (1...5).contains(n) else { return nil }
            self = .weekday(day, week: n)
        }
    }

    package var text: String {
        switch self {
        case .monthDay(-1): "last"
        case .monthDay(let n): "\(n)"
        case .weekday(let d, 0): Self.names[d]!
        case .weekday(let d, -1): "last" + Self.names[d]!
        case .weekday(let d, let w): "\(w)" + Self.names[d]!
        }
    }
}

private let monthNames = ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"]

/// Repeat options shared by events and reminders. Only `--repeat` (or `--no-repeat`) changes anything.
package struct RepeatOptions: ParsableArguments {
    @Option(name: .customLong("repeat"), help: "Repeat: daily, weekly, monthly or yearly.") package var frequency: Frequency?
    @Option(help: "Repeat every N days/weeks/months/years (default 1).") package var every: Int?
    @Option(help: "Which days, comma-separated: mon, 2tue or lastfri (weekly/monthly/yearly), 15 or last (monthly).")
    package var on: String?
    @Option(name: .customLong("in"), help: "Which months, comma-separated: jan,jul (yearly).") package var months: String?
    @Option(help: "Last day of the repeat: YYYY-MM-DD.") package var until: When?
    @Option(help: "Number of times in total.") package var count: Int?
    @Flag(help: "Stop repeating.") package var noRepeat = false

    package init() {}

    package var changesSomething: Bool { frequency != nil || noRepeat }

    package func validate() throws {
        let details = every != nil || on != nil || months != nil || until != nil || count != nil
        if noRepeat && (frequency != nil || details) { throw ValidationError("--no-repeat can't go with other repeat options.") }
        guard let frequency else {
            if details { throw ValidationError("Give --repeat with --every, --on, --in, --until or --count.") }
            return
        }
        if let every, every < 1 { throw ValidationError("--every starts at 1.") }
        if let count, count < 1 { throw ValidationError("--count starts at 1.") }
        if let until, !until.allDay { throw ValidationError("Give --until as a day without a time.") }
        if until != nil && count != nil { throw ValidationError("Give either --until or --count, not both.") }
        if months != nil && frequency != .yearly { throw ValidationError("--in only works with --repeat yearly.") }
        for day in try days() {
            switch (day, frequency) {
            case (_, .daily): throw ValidationError("--on doesn't work with --repeat daily.")
            case (.monthDay, .weekly), (.monthDay, .yearly): throw ValidationError("Days of the month only work with --repeat monthly.")
            case (.weekday(_, let w), .weekly) where w != 0: throw ValidationError("Numbered weekdays like 2tue need --repeat monthly or yearly.")
            default: break
            }
        }
        _ = try monthNumbers()
    }

    package func days() throws -> [RepeatDay] {
        try list(on).map { text in
            guard let day = RepeatDay(text) else { throw ValidationError("Can't read the day \"\(text)\" in --on.") }
            return day
        }
    }

    private func monthNumbers() throws -> [Int] {
        try list(months).map { m in
            guard let i = monthNames.firstIndex(of: m.lowercased()) else { throw ValidationError("Can't read the month \"\(m)\" in --in.") }
            return i + 1
        }
    }

    private func list(_ text: String?) -> [String] {
        text?.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) } ?? []
    }

    /// The rule to set: nil with no --repeat. Call only after validate().
    package func rule() throws -> EKRecurrenceRule? {
        guard let frequency else { return nil }
        let d = try days()
        let weekdays = d.compactMap { day -> EKRecurrenceDayOfWeek? in
            guard case let .weekday(wd, w) = day else { return nil }
            return EKRecurrenceDayOfWeek(wd, weekNumber: w)
        }
        let monthDays = d.compactMap { day -> NSNumber? in
            guard case let .monthDay(n) = day else { return nil }
            return NSNumber(value: n)
        }
        let months = try monthNumbers().map { NSNumber(value: $0) }
        let end = until.map { EKRecurrenceEnd(end: Calendar.current.date(byAdding: .day, value: 1, to: $0.date)!.addingTimeInterval(-1)) }
            ?? count.map { EKRecurrenceEnd(occurrenceCount: $0) }
        return EKRecurrenceRule(
            recurrenceWith: frequency.ek, interval: every ?? 1,
            daysOfTheWeek: weekdays.isEmpty ? nil : weekdays, daysOfTheMonth: monthDays.isEmpty ? nil : monthDays,
            monthsOfTheYear: months.isEmpty ? nil : months, weeksOfTheYear: nil, daysOfTheYear: nil, setPositions: nil,
            end: end
        )
    }

    /// The rule in the same words the options use, e.g. "weekly every 2 on mon,wed until 2027-01-31".
    package static func describe(_ r: EKRecurrenceRule) -> String {
        let freq: String = switch r.frequency {
        case .daily: "daily"
        case .weekly: "weekly"
        case .monthly: "monthly"
        case .yearly: "yearly"
        @unknown default: "repeating"
        }
        var s = freq
        if r.interval > 1 { s += " every \(r.interval)" }
        var on = (r.daysOfTheWeek ?? []).map { RepeatDay.weekday($0.dayOfTheWeek, week: $0.weekNumber).text }
        on += (r.daysOfTheMonth ?? []).map { RepeatDay.monthDay($0.intValue).text }
        if !on.isEmpty { s += " on " + on.joined(separator: ",") }
        if let m = r.monthsOfTheYear, !m.isEmpty { s += " in " + m.map { monthNames[$0.intValue - 1] }.joined(separator: ",") }
        if let end = r.recurrenceEnd {
            if let d = end.endDate { s += " until " + When.format(d, allDay: true) } else { s += " \(end.occurrenceCount) times" }
        }
        // Calendar can narrow a rule in ways the options can't type, e.g. "the last weekday" (setPositions -1): say so.
        if [r.setPositions, r.weeksOfTheYear, r.daysOfTheYear].contains(where: { !($0 ?? []).isEmpty }) { s += " (plus rules set in Calendar)" }
        return s
    }
}
