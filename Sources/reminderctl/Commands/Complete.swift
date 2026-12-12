import ArgumentParser
import EventKit
import EventKitCLI
import Foundation

struct Complete: AsyncParsableCommand {
    static let configuration = CommandConfiguration(abstract: "Mark a reminder as done.")
    @OptionGroup var ref: ReminderRef

    func run() async throws {
        try await act(ref) { store, r in
            r.isCompleted = true
            try store.save(r)
            return "Completed \"\(r.title ?? "")\"."
        }
    }
}
