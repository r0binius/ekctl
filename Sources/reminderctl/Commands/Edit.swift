import ArgumentParser
import EventKit
import EventKitCLI
import Foundation

struct Edit: AsyncParsableCommand {
    static let configuration = CommandConfiguration(abstract: "Change a reminder.")
    @OptionGroup var ref: ReminderRef
    @Option(help: "New title.") var title: String?
    @Option(help: "New notes (\"\" clears them).") var notes: String?
    @OptionGroup var reminder: ReminderOptions
    @Option(name: .customLong("list"), help: "Move the reminder to this list.", completion: listNames) var moveTo: String?
    @OptionGroup var item: ItemOptions
    @OptionGroup var opts: JSONFlag

    func validate() throws {
        if title == nil && notes == nil && moveTo == nil && !reminder.changesSomething && !item.changesSomething {
            throw ValidationError("Nothing to change: see `reminderctl edit --help` for what can change.")
        }
    }

    func run() async throws {
        let store = ReminderStore()
        try await store.requestAccess()
        let r = try await ref.resolveWritable(in: store)
        if let title { r.title = title }
        if let notes { r.notes = notes.isEmpty ? nil : notes }
        if let moveTo { r.calendar = try store.lists.writable(named: moveTo) }
        try item.apply(to: r)
        reminder.apply(to: r)  // after item, so --clear-alarms keeps a new --arrive/--leave
        try checkDueDate(r)
        try store.save(r)
        try await report(r, store: store, json: opts.json)
    }
}
