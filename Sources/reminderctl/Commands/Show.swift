import ArgumentParser
import EventKit
import EventKitCLI
import Foundation

/// `--due today` (and everything overdue), `--due overdue`, or `--due DAY` (that day and earlier).
enum DueFilter: Equatable, ExpressibleByArgument {
    case today, overdue
    case by(When)

    init?(argument: String) {
        switch argument.lowercased() {
        case "today": self = .today
        case "overdue": self = .overdue
        default:
            guard let w = When(argument), w.allDay else { return nil }
            self = .by(w)
        }
    }

    func keeps(_ r: EKReminder, now: Date = Date()) -> Bool {
        guard let due = dueMoment(r) else { return false }
        let endOf = { (d: Date) in Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: d))! }
        switch self {
        case .overdue: return due < now
        case .today: return due < endOf(now)
        case .by(let w): return due < endOf(w.date)
        }
    }
}

struct Show: AsyncParsableCommand {
    static let configuration = CommandConfiguration(abstract: "Show the reminders in one list, or in all lists.")
    @Argument(help: "The list (case doesn't matter); leave out for all lists.", completion: listNames) var list: String?
    @Flag(help: "Include completed reminders.") var all = false
    @Option(help: "Only open reminders due by: today (overdue included), overdue, or a day YYYY-MM-DD.") var due: DueFilter?
    @Option(help: "Only reminders completed on or after this day: YYYY-MM-DD, today.") var completedSince: When?
    @OptionGroup var opts: JSONFlag

    func validate() throws {
        if completedSince != nil && (due != nil || all) { throw ValidationError("--completed-since can't go with --due or --all.") }
        if let completedSince, !completedSince.allDay { throw ValidationError("Give --completed-since as a day without a time.") }
    }

    func run() async throws {
        let store = try await ReminderStore.open()
        let cals = try list.map { [try store.lists.named($0)] }
        let since = completedSince.map { Calendar.current.startOfDay(for: $0.date) }
        let items = await store.numbered(in: cals).filter { _, r in
            if let since { return r.isCompleted && (r.completionDate ?? .distantPast) >= since }
            if let due { return !r.isCompleted && due.keeps(r) }
            return all || !r.isCompleted
        }.map { Item(index: $0.index, $0.reminder) }
        try printList(items, json: opts.json, none: "No reminders.", heading: list == nil ? \.list : nil, line: line)
    }
}
