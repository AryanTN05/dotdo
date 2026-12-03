import AppKit
import DotdoCore
import SwiftUI

/// Which page of the menu bar drop-down is showing.
enum MenuTab: Equatable {
    case overview
    case insights
    case project(String)
}

/// The drop-down under the menu bar icon: tabs with a settings button, then the overview (summary,
/// projects, stats, 30-day chart), Insights (analytics and charts) or one project (its tasks, subtasks and a Completed section).
/// Long lists scroll inside a fixed height, so the view has a natural height the controller measures.
struct MenuBarView: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var ui: WidgetController
    let tab: MenuTab
    /// Nil: the page at its natural height. Set: the page scrolls inside this height.
    var bodyHeight: CGFloat? = nil

    static let width: CGFloat = 380
    static let inset: CGFloat = 14

    @Environment(\.docMode) private var docMode

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            MenuTabs(tab: tab).padding(.horizontal, 8).padding(.bottom, 8)
                .docMarker("tabs", at: UnitPoint(x: 0.55, y: 0.5), if: tab == .overview)
            Hairline()
            if let bodyHeight {
                ScrollView { Page(tab: tab) }
                    .scrollIndicators(.automatic)
                    .frame(height: bodyHeight)
            } else {
                Page(tab: tab)
            }
        }
        .padding(.top, 8)
        .padding(.bottom, 12)
        .frame(width: Self.width)
        .background {
            // The live panel blurs what is behind it; the off-screen docs renderer can't, so it gets
            // the dark popover's colour.
            if docMode {
                RoundedRectangle(cornerRadius: Metrics.corner, style: .continuous)
                    .fill(Color(red: 0.17, green: 0.17, blue: 0.18))
            } else {
                PanelBackground()
            }
        }
        .overlay(
            RoundedRectangle(cornerRadius: Metrics.corner, style: .continuous)
                .strokeBorder(Ink.hairline, lineWidth: 0.5))
        .foregroundStyle(Ink.ink)
        .background(Shortcuts())
    }

    /// The view's size with the store's current data, for sizing the panel.
    @MainActor
    static func fittingSize(tab: MenuTab, bodyHeight: CGFloat?, store: Store, ui: WidgetController) -> CGSize {
        measure(MenuBarView(tab: tab, bodyHeight: bodyHeight), store: store, ui: ui)
    }

    /// The page body's natural height alone, to work out how much of it must scroll.
    @MainActor
    static func pageHeight(tab: MenuTab, store: Store, ui: WidgetController) -> CGFloat {
        measure(Page(tab: tab).frame(width: width), store: store, ui: ui).height
    }

    @MainActor
    private static func measure<V: View>(_ view: V, store: Store, ui: WidgetController) -> CGSize {
        Measurer.shared.size(of: view.environmentObject(store).environmentObject(ui))
    }
}

/// Measures views off screen with one reused hosting controller. A new NSHostingView per measurement
/// (up to three per change) left ~19 MB of freed-but-held allocator memory after a few uses.
@MainActor
final class Measurer {
    static let shared = Measurer()
    private let host = NSHostingController(rootView: AnyView(EmptyView()))

    func size<V: View>(of view: V) -> CGSize {
        host.rootView = AnyView(view)
        return host.sizeThatFits(in: CGSize(width: MenuBarView.width, height: .greatestFiniteMagnitude))
    }
}

/// The overview or a project, with the drop-down's side and top padding.
struct Page: View {
    @EnvironmentObject var ui: WidgetController
    let tab: MenuTab

    var body: some View {
        Group {
            switch tab {
            case .overview: OverviewPage()
            case .insights: InsightsPage(openProject: { ui.select(.project($0)) })
            case .project(let id): ProjectPage(projectID: id)
            }
        }
        .padding(.horizontal, MenuBarView.inset)
        .padding(.top, 10)
    }
}

/// ⌘R and ⌘Q while the drop-down has the keyboard (an accessory app has no menu bar of its own).
struct Shortcuts: View {
    @EnvironmentObject var store: Store

    var body: some View {
        ZStack {
            Button("Reload") { store.reload() }.keyboardShortcut("r", modifiers: .command)
            Button("Quit") { NSApp.terminate(nil) }.keyboardShortcut("q", modifiers: .command)
        }
        .opacity(0)
        .frame(width: 0, height: 0)
        .accessibilityHidden(true)
    }
}

