import ArgumentParser
import EventKit
import EventKitCLI
import Foundation

struct Edit: AsyncParsableCommand {
    static let configuration = CommandConfiguration(abstract: "Change a reminder.")
    @OptionGroup var ref: ReminderRef
    @Option(help: "New title.") var title: String?
    @Option(help: "New due date: YYYY-MM-DD or \"YYYY-MM-DD HH:MM\".") var due: When?
    @Flag(help: "Remove the due date.") var noDue = false
    @Option(help: "New notes (\"\" clears them).") var notes: String?
    @Option(help: "none, low, medium or high.") var priority: Priority?
    @Option(name: .customLong("list"), help: "Move the reminder to this list.", completion: listNames) var moveTo: String?
    @OptionGroup var item: ItemOptions
    @OptionGroup var opts: JSONFlag

    func validate() throws {
        if due != nil && noDue { throw ValidationError("Use either --due or --no-due, not both.") }
        if title == nil && due == nil && !noDue && notes == nil && priority == nil && moveTo == nil && !item.changesSomething {
            throw ValidationError("Nothing to change: give --title, --due, --no-due, --notes, --priority, --list, --url, --alarm, --clear-alarms, --repeat or --no-repeat.")
        }
    }

    func run() async throws {
        let store = ReminderStore()
        try await store.requestAccess()
        let r = try await ref.resolveWritable(in: store)
        if let title { r.title = title }
        if let due { r.dueDateComponents = due.components }
        if noDue { r.dueDateComponents = nil }
        if let notes { r.notes = notes.isEmpty ? nil : notes }
        if let priority { r.priority = priority.ekValue }
        if let moveTo { r.calendar = try store.lists.writable(named: moveTo) }
        try item.apply(to: r)
        try checkDueDate(r)
        try store.save(r)
        try await report(r, store: store, json: opts.json)
    }
}
