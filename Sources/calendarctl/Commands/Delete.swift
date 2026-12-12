import ArgumentParser
import EventKit
import EventKitCLI
import Foundation

struct Delete: AsyncParsableCommand {
    static let configuration = CommandConfiguration(abstract: "Delete an event.")
    @OptionGroup var at: EventRef
    @Flag(help: "For a repeating event: delete this and all later ones, not only this one.") var future = false

    func run() async throws {
        let store = EventStore()
        try await store.requestAccess()
        let e = try writable(try at.resolve(in: store))
        try store.remove(e, span: future ? .futureEvents : .thisEvent)
        print("Deleted \"\(e.title ?? "")\".")
    }
}
