import ArgumentParser
import EventKit
import EventKitCLI
import Foundation

@main
struct ReminderCtl: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "reminderctl",
        abstract: "Read and change Apple Reminders.",
        subcommands: [Lists.self, ListCommand.self, Show.self, Add.self, Edit.self,
                      Complete.self, Uncomplete.self, Delete.self]
    )
}

// MARK: - Shared arguments

private let listNames = collectionNames(.reminder)

struct ListArg: ParsableArguments {
    @Argument(help: "The name of the list (case doesn't matter).", completion: listNames)
    var list: String
}

struct IndexArg: ParsableArguments {
    @Argument(help: "The reminder's number, as `show --all` prints it.")
    var index: Int

    func validate() throws {
        guard index >= 1 else { throw ValidationError("The index starts at 1.") }
    }
}

private func line(_ item: Item) -> String {
    var s = "\(item.index). \(item.completed ? "[x]" : "[ ]") \(item.title)"
    if let due = item.due { s += "  (due \(due))" }
    switch item.priority {
    case .high: s += "  !!!"
    case .medium: s += "  !!"
    case .low: s += "  !"
    case .none: break
    }
    return s
}

private func output(_ item: Item, json: Bool) throws {
    if json { try printJSON(item) } else { print(line(item)) }
}

/// Looks the reminder up again after saving, so the printed index matches `show`.
private func report(_ r: EKReminder, in cal: EKCalendar, store: ReminderStore, json: Bool) async throws {
    let all = await store.reminders(in: cal)
    let index = (all.firstIndex { $0.calendarItemIdentifier == r.calendarItemIdentifier } ?? -1) + 1
    try output(Item(index: index, r), json: json)
}

// MARK: - Lists

struct Lists: AsyncParsableCommand {
    static let configuration = CommandConfiguration(abstract: "Show all reminder lists.")
    @OptionGroup var opts: JSONFlag

    func run() async throws {
        let store = ReminderStore()
        try await store.requestAccess()
        try store.lists.printAll(json: opts.json)
    }
}

struct ListCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "list", abstract: "Create, rename or delete a list.",
        subcommands: [New.self, Rename.self, Remove.self]
    )

    struct New: AsyncParsableCommand {
        static let configuration = CommandConfiguration(abstract: "Create a list.")
        @Argument(help: "The name of the new list.") var name: String

        func run() async throws {
            let store = ReminderStore()
            try await store.requestAccess()
            print("Created \"\(try store.lists.create(named: name).title)\".")
        }
    }

    struct Rename: AsyncParsableCommand {
        static let configuration = CommandConfiguration(abstract: "Rename a list.")
        @OptionGroup var target: ListArg
        @Argument(help: "The new name.") var newName: String

        func run() async throws {
            let store = ReminderStore()
            try await store.requestAccess()
            let cal = try store.lists.writable(named: target.list)
            let old = cal.title
            cal.title = newName
            try store.lists.save(cal)
            print("Renamed \"\(old)\" to \"\(newName)\".")
        }
    }

    struct Remove: AsyncParsableCommand {
        static let configuration = CommandConfiguration(
            commandName: "delete", abstract: "Delete a list and every reminder in it."
        )
        @OptionGroup var target: ListArg
        @Flag(help: "Don't ask for confirmation.") var force = false

        func run() async throws {
            let store = ReminderStore()
            try await store.requestAccess()
            let cal = try store.lists.writable(named: target.list)
            if !force {
                let count = await store.reminders(in: cal).count
                guard confirm("Delete \"\(cal.title)\" and its \(count) reminders?") else { return }
            }
            try store.lists.remove(cal)
            print("Deleted \"\(cal.title)\".")
        }
    }
}

// MARK: - Reminders

struct Show: AsyncParsableCommand {
    static let configuration = CommandConfiguration(abstract: "Show the reminders in a list.")
    @OptionGroup var target: ListArg
    @Flag(help: "Include completed reminders.") var all = false
    @OptionGroup var opts: JSONFlag

