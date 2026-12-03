import Foundation

/// Numbers for the Insights page. Like BoardStats, they come from tasks as they are now: a task that
/// was unticked or deleted no longer counts.
extension Board {
    /// Completions in the last `days` days, by weekday: index 0 is Sunday, as in `Calendar`'s weekday - 1.
    public func completionsPerWeekday(days: Int, endingOn today: Date, calendar: Calendar) -> [Int] {
        var counts = Array(repeating: 0, count: 7)
        for done in completions(days: days, endingOn: today, calendar: calendar) {
            counts[calendar.component(.weekday, from: done) - 1] += 1
        }
        return counts
    }

    /// Completions in the last `days` days, by hour of the day (0-23).
    public func completionsPerHour(days: Int, endingOn today: Date, calendar: Calendar) -> [Int] {
        var counts = Array(repeating: 0, count: 24)
        for done in completions(days: days, endingOn: today, calendar: calendar) {
            counts[calendar.component(.hour, from: done)] += 1
        }
        return counts
    }

    /// Main tasks in active projects created in the last `days` days, and how many of them are done.
    public func createdAndDone(days: Int, endingOn today: Date, calendar: Calendar) -> DayCount {
        guard let first = Self.firstDay(days: days, endingOn: today, calendar: calendar) else {
            return DayCount(done: 0, total: 0)
        }
        let active = Set(activeProjects.map(\.id))
        var count = DayCount(done: 0, total: 0)
        for task in tasks.values where task.parentID == nil && active.contains(task.projectID) && task.createdAt >= first {
            count.total += 1
            if task.isDone { count.done += 1 }
        }
        return count
    }

    /// Open main tasks in active projects that have waited longest, oldest first.
    public func oldestOpenTasks(limit: Int) -> [TaskItem] {
        let active = Set(activeProjects.map(\.id))
        return tasks.values
            .filter { $0.parentID == nil && $0.completedAt == nil && active.contains($0.projectID) }
            .sorted { ($0.createdAt, $0.seq) < ($1.createdAt, $1.seq) }
            .prefix(limit).map { $0 }
    }

    /// Open priority main tasks in active projects.
    public var flaggedOpenCount: Int {
        let active = Set(activeProjects.map(\.id))
        return tasks.values.filter {
            $0.parentID == nil && $0.completedAt == nil && $0.flagged && active.contains($0.projectID)
        }.count
    }

    /// One project's main tasks, all time: `done` of `total`.
    public func totals(in projectID: String) -> DayCount {
        var count = DayCount(done: 0, total: 0)
        for task in tasks.values where task.parentID == nil && task.projectID == projectID {
            count.total += 1
            if task.isDone { count.done += 1 }
        }
        return count
    }

    /// A stable position for each project, oldest first, including archived ones, so a project keeps
    /// its colour when others are archived.
    public func colorIndex(of projectID: String) -> Int {
        projects.values.sorted { $0.seq < $1.seq }.firstIndex { $0.id == projectID } ?? 0
    }

    private func completions(days: Int, endingOn today: Date, calendar: Calendar) -> [Date] {
        guard let first = Self.firstDay(days: days, endingOn: today, calendar: calendar) else { return [] }
        return tasks.values.compactMap(\.completedAt).filter { $0 >= first }
    }

    private static func firstDay(days: Int, endingOn today: Date, calendar: Calendar) -> Date? {
        calendar.date(byAdding: .day, value: -(days - 1), to: calendar.startOfDay(for: today))
    }
}
