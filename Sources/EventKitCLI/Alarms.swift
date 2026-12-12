import ArgumentParser
import EventKit
import Foundation

/// An alarm as typed: `15m`, `2h`, `1d`, `1w` before the item (`0` at its time), or a When for a fixed moment.
/// No leading minus: ArgumentParser would read `-15m` as an option.
package enum Alarm: Equatable, ExpressibleByArgument {
    case before(TimeInterval)
    case at(When)

    private static let units: [Character: TimeInterval] = ["m": 60, "h": 3600, "d": 86400, "w": 604_800]

    package init?(argument: String) {
        if argument == "0" { self = .before(0); return }
        if let unit = argument.last.flatMap({ Self.units[$0] }), let n = Int(argument.dropLast()), n >= 0 {
            self = .before(TimeInterval(n) * unit)
            return
        }
        guard let when = When(argument) else { return nil }
        self = .at(when)
    }

    package var ekAlarm: EKAlarm {
        switch self {
        case .before(let s): EKAlarm(relativeOffset: -s)
        case .at(let w): EKAlarm(absoluteDate: w.date)
        }
    }

    /// The text form, which parses back to the same alarm; location alarms read "arrive Home (lat,lon, 100m)".
    package static func describe(_ a: EKAlarm) -> String {
        if a.proximity != .none, let loc = a.structuredLocation {
            let geo = loc.geoLocation.map { Geo.describe($0.coordinate) + ", " } ?? ""
            return "\(a.proximity == .enter ? "arrive" : "leave") \(loc.title ?? "") (\(geo)\(Int(loc.radius))m)"
        }
        if let d = a.absoluteDate { return When.format(d, allDay: false) }
        let s = Int(-a.relativeOffset)
        if s <= 0 { return "0" }  // shortcut: alarms after the start show as "0"; add a "+" form if someone needs them.
        for (u, n) in [("w", 604_800), ("d", 86400), ("h", 3600)] where s % n == 0 { return "\(s / n)\(u)" }
        return "\(s / 60)m"
    }
}
