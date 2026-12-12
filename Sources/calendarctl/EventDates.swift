import EventKitCLI
import Foundation

/// Start, end and all-day flag for an event. Without an end: keep `duration` if given, else 1 hour (timed) or the same day (all-day).
/// All-day ends are inclusive days, so they may equal the start.
func eventDates(start: When, end: When?, duration: TimeInterval? = nil) throws -> (start: Date, end: Date, allDay: Bool) {
    let s = start.date
    guard let end else {
        return (s, s.addingTimeInterval(duration ?? (start.allDay ? 0 : 3600)), start.allDay)
    }
    guard end.allDay == start.allDay else {
        throw CLIError("Give start and end both as a day or both with a time.")
    }
    let e = end.date
    guard start.allDay ? e >= s : e > s else { throw CLIError("The end must be after the start.") }
    return (s, e, start.allDay)
}
