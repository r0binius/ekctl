import ArgumentParser
import EventKit
import EventKitCLI
import Foundation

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
