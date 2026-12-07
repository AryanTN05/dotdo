import DotdoCore
import SwiftUI

/// The Insights tab, in dots: this week against last, key numbers, a 20-week activity grid, the best
/// weekday and hour, open work by project, and the tasks that have waited longest.
struct InsightsPage: View {
    @EnvironmentObject var store: Store
    /// Opens a project: a tab in the Mac drop-down, a pushed screen on iPhone.
    let openProject: (String) -> Void
    /// Weeks in the activity grid: 20 fit the Mac drop-down, fewer fit a narrow iPhone.
    var calendarWeeks = 20

    var body: some View {
        let board = store.board
        let calendar = Calendar.autoupdatingCurrent
        let now = Date()
        let days = board.completionsPerDay(days: 30, endingOn: now, calendar: calendar)
        let fortnight = board.completionsPerDay(days: 14, endingOn: now, calendar: calendar)
        let created = board.createdAndDone(days: 30, endingOn: now, calendar: calendar)
        let best = days.max() ?? 0
        VStack(alignment: .leading, spacing: 16) {
            WeekHero(
                thisWeek: fortnight.suffix(7).reduce(0, +), lastWeek: fortnight.prefix(7).reduce(0, +), last14: fortnight,
                streak: board.streak(endingOn: now, calendar: calendar)
            )
            .docMarker("hero")

            Grid(horizontalSpacing: 8, verticalSpacing: 8) {
                GridRow {
                    StatTile(
                        label: "Completion rate",
                        value: created.total == 0 ? "–" : "\(Int((Double(created.done) / Double(created.total) * 100).rounded()))%",
                        detail: "\(created.done) of \(created.total) new, 30 days")
                    StatTile(
                        label: "Per day", value: String(format: "%.1f", Double(days.reduce(0, +)) / 30),
                        detail: "30-day average")
                }
                GridRow {
                    StatTile(
                        label: "Best day", value: "\(best)",
                        detail: best == 0 ? "No completions yet" : Self.bestDay(days, now: now, calendar: calendar))
                    StatTile(label: "Priority open", value: "\(board.flaggedOpenCount)", detail: "\(board.openCount) open in all")
                }
            }
            .docMarker("rates")

            Block(title: "Activity", trailing: "Last \(calendarWeeks) weeks") {
                Card { ActivityGrid(board: board, now: now, calendar: calendar, weeks: calendarWeeks) }
            }
            .docMarker("calendar")

            HStack(alignment: .top, spacing: 8) {
                Block(title: "By weekday") {
                    Card(padding: 10) { WeekdayDots(counts: board.completionsPerWeekday(days: 56, endingOn: now, calendar: calendar), calendar: calendar) }
                }
                Block(title: "By hour") {
                    Card(padding: 10) { HourDots(counts: board.completionsPerHour(days: 30, endingOn: now, calendar: calendar)) }
                }
            }
            .docMarker("rhythm")

            Block(title: "Open by project") {
                Card { ProjectBreakdown(openProject: openProject) }
            }
            .docMarker("breakdown")

            let waiting = board.oldestOpenTasks(limit: 3)
            if !waiting.isEmpty {
                Block(title: "Waiting longest") {
                    VStack(spacing: 0) {
                        ForEach(waiting) { WaitingRow(task: $0, now: now, openProject: openProject) }
                    }
                }
                .docMarker("waiting")
            }
        }
    }

    /// "TUE 1 DEC": the most recent day with the highest count.
    static func bestDay(_ days: [Int], now: Date, calendar: Calendar) -> String {
        guard let peak = days.max(), let index = days.lastIndex(of: peak),
            let date = calendar.date(byAdding: .day, value: index - (days.count - 1), to: now)
        else { return "" }
        return Format.dayLabel(date)
    }
}

/// The card at the top: tasks done this week, the change from last week, the streak, and the last
/// 14 days as dots.
struct WeekHero: View {
    let thisWeek: Int
    let lastWeek: Int
    let last14: [Int]
    let streak: Int

