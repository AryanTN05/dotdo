import DotdoCore
import SwiftUI

/// The Insights tab: this week against last, key rates, an activity calendar, the best weekday and
/// hour, open work by project, and the tasks that have waited longest.
struct InsightsPage: View {
    @EnvironmentObject var store: Store
    /// Opens a project: a tab in the Mac drop-down, a pushed screen on iPhone.
    let openProject: (String) -> Void
    /// Weeks in the activity calendar: 20 fit the Mac drop-down, fewer fit a narrow iPhone.
    var calendarWeeks = 20

    var body: some View {
        let board = store.board
        let calendar = Calendar.autoupdatingCurrent
        let now = Date()
        let days = board.completionsPerDay(days: 30, endingOn: now, calendar: calendar)
        let fortnight = board.completionsPerDay(days: 14, endingOn: now, calendar: calendar)
        let thisWeek = fortnight.suffix(7).reduce(0, +)
        let lastWeek = fortnight.prefix(7).reduce(0, +)
        let created = board.createdAndDone(days: 30, endingOn: now, calendar: calendar)
        let best = days.max() ?? 0
        VStack(alignment: .leading, spacing: 14) {
            WeekHero(
                thisWeek: thisWeek, lastWeek: lastWeek, last14: fortnight,
                streak: board.streak(endingOn: now, calendar: calendar)
            )
            .docMarker("hero")

            Grid(horizontalSpacing: 6, verticalSpacing: 6) {
                GridRow {
                    StatTile(
                        symbol: "chart.pie.fill", color: Brand.green,
                        value: created.total == 0 ? "–" : "\(Int((Double(created.done) / Double(created.total) * 100).rounded()))%",
                        label: "Completion rate", detail: "\(created.done) of \(created.total) new, 30 days")
                    StatTile(
                        symbol: "speedometer", color: Brand.projects[0],
                        value: String(format: "%.1f", Double(days.reduce(0, +)) / 30), label: "Per day",
                        detail: "30-day average")
                }
                GridRow {
                    StatTile(
                        symbol: "trophy.fill", color: Brand.projects[6], value: "\(best)", label: "Best day",
                        detail: best == 0 ? "No completions yet" : Self.bestDay(days, now: now, calendar: calendar))
                    StatTile(
                        symbol: "flag.fill", color: Ink.priority, value: "\(board.flaggedOpenCount)", label: "Priority open",
                        detail: "\(board.openCount) open in all")
                }
            }
            .docMarker("rates")

            Section(title: "Activity", trailing: "Last \(calendarWeeks) weeks") {
                ActivityCalendar(board: board, now: now, calendar: calendar, weeks: calendarWeeks)
            }
            .docMarker("calendar")

            HStack(alignment: .top, spacing: 10) {
                Section(title: "By weekday", trailing: nil) {
                    WeekdayBars(counts: board.completionsPerWeekday(days: 56, endingOn: now, calendar: calendar), calendar: calendar)
                }
                Section(title: "By hour", trailing: nil) {
                    HourBars(counts: board.completionsPerHour(days: 30, endingOn: now, calendar: calendar))
                }
            }
            .docMarker("rhythm")

            Section(title: "Open by project", trailing: nil) {
                ProjectBreakdown(openProject: openProject)
            }
            .docMarker("breakdown")

            let waiting = board.oldestOpenTasks(limit: 3)
            if !waiting.isEmpty {
                Section(title: "Waiting longest", trailing: nil) {
                    VStack(spacing: 0) {
                        ForEach(waiting) { WaitingRow(task: $0, now: now, openProject: openProject) }
                    }
                }
                .docMarker("waiting")
            }
        }
    }

    /// "Tue 1 Dec": the most recent day with the highest count.
    static func bestDay(_ days: [Int], now: Date, calendar: Calendar) -> String {
        guard let peak = days.max(), let index = days.lastIndex(of: peak),
            let date = calendar.date(byAdding: .day, value: index - (days.count - 1), to: now)
        else { return "" }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "EEE d MMM"
        return f.string(from: date)
    }
}

/// A titled block on the Insights page.
private struct Section<Content: View>: View {
    let title: String
    let trailing: String?
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            SectionHeader(title: title, trailing: trailing)
            content
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Ink.fill))
        }
    }
}

