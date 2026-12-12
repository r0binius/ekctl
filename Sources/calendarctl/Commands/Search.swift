import ArgumentParser
import EventKit
import EventKitCLI
import Foundation

struct Search: AsyncParsableCommand {
    static let configuration = CommandConfiguration(abstract: "Find events whose title, location or notes contain some text.")
    @Argument(help: "The text to look for (case doesn't matter).") var text: String
    @OptionGroup var window: DaysOptions
    @Option(help: "How many days to search from --from.") var days = 365
    @OptionGroup var opts: JSONFlag

    func validate() throws {
        guard !text.isEmpty else { throw ValidationError("Give some text to look for.") }
        // EventKit searches at most four years in one go; we ask day by day, so this only keeps it quick.
        guard (1...1461).contains(days) else { throw ValidationError("--days goes from 1 to 1461 (four years).") }
    }

    func run() async throws {
        let store = try await EventStore.open()
        let found = try window.events(days: days, in: store) { e in
            [e.title, e.location, e.notes].contains { $0?.localizedCaseInsensitiveContains(text) == true }
        }
        // A repeating event or one spanning days shows on each of its days, as in `show`.
        try printList(found, json: opts.json, none: "Nothing found.", heading: \.day, line: line)
    }
}