    var body: some View {
        Card(padding: 14) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    MonoLabel(text: "This week", size: 9, color: Ink.dim)
                    Spacer()
                    MonoLabel(text: streak == 1 ? "1-day streak" : "\(streak)-day streak", size: 9, color: Ink.ink)
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .overlay(Capsule().strokeBorder(Ink.muted, lineWidth: 1))
                }
                HStack(alignment: .bottom, spacing: 16) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("\(thisWeek)").font(Typeface.doto(44))
                        MonoLabel(text: thisWeek == 1 ? "Task done" : "Tasks done", size: 10, color: Ink.muted)
                        MonoLabel(text: change, size: 9, color: Ink.dim)
                    }
                    Spacer(minLength: 0)
                    DotColumns(counts: last14, rows: 7, dot: 4, gap: 2.5, highlight: last14.count - 1)
                        .frame(width: 128)
                }
            }
        }
    }

    private var change: String {
        if lastWeek == 0 { return thisWeek == 0 ? "No activity yet" : "New this week" }
        let percent = Int((Double(thisWeek - lastWeek) / Double(lastWeek) * 100).rounded())
        if percent == 0 { return "Same as last week" }
        return "\(percent > 0 ? "+" : "-")\(abs(percent))% vs last week"
    }
}

/// A big number with a small label and a detail line.
struct StatTile: View {
    let label: String
    let value: String
    var detail: String? = nil

    var body: some View {
        Card(padding: 10) {
            VStack(alignment: .leading, spacing: 3) {
                MonoLabel(text: label, size: 8, color: Ink.dim)
                Text(value).font(Typeface.doto(24))
                if let detail { MonoLabel(text: detail, size: 8, color: Ink.dim).lineLimit(1) }
            }
        }
    }
}

/// A contributions-style grid of dots: one column per week, one row per weekday, brighter for busier
/// days. The last column ends with today, which has a ring.
struct ActivityGrid: View {
    let board: Board
    let now: Date
    let calendar: Calendar
    var weeks = 20
    static let dot: CGFloat = 8

