import EventKit
import EventKitCLI
import Testing

@Test func alarmsParseAndDescribeBack() throws {
    #expect(Alarm(argument: "15m") == .before(900))
    #expect(Alarm(argument: "0") == .before(0))
    #expect(Alarm(argument: "2026-12-13 09:00") == .at(When("2026-12-13 09:00")!))
    for text in ["15m", "90m", "2h", "1d", "1w", "0", "2026-12-13 09:00"] {
        let a = try #require(Alarm(argument: text))
        #expect(Alarm.describe(a.ekAlarm) == text)
    }
}

@Test(arguments: ["", "m", "15x", "-15m", "1.5h", "soon"])
func alarmRejects(_ text: String) {
    #expect(Alarm(argument: text) == nil)
}

@Test func repeatDaysRoundTrip() {
    for text in ["mon", "sun", "2tue", "5sat", "lastfri", "1", "31", "last"] {
        #expect(RepeatDay(text)?.text == text)
    }
    for bad in ["0", "32", "6mon", "funday", "lastlast", "x"] { #expect(RepeatDay(bad) == nil) }
}

@Test func repeatRulesBuildAndDescribe() throws {
    let cases: [([String], String)] = [
        (["--repeat", "daily"], "daily"),
        (["--repeat", "weekly", "--every", "2", "--on", "mon,wed", "--until", "2027-01-31"], "weekly every 2 on mon,wed until 2027-01-31"),
        (["--repeat", "monthly", "--on", "15,last", "--count", "6"], "monthly on 15,last 6 times"),
        (["--repeat", "monthly", "--on", "2tue"], "monthly on 2tue"),
        (["--repeat", "yearly", "--in", "jan,jul", "--on", "lastsun"], "yearly on lastsun in jan,jul"),
    ]
    for (args, text) in cases {
        let rule = try #require(try RepeatOptions.parse(args).rule())
        #expect(RepeatOptions.describe(rule) == text)
    }
    #expect(try RepeatOptions.parse([]).rule() == nil)
    // Calendar's "last weekday of the month": Mon–Fri narrowed to the last match.
    let lastWeekday = EKRecurrenceRule(
        recurrenceWith: .monthly, interval: 1,
        daysOfTheWeek: [.monday, .tuesday, .wednesday, .thursday, .friday].map { EKRecurrenceDayOfWeek($0) },
        daysOfTheMonth: nil, monthsOfTheYear: nil, weeksOfTheYear: nil, daysOfTheYear: nil, setPositions: [-1], end: nil
    )
    #expect(RepeatOptions.describe(lastWeekday) == "monthly on mon,tue,wed,thu,fri (plus rules set in Calendar)")
}

@Test func repeatOptionsReject() {
    let bad: [[String]] = [
        ["--every", "2"],                                  // details without --repeat
        ["--repeat", "daily", "--no-repeat"],
        ["--repeat", "weekly", "--every", "0"],
        ["--repeat", "weekly", "--until", "2027-01-01", "--count", "3"],
        ["--repeat", "weekly", "--until", "2027-01-01 10:00"],
        ["--repeat", "daily", "--on", "mon"],
        ["--repeat", "weekly", "--on", "15"],
        ["--repeat", "weekly", "--on", "2tue"],
        ["--repeat", "monthly", "--in", "jan"],
        ["--repeat", "yearly", "--in", "janu"],
        ["--repeat", "hourly"],
    ]
    for args in bad { #expect(throws: (any Error).self, "\(args)") { try RepeatOptions.parse(args) } }
}

@Test func itemOptionsApply() throws {
    let ek = EKEventStore()
    let e = EKEvent(eventStore: ek)
    e.addAlarm(EKAlarm(relativeOffset: -60))
    try ItemOptions.parse(["--url", "https://example.com", "--clear-alarms", "--alarm", "15m", "--alarm", "1d", "--repeat", "weekly"]).apply(to: e)
    #expect(e.url?.absoluteString == "https://example.com")
    #expect(e.alarmTexts == ["15m", "1d"] && e.repeatText == "weekly")

    try ItemOptions.parse(["--url", "", "--no-repeat"]).apply(to: e)
    #expect(e.url == nil && !e.hasRecurrenceRules && e.alarmTexts == ["15m", "1d"])

    try ItemOptions.parse(["--alarm", "2026-12-13 09:00", "--alarm", "1w", "--alarm", "0"]).apply(to: e)
    #expect(e.alarmTexts == ["0", "15m", "1d", "1w", "2026-12-13 09:00"])

    #expect(throws: (any Error).self) { try ItemOptions.parse(["--url", "example.com"]) }
    #expect(try !ItemOptions.parse([]).changesSomething)
}
