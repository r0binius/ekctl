import EventKit
import EventKitCLI

/// A reminder as printed by `--json`.
struct Item: Codable {
    let index: Int
    let id: String
    let title: String
    let list: String
    let due: String?
    let priority: Priority
    let completed: Bool
    let notes: String?
    let url: String?
    let alarms: [String]
    let `repeat`: String?

    init(index: Int, _ r: EKReminder) {
        self.index = index
        id = r.calendarItemIdentifier
        title = r.title ?? ""
        list = r.calendar.title
        due = r.dueDateComponents.map(When.format)
        priority = Priority(ekValue: r.priority)
        completed = r.isCompleted
        notes = r.notes
        url = r.url?.absoluteString
        alarms = r.alarmTexts
        `repeat` = r.repeatText
    }
}
