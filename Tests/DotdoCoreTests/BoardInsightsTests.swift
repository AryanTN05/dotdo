import Foundation
import Testing

@testable import DotdoCore

struct BoardInsightsTests {
    var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = kolkata
        return c
    }

    /// `hour`:00 on 2 Dec 2026 (a Wednesday) minus `daysAgo` days, in Kolkata.
    func day(_ daysAgo: Int, hour: Int = 12) -> Date {
        let base = calendar.date(from: DateComponents(year: 2026, month: 12, day: 2, hour: hour))!
        return calendar.date(byAdding: .day, value: -daysAgo, to: base)!
    }

    func board() -> Board {
        var b = Board()
        _ = b.apply(Event(ts: day(60), kind: .projectAdd, id: "p", name: "P"))
        _ = b.apply(Event(ts: day(60), kind: .projectAdd, id: "q", name: "Q"))
        // Done: today 09:00 and 15:00 (Wed), yesterday 15:00 (Tue), 40 days ago (outside 30 days).
        for (id, ago, hour) in [("a", 0, 9), ("b", 0, 15), ("c", 1, 15), ("old", 40, 15)] {
            _ = b.apply(Event(ts: day(50), kind: .taskAdd, id: id, project: "p", title: id))
            _ = b.apply(Event(ts: day(ago, hour: hour), kind: .taskDone, id: id))
        }
        // Open: one old, one recent and flagged, one in q.
        _ = b.apply(Event(ts: day(20), kind: .taskAdd, id: "o1", project: "p", title: "o1"))
        _ = b.apply(Event(ts: day(2), kind: .taskAdd, id: "o2", project: "p", title: "o2"))
        _ = b.apply(Event(ts: day(2), kind: .taskFlag, id: "o2"))
        _ = b.apply(Event(ts: day(5), kind: .taskAdd, id: "q1", project: "q", title: "q1"))
        return b
    }

    @Test func weekdaysAndHoursCountOnlyTheWindow() {
        let b = board()
        let weekdays = b.completionsPerWeekday(days: 30, endingOn: day(0), calendar: calendar)
        #expect(weekdays == [0, 0, 1, 2, 0, 0, 0], "Tue 1, Wed 2; the 40-day-old one is left out")
        let hours = b.completionsPerHour(days: 30, endingOn: day(0), calendar: calendar)
        #expect(hours[9] == 1 && hours[15] == 2 && hours.reduce(0, +) == 3)
    }

    @Test func createdAndDoneCountsTasksCreatedInTheWindow() {
        let b = board()
        #expect(b.createdAndDone(days: 30, endingOn: day(0), calendar: calendar) == DayCount(done: 0, total: 3))
        #expect(b.createdAndDone(days: 60, endingOn: day(0), calendar: calendar) == DayCount(done: 4, total: 7))
    }

    @Test func oldestOpenTasksAndPriority() {
        var b = board()
        #expect(b.oldestOpenTasks(limit: 2).map(\.id) == ["o1", "q1"])
        #expect(b.flaggedOpenCount == 1)
        _ = b.apply(Event(ts: day(0), kind: .projectArchive, id: "q"))
        #expect(b.oldestOpenTasks(limit: 5).map(\.id) == ["o1", "o2"], "archived projects are left out")
    }

    @Test func totalsAndStableColours() {
        var b = board()
        #expect(b.totals(in: "p") == DayCount(done: 4, total: 6))
        #expect(b.colorIndex(of: "q") == 1)
        _ = b.apply(Event(ts: day(0), kind: .projectArchive, id: "p"))
        #expect(b.colorIndex(of: "q") == 1, "archiving another project doesn't change a colour")
    }
}
