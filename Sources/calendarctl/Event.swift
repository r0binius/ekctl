import EventKit
import EventKitCLI
import Foundation

/// An attendee or organizer. EventKit can read these but not add or change them.
struct Person: Codable {
    let name: String?
    let email: String?
    let status: String
    let role: String
    let me: Bool

    init(_ p: EKParticipant) {
        name = p.name
        email = p.url.absoluteString.hasPrefix("mailto:") ? String(p.url.absoluteString.dropFirst(7)) : nil
        status = switch p.participantStatus {
        case .accepted: "accepted"
        case .declined: "declined"
        case .tentative: "tentative"
        case .pending: "pending"
        case .delegated: "delegated"
        case .completed: "completed"
        case .inProcess: "in-process"
        default: "unknown"
        }
        role = switch p.participantRole {
        case .required: "required"
        case .optional: "optional"
        case .chair: "chair"
        case .nonParticipant: "non-participant"
        default: "unknown"
        }
        me = p.isCurrentUser
    }

    var text: String { [name, email.map { "<\($0)>" }].compactMap { $0 }.joined(separator: " ") }
}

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
    let timeZone: String?
    let location: String?
    let geo: String?
    let notes: String?
    let recurring: Bool
    let detached: Bool
    let url: String?
    let alarms: [String]
    let `repeat`: String?
    let availability: String?
    let status: String?
    let organizer: Person?
    let attendees: [Person]
    let birthdayContact: String?

    init(index: Int, day: Date, _ e: EKEvent) {
        self.index = index
        self.day = When.format(day, allDay: true)
        id = e.eventIdentifier ?? ""
        title = e.title ?? ""
        calendar = e.calendar.title
        start = When.format(e.startDate, allDay: e.isAllDay)
        end = When.format(e.endDate, allDay: e.isAllDay)
        allDay = e.isAllDay
        timeZone = e.isAllDay ? nil : e.timeZone?.identifier
        location = e.location.flatMap { $0.isEmpty ? nil : $0 }
        geo = e.structuredLocation?.geoLocation.map { Geo.describe($0.coordinate) }
        notes = e.notes
        recurring = e.hasRecurrenceRules
        detached = e.isDetached
        url = e.url?.absoluteString
        alarms = e.alarmTexts
        `repeat` = e.repeatText
        availability = Availability(ek: e.availability)?.rawValue
        status = switch e.status {
        case .confirmed: "confirmed"
        case .tentative: "tentative"
        case .canceled: "canceled"
        default: nil
        }
        organizer = e.organizer.map(Person.init)
        attendees = (e.attendees ?? []).map(Person.init)
        birthdayContact = e.birthdayContactIdentifier
    }
}
