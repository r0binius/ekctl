import ArgumentParser
import EventKit
import EventKitCLI
import Foundation

struct Lists: AsyncParsableCommand {
    static let configuration = CommandConfiguration(abstract: "Show all reminder lists.")
    @OptionGroup var opts: JSONFlag

    func run() async throws {
        let store = ReminderStore()
        try await store.requestAccess()
        try store.lists.printAll(json: opts.json)
    }
}
