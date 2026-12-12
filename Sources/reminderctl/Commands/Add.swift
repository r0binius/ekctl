import ArgumentParser
import EventKit
import EventKitCLI
import Foundation

struct Add: AsyncParsableCommand {
    static let configuration = CommandConfiguration(abstract: "Add a reminder.")
    @OptionGroup var target: ListArg
    @Argument(help: "The title.") var title: String
    @Option(help: "Due date: YYYY-MM-DD or \"YYYY-MM-DD HH:MM\".") var due: When?
    @Option(help: "Notes.") var notes: String?
    @Option(help: "none, low, medium or high.") var priority: Priority?
    @OptionGroup var item: ItemOptions
    @OptionGroup var opts: JSONFlag

    func run() async throws {
        let store = ReminderStore()
        try await store.requestAccess()
        let cal = try store.lists.writable(named: target.list)
        let r = EKReminder(eventStore: store.ek)
        r.calendar = cal
        r.title = title
        r.dueDateComponents = due?.components
        r.notes = notes
        r.priority = priority?.ekValue ?? 0
        try item.apply(to: r)
        try checkDueDate(r)
        try store.save(r)
        try await report(r, store: store, json: opts.json)
    }
}
