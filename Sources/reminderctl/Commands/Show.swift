import ArgumentParser
import EventKit
import EventKitCLI
import Foundation

struct Show: AsyncParsableCommand {
    static let configuration = CommandConfiguration(abstract: "Show the reminders in a list.")
    @OptionGroup var target: ListArg
    @Flag(help: "Include completed reminders.") var all = false
    @OptionGroup var opts: JSONFlag

    func run() async throws {
        let store = ReminderStore()
        try await store.requestAccess()
        let cal = try store.lists.named(target.list)
        let items = await store.reminders(in: cal).enumerated()
            .map { Item(index: $0.offset + 1, $0.element) }
            .filter { all || !$0.completed }
        if opts.json { try printJSON(items) } else { items.forEach { print(line($0)) } }
    }
}
