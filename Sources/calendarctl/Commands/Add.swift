import ArgumentParser
import EventKit
import EventKitCLI
import Foundation

struct Add: AsyncParsableCommand {
    static let configuration = CommandConfiguration(abstract: "Add an event.")
    @OptionGroup var target: CalendarArg
    @Argument(help: "The title.") var title: String
    @Option(help: "Start: \(whenHelp)") var start: When
    @Option(help: "End, same form as --start (default: 1 hour later, or the same day).") var end: When?
    @Option(help: "Location.") var location: String?
    @Option(help: "Notes.") var notes: String?
    @OptionGroup var item: ItemOptions
    @OptionGroup var event: EventOptions
    @OptionGroup var opts: JSONFlag

    func validate() throws { _ = try eventDates(start: start, end: end, zone: event.inputZone) }

    func run() async throws {
        let store = EventStore()
        try await store.requestAccess()
        let cal = try store.calendars.writable(named: target.calendar)
        let dates = try eventDates(start: start, end: end, zone: event.inputZone)
        let e = EKEvent(eventStore: store.ek)
        e.calendar = cal
        e.title = title
        e.isAllDay = dates.allDay
        e.startDate = dates.start
        e.endDate = dates.end
        e.location = location
        e.notes = notes
        try item.apply(to: e)
        event.apply(to: e)
        try store.save(e, span: .thisEvent)
        try report(e, store: store, json: opts.json)
    }
}
