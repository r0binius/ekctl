import EventKit
import EventKitCLI
import Foundation

final class EventStore {
    let ek = EKEventStore()
    lazy var calendars = Collections(ek, .event)

    func requestAccess() async throws { try await ek.requestFullAccess(to: .event) }

    /// Every event touching that day, all calendars: all-day first, then by start, then title.
    /// The position in this array, from 1, is the number every command uses.
    func events(on day: Date) -> [EKEvent] {
        let start = Calendar.current.startOfDay(for: day)
        let end = Calendar.current.date(byAdding: .day, value: 1, to: start)!
        return ek.events(matching: ek.predicateForEvents(withStart: start, end: end, calendars: nil)).sorted {
            if $0.isAllDay != $1.isAllDay { return $0.isAllDay }
            if $0.startDate != $1.startDate { return $0.startDate < $1.startDate }
            return ($0.title ?? "").localizedCompare($1.title ?? "") == .orderedAscending
        }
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
