import ArgumentParser
import EventKit
import EventKitCLI
import Foundation

struct Delete: AsyncParsableCommand {
    static let configuration = CommandConfiguration(abstract: "Delete an event.")
    @OptionGroup var at: EventRef
    @Flag(help: "For a repeating event: delete this and all later ones, not only this one.") var future = false
    @Flag(help: "Don't ask for confirmation.") var force = false

    func run() async throws {
        let store = try await EventStore.open()
        let e = try at.resolveWritable(in: store)
        // Numbers shift when anything changes, so say which event this is before it's gone.
        let what = "\"\(e.title ?? "")\" on \(When.format(e.startDate, allDay: e.isAllDay))" + (future ? " and all later ones" : "")
        guard force || confirm("Delete \(what)?") else { return }
        try store.remove(e, span: future ? .futureEvents : .thisEvent)
        print("Deleted \"\(e.title ?? "")\".")
    }
}