/// The gradient card at the top: tasks done this week, the change from last week, the streak, and
/// the last 14 days as small bars.
struct WeekHero: View {
    let thisWeek: Int
    let lastWeek: Int
    let last14: [Int]
    let streak: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text("This week").font(.system(size: 12, weight: .medium)).opacity(0.85)
                Spacer()
                Pill(text: streak == 1 ? "1-day streak" : "\(streak)-day streak", symbol: "flame.fill")
            }
            HStack(alignment: .bottom, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline, spacing: 5) {
                        Text("\(thisWeek)").font(.system(size: 32, weight: .bold, design: .rounded).monospacedDigit())
                        Text(thisWeek == 1 ? "task done" : "tasks done").font(.system(size: 13, weight: .medium)).opacity(0.85)
                    }
                    Pill(text: change, symbol: changeSymbol)
                }
                Spacer(minLength: 0)
                Sparkbars(counts: last14)
            }
        }
        .foregroundStyle(.white)
        .padding(14)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Brand.gradient)
                // The logo's dot, large and faint, as decoration.
                Circle().fill(Brand.dot.opacity(0.35)).frame(width: 120).blur(radius: 30).offset(x: 130, y: -40)
            }
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        )
    }

    private var change: String {
        if lastWeek == 0 { return thisWeek == 0 ? "No activity yet" : "New this week" }
        let percent = Int((Double(thisWeek - lastWeek) / Double(lastWeek) * 100).rounded())
        if percent == 0 { return "Same as last week" }
        return "\(abs(percent))% vs last week"
    }

    private var changeSymbol: String {
        if lastWeek == 0 || thisWeek == lastWeek { return "equal" }
        return thisWeek > lastWeek ? "arrow.up.right" : "arrow.down.right"
    }
}

private struct Pill: View {
    let text: String
    let symbol: String

    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: symbol).font(.system(size: 9, weight: .bold))
            Text(text).font(.system(size: 11, weight: .semibold))
        }
        .lineLimit(1)
        .fixedSize()
        .padding(.horizontal, 7).padding(.vertical, 3)
        .background(Capsule().fill(.white.opacity(0.2)))
    }
}

/// Small white bars for the hero card; today is solid.
private struct Sparkbars: View {
    let counts: [Int]

    var body: some View {
        let peak = max(counts.max() ?? 0, 1)
        HStack(alignment: .bottom, spacing: 3) {
            ForEach(Array(counts.enumerated()), id: \.offset) { index, count in
                RoundedRectangle(cornerRadius: 1.5)
                    .fill(.white.opacity(index == counts.count - 1 ? 1 : (count == 0 ? 0.25 : 0.6)))
                    .frame(width: 5, height: count == 0 ? 3 : max(5, CGFloat(count) / CGFloat(peak) * 46))
            }
        }
        .frame(height: 46, alignment: .bottom)
    }
}

/// A tile with a coloured symbol, a value, a label and a detail line.
struct StatTile: View {
    let symbol: String
    let color: Color
    let value: String
    let label: String
    var detail: String? = nil

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 22, height: 22)
                .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(color.gradient))
            VStack(alignment: .leading, spacing: 0) {
                Text(value).font(.system(size: 16, weight: .semibold, design: .rounded).monospacedDigit())
                Text(label).font(.system(size: 11, weight: .medium)).foregroundStyle(Ink.ink.opacity(0.8))
                if let detail { Caption(text: detail, size: 10, color: Ink.dim).lineLimit(1) }
            }
            Spacer(minLength: 0)
        }
        .padding(9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Ink.fill))
    }
}

/// A contributions-style calendar: one column per week, one row per weekday, darker for busier days.
struct ActivityCalendar: View {
    let board: Board
    let now: Date
    let calendar: Calendar
    var weeks = 20
    static let cell: CGFloat = 12
    static let gap: CGFloat = 3

