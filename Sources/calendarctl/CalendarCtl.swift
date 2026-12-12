import ArgumentParser
import EventKit
import EventKitCLI
import Foundation

@main
struct CalendarCtl: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "calendarctl",
        abstract: "Read and change Apple Calendar events.",
        subcommands: [ListCollections<Calendars>.self, CollectionCommand<Calendars>.self, Accounts<Calendars>.self, Watch<Calendars>.self,
                      Show.self, Search.self, Info.self, Add.self, Edit.self, Delete.self]
    )
}

enum Calendars: CollectionKind {
    static let type = EKEntityType.event
    static func contents(of cal: EKCalendar, in ek: EKEventStore) async -> String { "all its events" }
}

// MARK: - Shared arguments

let calendarNames = collectionNames(.event)
let whenHelp = "YYYY-MM-DD (all-day), \"YYYY-MM-DD HH:MM\", today or tomorrow."

struct CalendarArg: ParsableArguments {
    @Argument(help: "The name of the calendar (case doesn't matter).", completion: calendarNames)
    var calendar: String
}

/// One event: DAY NUMBER as `show` prints it, or --id (plus DAY to pick one occurrence of a repeating event).
struct EventRef: ParsableArguments {
    @Argument(help: "The day: YYYY-MM-DD, today or tomorrow.") var day: When?
    @Argument(help: "The event's number on that day, as `show` prints it.") var index: Int?
    @Option(help: "The event's id, as --json prints it. With a day: that day's occurrence of a repeating event.")
    var id: String?

    func validate() throws {
        if let day, !day.allDay { throw ValidationError("Give the day without a time.") }
        if id != nil {
            guard index == nil else { throw ValidationError("Give either a number or --id, not both.") }
        } else {
            guard day != nil, let index else { throw ValidationError("Give the day and the event's number, or --id.") }
            guard index >= 1 else { throw ValidationError("The number starts at 1.") }
        }
    }

    func resolve(in store: EventStore) throws -> EKEvent {
        if let id { return try store.event(id: id, on: day?.date) }
        return try store.event(on: day!.date, at: index!)
    }

    /// The event, checked to be in a calendar that can be changed.
    func resolveWritable(in store: EventStore) throws -> EKEvent {
        let e = try resolve(in: store)
        _ = try store.calendars.writable(e.calendar)
        return e
    }
}

// MARK: - Output

func line(_ e: Event) -> String {
    let time = e.allDay ? "all-day" : "\(e.start.suffix(5))–\(e.end.suffix(5))"
    var s = "\(e.index). \(time) \(e.title)  [\(e.calendar)]"
    if let loc = e.location { s += "  @\(loc)" }
    if e.recurring { s += "  ↻" }
    return s
}

/// Looks the event up again after saving, so the printed number matches `show`.
func report(_ e: EKEvent, store: EventStore, json: Bool) throws {
    let item = store.item(e)
    if json { try printJSON(item) } else { print("\(item.day) \(line(item))") }
}
