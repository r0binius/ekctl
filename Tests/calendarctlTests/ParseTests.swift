import Foundation
import Testing
@testable import calendarctl
import EventKitCLI

@Test func eventDatesDefaultsAndChecks() throws {
    let timed = try eventDates(start: #require(When("2026-12-13 10:00")), end: nil)
    #expect(!timed.allDay && timed.end.timeIntervalSince(timed.start) == 3600)

    let kept = try eventDates(start: #require(When("2026-12-13 10:00")), end: nil, duration: 1800)
    #expect(kept.end.timeIntervalSince(kept.start) == 1800)

    let day = try eventDates(start: #require(When("2026-12-13")), end: nil)
    #expect(day.allDay && day.end == day.start)
    #expect(throws: (any Error).self) { try eventDates(start: #require(When("2026-12-13 10:00")), end: When("2026-12-13 09:00")) }
    #expect(throws: (any Error).self) { try eventDates(start: #require(When("2026-12-13 10:00")), end: When("2026-12-13 10:00")) }
    #expect(throws: (any Error).self) { try eventDates(start: #require(When("2026-12-13")), end: When("2026-12-13 10:00")) }
    #expect(throws: (any Error).self) { try eventDates(start: #require(When("2026-12-13")), end: When("2026-12-12")) }
}

@Test func arguments() throws {
    #expect(throws: (any Error).self) { try CalendarCtl.parseAsRoot(["edit", "2026-12-13", "1"]) }
    #expect(throws: (any Error).self) { try CalendarCtl.parseAsRoot(["edit", "2026-12-13", "0", "--title", "x"]) }
    #expect(throws: (any Error).self) { try CalendarCtl.parseAsRoot(["delete", "2026-12-13 10:00", "1"]) }
    #expect(throws: (any Error).self) { try CalendarCtl.parseAsRoot(["add", "Work", "x"]) }
    #expect(throws: (any Error).self) { try CalendarCtl.parseAsRoot(["add", "Work", "x", "--start", "2026-12-13 10:00", "--end", "2026-12-13 09:00"]) }
    #expect(throws: (any Error).self) { try CalendarCtl.parseAsRoot(["show", "--days", "0"]) }

    let edit = try #require(try CalendarCtl.parseAsRoot(["edit", "2026-12-13", "2", "--calendar", "Home", "--future"]) as? Edit)
    #expect(edit.at.index == 2 && edit.calendar == "Home" && edit.future)
    let add = try #require(try CalendarCtl.parseAsRoot(["add", "Work", "x", "--start", "2026-12-13"]) as? Add)
    #expect(add.start.allDay && add.end == nil)

    // --id instead of DAY NUMBER; a day may pick one occurrence, a number may not come with it.
    let byID = try #require(try CalendarCtl.parseAsRoot(["delete", "--id", "ABC"]) as? Delete)
    #expect(byID.at.id == "ABC" && byID.at.day == nil)
    let occurrence = try #require(try CalendarCtl.parseAsRoot(["edit", "2026-12-13", "--id", "ABC", "--title", "x"]) as? Edit)
    #expect(occurrence.at.id == "ABC" && occurrence.at.day == When("2026-12-13"))
    #expect(throws: (any Error).self) { try CalendarCtl.parseAsRoot(["delete", "2026-12-13", "1", "--id", "ABC"]) }
    #expect(throws: (any Error).self) { try CalendarCtl.parseAsRoot(["delete", "2026-12-13"]) }
    #expect(throws: (any Error).self) { try CalendarCtl.parseAsRoot(["delete"]) }

    // The shared item options reach add and edit; they alone count as a change.
    let alarmOnly = try #require(try CalendarCtl.parseAsRoot(["edit", "2026-12-13", "1", "--alarm", "10m"]) as? Edit)
    #expect(alarmOnly.item.alarms == [.before(600)])
    let weekly = try #require(try CalendarCtl.parseAsRoot(["add", "Work", "x", "--start", "2026-12-13 10:00", "--repeat", "weekly", "--on", "mon"]) as? Add)
    #expect(weekly.item.repeats.frequency == .weekly)
}

@Test func collectionCommands() throws {
    for ok in [["calendars", "--json"], ["accounts"], ["calendar", "new", "X", "--color", "#FF0000", "--account", "iCloud"],
               ["calendar", "color", "X", "#00ff00"], ["calendar", "rename", "X", "Y"], ["calendar", "delete", "X", "--force"]] {
        _ = try CalendarCtl.parseAsRoot(ok)
    }
    #expect(throws: (any Error).self) { try CalendarCtl.parseAsRoot(["calendar", "color", "X", "green"]) }
    #expect(throws: (any Error).self) { try CalendarCtl.parseAsRoot(["calendar", "new", "X", "--color", "#FF00"]) }
}