    var body: some View {
        // Rows follow the user's first weekday; the last column ends with today.
        let todayRow = (calendar.component(.weekday, from: now) - calendar.firstWeekday + 7) % 7
        let shown = (weeks - 1) * 7 + todayRow + 1
        let counts = board.completionsPerDay(days: shown, endingOn: now, calendar: calendar)
        let peak = max(counts.max() ?? 0, 1)
        let symbols = calendar.veryShortWeekdaySymbols
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: Self.gap) {
                VStack(spacing: Self.gap) {
                    ForEach(0..<7, id: \.self) { row in
                        Text(row % 2 == 1 ? symbols[(row + calendar.firstWeekday - 1) % 7] : "")
                            .font(.system(size: 8, weight: .medium)).foregroundStyle(Ink.dim)
                            .frame(width: 10, height: Self.cell)
                    }
                }
                ForEach(0..<weeks, id: \.self) { column in
                    VStack(spacing: Self.gap) {
                        ForEach(0..<7, id: \.self) { row in
                            let index = column * 7 + row
                            RoundedRectangle(cornerRadius: 3, style: .continuous)
                                .fill(index < shown ? Self.shade(counts[index], peak: peak) : .clear)
                                .overlay {
                                    if index == shown - 1 {
                                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                                            .strokeBorder(Ink.ink.opacity(0.6), lineWidth: 1)
                                    }
                                }
                                .frame(width: Self.cell, height: Self.cell)
                        }
                    }
                }
            }
            HStack(spacing: 3) {
                Caption(text: "\(counts.reduce(0, +)) done · \(counts.filter { $0 > 0 }.count) active days", size: 10, color: Ink.dim)
                Spacer()
                Caption(text: "Less", size: 10, color: Ink.dim)
                ForEach([0, 1, 2, 3, 4], id: \.self) { level in
                    RoundedRectangle(cornerRadius: 2).fill(Self.level(level)).frame(width: 9, height: 9)
                }
                Caption(text: "More", size: 10, color: Ink.dim)
            }
        }
    }

    static func shade(_ count: Int, peak: Int) -> Color {
        count == 0 ? level(0) : level(min(4, Int((Double(count) / Double(peak) * 4).rounded(.up))))
    }

    static func level(_ level: Int) -> Color {
        [Ink.faint, Brand.accent.opacity(0.35), Brand.accent.opacity(0.55), Brand.accent.opacity(0.8), Brand.violet][level]
    }
}

/// Completions per weekday over eight weeks; the best day is highlighted and named.
struct WeekdayBars: View {
    let counts: [Int]
    let calendar: Calendar

    var body: some View {
        let order = (0..<7).map { ($0 + calendar.firstWeekday - 1) % 7 }
        let peak = max(counts.max() ?? 0, 1)
        let best = counts.max() ?? 0 > 0 ? counts.firstIndex(of: counts.max()!) : nil
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .bottom, spacing: 4) {
                ForEach(order, id: \.self) { day in
                    VStack(spacing: 3) {
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(day == best ? AnyShapeStyle(Brand.barGradient) : AnyShapeStyle(Brand.accent.opacity(counts[day] == 0 ? 0.12 : 0.35)))
                            .frame(height: counts[day] == 0 ? 3 : max(6, CGFloat(counts[day]) / CGFloat(peak) * 48))
                        Text(calendar.veryShortWeekdaySymbols[day])
                            .font(.system(size: 9, weight: day == best ? .bold : .medium))
                            .foregroundStyle(day == best ? Ink.ink : Ink.dim)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(height: 64, alignment: .bottom)
            Caption(text: best.map { "Best: \(calendar.weekdaySymbols[$0])s" } ?? "No data yet", size: 10, color: Ink.muted)
                .lineLimit(1)
        }
    }
}

/// Completions per hour of the day over 30 days; the busiest hour is highlighted and named.
struct HourBars: View {
    let counts: [Int]

    var body: some View {
        let peak = max(counts.max() ?? 0, 1)
        let best = counts.max() ?? 0 > 0 ? counts.firstIndex(of: counts.max()!) : nil
        VStack(alignment: .leading, spacing: 6) {
            VStack(spacing: 3) {
                HStack(alignment: .bottom, spacing: 1) {
                    ForEach(0..<24, id: \.self) { hour in
                        RoundedRectangle(cornerRadius: 1, style: .continuous)
                            .fill(hour == best ? AnyShapeStyle(Brand.barGradient) : AnyShapeStyle(Brand.dot.opacity(counts[hour] == 0 ? 0.15 : 0.6)))
                            .frame(maxWidth: .infinity)
                            .frame(height: counts[hour] == 0 ? 3 : max(6, CGFloat(counts[hour]) / CGFloat(peak) * 48))
                    }
                }
                .frame(height: 48, alignment: .bottom)
                HStack {
                    ForEach(["0", "6", "12", "18"], id: \.self) { label in
                        Text(label).font(.system(size: 9, weight: .medium)).foregroundStyle(Ink.dim)
                        if label != "18" { Spacer() }
                    }
                    Spacer()
                }
            }
            .frame(height: 64, alignment: .bottom)
            Caption(text: best.map { String(format: "Peak: %02d:00–%02d:00", $0, ($0 + 1) % 24) } ?? "No data yet", size: 10, color: Ink.muted)
                .lineLimit(1)
        }
    }
}

/// A donut of open tasks per project, with each project's all-time completion beside it.
struct ProjectBreakdown: View {
    @EnvironmentObject var store: Store
    let openProject: (String) -> Void

