import ArgumentParser
import CoreLocation
import EventKit
import EventKitCLI

/// Fields only reminders have, for `add` and `edit`.
struct ReminderOptions: ParsableArguments {
    @Option(help: "Due date: YYYY-MM-DD, \"YYYY-MM-DD HH:MM\", today or tomorrow.") var due: When?
    @Flag(help: "Remove the due date.") var noDue = false
    @Option(help: "Start date, same form as --due.") var start: When?
    @Flag(help: "Remove the start date.") var noStart = false
    @Option(help: "none, low, medium or high.") var priority: Priority?
    @Option(help: "Alarm when arriving at lat,lon (negative values need =, e.g. --arrive=-33.86,151.21).") var arrive: Geo?
    @Option(help: "Alarm when leaving lat,lon.") var leave: Geo?
    @Option(help: "Name of the place for --arrive/--leave, as Reminders shows it.") var place: String?
    @Option(help: "Radius in metres for --arrive/--leave.") var radius = 100.0

    var changesSomething: Bool { due != nil || noDue || start != nil || noStart || priority != nil || arrive != nil || leave != nil }

    func validate() throws {
        if due != nil && noDue { throw ValidationError("Use either --due or --no-due, not both.") }
        if start != nil && noStart { throw ValidationError("Use either --start or --no-start, not both.") }
        if arrive != nil && leave != nil { throw ValidationError("One location alarm per reminder: --arrive or --leave.") }
        if [arrive, leave].contains(where: { $0 != nil && $0?.coordinate == nil }) {
            throw ValidationError("--arrive and --leave need coordinates lat,lon.")
        }
        if place != nil && arrive == nil && leave == nil { throw ValidationError("--place goes with --arrive or --leave.") }
        guard radius > 0 else { throw ValidationError("--radius must be above 0.") }
    }

    func apply(to r: EKReminder) {
        if let due { r.dueDateComponents = due.components }
        if noDue { r.dueDateComponents = nil }
        if let start { r.startDateComponents = start.components }
        if noStart { r.startDateComponents = nil }
        if let priority { r.priority = priority.ekValue }
        if let (geo, proximity) = arrive.map({ ($0, EKAlarmProximity.enter) }) ?? leave.map({ ($0, .leave) }), let c = geo.coordinate {
            // Reminders keeps one location alarm; a new one replaces the old.
            r.alarms?.filter { $0.proximity != .none }.forEach(r.removeAlarm)
            let loc = EKStructuredLocation(title: place ?? Geo.describe(c))
            loc.geoLocation = CLLocation(latitude: c.latitude, longitude: c.longitude)
            loc.radius = radius
            let alarm = EKAlarm()
            alarm.structuredLocation = loc
            alarm.proximity = proximity
            r.addAlarm(alarm)
        }
    }
}