// MARK: - Tabs and settings

struct MenuTabs: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var ui: WidgetController
    let tab: MenuTab

    var body: some View {
        let projects = store.board.activeProjects
        var shown = Array(projects.prefix(2))
        if case .project(let id) = tab, !shown.contains(where: { $0.id == id }), let current = store.board.projects[id] {
            shown.append(current)  // a project opened from the list gets its own tab
        }
        return HStack(spacing: 2) {
            TabButton(title: "Overview", symbol: "square.grid.2x2.fill", selected: tab == .overview) { ui.select(.overview) }
                .fixedSize()  // always readable; project tabs shrink instead
                .layoutPriority(1)
            TabButton(title: "Insights", symbol: "chart.bar.xaxis", selected: tab == .insights) { ui.select(.insights) }
                .fixedSize()
                .layoutPriority(1)
                .docMarker("insightsTab", at: .bottom, if: tab == .insights)
            ForEach(shown) { project in
                TabButton(
                    title: project.name, color: Brand.project(project.id, in: store.board),
                    selected: tab == .project(project.id)
                ) { ui.select(.project(project.id)) }
            }
            Spacer(minLength: 4)
            SettingsButton()
        }
    }
}

struct TabButton: View {
    let title: String
    var symbol: String? = nil
    /// A project's colour, shown as a dot before its name.
    var color: Color? = nil
    let selected: Bool
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if let symbol {
                    Image(systemName: symbol).font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(selected ? AnyShapeStyle(Brand.gradient) : AnyShapeStyle(Ink.muted))
                }
                if let color { Circle().fill(color).frame(width: 7, height: 7) }
                Text(title)
                    .font(.system(size: 12, weight: selected ? .semibold : .regular))
                    .lineLimit(1).truncationMode(.tail)
            }
            .foregroundStyle(selected || hovering ? Ink.ink : Ink.muted)
            .padding(.horizontal, 8).padding(.vertical, 4)
            .frame(maxWidth: 96)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(selected ? Ink.selected : (hovering ? Ink.hover : .clear)))
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }
}

/// One gear button for everything that isn't a task: log, reload, about, quit.
struct SettingsButton: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var ui: WidgetController
    @Environment(\.docMode) private var docMode

    var body: some View {
        if docMode {
            icon.docMarker("settings", at: .bottom)  // the docs renderer can't draw a live menu
        } else {
            menu
        }
    }

    private var menu: some View {
        Menu {
            Button("Reveal Log in Finder") { ui.revealLog() }
            Button("Reload Log    ⌘R") { store.reload() }
            Divider()
            Button("About dotdo") { ui.showAbout() }
            Button("Quit dotdo    ⌘Q") { NSApp.terminate(nil) }
        } label: {
            icon
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help("Settings")
    }

    private var icon: some View {
        Image(systemName: "gearshape")
            .font(.system(size: 13))
            .foregroundStyle(Ink.muted)
            .frame(width: 24, height: 24)
            .contentShape(Rectangle())
    }
}

// MARK: - Overview

