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

    /// "calendar" or "list", for messages.
    package var noun: String { type == .event ? "calendar" : "list" }
    private var listCommand: String { type == .event ? "calendarctl calendars" : "reminderctl lists" }

    package func all() -> [EKCalendar] {
        ek.calendars(for: type).sorted { $0.title.localizedCompare($1.title) == .orderedAscending }
    }

    package func named(_ name: String) throws -> EKCalendar {
        let matches = all().filter { $0.title.caseInsensitiveCompare(name) == .orderedSame }
        switch matches.count {
        case 1: return matches[0]
        case 0: throw CLIError("No \(noun) named \"\(name)\". Run `\(listCommand)`.")
        default: throw CLIError("More than one \(noun) is named \"\(name)\".")
        }
    }

    package func writable(named name: String) throws -> EKCalendar {
        let cal = try named(name)
        guard cal.allowsContentModifications else { throw CLIError("The \(noun) \"\(cal.title)\" is read-only.") }
        return cal
    }

    /// Creates it in the account of the default collection for new items.
    package func create(named name: String) throws -> EKCalendar {
        if all().contains(where: { $0.title.caseInsensitiveCompare(name) == .orderedSame }) {
            throw CLIError("A \(noun) named \"\(name)\" already exists.")
        }
        let def = type == .event ? ek.defaultCalendarForNewEvents : ek.defaultCalendarForNewReminders()
        guard let source = def?.source else { throw CLIError("Can't find an account to create the \(noun) in.") }
        let cal = EKCalendar(for: type, eventStore: ek)
        cal.title = name
        cal.source = source
        try ek.saveCalendar(cal, commit: true)
        return cal
    }

    package func save(_ cal: EKCalendar) throws { try ek.saveCalendar(cal, commit: true) }
    package func remove(_ cal: EKCalendar) throws { try ek.removeCalendar(cal, commit: true) }

    /// What `calendars` / `lists` print.
    package func printAll(json: Bool) throws {
        let cals = all()
        if json {
            struct C: Encodable { let id, title: String; let readOnly: Bool }
            try printJSON(cals.map { C(id: $0.calendarIdentifier, title: $0.title, readOnly: !$0.allowsContentModifications) })
        } else {
            cals.forEach { print($0.title + ($0.allowsContentModifications ? "" : "  (read-only)")) }
        }
    }
}

/// Collection names for shell completion; empty until the user has granted access once.
package func collectionNames(_ type: EKEntityType) -> CompletionKind {
    .custom { _, _, _ in
        guard EKEventStore.authorizationStatus(for: type) == .fullAccess else { return [] }
        return EKEventStore().calendars(for: type).map(\.title)
    }
}
