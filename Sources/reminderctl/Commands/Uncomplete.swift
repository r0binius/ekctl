import ArgumentParser
import EventKit
import EventKitCLI
import Foundation

struct Uncomplete: AsyncParsableCommand {
    static let configuration = CommandConfiguration(abstract: "Mark a reminder as not done.")
    @OptionGroup var ref: ReminderRef

    func run() async throws {
        try await act(ref) { store, r in
            r.isCompleted = false
            try store.save(r)
            return "Reopened \"\(r.title ?? "")\"."
        }
    }
}
