import ArgumentParser
import EventKit
import EventKitCLI
import Foundation

struct Delete: AsyncParsableCommand {
    static let configuration = CommandConfiguration(abstract: "Delete a reminder.")
    @OptionGroup var ref: ReminderRef
    @Flag(help: "Don't ask for confirmation.") var force = false

    func run() async throws {
        try await act(ref) { store, r in
            // Numbers shift when anything changes, so say which reminder this is before it's gone.
            guard force || confirm("Delete \"\(r.title ?? "")\" from \(r.calendar.title)?") else { return nil }
            try store.remove(r)
            return "Deleted \"\(r.title ?? "")\"."
        }
    }
}
