import ArgumentParser
import EventKit
import EventKitCLI
import Foundation

struct Info: AsyncParsableCommand {
    static let configuration = CommandConfiguration(abstract: "Show everything about one event.")
    @OptionGroup var at: EventRef
    @OptionGroup var opts: JSONFlag

    func run() async throws {
        let store = EventStore()
        try await store.requestAccess()
        let ek = try at.resolve(in: store)
        let day = at.day?.date ?? Calendar.current.startOfDay(for: ek.startDate)
        let index = (store.events(on: day).firstIndex { $0.eventIdentifier == ek.eventIdentifier && $0.startDate == ek.startDate } ?? -1) + 1
        let e = Event(index: index, day: day, ek)
        if opts.json { return try printJSON(e) }

        print(e.title)
        let when = e.start == e.end ? e.start : "\(e.start) – \(e.end)"
        let fields: [(String, String?)] = [
            ("when", when + (e.timeZone.map { " (\($0))" } ?? (e.allDay ? "" : " (floating)"))),
            ("calendar", e.calendar),
            ("location", e.location.map { $0 + (e.geo.map { " (\($0))" } ?? "") } ?? e.geo),
            ("repeat", e.repeat.map { $0 + (e.detached ? " (this one changed)" : "") }),
            ("alarms", e.alarms.isEmpty ? nil : e.alarms.joined(separator: ", ")),
            ("availability", e.availability),
            ("status", e.status),
            ("organizer", e.organizer?.text),
            ("url", e.url),
            ("notes", e.notes),
            ("number", "\(e.index) on \(e.day)"),
            ("id", e.id),
        ]
        for case let (key, value?) in fields { print("  \(key): \(value)") }
        if !e.attendees.isEmpty {
            print("  attendees:")
            e.attendees.forEach { print("    \($0.text)  \($0.status)\($0.role == "required" ? "" : ", \($0.role)")\($0.me ? "  (you)" : "")") }
        }
    }
}
