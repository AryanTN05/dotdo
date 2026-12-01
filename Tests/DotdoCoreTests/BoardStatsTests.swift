import Foundation
import Testing

@testable import DotdoCore

struct BoardStatsTests {
    var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = kolkata
        return c
    }

    /// Noon on 2 Dec 2026 minus `daysAgo` days, in Kolkata.
    func day(_ daysAgo: Int, hour: Int = 12) -> Date {
        let base = calendar.date(from: DateComponents(year: 2026, month: 12, day: 2, hour: hour))!
        return calendar.date(byAdding: .day, value: -daysAgo, to: base)!
    }

    func board(doneDaysAgo: [Int], open: Int = 0) -> Board {
        var b = Board()
        _ = b.apply(Event(ts: day(40), kind: .projectAdd, id: "p", name: "P"))
        for (i, ago) in doneDaysAgo.enumerated() {
            _ = b.apply(Event(ts: day(40), kind: .taskAdd, id: "d\(i)", project: "p", title: "d\(i)"))
            _ = b.apply(Event(ts: day(ago), kind: .taskDone, id: "d\(i)"))
        }
        for i in 0..<open { _ = b.apply(Event(ts: day(40), kind: .taskAdd, id: "o\(i)", project: "p", title: "o\(i)")) }
        return b
    }

    @Test func countsPerDayOldestFirstAndIgnoresOlderDays() {
        let b = board(doneDaysAgo: [0, 0, 1, 3, 31])
        #expect(b.completionsPerDay(days: 5, endingOn: day(0), calendar: calendar) == [0, 1, 0, 1, 2])
        #expect(b.completionsPerDay(days: 30, endingOn: day(0), calendar: calendar).reduce(0, +) == 4)
    }

    @Test func dayBoundariesFollowTheCalendarNotUTC() {
        // 00:30 local on 2 Dec is still 1 Dec in UTC; it must count as today.
        let b = board(doneDaysAgo: [])
        var withLate = b
        _ = withLate.apply(Event(ts: day(40), kind: .taskAdd, id: "late", project: "p", title: "late"))
        _ = withLate.apply(Event(ts: day(0, hour: 0).addingTimeInterval(1800), kind: .taskDone, id: "late"))
        #expect(withLate.completionsPerDay(days: 2, endingOn: day(0), calendar: calendar) == [0, 1])
    }

    @Test func streakCountsBackFromTodayOrYesterday() {
        #expect(board(doneDaysAgo: [0, 1, 2, 4]).streak(endingOn: day(0), calendar: calendar) == 3)
        #expect(board(doneDaysAgo: [1, 2]).streak(endingOn: day(0), calendar: calendar) == 2, "nothing yet today")
        #expect(board(doneDaysAgo: [2]).streak(endingOn: day(0), calendar: calendar) == 0)
        #expect(board(doneDaysAgo: []).streak(endingOn: day(0), calendar: calendar) == 0)
    }

    @Test func completedSectionHoldsEveryDoneTaskNewestFirstAndOpenListTheRest() {
        var b = board(doneDaysAgo: [3, 0, 10], open: 2)
        #expect(b.completedTasks(in: "p").map(\.id) == ["d1", "d0", "d2"], "older days too, not just today")
        #expect(b.openTasks(in: "p").map(\.id) == ["o0", "o1"])
        _ = b.apply(Event(ts: day(0), kind: .taskUndo, id: "d1"))
        #expect(b.completedTasks(in: "p").map(\.id) == ["d0", "d2"], "unticked goes back to the open list")
        #expect(b.openTasks(in: "p").map(\.id) == ["d1", "o0", "o1"], "in creation order")
    }

    @Test func completedTiesInTheSameSecondKeepAStableOrder() {
        var b = Board()
        _ = b.apply(Event(ts: day(0), kind: .projectAdd, id: "p", name: "P"))
        for i in 0..<30 {
            _ = b.apply(Event(ts: day(0), kind: .taskAdd, id: "t\(i)", project: "p", title: "t\(i)"))
            _ = b.apply(Event(ts: day(0), kind: .taskDone, id: "t\(i)"))  // all in the same second
        }
        #expect(b.completedTasks(in: "p").map(\.id) == (0..<30).reversed().map { "t\($0)" }, "newest added first")
    }

    @Test func openCountSkipsSubtasksAndArchivedProjects() {
        var b = board(doneDaysAgo: [3, 0, 1], open: 2)
        _ = b.apply(Event(ts: day(0), kind: .taskAdd, id: "sub", project: "p", title: "sub", parent: "o0"))
        #expect(b.openCount == 2, "a subtask isn't an open main task")
        _ = b.apply(Event(ts: day(0), kind: .projectArchive, id: "p"))
        #expect(b.openCount == 0)
    }
}