    var body: some View {
        // Rows follow the user's first weekday.
        let todayRow = (calendar.component(.weekday, from: now) - calendar.firstWeekday + 7) % 7
        let shown = (weeks - 1) * 7 + todayRow + 1
        let counts = board.completionsPerDay(days: shown, endingOn: now, calendar: calendar)
        let peak = max(counts.max() ?? 0, 1)
        let symbols = calendar.veryShortWeekdaySymbols
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 0) {
                VStack(spacing: 4) {
                    ForEach(0..<7, id: \.self) { row in
                        Text(row % 2 == 1 ? symbols[(row + calendar.firstWeekday - 1) % 7] : "")
                            .font(Typeface.mono(8)).foregroundStyle(Ink.dim)
                            .frame(width: 12, height: Self.dot)
                    }
                }
                ForEach(0..<weeks, id: \.self) { column in
                    VStack(spacing: 4) {
                        ForEach(0..<7, id: \.self) { row in
                            let index = column * 7 + row
                            Circle()
                                .fill(index < shown ? Self.shade(counts[index], peak: peak) : .clear)
                                .overlay { if index == shown - 1 { Circle().strokeBorder(Ink.ink, lineWidth: 1).padding(-2.5) } }
                                .frame(width: Self.dot, height: Self.dot)
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            HStack(spacing: 4) {
                MonoLabel(text: "\(counts.reduce(0, +)) done · \(counts.filter { $0 > 0 }.count) active days", size: 8, color: Ink.dim)
                Spacer()
                MonoLabel(text: "Less", size: 8, color: Ink.dim)
                ForEach(0..<5, id: \.self) { level in Circle().fill(Self.level(level)).frame(width: 6, height: 6) }
                MonoLabel(text: "More", size: 8, color: Ink.dim)
            }
        }
    }

    static func shade(_ count: Int, peak: Int) -> Color {
        count == 0 ? level(0) : level(min(4, Int((Double(count) / Double(peak) * 4).rounded(.up))))
    }

    /// Five greys, from an unlit dot to full ink.
    static func level(_ level: Int) -> Color {
        [Ink.faint, Color(white: 0.42), Color(white: 0.6), Color(white: 0.8), Ink.ink][level]
    }
}

/// Completions per weekday over eight weeks; the best day is lit in full ink and named.
struct WeekdayDots: View {
    let counts: [Int]
    let calendar: Calendar

    var body: some View {
        let order = (0..<7).map { ($0 + calendar.firstWeekday - 1) % 7 }
        let ordered = order.map { counts[$0] }
        let peak = counts.max() ?? 0
        let best = peak > 0 ? order.firstIndex(of: counts.firstIndex(of: peak)!) : nil
        VStack(alignment: .leading, spacing: 8) {
            DotColumns(
                counts: ordered, rows: 6, dot: 4, gap: 2.5, highlight: best,
                labels: order.map { calendar.veryShortWeekdaySymbols[$0] })
            MonoLabel(text: best.map { "Best: \(calendar.shortWeekdaySymbols[order[$0]])" } ?? "No data yet", size: 8, color: Ink.dim)
                .lineLimit(1)
        }
    }
}

/// Completions per hour of the day over 30 days; the busiest hour is lit in full ink and named.
struct HourDots: View {
    let counts: [Int]

    var body: some View {
        let peak = counts.max() ?? 0
        let best = peak > 0 ? counts.firstIndex(of: peak) : nil
        VStack(alignment: .leading, spacing: 8) {
            DotColumns(
                counts: counts, rows: 6, dot: 2.5, gap: 2.5, highlight: best,
                labels: (0..<24).map { [0, 6, 12, 18].contains($0) ? "\($0)" : "" })
            MonoLabel(text: best.map { String(format: "Peak: %02d:00", $0) } ?? "No data yet", size: 8, color: Ink.dim)
                .lineLimit(1)
        }
    }
}

/// Each project's open tasks and how much of it is done, all time, as a bar of dots. Click opens it.
struct ProjectBreakdown: View {
    @EnvironmentObject var store: Store
    let openProject: (String) -> Void

    var body: some View {
        let board = store.board
        let rows = board.activeProjects.map { project in
            (project: project, open: board.openTasks(in: project.id).count, totals: board.totals(in: project.id))
        }
        if rows.isEmpty {
            EmptyState(text: "Add a project to see it here")
        } else {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(rows, id: \.project.id) { row in
                    Button { openProject(row.project.id) } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(row.project.name.uppercased())
                                    .font(Typeface.mono(11, weight: 600)).tracking(1).lineLimit(1)
                                Spacer(minLength: 8)
                                MonoLabel(
                                    text: "\(row.open) open · "
                                        + (row.totals.total == 0 ? "–" : "\(Int((Double(row.totals.done) / Double(row.totals.total) * 100).rounded()))% done"),
                                    size: 9)
                            }
                            DotBar(done: row.totals.done, total: row.totals.total, dots: 40)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

/// An open task that has waited a while: a bar if it is priority, its title and its age (bold from a
/// week on). Click opens the project.
private struct WaitingRow: View {
    let task: TaskItem
    let now: Date
    let openProject: (String) -> Void
    @State private var hovering = false

    var body: some View {
        let age = Calendar.autoupdatingCurrent.dateComponents([.day], from: task.createdAt, to: now).day ?? 0
        Button { openProject(task.projectID) } label: {
            HStack(spacing: 8) {
                RoundedRectangle(cornerRadius: 1.5).fill(task.flagged ? Ink.ink : .clear).frame(width: 3, height: 14)
                Text(task.title).font(Typeface.sans(12, weight: task.flagged ? 600 : 400)).lineLimit(1)
                Spacer(minLength: 6)
                Text((age == 0 ? "today" : age == 1 ? "1 day" : "\(age) days").uppercased())
                    .font(Typeface.mono(9, weight: age >= 7 ? 700 : 500)).tracking(1)
                    .foregroundStyle(age >= 7 ? Ink.ink : Ink.muted)
            }
            .padding(.horizontal, 4)
            .frame(height: 28)
            .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(hovering ? Ink.hover : .clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }
}
