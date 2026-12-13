import ArgumentParser
import EventKit

/// Calendars (for events) and lists (for reminders) are both EKCalendar; this handles either kind.
package struct Collections {
    package let ek: EKEventStore
    package let type: EKEntityType

    package init(_ ek: EKEventStore, _ type: EKEntityType) {
        self.ek = ek
        self.type = type
    }

    private var noun: String { type.noun }
    private var tool: String { type.tool }

    package func all() -> [EKCalendar] {
        ek.calendars(for: type).sorted { $0.title.localizedCompare($1.title) == .orderedAscending }
    }

    package var defaultCollection: EKCalendar? {
        type == .event ? ek.defaultCalendarForNewEvents : ek.defaultCalendarForNewReminders()
    }

    /// Finds a collection by name, or by its id (as `--json` prints it) when names are shared.
    package func named(_ name: String) throws -> EKCalendar { try named(name, in: all()) }

    package func named(_ name: String, in calendars: [EKCalendar]) throws -> EKCalendar {
        if let byID = calendars.first(where: { $0.calendarIdentifier == name }) { return byID }
        let matches = calendars.filter { $0.title.caseInsensitiveCompare(name) == .orderedSame }
        switch matches.count {
        case 1: return matches[0]
        case 0: throw CLIError("No \(noun) named \"\(name)\". Run `\(tool) \(noun)s`.")
        default: throw CLIError("More than one \(noun) is named \"\(name)\"; give its id from `\(tool) \(noun)s --json`.")
        }
    }

    package func writable(named name: String) throws -> EKCalendar { try writable(named(name)) }

    package func writable(_ cal: EKCalendar) throws -> EKCalendar {
        guard cal.allowsContentModifications else { throw CLIError("The \(noun) \"\(cal.title)\" is read-only.") }
        return cal
    }

    /// An account by name (case doesn't matter) or by id, as `accounts` prints them.
    package func account(named name: String) throws -> EKSource {
        var matches = ek.sources.filter { $0.sourceIdentifier == name || $0.title.caseInsensitiveCompare(name) == .orderedSame }
        // iCloud shows up twice, once for calendars and once for lists: prefer the one already holding this kind.
        if matches.count > 1 { matches = matches.filter { !$0.calendars(for: type).isEmpty } }
        switch matches.count {
        case 1: return matches[0]
        case 0: throw CLIError("No account named \"\(name)\". Run `\(tool) accounts`.")
        default: throw CLIError("More than one account is named \"\(name)\"; give its id from `\(tool) accounts`.")
        }
    }

    /// Creates it in `account`, or else in the account of the default collection for new items.
    package func create(named name: String, account: String? = nil, color: HexColor? = nil) throws -> EKCalendar {
        if all().contains(where: { $0.title.caseInsensitiveCompare(name) == .orderedSame }) {
            throw CLIError("A \(noun) named \"\(name)\" already exists.")
        }
        guard let source = try account.map(self.account(named:)) ?? defaultCollection?.source else {
            throw CLIError("Can't find an account to create the \(noun) in.")
        }
        let cal = EKCalendar(for: type, eventStore: ek)
        cal.title = name
        cal.source = source
        if let color { cal.cgColor = color.cgColor }
        try ek.saveCalendar(cal, commit: true)
        return cal
    }

    package func save(_ cal: EKCalendar) throws { try ek.saveCalendar(cal, commit: true) }
    package func remove(_ cal: EKCalendar) throws { try ek.removeCalendar(cal, commit: true) }
}

extension EKEntityType {
    /// "calendar" or "list", for messages.
    package var noun: String { self == .event ? "calendar" : "list" }
    /// "Calendar" or "Reminders", as the app is called.
    package var app: String { self == .event ? "Calendar" : "Reminders" }
    var tool: String { self == .event ? "calendarctl" : "reminderctl" }
}

/// Collection names for shell completion; empty until the user has granted access once.
package func collectionNames(_ type: EKEntityType) -> CompletionKind {
    .custom { _, _, _ in
        guard EKEventStore.authorizationStatus(for: type) == .fullAccess else { return [] }
        return EKEventStore().calendars(for: type).map(\.title)
    }
}
