import Foundation

/// Numbers for the menu bar's overview. They come from tasks that are done now, so a task that was
/// unticked or deleted no longer counts (the log still has its history).
extension Board {
    /// Tasks completed on each of the `days` days ending with `today`'s day, oldest first.
    public func completionsPerDay(days: Int, endingOn today: Date, calendar: Calendar) -> [Int] {
        let lastDay = calendar.startOfDay(for: today)
        guard let firstDay = calendar.date(byAdding: .day, value: -(days - 1), to: lastDay) else { return [] }
        var counts = Array(repeating: 0, count: days)
        for task in tasks.values {
            guard let done = task.completedAt, done >= firstDay else { continue }
            let index = calendar.dateComponents([.day], from: firstDay, to: calendar.startOfDay(for: done)).day ?? -1
            if counts.indices.contains(index) { counts[index] += 1 }
        }
        return counts
    }

    /// Days in a row with at least one completion, ending today (or yesterday, if nothing is done yet today).
    public func streak(endingOn today: Date, calendar: Calendar) -> Int {
        let counts = completionsPerDay(days: 366, endingOn: today, calendar: calendar)
        var index = counts.count - 1
        if counts[index] == 0 { index -= 1 }  // today isn't over yet
        var streak = 0
        while index >= 0, counts[index] > 0 {
            streak += 1
            index -= 1
        }
        return streak
    }

    /// Every completed main task in one project, newest first: the Completed section.
    public func completedTasks(in projectID: String) -> [TaskItem] {
        // Times are whole seconds, so ties are common; the newer task wins, or rows reshuffle on redraw.
        tasks.values.filter { $0.projectID == projectID && $0.parentID == nil && $0.completedAt != nil }
            .sorted { ($0.completedAt!, $0.seq) > ($1.completedAt!, $1.seq) }
    }

    /// Open main tasks in one project: priority first, then creation order.
    public func openTasks(in projectID: String) -> [TaskItem] {
        tasks.values.filter { $0.projectID == projectID && $0.parentID == nil && $0.completedAt == nil }
            .sorted { ($0.flagged ? 0 : 1, $0.seq) < ($1.flagged ? 0 : 1, $1.seq) }
    }

    /// A main task's subtasks, open and done, in creation order (they stay under their task).
    public func subtasks(of taskID: String) -> [TaskItem] {
        tasks.values.filter { $0.parentID == taskID }.sorted { $0.seq < $1.seq }
    }

    /// Open main tasks across active projects.
    public var openCount: Int {
        let active = Set(activeProjects.map(\.id))
        return tasks.values.filter { $0.parentID == nil && $0.completedAt == nil && active.contains($0.projectID) }.count
    }
}
