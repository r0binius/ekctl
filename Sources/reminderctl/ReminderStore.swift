import EventKit
import EventKitCLI
import Foundation

final class ReminderStore {
    let ek = EKEventStore()
    lazy var lists = Collections(ek, .reminder)

    static func open() async throws -> ReminderStore {
        let store = ReminderStore()
        try await store.ek.requestFullAccess(to: .reminder)
        return store
    }

    /// The position in this array, from 1, is the index every command uses.
    func reminders(in cal: EKCalendar) async -> [EKReminder] { Self.sorted(await ek.reminders(in: cal)) }

    /// Open reminders first (by due date, then creation date), then completed ones (newest first);
    /// the id settles ties so numbers don't swap between runs.
    static func sorted(_ all: [EKReminder]) -> [EKReminder] {
        let open = all.filter { !$0.isCompleted }.sorted {
            (dueDate($0), $0.creationDate ?? .distantPast, $0.calendarItemIdentifier)
                < (dueDate($1), $1.creationDate ?? .distantPast, $1.calendarItemIdentifier)
        }
        let done = all.filter(\.isCompleted).sorted {
            ($1.completionDate ?? .distantPast, $0.calendarItemIdentifier) < ($0.completionDate ?? .distantPast, $1.calendarItemIdentifier)
        }
        return open + done
    }

    /// The reminder as printed, numbered as in its list.
    func item(_ r: EKReminder) async -> Item {
        let index = await reminders(in: r.calendar).firstIndex { $0.calendarItemIdentifier == r.calendarItemIdentifier }
        return Item(index: (index ?? -1) + 1, r)
    }

    func reminder(in cal: EKCalendar, at index: Int) async throws -> EKReminder {
        let all = await reminders(in: cal)
        guard index >= 1, index <= all.count else {
            throw CLIError("No reminder \(index) in \"\(cal.title)\" (it has \(all.count)).")
        }
        return all[index - 1]
    }

    /// Every reminder of these lists (all lists if none given) with its number in its own list.
    func numbered(in cals: [EKCalendar]? = nil) async -> [(index: Int, reminder: EKReminder)] {
        var out: [(Int, EKReminder)] = []
        for cal in cals ?? lists.all() {
            out += await reminders(in: cal).enumerated().map { ($0.offset + 1, $0.element) }
        }
        return out
    }

    func reminder(id: String) throws -> EKReminder {
        guard let r = ek.calendarItem(withIdentifier: id) as? EKReminder else { throw CLIError("No reminder with the id \"\(id)\".") }
        return r
    }

    private static func dueDate(_ r: EKReminder) -> Date {
        r.dueDateComponents.flatMap { Calendar.current.date(from: $0) } ?? .distantFuture
    }

    func save(_ r: EKReminder) throws { try ek.save(r, commit: true) }
    func remove(_ r: EKReminder) throws { try ek.remove(r, commit: true) }
}

extension EKEventStore {
    func reminders(in cal: EKCalendar) async -> [EKReminder] {
        await withCheckedContinuation { cont in
            fetchReminders(matching: predicateForReminders(in: [cal])) { cont.resume(returning: $0 ?? []) }
        }
    }
}
