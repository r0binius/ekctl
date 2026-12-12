import ArgumentParser
import EventKit
import EventKitCLI
import Foundation

/// The day window and calendar filter `show` and `search` share.
struct DaysOptions: ParsableArguments {
    @Option(help: "First day: YYYY-MM-DD, today or tomorrow.") var from = When("today")!
    @Option(name: .customLong("calendar"), help: "Only this calendar; repeatable (numbers stay those of the whole day).", completion: calendarNames)
    var calendars: [String] = []

    func validate() throws {
        guard from.allDay else { throw ValidationError("Give --from without a time.") }
    }

    /// Every event in the window that passes `keep`, numbered as on its whole day.
    func events(days: Int, in store: EventStore, keep: (EKEvent) -> Bool = { _ in true }) throws -> [Event] {
        let only = try Set(calendars.map { try store.calendars.named($0).calendarIdentifier })
        return (0..<days).flatMap { offset in
            let day = Calendar.current.date(byAdding: .day, value: offset, to: from.date)!
            return store.events(on: day).enumerated()
                .filter { (only.isEmpty || only.contains($0.element.calendar.calendarIdentifier)) && keep($0.element) }
                .map { Event(index: $0.offset + 1, day: day, $0.element) }
        }
    }
}

/// Text: grouped under a heading per day. JSON: one flat array.
func printEvents(_ events: [Event], json: Bool, none: String) throws {
    if json { return try printJSON(events) }
    if events.isEmpty { return print(none) }
    var lastDay: String?
    for e in events {
        if e.day != lastDay {
            if lastDay != nil { print() }
            print(e.day)
            lastDay = e.day
        }
        print(line(e))
    }
}

struct Show: AsyncParsableCommand {
    static let configuration = CommandConfiguration(abstract: "Show the events of one or more days.")
    @OptionGroup var window: DaysOptions
    @Option(help: "How many days.") var days = 1
    @OptionGroup var opts: JSONFlag

    func validate() throws {
        guard days >= 1 else { throw ValidationError("--days starts at 1.") }
    }

    func run() async throws {
        let store = EventStore()
        try await store.requestAccess()
        try printEvents(window.events(days: days, in: store), json: opts.json, none: "No events.")
    }
}