struct OverviewPage: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var ui: WidgetController

    var body: some View {
        let board = store.board
        let calendar = Calendar.autoupdatingCurrent
        let now = Date()
        let today = board.count(in: nil, since: store.dayStart)
        let days = board.completionsPerDay(days: 30, endingOn: now, calendar: calendar)
        let projects = board.activeProjects
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 10) {
                LogoMark(size: 34)
                VStack(alignment: .leading, spacing: 1) {
                    Text(Format.greeting(now)).font(.system(size: 15, weight: .semibold))
                    Caption(text: "\(Format.dayTitle(store.dayStart)) · \(board.openCount) open", size: 12)
                }
                Spacer()
                ProgressRing(done: today.done, total: today.total, size: 34)
            }
            ProblemSummary()
            // First thing under the date, with the cursor in it: open, type a name, Return.
            AddField(prompt: "New project", autofocus: true) { name in
                guard let id = store.addProject(name) else { return false }
                ui.select(.project(id))
                return true
            }
            .docMarker("newProject")

            VStack(alignment: .leading, spacing: 4) {
                SectionHeader(title: "Projects")
                if projects.isEmpty {
                    EmptyState(symbol: "folder.badge.plus", text: "Name your first project above")
                } else {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(projects) { ProjectBar(project: $0).docMarker("projectBar", if: $0.id == projects.first?.id) }
                    }
                    .padding(.horizontal, -6)  // row highlights reach the page edge, text stays aligned
                }
            }

            SectionHeader(title: "Statistics")
            Grid(alignment: .leading, horizontalSpacing: 6, verticalSpacing: 6) {
                GridRow {
                    Stat(symbol: "checkmark.circle.fill", color: Brand.green, label: "Done today", value: today.done)
                    Stat(symbol: "tray.full.fill", color: Brand.projects[0], label: "Open", value: board.openCount)
                    Stat(
                        symbol: "flame.fill", color: Brand.projects[2], label: "Streak",
                        value: board.streak(endingOn: now, calendar: calendar), unit: "d")
                }
                GridRow {
                    Stat(symbol: "calendar", color: Brand.violet, label: "7 days", value: days.suffix(7).reduce(0, +))
                    Stat(symbol: "chart.bar.fill", color: Brand.indigo, label: "30 days", value: days.reduce(0, +))
                    Stat(symbol: "folder.fill", color: Brand.projects[5], label: "Projects", value: projects.count)
                }
            }
            .docMarker("stats")

            VStack(alignment: .leading, spacing: 6) {
                SectionHeader(title: "Completed per Day", trailing: "Last 30 days · max \(days.max() ?? 0)")
                BarChart(counts: days).docMarker("chart")
            }
            InsightsLink()
        }
    }

}

/// A project row: its name, today's count and a progress bar. Click opens its tab.
struct ProjectBar: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var ui: WidgetController
    let project: Project
    @State private var hovering = false

    var body: some View {
        let count = store.board.count(in: project.id, since: store.dayStart)
        let color = Brand.project(project.id, in: store.board)
        Button {
            ui.select(.project(project.id))
        } label: {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    Circle().fill(color).frame(width: 8, height: 8)
                    Text(project.name).font(.system(size: 13, weight: .medium)).lineLimit(1)
                    Spacer(minLength: 8)
                    Caption(text: "\(count.done) of \(count.total)", size: 11).monospacedDigit()
                    Image(systemName: "chevron.right").font(.system(size: 9, weight: .semibold)).foregroundStyle(Ink.dim)
                }
                ProgressBar(done: count.done, total: count.total, color: color)
            }
            .padding(.horizontal, 6).padding(.vertical, 6)
            .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(hovering ? Ink.hover : .clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .contextMenu {
            Button("Open") { ui.select(.project(project.id)) }
            Button("Archive") { store.archiveProject(project.id) }
            Divider()
            Button("Delete Project…") { ui.confirmDeleteProject(project.id) }
        }
    }
}

/// Red line when anything failed; click lists the problems.
struct ProblemSummary: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var ui: WidgetController

    var body: some View {
        if let first = store.problems.first {
            Button(action: ui.showProblems) {
                HStack(alignment: .top, spacing: 6) {
                    Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 11)).foregroundStyle(Ink.alert)
                    Text("\(first)\(store.problems.count > 1 ? " (+\(store.problems.count - 1) more)" : ""). Click for details.")
                        .font(.system(size: 11)).foregroundStyle(Ink.alert).lineLimit(3)
                        .multilineTextAlignment(.leading)
                }
            }
            .buttonStyle(.plain)
        }
    }
}

// MARK: - Project

