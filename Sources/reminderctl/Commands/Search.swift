import ArgumentParser
import EventKit
import EventKitCLI
import Foundation

struct Search: AsyncParsableCommand {
    static let configuration = CommandConfiguration(abstract: "Find reminders whose title or notes contain some text.")
    @Argument(help: "The text to look for (case doesn't matter).") var text: String
    @Option(name: .customLong("list"), help: "Only this list; repeatable.", completion: listNames) var lists: [String] = []
    @Flag(help: "Include completed reminders.") var all = false
    @OptionGroup var opts: JSONFlag

    func validate() throws {
        guard !text.isEmpty else { throw ValidationError("Give some text to look for.") }
    }

    func run() async throws {
        let store = ReminderStore()
        try await store.requestAccess()
        let cals = lists.isEmpty ? nil : try lists.map { try store.lists.named($0) }
        let items = await store.numbered(in: cals).filter { _, r in
            (all || !r.isCompleted) && [r.title, r.notes].contains { $0?.localizedCaseInsensitiveContains(text) == true }
        }.map { Item(index: $0.index, $0.reminder) }
        try printItems(items, grouped: true, json: opts.json, none: "Nothing found.")
    }
}
