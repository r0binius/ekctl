import ArgumentParser
import EventKit
import EventKitCLI
import Foundation

@main
struct CalendarCtl: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "calendarctl",
        abstract: "Read and change Apple Calendar events.",
        subcommands: [Calendars.self, CalendarCommand.self, Show.self, Add.self, Edit.self, Delete.self]
    )
}

// MARK: - Shared arguments

private let calendarNames = collectionNames(.event)

struct CalendarArg: ParsableArguments {
    @Argument(help: "The name of the calendar (case doesn't matter).", completion: calendarNames)
    var calendar: String
}

struct DayIndexArg: ParsableArguments {
    @Argument(help: "The day: YYYY-MM-DD, today or tomorrow.") var day: When
    @Argument(help: "The event's number on that day, as `show` prints it.") var index: Int

    func validate() throws {
        guard day.allDay else { throw ValidationError("Give the day without a time.") }
        guard index >= 1 else { throw ValidationError("The number starts at 1.") }
    }
}

private let whenHelp = "YYYY-MM-DD (all-day), \"YYYY-MM-DD HH:MM\", today or tomorrow."

private func line(_ e: Event) -> String {
    let time = e.allDay ? "all-day" : "\(e.start.suffix(5))–\(e.end.suffix(5))"
    var s = "\(e.index). \(time) \(e.title)  [\(e.calendar)]"
    if let loc = e.location { s += "  @\(loc)" }
    if e.recurring { s += "  ↻" }
    return s
}

/// Looks the event up again after saving, so the printed number matches `show`.
private func report(_ e: EKEvent, store: EventStore, json: Bool) throws {
    let day = Calendar.current.startOfDay(for: e.startDate)
    let index = (store.events(on: day).firstIndex {
        $0.eventIdentifier == e.eventIdentifier && $0.startDate == e.startDate
    } ?? -1) + 1
    let item = Event(index: index, day: day, e)
    if json { try printJSON(item) } else { print("\(item.day) \(line(item))") }
}

private func writable(_ e: EKEvent) throws -> EKEvent {
    guard e.calendar.allowsContentModifications else { throw CLIError("The calendar \"\(e.calendar.title)\" is read-only.") }
    return e
}

// MARK: - Calendars

struct Calendars: AsyncParsableCommand {
    static let configuration = CommandConfiguration(abstract: "Show all calendars.")
    @OptionGroup var opts: JSONFlag

    func run() async throws {
        let store = EventStore()
        try await store.requestAccess()
        try store.calendars.printAll(json: opts.json)
    }
}

struct CalendarCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "calendar", abstract: "Create, rename or delete a calendar.",
        subcommands: [New.self, Rename.self, Remove.self]
    )

    struct New: AsyncParsableCommand {
        static let configuration = CommandConfiguration(abstract: "Create a calendar.")
        @Argument(help: "The name of the new calendar.") var name: String

        func run() async throws {
            let store = EventStore()
            try await store.requestAccess()
            print("Created \"\(try store.calendars.create(named: name).title)\".")
        }
    }

    struct Rename: AsyncParsableCommand {
        static let configuration = CommandConfiguration(abstract: "Rename a calendar.")
        @OptionGroup var target: CalendarArg
        @Argument(help: "The new name.") var newName: String

        func run() async throws {
            let store = EventStore()
            try await store.requestAccess()
            let cal = try store.calendars.writable(named: target.calendar)
            let old = cal.title
            cal.title = newName
            try store.calendars.save(cal)
            print("Renamed \"\(old)\" to \"\(newName)\".")
        }
    }

    struct Remove: AsyncParsableCommand {
        static let configuration = CommandConfiguration(
            commandName: "delete", abstract: "Delete a calendar and every event in it."
        )
        @OptionGroup var target: CalendarArg
        @Flag(help: "Don't ask for confirmation.") var force = false

        func run() async throws {
            let store = EventStore()
            try await store.requestAccess()
            let cal = try store.calendars.writable(named: target.calendar)
            guard force || confirm("Delete \"\(cal.title)\" and all its events?") else { return }
            try store.calendars.remove(cal)
            print("Deleted \"\(cal.title)\".")
        }
    }
}

// MARK: - Events

struct Show: AsyncParsableCommand {
    static let configuration = CommandConfiguration(abstract: "Show the events of one or more days.")
    @Option(help: "First day: YYYY-MM-DD, today or tomorrow.") var from = When("today")!
    @Option(help: "How many days.") var days = 1
    @Option(help: "Only this calendar (numbers stay those of the whole day).", completion: calendarNames) var calendar: String?
    @OptionGroup var opts: JSONFlag

