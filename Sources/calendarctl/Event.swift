import EventKit
import EventKitCLI
import Foundation

/// An event as printed by `--json`.
struct Event: Codable {
    let index: Int
    let day: String
    let id: String
    let title: String
    let calendar: String
    let start: String
    let end: String
    let allDay: Bool
    let location: String?
    let notes: String?
    let recurring: Bool
    let url: String?
    let alarms: [String]
    let `repeat`: String?

    init(index: Int, day: Date, _ e: EKEvent) {
        self.index = index
        self.day = When.format(day, allDay: true)
        id = e.eventIdentifier ?? ""
        title = e.title ?? ""
        calendar = e.calendar.title
        start = When.format(e.startDate, allDay: e.isAllDay)
        end = When.format(e.endDate, allDay: e.isAllDay)
        allDay = e.isAllDay
        location = e.location.flatMap { $0.isEmpty ? nil : $0 }
        notes = e.notes
        recurring = e.hasRecurrenceRules
        url = e.url?.absoluteString
        alarms = e.alarmTexts
        `repeat` = e.repeatText
    }
}
