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
    #expect(edit.target.list == "Inbox" && edit.at.index == 2 && edit.noDue && edit.priority == .high)
    let move = try #require(try ReminderCtl.parseAsRoot(["edit", "Inbox", "2", "--list", "Telekom"]) as? Edit)
    #expect(move.moveTo == "Telekom")
}