    func validate() throws {
        guard from.allDay else { throw ValidationError("Give --from without a time.") }
        guard days >= 1 else { throw ValidationError("--days starts at 1.") }
    }

    func run() async throws {
        let store = EventStore()
        try await store.requestAccess()
        let only = try calendar.map { try store.calendars.named( $0).calendarIdentifier }
        var all: [Event] = []
        for offset in 0..<days {
            let day = Calendar.current.date(byAdding: .day, value: offset, to: from.date)!
            let items = store.events(on: day).enumerated()
                .filter { only == nil || $0.element.calendar.calendarIdentifier == only }
                .map { Event(index: $0.offset + 1, day: day, $0.element) }
            if !opts.json && !items.isEmpty {
                if !all.isEmpty { print() }
                print(When.format(day, allDay: true))
                items.forEach { print(line($0)) }
            }
            all += items
        }
        if opts.json { try printJSON(all) } else if all.isEmpty { print("No events.") }
    }
}

struct Add: AsyncParsableCommand {
    static let configuration = CommandConfiguration(abstract: "Add an event.")
    @OptionGroup var target: CalendarArg
    @Argument(help: "The title.") var title: String
    @Option(help: "Start: \(whenHelp)") var start: When
    @Option(help: "End, same form as --start (default: 1 hour later, or the same day).") var end: When?
    @Option(help: "Location.") var location: String?
    @Option(help: "Notes.") var notes: String?
    @OptionGroup var opts: JSONFlag

    func validate() throws { _ = try eventDates(start: start, end: end) }

    func run() async throws {
        let store = EventStore()
        try await store.requestAccess()
        let cal = try store.calendars.writable(named: target.calendar)
        let dates = try eventDates(start: start, end: end)
        let e = EKEvent(eventStore: store.ek)
        e.calendar = cal
        e.title = title
        e.isAllDay = dates.allDay
        e.startDate = dates.start
        e.endDate = dates.end
        e.location = location
        e.notes = notes
        try store.save(e, span: .thisEvent)
        try report(e, store: store, json: opts.json)
    }
}

struct Edit: AsyncParsableCommand {
    static let configuration = CommandConfiguration(abstract: "Change an event.")
    @OptionGroup var at: DayIndexArg
    @Option(help: "New title.") var title: String?
    @Option(help: "New start: \(whenHelp) Keeps the length if --end is left out.") var start: When?
    @Option(help: "New end, same form as the start.") var end: When?
    @Option(help: "New location (\"\" clears it).") var location: String?
    @Option(help: "New notes (\"\" clears them).") var notes: String?
    @Option(help: "Move the event to this calendar.", completion: calendarNames) var calendar: String?
    @Flag(help: "For a repeating event: change this and all later ones, not only this one.") var future = false
    @OptionGroup var opts: JSONFlag

    func validate() throws {
        if title == nil && start == nil && end == nil && location == nil && notes == nil && calendar == nil {
            throw ValidationError("Nothing to change: give --title, --start, --end, --location, --notes or --calendar.")
        }
    }

    func run() async throws {
        let store = EventStore()
        try await store.requestAccess()
        let e = try writable(try store.event(on: at.day.date, at: at.index))
        if let title { e.title = title }
        if start != nil || end != nil {
            let s = start ?? When(e.startDate, allDay: e.isAllDay)
            let keep = start != nil && end == nil && s.allDay == e.isAllDay ? e.endDate.timeIntervalSince(e.startDate) : nil
            let dates = try eventDates(start: s, end: end, duration: keep)
            e.isAllDay = dates.allDay
            e.startDate = dates.start
            e.endDate = dates.end
        }
        if let location { e.location = location.isEmpty ? nil : location }
        if let notes { e.notes = notes.isEmpty ? nil : notes }
        if let calendar { e.calendar = try store.calendars.writable(named: calendar) }
        try store.save(e, span: future ? .futureEvents : .thisEvent)
        try report(e, store: store, json: opts.json)
    }
}

struct Delete: AsyncParsableCommand {
    static let configuration = CommandConfiguration(abstract: "Delete an event.")
    @OptionGroup var at: DayIndexArg
    @Flag(help: "For a repeating event: delete this and all later ones, not only this one.") var future = false

    func run() async throws {
        let store = EventStore()
        try await store.requestAccess()
        let e = try writable(try store.event(on: at.day.date, at: at.index))
        try store.remove(e, span: future ? .futureEvents : .thisEvent)
        print("Deleted \"\(e.title ?? "")\".")
    }
}
