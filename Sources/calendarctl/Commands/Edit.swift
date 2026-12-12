import ArgumentParser
import EventKit
import EventKitCLI
import Foundation

struct Edit: AsyncParsableCommand {
    static let configuration = CommandConfiguration(abstract: "Change an event.")
    @OptionGroup var at: EventRef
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
        let e = try writable(try at.resolve(in: store))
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
