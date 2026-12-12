import ArgumentParser
import EventKit
import EventKitCLI
import Foundation

@main
struct ReminderCtl: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "reminderctl",
        abstract: "Read and change Apple Reminders.",
        subcommands: [ListCollections<Lists>.self, CollectionCommand<Lists>.self, Accounts<Lists>.self, Watch<Lists>.self,
                      Show.self, Search.self, Info.self, Add.self, Edit.self,
                      Complete.self, Uncomplete.self, Delete.self]
    )
}

enum Lists: CollectionKind {
    static let type = EKEntityType.reminder
    static func contents(of cal: EKCalendar, in ek: EKEventStore) async -> String {
        let count = await withCheckedContinuation { cont in
            ek.fetchReminders(matching: ek.predicateForReminders(in: [cal])) { cont.resume(returning: $0?.count ?? 0) }
        }
        return "its \(count) reminders"
    }
}

// MARK: - Shared arguments

let listNames = collectionNames(.reminder)

/// The date of a due date: for a day without time, the end of that day.
func dueMoment(_ r: EKReminder) -> Date? {
    guard let c = r.dueDateComponents, let d = Calendar.current.date(from: c) else { return nil }
    return c.hour == nil ? Calendar.current.date(byAdding: .day, value: 1, to: d)!.addingTimeInterval(-1) : d
}

struct ListArg: ParsableArguments {
    @Argument(help: "The name of the list (case doesn't matter).", completion: listNames)
    var list: String
}

/// One reminder: LIST NUMBER as `show --all` prints it, or --id.
struct ReminderRef: ParsableArguments {
    @Argument(help: "The name of the list (case doesn't matter).", completion: listNames) var list: String?
    @Argument(help: "The reminder's number, as `show --all` prints it.") var index: Int?
    @Option(help: "The reminder's id, as --json prints it.") var id: String?

    func validate() throws {
        if id != nil {
            guard list == nil, index == nil else { throw ValidationError("Give either a list and number or --id, not both.") }
        } else {
            guard list != nil, let index else { throw ValidationError("Give the list and the reminder's number, or --id.") }
            guard index >= 1 else { throw ValidationError("The index starts at 1.") }
        }
    }

    func resolve(in store: ReminderStore) async throws -> EKReminder {
        if let id { return try store.reminder(id: id) }
        return try await store.reminder(in: store.lists.named(list!), at: index!)
    }

    /// The reminder, checked to be in a list that can be changed.
    func resolveWritable(in store: ReminderStore) async throws -> EKReminder {
        let r = try await resolve(in: store)
        guard r.calendar.allowsContentModifications else { throw CLIError("The list \"\(r.calendar.title)\" is read-only.") }
        return r
    }
}

// MARK: - Output

func line(_ item: Item) -> String {
    var s = "\(item.index). \(item.completed ? "[x]" : "[ ]") \(item.title)"
    if let due = item.due { s += "  (due \(due))" }
    if item.repeat != nil { s += "  ↻" }
    switch item.priority {
    case .high: s += "  !!!"
    case .medium: s += "  !!"
    case .low: s += "  !"
    case .none: break
    }
    return s
}

/// Text: one list's lines, or with `grouped` a heading per list. JSON: one flat array.
func printItems(_ items: [Item], grouped: Bool, json: Bool, none: String) throws {
    if json { return try printJSON(items) }
    if items.isEmpty { return print(none) }
    var lastList: String?
    for item in items {
        if grouped && item.list != lastList {
            if lastList != nil { print() }
            print(item.list)
            lastList = item.list
        }
        print(line(item))
    }
}

/// Looks the reminder up again after saving, so the printed index matches `show`.
func report(_ r: EKReminder, store: ReminderStore, json: Bool) async throws {
    let all = await store.reminders(in: r.calendar)
    let index = (all.firstIndex { $0.calendarItemIdentifier == r.calendarItemIdentifier } ?? -1) + 1
    let item = Item(index: index, r)
    if json { try printJSON(item) } else { print(line(item)) }
}

/// A repeat or an alarm like 15m counts from the due date, so it can't exist without one.
func checkDueDate(_ r: EKReminder) throws {
    let relative = r.alarms?.contains { $0.absoluteDate == nil && $0.proximity == .none } ?? false
    if r.dueDateComponents == nil && (r.hasRecurrenceRules || relative) {
        throw CLIError("Repeats and alarms like 15m need a due date: give --due.")
    }
}

/// complete / uncomplete / delete share everything but the action.
func act(_ ref: ReminderRef, _ action: (ReminderStore, EKReminder) throws -> String) async throws {
    let store = ReminderStore()
    try await store.requestAccess()
    print(try action(store, try await ref.resolveWritable(in: store)))
}
