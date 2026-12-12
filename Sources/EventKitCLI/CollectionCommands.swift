import ArgumentParser
import EventKit

/// What a tool says about its collections; the commands below are written once for both kinds.
package protocol CollectionKind {
    static var type: EKEntityType { get }
    /// What deleting the collection takes with it, e.g. "all its events" or "its 3 reminders".
    static func contents(of cal: EKCalendar, in ek: EKEventStore) async -> String
}

extension CollectionKind {
    static var noun: String { type == .event ? "calendar" : "list" }

    static func open() async throws -> Collections {
        let ek = EKEventStore()
        try await ek.requestFullAccess(to: type)
        return Collections(ek, type)
    }
}

private func typeName(_ t: EKCalendarType) -> String {
    switch t {
    case .local: "local"
    case .calDAV: "caldav"
    case .exchange: "exchange"
    case .subscription: "subscription"
    case .birthday: "birthday"
    @unknown default: "other"
    }
}

private func typeName(_ t: EKSourceType) -> String {
    switch t {
    case .local: "local"
    case .exchange: "exchange"
    case .calDAV: "caldav"
    case .mobileMe: "mobileme"
    case .subscribed: "subscribed"
    case .birthdays: "birthdays"
    @unknown default: "other"
    }
}

// MARK: - calendars / lists

package struct ListCollections<K: CollectionKind>: AsyncParsableCommand {
    package static var configuration: CommandConfiguration {
        CommandConfiguration(commandName: K.noun + "s", abstract: "Show all \(K.noun)s with colour, account and type.")
    }

    @OptionGroup var opts: JSONFlag
    package init() {}

    struct Row: Encodable {
        let id, title, account, type: String
        let color: String?
        let isDefault, readOnly, subscribed: Bool
    }

    package func run() async throws {
        let c = try await K.open()
        let def = c.defaultCollection?.calendarIdentifier
        let rows = c.all().map {
            Row(id: $0.calendarIdentifier, title: $0.title, account: $0.source?.title ?? "", type: typeName($0.type),
                color: HexColor.describe($0.cgColor), isDefault: $0.calendarIdentifier == def,
                readOnly: !$0.allowsContentModifications, subscribed: $0.isSubscribed)
        }
        if opts.json { return try printJSON(rows) }
        for r in rows {
            var s = "\(r.title)  \(r.color ?? "")  [\(r.account)]"
            if r.isDefault { s += "  (default)" }
            if r.readOnly { s += "  (read-only)" }
            print(s)
        }
    }
}

// MARK: - accounts

package struct Accounts<K: CollectionKind>: AsyncParsableCommand {
    package static var configuration: CommandConfiguration {
        CommandConfiguration(commandName: "accounts", abstract: "Show the accounts (iCloud, Exchange, On My Mac, …) and how many \(K.noun)s each holds.")
    }

    @OptionGroup var opts: JSONFlag
    package init() {}

    struct Row: Encodable {
        let id, title, type: String
        let count: Int
    }

    package func run() async throws {
        let c = try await K.open()
        let rows = c.ek.sources
            .map { Row(id: $0.sourceIdentifier, title: $0.title, type: typeName($0.sourceType), count: $0.calendars(for: K.type).count) }
            .sorted { $0.title.localizedCompare($1.title) == .orderedAscending }
        if opts.json { return try printJSON(rows) }
        rows.forEach { print("\($0.title)  (\($0.type), \($0.count) \(K.noun)\($0.count == 1 ? "" : "s"))  \($0.id)") }
    }
}

// MARK: - calendar / list subcommands

package struct CollectionCommand<K: CollectionKind>: AsyncParsableCommand {
    package static var configuration: CommandConfiguration {
        CommandConfiguration(
            commandName: K.noun, abstract: "Create, rename, recolour or delete a \(K.noun).",
            subcommands: [New.self, Rename.self, Recolor.self, Remove.self]
        )
    }
    package init() {}

    struct Target: ParsableArguments {
        @Argument(help: "The name of the \(K.noun) (case doesn't matter).", completion: collectionNames(K.type))
        var name: String
    }

    struct New: AsyncParsableCommand {
        static var configuration: CommandConfiguration { CommandConfiguration(abstract: "Create a \(K.noun).") }
        @Argument(help: "The name of the new \(K.noun).") var name: String
        @Option(help: "The account to create it in, by name or id (default: that of the default \(K.noun)).") var account: String?
        @Option(help: "Colour: #RRGGBB.") var color: HexColor?

        func run() async throws {
            let cal = try await K.open().create(named: name, account: account, color: color)
            // EventKit may hand back a reminder list without its source right after saving.
            print("Created \"\(cal.title)\"" + (cal.source.map { " in \($0.title)." } ?? "."))
        }
    }

    struct Rename: AsyncParsableCommand {
        static var configuration: CommandConfiguration { CommandConfiguration(abstract: "Rename a \(K.noun).") }
        @OptionGroup var target: Target
        @Argument(help: "The new name.") var newName: String

        func run() async throws {
            let c = try await K.open()
            let cal = try c.writable(named: target.name)
            let old = cal.title
            cal.title = newName
            try c.save(cal)
            print("Renamed \"\(old)\" to \"\(newName)\".")
        }
    }

    struct Recolor: AsyncParsableCommand {
        static var configuration: CommandConfiguration { CommandConfiguration(commandName: "color", abstract: "Change the colour of a \(K.noun).") }
        @OptionGroup var target: Target
        @Argument(help: "The colour: #RRGGBB.") var color: HexColor

        func run() async throws {
            let c = try await K.open()
            let cal = try c.writable(named: target.name)
            cal.cgColor = color.cgColor
            try c.save(cal)
            print("\"\(cal.title)\" is now \(HexColor.describe(cal.cgColor) ?? "").")
        }
    }

    struct Remove: AsyncParsableCommand {
        static var configuration: CommandConfiguration {
            CommandConfiguration(commandName: "delete", abstract: "Delete a \(K.noun) and everything in it.")
        }
        @OptionGroup var target: Target
        @Flag(help: "Don't ask for confirmation.") var force = false

        func run() async throws {
            let c = try await K.open()
            let cal = try c.writable(named: target.name)
            if !force {
                let contents = await K.contents(of: cal, in: c.ek)
                guard confirm("Delete \"\(cal.title)\" and \(contents)?") else { return }
            }
            try c.remove(cal)
            print("Deleted \"\(cal.title)\".")
        }
    }
}