    func run() async throws {
        let store = ReminderStore()
        try await store.requestAccess()
        let cal = try store.lists.named( target.list)
        let items = await store.reminders(in: cal).enumerated()
            .map { Item(index: $0.offset + 1, $0.element) }
            .filter { all || !$0.completed }
        if opts.json { try printJSON(items) } else { items.forEach { print(line($0)) } }
    }
}

struct Add: AsyncParsableCommand {
    static let configuration = CommandConfiguration(abstract: "Add a reminder.")
    @OptionGroup var target: ListArg
    @Argument(help: "The title.") var title: String
    @Option(help: "Due date: YYYY-MM-DD or \"YYYY-MM-DD HH:MM\".") var due: When?
    @Option(help: "Notes.") var notes: String?
    @Option(help: "none, low, medium or high.") var priority: Priority?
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
        try store.save(r)
        try await report(r, in: cal, store: store, json: opts.json)
    }
}

struct Edit: AsyncParsableCommand {
    static let configuration = CommandConfiguration(abstract: "Change a reminder.")
    @OptionGroup var target: ListArg
    @OptionGroup var at: IndexArg
    @Option(help: "New title.") var title: String?
    @Option(help: "New due date: YYYY-MM-DD or \"YYYY-MM-DD HH:MM\".") var due: When?
    @Flag(help: "Remove the due date.") var noDue = false
    @Option(help: "New notes (\"\" clears them).") var notes: String?
    @Option(help: "none, low, medium or high.") var priority: Priority?
    @Option(name: .customLong("list"), help: "Move the reminder to this list.", completion: listNames) var moveTo: String?
    @OptionGroup var opts: JSONFlag

    func validate() throws {
        if due != nil && noDue { throw ValidationError("Use either --due or --no-due, not both.") }
        if title == nil && due == nil && !noDue && notes == nil && priority == nil && moveTo == nil {
            throw ValidationError("Nothing to change: give --title, --due, --no-due, --notes, --priority or --list.")
        }
    }

    func run() async throws {
        let store = ReminderStore()
        try await store.requestAccess()
        let cal = try store.lists.writable(named: target.list)
        let r = try await store.reminder(in: cal, at: at.index)
        if let title { r.title = title }
        if let due { r.dueDateComponents = due.components }
        if noDue { r.dueDateComponents = nil }
        if let notes { r.notes = notes.isEmpty ? nil : notes }
        if let priority { r.priority = priority.ekValue }
        let dest = try moveTo.map { try store.lists.writable(named: $0) } ?? cal
        r.calendar = dest
        try store.save(r)
        try await report(r, in: dest, store: store, json: opts.json)
    }
}

/// complete / uncomplete / delete share everything but the action.
private func act(_ target: ListArg, _ at: IndexArg, _ action: (ReminderStore, EKReminder) throws -> String) async throws {
    let store = ReminderStore()
    try await store.requestAccess()
    let cal = try store.lists.writable(named: target.list)
    let r = try await store.reminder(in: cal, at: at.index)
    print(try action(store, r))
}

struct Complete: AsyncParsableCommand {
    static let configuration = CommandConfiguration(abstract: "Mark a reminder as done.")
    @OptionGroup var target: ListArg
    @OptionGroup var at: IndexArg

    func run() async throws {
        try await act(target, at) { store, r in
            r.isCompleted = true
            try store.save(r)
            return "Completed \"\(r.title ?? "")\"."
        }
    }
}

struct Uncomplete: AsyncParsableCommand {
    static let configuration = CommandConfiguration(abstract: "Mark a reminder as not done.")
    @OptionGroup var target: ListArg
    @OptionGroup var at: IndexArg

    func run() async throws {
        try await act(target, at) { store, r in
            r.isCompleted = false
            try store.save(r)
            return "Reopened \"\(r.title ?? "")\"."
        }
    }
}

struct Delete: AsyncParsableCommand {
    static let configuration = CommandConfiguration(abstract: "Delete a reminder.")
    @OptionGroup var target: ListArg
    @OptionGroup var at: IndexArg

    func run() async throws {
        try await act(target, at) { store, r in
            try store.remove(r)
            return "Deleted \"\(r.title ?? "")\"."
        }
    }
}
