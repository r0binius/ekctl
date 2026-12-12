import ArgumentParser
import EventKit
import Foundation

/// Prints a line each time Calendar or Reminders data changes, from any app or device, until Ctrl-C.
/// EventKit says only that something changed, not what: run `show` or `info` to see.
package struct Watch<K: CollectionKind>: AsyncParsableCommand {
    package static var configuration: CommandConfiguration {
        CommandConfiguration(commandName: "watch", abstract: "Print a line whenever \(K.type == .event ? "Calendar" : "Reminders") changes, until Ctrl-C.")
    }

    @OptionGroup var opts: JSONFlag
    package init() {}

    package func run() async throws {
        let c = try await K.open()
        let app = K.type == .event ? "calendar" : "reminders"
        var last = Date.distantPast
        for await _ in NotificationCenter.default.notifications(named: .EKEventStoreChanged, object: c.ek) {
            // shortcut: EventKit sends a burst per change; 1 s apart counts as one, split them if exact counts matter.
            let now = Date()
            guard now.timeIntervalSince(last) > 1 else { continue }
            last = now
            let time = When.format(now, allDay: false) + String(format: ":%02d", Calendar.current.component(.second, from: now))
            if opts.json {
                try printJSON(["time": time, "changed": app])
            } else {
                print("\(time) \(app) changed")
            }
            fflush(stdout)  // so a pipe sees each line at once
        }
    }
}
