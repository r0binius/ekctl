import ArgumentParser
import EventKit
import EventKitCLI
import Foundation

struct Delete: AsyncParsableCommand {
    static let configuration = CommandConfiguration(abstract: "Delete a reminder.")
    @OptionGroup var ref: ReminderRef

    func run() async throws {
        try await act(ref) { store, r in
            try store.remove(r)
            return "Deleted \"\(r.title ?? "")\"."
        }
    }
}
