import ArgumentParser
import EventKit
import Foundation

/// Fields every event and reminder has, for `add` and `edit`.
package struct ItemOptions: ParsableArguments {
    @Option(help: "A web link (\"\" clears it).") package var url: String?
    @Option(name: .customLong("alarm"), help: "An alarm: 15m, 2h, 1d or 1w before (0 at the time), or a date \"YYYY-MM-DD HH:MM\". Repeatable.")
    package var alarms: [Alarm] = []
    @Flag(help: "Remove the existing alarms first.") package var clearAlarms = false
    @OptionGroup package var repeats: RepeatOptions

    package init() {}

    package var changesSomething: Bool { url != nil || !alarms.isEmpty || clearAlarms || repeats.changesSomething }

    package func validate() throws {
        if let url, !url.isEmpty, URL(string: url)?.scheme == nil {
            throw ValidationError("--url needs a full link like https://example.com.")
        }
    }

    package func apply(to item: EKCalendarItem) throws {
        if let url { item.url = url.isEmpty ? nil : URL(string: url) }
        if clearAlarms { item.alarms = nil }
        alarms.forEach { item.addAlarm($0.ekAlarm) }
        if repeats.noRepeat { item.recurrenceRules = nil }
        if let rule = try repeats.rule() { item.recurrenceRules = [rule] }
    }
}

extension EKCalendarItem {
    /// For the JSON output of both tools.
    /// EventKit doesn't keep alarms in order: relative ones first, nearest first, then fixed dates.
    package var alarmTexts: [String] {
        (alarms ?? []).sorted {
            switch ($0.absoluteDate, $1.absoluteDate) {
            case (nil, nil): $0.relativeOffset > $1.relativeOffset
            case let (a?, b?): a < b
            case (nil, _): true
            case (_, nil): false
            }
        }.map(Alarm.describe)
    }
    package var repeatText: String? { recurrenceRules?.first.map(RepeatOptions.describe) }
}
