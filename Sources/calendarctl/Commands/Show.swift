import ArgumentParser
import EventKit
import EventKitCLI
import Foundation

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
        let only = try calendar.map { try store.calendars.named($0).calendarIdentifier }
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