    var body: some View {
        let board = store.board
        let rows = board.activeProjects.map { project in
            (project: project, open: board.openTasks(in: project.id).count, totals: board.totals(in: project.id),
             color: Brand.project(project.id, in: board))
        }
        let open = rows.reduce(0) { $0 + $1.open }
        if rows.isEmpty {
            EmptyState(symbol: "folder.badge.plus", text: "Add a project to see it here")
        } else {
            HStack(alignment: .center, spacing: 14) {
                ZStack {
                    Circle().stroke(Ink.faint, lineWidth: 12)
                    ForEach(Array(segments(rows.map(\.open)).enumerated()), id: \.offset) { index, segment in
                        Circle().trim(from: segment.from, to: segment.to)
                            .stroke(rows[index].color, style: StrokeStyle(lineWidth: 12, lineCap: .butt))
                            .rotationEffect(.degrees(-90))
                    }
                    VStack(spacing: 0) {
                        Text("\(open)").font(.system(size: 18, weight: .bold, design: .rounded).monospacedDigit())
                        Caption(text: "open", size: 9, color: Ink.dim)
                    }
                }
                .frame(width: 78, height: 78)
                .padding(6)
                VStack(alignment: .leading, spacing: 5) {
                    ForEach(rows, id: \.project.id) { row in
                        Button { openProject(row.project.id) } label: {
                            HStack(spacing: 6) {
                                Circle().fill(row.color).frame(width: 8, height: 8)
                                Text(row.project.name).font(.system(size: 12, weight: .medium)).lineLimit(1)
                                Spacer(minLength: 4)
                                Caption(text: "\(row.open) open", size: 11).monospacedDigit()
                                Caption(
                                    text: row.totals.total == 0 ? "–" : "\(Int((Double(row.totals.done) / Double(row.totals.total) * 100).rounded()))%",
                                    size: 11, color: row.color
                                )
                                .monospacedDigit()
                                .frame(width: 34, alignment: .trailing)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                    Caption(text: "% of each project's tasks done, all time", size: 9, color: Ink.dim)
                }
            }
        }
    }

    /// Start and end fractions of each slice, with a small gap between slices.
    private func segments(_ values: [Int]) -> [(from: CGFloat, to: CGFloat)] {
        let total = CGFloat(values.reduce(0, +))
        guard total > 0 else { return values.map { _ in (0, 0) } }
        let gap: CGFloat = values.filter { $0 > 0 }.count > 1 ? 0.008 : 0
        var start: CGFloat = 0
        return values.map { value in
            let end = start + CGFloat(value) / total
            defer { start = end }
            return value == 0 ? (start, start) : (start + gap / 2, end - gap / 2)
        }
    }
}

/// An open task that has waited a while: its project's colour, title and age. Click opens the project.
private struct WaitingRow: View {
    @EnvironmentObject var store: Store
    let task: TaskItem
    let now: Date
    let openProject: (String) -> Void
    @State private var hovering = false

    var body: some View {
        let age = Calendar.autoupdatingCurrent.dateComponents([.day], from: task.createdAt, to: now).day ?? 0
        Button { openProject(task.projectID) } label: {
            HStack(spacing: 8) {
                Circle().fill(Brand.project(task.projectID, in: store.board)).frame(width: 8, height: 8)
                Text(task.title).font(.system(size: 12)).lineLimit(1)
                if task.flagged { Image(systemName: "flag.fill").font(.system(size: 9)).foregroundStyle(Ink.priority) }
                Spacer(minLength: 6)
                Text(age == 0 ? "today" : age == 1 ? "1 day" : "\(age) days")
                    .font(.system(size: 11, weight: .medium).monospacedDigit())
                    .foregroundStyle(age >= 7 ? Ink.priority : Ink.muted)
            }
            .padding(.horizontal, 4)
            .frame(height: 24)
            .background(RoundedRectangle(cornerRadius: 5).fill(hovering ? Ink.hover : .clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }
}

/// A large symbol in a soft brand circle with a line of text, for empty lists.
struct EmptyState: View {
    let symbol: String
    let text: String

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.system(size: 22, weight: .medium))
                .foregroundStyle(Brand.gradient)
                .frame(width: 48, height: 48)
                .background(Circle().fill(Brand.accent.opacity(0.12)))
            Caption(text: text, size: 12, color: Ink.muted)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
    }
}