struct ProjectPage: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var ui: WidgetController
    @Environment(\.docMode) private var docMode
    let projectID: String

    var body: some View {
        let project = store.board.projects[projectID]
        let open = store.board.openTasks(in: projectID)
        let completed = store.board.completedTasks(in: projectID)
        let count = store.board.count(in: projectID, since: store.dayStart)
        let color = Brand.project(projectID, in: store.board)
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 10) {
                Image(systemName: "folder.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 34, height: 34)
                    .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(color.gradient))
                VStack(alignment: .leading, spacing: 1) {
                    if ui.editingID == projectID {
                        RenameField(initial: project?.name ?? "", font: .system(size: 15, weight: .semibold)) { name in
                            if store.renameProject(projectID, to: name) { ui.editingID = nil }
                        }
                        .frame(height: 20)
                    } else {
                        Text(project?.name ?? "").font(.system(size: 15, weight: .semibold)).lineLimit(1)
                            .onTapGesture(count: 2) { ui.editingID = projectID }
                    }
                    HStack(spacing: 4) {
                        Caption(
                            text: "Since \(project.map { Format.shortDate($0.createdAt) } ?? "")", size: 12)
                        if docMode {  // the docs renderer can't draw a live menu
                            Image(systemName: "ellipsis.circle").font(.system(size: 12)).foregroundStyle(Ink.muted)
                                .docMarker("projectMenu")
                        } else {
                            Menu {
                                Button("Rename") { ui.editingID = projectID }
                                Button("Archive") { store.archiveProject(projectID) }
                                Divider()
                                Button("Delete Project…") { ui.confirmDeleteProject(projectID) }
                            } label: {
                                Image(systemName: "ellipsis.circle").font(.system(size: 12)).foregroundStyle(Ink.muted)
                            }
                            .menuStyle(.borderlessButton)
                            .menuIndicator(.hidden)
                            .fixedSize()
                            .help("Project options")
                        }
                    }
                }
                Spacer(minLength: 8)
                ProgressRing(done: count.done, total: count.total, size: 34, style: AnyShapeStyle(color))
            }
            ProblemSummary()
            AddField(prompt: "Add task", autofocus: true) { title in store.addTask(title, to: projectID) != nil }
                .docMarker("addTask")
            if open.isEmpty {
                if completed.isEmpty {
                    EmptyState(symbol: "checklist", text: "No tasks yet. Add one above.")
                } else {
                    EmptyState(symbol: "party.popper.fill", text: "All done. Nice work!")
                }
            }
            TaskList(tasks: open).padding(.horizontal, -4)
            if !completed.isEmpty {
                CompletedToggle(count: completed.count).docMarker("completed")
                if ui.showCompleted { TaskList(tasks: completed).padding(.horizontal, -4) }
            }
        }
    }
}

/// The Completed section's header: a disclosure chevron that turns when it opens, as in Finder.
struct CompletedToggle: View {
    @EnvironmentObject var ui: WidgetController
    let count: Int
    @State private var hovering = false

    var body: some View {
        Button {
            ui.showCompleted.toggle()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Ink.muted)
                    .rotationEffect(.degrees(ui.showCompleted ? 90 : 0))
                    .frame(width: 12)
                Text("Completed").font(.system(size: 12, weight: .semibold)).foregroundStyle(Ink.muted)
                Text("\(count)")
                    .font(.system(size: 11, weight: .medium).monospacedDigit())
                    .foregroundStyle(Ink.muted)
                    .padding(.horizontal, 6).padding(.vertical, 1)
                    .background(Capsule().fill(Ink.faint))
                Spacer()
                if hovering { Caption(text: ui.showCompleted ? "Hide" : "Show", size: 11, color: Ink.dim) }
            }
            .padding(.horizontal, 6)
            .frame(height: Metrics.completedToggle)
            .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(hovering ? Ink.hover : .clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .padding(.horizontal, -6)
    }
}

/// Task rows with their subtasks. No scrolling of its own: when the page is taller than the screen,
/// the whole page body scrolls as one (see MenuBarView.bodyHeight).
struct TaskList: View {
    let tasks: [TaskItem]

    var body: some View {
        VStack(spacing: 0) { ForEach(tasks) { TaskRow(task: $0) } }
    }
}

/// The overview's way into the Insights tab.
struct InsightsLink: View {
    @EnvironmentObject var ui: WidgetController
    @State private var hovering = false

    var body: some View {
        Button { ui.select(.insights) } label: {
            HStack(spacing: 8) {
                Image(systemName: "sparkles").font(.system(size: 12, weight: .semibold)).foregroundStyle(Brand.gradient)
                Text("See all insights").font(.system(size: 12, weight: .semibold))
                Caption(text: "calendar, best day, peak hour", size: 11, color: Ink.dim)
                Spacer()
                Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold)).foregroundStyle(Ink.dim)
            }
            .padding(.horizontal, 10)
            .frame(height: 32)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Brand.accent.opacity(hovering ? 0.18 : 0.1)))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .docMarker("insightsLink")
    }
}

struct Hairline: View {
    var body: some View { Rectangle().fill(Ink.hairline).frame(height: 1).padding(.horizontal, 10) }
}
