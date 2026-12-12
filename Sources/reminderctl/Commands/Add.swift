import ArgumentParser
import EventKit
import EventKitCLI
import Foundation

struct Add: AsyncParsableCommand {
    static let configuration = CommandConfiguration(abstract: "Add a reminder.")
    @OptionGroup var target: ListArg
    @Argument(help: "The title.") var title: String
    @Option(help: "Notes.") var notes: String?
    @OptionGroup var reminder: ReminderOptions
    @OptionGroup var item: ItemOptions
    @OptionGroup var opts: JSONFlag

    func run() async throws {
        let store = ReminderStore()
        try await store.requestAccess()
        let cal = try store.lists.writable(named: target.list)
        let r = EKReminder(eventStore: store.ek)
        r.calendar = cal
        r.title = title
        r.notes = notes
        try item.apply(to: r)
        reminder.apply(to: r)  // after item, so --clear-alarms keeps a new --arrive/--leave
        try checkDueDate(r)
        try store.save(r)
        try await report(r, store: store, json: opts.json)
    }
}
