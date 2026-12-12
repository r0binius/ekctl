import EventKit
import Foundation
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
    #expect(edit.ref.list == "Inbox" && edit.ref.index == 2 && edit.reminder.noDue && edit.reminder.priority == .high)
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

private func reminder(due: String?) -> EKReminder {
    let r = EKReminder(eventStore: EKEventStore())
    r.dueDateComponents = due.flatMap { When($0)?.components }
    return r
}

@Test func dueFilterKeeps() throws {
    let now = try #require(When("2026-12-12 15:00")).date
    let overdue = reminder(due: "2026-12-12 09:00"), laterToday = reminder(due: "2026-12-12 18:00")
    let today = reminder(due: "2026-12-12"), tomorrow = reminder(due: "2026-12-13"), none = reminder(due: nil)
    let f = { (text: String) in try #require(DueFilter(argument: text)) }
    #expect(try f("overdue").keeps(overdue, now: now) && !(try f("overdue").keeps(laterToday, now: now)))
    #expect(try !f("overdue").keeps(today, now: now))  // a day without time is due until its end
    #expect(try [overdue, laterToday, today].allSatisfy { try f("today").keeps($0, now: now) })
    #expect(try !f("today").keeps(tomorrow, now: now) && !f("today").keeps(none, now: now))
    #expect(try f("2026-12-13").keeps(tomorrow, now: now))
    #expect(DueFilter(argument: "2026-12-13 10:00") == nil && DueFilter(argument: "soon") == nil)
}

@Test func reminderOptions() throws {
    let r = reminder(due: nil)
    try ReminderOptions.parse(["--start", "2026-12-14", "--priority", "medium", "--arrive", "52.52,13.405", "--place", "Home", "--radius", "50"]).apply(to: r)
    #expect(r.startDateComponents.map(When.format) == "2026-12-14" && Priority(ekValue: r.priority) == .medium)
    #expect(r.alarmTexts == ["arrive Home (52.52,13.405, 50m)"])
    try checkDueDate(r)  // a location alarm needs no due date

    try ReminderOptions.parse(["--leave", "48.1,11.6", "--no-start"]).apply(to: r)
    #expect(r.alarmTexts == ["leave 48.1,11.6 (48.1,11.6, 100m)"] && r.startDateComponents == nil)

    let bad: [[String]] = [["--arrive", "1,2", "--leave", "3,4"], ["--place", "Home"], ["--arrive", ""], ["--arrive", "1,2", "--radius", "0"],
                           ["--start", "2026-12-14", "--no-start"], ["--due", "2026-12-14", "--no-due"]]
    for args in bad { #expect(throws: (any Error).self, "\(args)") { try ReminderOptions.parse(args) } }
}

@Test func showAndSearchArguments() throws {
    let all = try #require(try ReminderCtl.parseAsRoot(["show", "--due", "today"]) as? Show)
    #expect(all.list == nil && all.due == .today)
    _ = try ReminderCtl.parseAsRoot(["show", "Inbox", "--completed-since", "2026-12-01"])
    _ = try ReminderCtl.parseAsRoot(["search", "rent", "--list", "Inbox", "--list", "Coding", "--all"])
    _ = try ReminderCtl.parseAsRoot(["info", "--id", "ABC", "--json"])
    #expect(throws: (any Error).self) { try ReminderCtl.parseAsRoot(["show", "--completed-since", "2026-12-01", "--due", "today"]) }
    #expect(throws: (any Error).self) { try ReminderCtl.parseAsRoot(["search", ""]) }
}

@Test func watchArguments() throws {
    _ = try ReminderCtl.parseAsRoot(["watch", "--json"])
    #expect(throws: (any Error).self) { try ReminderCtl.parseAsRoot(["watch", "extra"]) }
}

@Test func remindersSortTheSameWhateverOrderTheyCome() throws {
    let a = reminder(due: "2026-12-12"), b = reminder(due: "2026-12-12"), early = reminder(due: "2026-12-11"), none = reminder(due: nil)
    let done = reminder(due: nil)
    done.isCompleted = true
    #expect(a.calendarItemIdentifier != b.calendarItemIdentifier)  // the tie-breaker needs distinct ids
    let sorted = ReminderStore.sorted([done, none, b, a, early])
    #expect(sorted.first === early && sorted.suffix(2).map(ObjectIdentifier.init) == [none, done].map(ObjectIdentifier.init))
    #expect(ReminderStore.sorted([a, b]).map(ObjectIdentifier.init) == ReminderStore.sorted([b, a]).map(ObjectIdentifier.init))
}
