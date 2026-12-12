import EventKit
import EventKitCLI
import Foundation

final class EventStore {
    let ek = EKEventStore()
    lazy var calendars = Collections(ek, .event)

    static func open() async throws -> EventStore {
        let store = EventStore()
        try await store.ek.requestFullAccess(to: .event)
        return store
    }

    /// Every event touching that day, all calendars, in `order`.
    /// The position in this array, from 1, is the number every command uses.
    func events(on day: Date) -> [EKEvent] {
        let start = Calendar.current.startOfDay(for: day)
        let end = Calendar.current.date(byAdding: .day, value: 1, to: start)!
        return ek.events(matching: ek.predicateForEvents(withStart: start, end: end, calendars: nil)).sorted(by: Self.order)
    }

    /// All-day first, then by start, then title; the id settles ties so numbers don't swap between runs.
    static func order(_ a: EKEvent, _ b: EKEvent) -> Bool {
        if a.isAllDay != b.isAllDay { return a.isAllDay }
        if a.startDate != b.startDate { return a.startDate < b.startDate }
        let t = (a.title ?? "").localizedCompare(b.title ?? "")
        return t == .orderedSame ? a.calendarItemIdentifier < b.calendarItemIdentifier : t == .orderedAscending
    }

    /// The event as printed, numbered as on `day` (default: the day it starts).
    func item(_ e: EKEvent, on day: Date? = nil) -> Event {
        let day = day ?? Calendar.current.startOfDay(for: e.startDate)
        let index = events(on: day).firstIndex { $0.eventIdentifier == e.eventIdentifier && $0.startDate == e.startDate }
        return Event(index: (index ?? -1) + 1, day: day, e)
    }

    func event(on day: Date, at index: Int) throws -> EKEvent {
        let all = events(on: day)
        guard index >= 1, index <= all.count else {
            throw CLIError("No event \(index) on \(When.format(day, allDay: true)) (it has \(all.count)).")
        }
        return all[index - 1]
    }

    /// Without a day: the series (its first occurrence). With a day: that day's occurrence.
    func event(id: String, on day: Date?) throws -> EKEvent {
        guard let day else {
            guard let e = ek.event(withIdentifier: id) else { throw CLIError("No event with the id \"\(id)\".") }
            return e
        }
        guard let e = events(on: day).first(where: { $0.eventIdentifier == id }) else {
            throw CLIError("No event with the id \"\(id)\" on \(When.format(day, allDay: true)).")
        }
        return e
    }

    func save(_ e: EKEvent, span: EKSpan) throws { try ek.save(e, span: span, commit: true) }
    func remove(_ e: EKEvent, span: EKSpan) throws { try ek.remove(e, span: span, commit: true) }
}
