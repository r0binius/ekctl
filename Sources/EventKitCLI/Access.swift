import EventKit

extension EKEventStore {
    /// Asks for full access once; macOS remembers the answer per binary.
    package func requestFullAccess(to type: EKEntityType) async throws {
        let granted = type == .event ? try await requestFullAccessToEvents() : try await requestFullAccessToReminders()
        guard granted else {
            let app = type == .event ? "Calendar" : "Reminders"
            let pane = type == .event ? "Calendars" : "Reminders"
            throw CLIError("No access to \(app). Allow it in System Settings → Privacy & Security → \(pane).")
        }
    }
}
