import ArgumentParser
import EventKit
import EventKitCLI
import Foundation

struct Calendars: AsyncParsableCommand {
    static let configuration = CommandConfiguration(abstract: "Show all calendars.")
    @OptionGroup var opts: JSONFlag

    func run() async throws {
        let store = EventStore()
        try await store.requestAccess()
        try store.calendars.printAll(json: opts.json)
    }
}
