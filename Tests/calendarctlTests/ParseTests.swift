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

@Test func eventOptionsParse() throws {
    #expect(Geo(argument: "52.52, 13.405")?.coordinate?.latitude == 52.52)
    #expect(Geo(argument: "")?.coordinate == nil)
    for bad in ["52.52", "91,0", "0,181", "a,b", "1,2,3"] { #expect(Geo(argument: bad) == nil) }
    #expect(Zone(argument: "Asia/Tokyo")?.timeZone?.identifier == "Asia/Tokyo")
    #expect(Zone(argument: "floating")?.timeZone == nil && Zone(argument: "Mars/Olympus") == nil)

    let neg = try #require(try CalendarCtl.parseAsRoot(["edit", "2026-12-13", "1", "--geo=-33.86,151.21"]) as? Edit)
    #expect(neg.event.geo?.coordinate?.latitude == -33.86)
    let tz = try #require(try CalendarCtl.parseAsRoot(["edit", "2026-12-13", "1", "--timezone", "Asia/Tokyo"]) as? Edit)
    #expect(tz.event.inputZone.identifier == "Asia/Tokyo")
    #expect(throws: (any Error).self) { try CalendarCtl.parseAsRoot(["edit", "2026-12-13", "1", "--availability", "maybe"]) }

    let show = try #require(try CalendarCtl.parseAsRoot(["show", "--calendar", "Work", "--calendar", "Home"]) as? Show)
    #expect(show.window.calendars == ["Work", "Home"])
    #expect(throws: (any Error).self) { try CalendarCtl.parseAsRoot(["search", ""]) }
    #expect(throws: (any Error).self) { try CalendarCtl.parseAsRoot(["search", "x", "--days", "2000"]) }
    _ = try CalendarCtl.parseAsRoot(["info", "--id", "ABC", "--json"])
}

@Test func eventDatesReadTimesInTheGivenZone() throws {
    let tokyo = TimeZone(identifier: "Asia/Tokyo")!
    let d = try eventDates(start: #require(When("2026-12-13 10:00")), end: When("2026-12-13 11:30"), zone: tokyo)
    #expect(d.start == Date(timeIntervalSince1970: 1_797_123_600))  // 2026-12-13 01:00 UTC
    #expect(d.end.timeIntervalSince(d.start) == 5400)
    // The wall clock seen in a zone reads back to the same moment there.
    #expect(When(d.start, allDay: false, zone: tokyo) == When("2026-12-13 10:00"))
}

@Test func watchArguments() throws {
    _ = try CalendarCtl.parseAsRoot(["watch", "--json"])
    #expect(throws: (any Error).self) { try CalendarCtl.parseAsRoot(["watch", "extra"]) }
}
