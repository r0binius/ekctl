import EventKit
import EventKitCLI
import Testing

@Test func collectionsAreFoundByNameOrByIDWhenNamesRepeat() throws {
    let ek = EKEventStore()
    let collections = Collections(ek, .event)
    func calendar(_ title: String) -> EKCalendar {
        let c = EKCalendar(for: .event, eventStore: ek)
        c.title = title
        return c
    }
    let work = calendar("Work"), testA = calendar("test"), testB = calendar("test")
    let all = [work, testA, testB]

    #expect(try collections.named("work", in: all) === work)
    #expect(try collections.named(testB.calendarIdentifier, in: all) === testB)
    #expect(throws: CLIError.self) { try collections.named("test", in: all) }
    #expect(throws: CLIError.self) { try collections.named("missing", in: all) }
}
