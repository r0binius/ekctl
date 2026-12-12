import ArgumentParser
import EventKit
import EventKitCLI
import Foundation

struct CalendarCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "calendar", abstract: "Create, rename or delete a calendar.",
        subcommands: [New.self, Rename.self, Remove.self]
    )

    struct New: AsyncParsableCommand {
        static let configuration = CommandConfiguration(abstract: "Create a calendar.")
        @Argument(help: "The name of the new calendar.") var name: String

        func run() async throws {
            let store = EventStore()
            try await store.requestAccess()
            print("Created \"\(try store.calendars.create(named: name).title)\".")
        }
    }

    struct Rename: AsyncParsableCommand {
        static let configuration = CommandConfiguration(abstract: "Rename a calendar.")
        @OptionGroup var target: CalendarArg
        @Argument(help: "The new name.") var newName: String

        func run() async throws {
            let store = EventStore()
            try await store.requestAccess()
            let cal = try store.calendars.writable(named: target.calendar)
            let old = cal.title
            cal.title = newName
            try store.calendars.save(cal)
            print("Renamed \"\(old)\" to \"\(newName)\".")
        }
    }

    struct Remove: AsyncParsableCommand {
        static let configuration = CommandConfiguration(
            commandName: "delete", abstract: "Delete a calendar and every event in it."
        )
        @OptionGroup var target: CalendarArg
        @Flag(help: "Don't ask for confirmation.") var force = false

        func run() async throws {
            let store = EventStore()
            try await store.requestAccess()
            let cal = try store.calendars.writable(named: target.calendar)
            guard force || confirm("Delete \"\(cal.title)\" and all its events?") else { return }
            try store.calendars.remove(cal)
            print("Deleted \"\(cal.title)\".")
        }
    }
}
