import Testing
@testable import reminderctl
import EventKitCLI

@Test func priorityRoundTripsThroughEventKitValues() {
    for p in Priority.allCases { #expect(Priority(ekValue: p.ekValue) == p) }
    #expect(Priority(ekValue: 3) == .high)
    #expect(Priority(ekValue: 7) == .low)
}

@Test func editArguments() throws {
    #expect(throws: (any Error).self) { try ReminderCtl.parseAsRoot(["edit", "Inbox", "1", "--due", "2026-12-13", "--no-due"]) }
    #expect(throws: (any Error).self) { try ReminderCtl.parseAsRoot(["edit", "Inbox", "1"]) }
    #expect(throws: (any Error).self) { try ReminderCtl.parseAsRoot(["edit", "Inbox", "0", "--title", "x"]) }
    #expect(throws: (any Error).self) { try ReminderCtl.parseAsRoot(["complete", "Inbox"]) }
    #expect(throws: (any Error).self) { try ReminderCtl.parseAsRoot(["add", "Inbox", "x", "--priority", "urgent"]) }

    let edit = try #require(try ReminderCtl.parseAsRoot(["edit", "Inbox", "2", "--no-due", "--priority", "high"]) as? Edit)
    #expect(edit.ref.list == "Inbox" && edit.ref.index == 2 && edit.noDue && edit.priority == .high)
    let move = try #require(try ReminderCtl.parseAsRoot(["edit", "Inbox", "2", "--list", "Telekom"]) as? Edit)
    #expect(move.moveTo == "Telekom")

    // --id instead of LIST NUMBER, never both.
    let byID = try #require(try ReminderCtl.parseAsRoot(["complete", "--id", "ABC"]) as? Complete)
    #expect(byID.ref.id == "ABC" && byID.ref.list == nil)
    let moveByID = try #require(try ReminderCtl.parseAsRoot(["edit", "--id", "ABC", "--list", "Telekom"]) as? Edit)
    #expect(moveByID.ref.id == "ABC" && moveByID.moveTo == "Telekom")
    #expect(throws: (any Error).self) { try ReminderCtl.parseAsRoot(["delete", "Inbox", "1", "--id", "ABC"]) }
    #expect(throws: (any Error).self) { try ReminderCtl.parseAsRoot(["delete", "Inbox", "--id", "ABC"]) }
    #expect(throws: (any Error).self) { try ReminderCtl.parseAsRoot(["delete"]) }

    let noRepeat = try #require(try ReminderCtl.parseAsRoot(["edit", "Inbox", "1", "--no-repeat"]) as? Edit)
    #expect(noRepeat.item.repeats.noRepeat)
    #expect(throws: (any Error).self) { try ReminderCtl.parseAsRoot(["add", "Inbox", "x", "--alarm", "soon"]) }
}

@Test func collectionCommands() throws {
    for ok in [["lists", "--json"], ["accounts"], ["list", "new", "X", "--color", "#FF0000", "--account", "iCloud"],
               ["list", "color", "X", "#00ff00"], ["list", "rename", "X", "Y"], ["list", "delete", "X", "--force"]] {
        _ = try ReminderCtl.parseAsRoot(ok)
    }
    #expect(throws: (any Error).self) { try ReminderCtl.parseAsRoot(["list", "color", "X", "green"]) }
    #expect(throws: (any Error).self) { try ReminderCtl.parseAsRoot(["list", "new", "X", "--color", "#FF00"]) }
}
