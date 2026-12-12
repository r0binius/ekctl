import ArgumentParser
import EventKit
import EventKitCLI
import Foundation

struct Info: AsyncParsableCommand {
    static let configuration = CommandConfiguration(abstract: "Show everything about one reminder.")
    @OptionGroup var ref: ReminderRef
    @OptionGroup var opts: JSONFlag

    func run() async throws {
        let store = ReminderStore()
        try await store.requestAccess()
        let r = try await ref.resolve(in: store)
        let index = (await store.reminders(in: r.calendar).firstIndex { $0.calendarItemIdentifier == r.calendarItemIdentifier } ?? -1) + 1
        let item = Item(index: index, r)
        if opts.json { return try printJSON(item) }

        print(item.title)
        let fields: [(String, String?)] = [
            ("list", item.list),
            ("done", item.completed ? item.completedAt ?? "yes" : nil),
            ("due", item.due),
            ("start", item.start),
            ("priority", item.priority == .none ? nil : item.priority.rawValue),
            ("repeat", item.repeat),
            ("alarms", item.alarms.isEmpty ? nil : item.alarms.joined(separator: ", ")),
            ("url", item.url),
            ("notes", item.notes),
            ("created", item.created),
            ("modified", item.modified),
            ("number", "\(item.index) in \(item.list)"),
            ("id", item.id),
        ]
        for case let (key, value?) in fields { print("  \(key): \(value)") }
    }
}
