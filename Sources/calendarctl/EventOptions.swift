import ArgumentParser
import CoreLocation
import EventKit
import EventKitCLI
import Foundation

enum Availability: String, CaseIterable, ExpressibleByArgument {
    case busy, free, tentative, unavailable

    var ek: EKEventAvailability {
        switch self {
        case .busy: .busy
        case .free: .free
        case .tentative: .tentative
        case .unavailable: .unavailable
        }
    }

    init?(ek: EKEventAvailability) {
        switch ek {
        case .busy: self = .busy
        case .free: self = .free
        case .tentative: self = .tentative
        case .unavailable: self = .unavailable
        default: return nil
        }
    }
}

/// `floating` (the same wall-clock time everywhere) or an IANA name like Europe/Berlin.
struct Zone: Equatable, ExpressibleByArgument {
    let timeZone: TimeZone?

    init?(argument: String) {
        if argument.lowercased() == "floating" { timeZone = nil; return }
        guard let tz = TimeZone(identifier: argument) else { return nil }
        timeZone = tz
    }
}

/// Fields only events have, for `add` and `edit`.
struct EventOptions: ParsableArguments {
    @Option(help: "busy, free, tentative or unavailable (not every calendar supports all).") var availability: Availability?
    @Option(name: .customLong("timezone"), help: "Time zone like Europe/Berlin, or floating. Times typed with --start/--end are read in it.")
    var zone: Zone?
    @Option(help: "Coordinates lat,lon for the location (\"\" clears them). Negative values need =, e.g. --geo=-33.86,151.21.")
    var geo: Geo?

    var changesSomething: Bool { availability != nil || zone != nil || geo != nil }

    /// The zone typed times are read in: --timezone if given, else the computer's.
    var inputZone: TimeZone { zone?.timeZone ?? .current }

    func apply(to e: EKEvent) {
        if let availability { e.availability = availability.ek }
        if let zone, !e.isAllDay { e.timeZone = zone.timeZone }
        if let geo {
            if let c = geo.coordinate {
                let loc = EKStructuredLocation(title: e.location ?? "")
                loc.geoLocation = CLLocation(latitude: c.latitude, longitude: c.longitude)
                e.structuredLocation = loc
            } else {
                let title = e.location
                e.structuredLocation = nil
                e.location = title  // clearing the structured location also clears the text; keep it
            }
        }
    }
}
