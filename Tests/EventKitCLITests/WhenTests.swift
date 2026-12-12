import EventKitCLI
import Foundation
import Testing

@Test func whenParsesDayAndTime() throws {
    let day = try #require(When("2026-12-13"))
    #expect(day.allDay && day.components.year == 2026 && day.components.month == 12 && day.components.day == 13)
    #expect(When.format(day.components) == "2026-12-13")

    let timed = try #require(When("2026-12-13 09:05"))
    #expect(!timed.allDay && When.format(timed.components) == "2026-12-13 09:05")

    #expect(When("today") == When(Date(), allDay: true))
    #expect(When("Tomorrow") == When(Calendar.current.date(byAdding: .day, value: 1, to: Date())!, allDay: true))
}

@Test(arguments: ["", "2026-13-01", "2026-02-30", "2026-12", "12/13/2026", "2026-12-13 25:00", "2026-12-13 9", "x-y-z"])
func whenRejects(_ text: String) {
    #expect(When(text) == nil)
}
