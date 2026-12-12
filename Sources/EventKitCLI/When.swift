import ArgumentParser
import Foundation

/// A date as typed: `YYYY-MM-DD` (all-day), `YYYY-MM-DD HH:MM`, `today` or `tomorrow`; local time.
package struct When: Equatable, ExpressibleByArgument {
    package let components: DateComponents

    package var allDay: Bool { components.hour == nil }
    package var date: Date { date(in: .current) }

    /// The moment this wall-clock time means in `zone`.
    package func date(in zone: TimeZone) -> Date {
        var cal = Calendar.current
        cal.timeZone = zone
        return cal.date(from: components)!
    }

    /// The wall-clock time of `date` as seen in `zone`.
    package init(_ date: Date, allDay: Bool, zone: TimeZone = .current) {
        var cal = Calendar.current
        cal.timeZone = zone
        components = cal.dateComponents(allDay ? [.year, .month, .day] : [.year, .month, .day, .hour, .minute], from: date)
    }

    package init?(argument: String) { self.init(argument) }

    package init?(_ text: String) {
        switch text.lowercased() {
        case "today": self = When(Date(), allDay: true); return
        case "tomorrow": self = When(Calendar.current.date(byAdding: .day, value: 1, to: Date())!, allDay: true); return
        default: break
        }
        let parts = text.split(separator: " ", omittingEmptySubsequences: true)
        guard (1...2).contains(parts.count) else { return nil }
        let ymd = parts[0].split(separator: "-", omittingEmptySubsequences: false).map { Int($0) }
        guard ymd.count == 3, let y = ymd[0], let m = ymd[1], let d = ymd[2] else { return nil }
        var c = DateComponents(year: y, month: m, day: d)
        if parts.count == 2 {
            let hm = parts[1].split(separator: ":", omittingEmptySubsequences: false).map { Int($0) }
            guard hm.count == 2, let h = hm[0], let min = hm[1] else { return nil }
            c.hour = h
            c.minute = min
        }
        // Reject impossible dates like 2026-02-30 (Calendar would roll them over).
        let cal = Calendar.current
        guard let date = cal.date(from: c) else { return nil }
        let back = cal.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        guard back.year == y, back.month == m, back.day == d,
              c.hour == nil || (back.hour == c.hour && back.minute == c.minute) else { return nil }
        components = c
    }

    package static func format(_ c: DateComponents) -> String {
        var s = String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
        if let h = c.hour { s += String(format: " %02d:%02d", h, c.minute ?? 0) }
        return s
    }

    package static func format(_ date: Date, allDay: Bool) -> String { format(When(date, allDay: allDay).components) }
}
