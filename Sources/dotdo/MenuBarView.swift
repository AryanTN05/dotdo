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
/// projects, stats, 30-day dot chart) or one project (its tasks, subtasks and a Completed section).
/// Long lists scroll inside a fixed height, so the view has a natural height the controller measures.
struct MenuBarView: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var ui: WidgetController
    let tab: MenuTab
    /// Nil: the page at its natural height. Set: the page scrolls inside this height.
    var bodyHeight: CGFloat? = nil

    static let width: CGFloat = 360
    static let inset: CGFloat = 14

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            MenuTabs(tab: tab).padding(.horizontal, 10).padding(.bottom, 8)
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
        .padding(.top, 10)
        .padding(.bottom, 14)
        .frame(width: Self.width)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Ink.bg)
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Ink.hairline, lineWidth: 1))
        )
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
        Measurer.shared.size(of: view.environmentObject(store).environmentObject(ui).environment(\.colorScheme, .dark))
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
        .padding(.top, 12)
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
    @Environment(\.docMode) private var docMode
    let tab: MenuTab

    var body: some View {
        var shown = store.board.activeProjects
        if case .project(let id) = tab, !shown.contains(where: { $0.id == id }), let current = store.board.projects[id] {
            shown.append(current)  // a project opened from elsewhere still gets its tab
        }
        return HStack(spacing: 4) {
            // Every project is a tab; the row scrolls sideways when they don't fit, and keeps the open one in view.
            ScrollViewReader { proxy in
                ScrollViewOrRow(docMode: docMode) {
                    HStack(spacing: 4) {
                        TabButton(title: "Overview", selected: tab == .overview) { ui.select(.overview) }
                            .id(Self.overviewID)
                        ForEach(shown) { project in
                            TabButton(title: project.name, selected: tab == .project(project.id)) { ui.select(.project(project.id)) }
                                .id(project.id)
                        }
                    }
                }
                // A soft edge on the right says there is more to scroll to.
                .mask(
                    LinearGradient(
                        stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.92), .init(color: .clear, location: 1)],
                        startPoint: .leading, endPoint: .trailing)
                )
                .onChange(of: tab) { _, new in reveal(new, with: proxy, animated: true) }
                .onAppear { reveal(tab, with: proxy, animated: false) }
            }
            SettingsButton()
        }
    }

    private static let overviewID = "overview-tab"

    private func reveal(_ tab: MenuTab, with proxy: ScrollViewProxy, animated: Bool) {
        let id: String
        switch tab {
        case .overview: id = Self.overviewID
        case .project(let project): id = project
        case .insights: return  // Insights lives in the settings menu, not in the row
        }
        if animated { withAnimation(.easeOut(duration: 0.2)) { proxy.scrollTo(id, anchor: .center) } } else { proxy.scrollTo(id, anchor: .center) }
    }
}

/// A sideways scroller; in the docs renderer, which can't draw a ScrollView, just the row clipped to the width.
private struct ScrollViewOrRow<Content: View>: View {
    let docMode: Bool
    @ViewBuilder let content: Content

    var body: some View {
        if docMode {
            content.fixedSize(horizontal: true, vertical: false).frame(maxWidth: .infinity, alignment: .leading).clipped()
        } else {
            ScrollView(.horizontal, showsIndicators: false) { content }
        }
    }
}

struct TabButton: View {
    let title: String
    let selected: Bool
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Text(title.uppercased())
                .font(Typeface.mono(10, weight: 600)).tracking(1)
                .lineLimit(1).truncationMode(.tail)
                .foregroundStyle(selected ? Ink.bg : (hovering ? Ink.ink : Ink.muted))
                .padding(.horizontal, 10).padding(.vertical, 6)
                .frame(maxWidth: 140)
                .background(Capsule().fill(selected ? Ink.ink : (hovering ? Ink.hover : .clear)))
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }
}

/// One round button for everything that isn't a task: Insights, log, reload, about, quit.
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
            Button("Insights") { ui.select(.insights) }
            Divider()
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
        Image(systemName: "line.3.horizontal")
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(Ink.ink)
            .frame(width: 26, height: 26)
            .background(Circle().strokeBorder(Ink.hairline, lineWidth: 1))
            .contentShape(Circle())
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
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 4) {
                    MonoLabel(text: "Today", size: 9, color: Ink.dim)
                    Text(Format.dayLabel(store.dayStart)).font(Typeface.doto(22))
                }
                Spacer()
                Text("\(today.done)/\(today.total)").font(Typeface.doto(30))
            }
            ProblemSummary()
            // First thing under the date, with the cursor in it: open, type a name, Return.
            AddField(prompt: "New project", autofocus: true) { name in
                guard let id = store.addProject(name) else { return false }
                ui.select(.project(id))
                return true
            }
            .docMarker("newProject")

            if projects.isEmpty {
                MonoLabel(text: "No projects yet", size: 10, color: Ink.dim)
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(projects) { ProjectBar(project: $0).docMarker("projectBar", if: $0.id == projects.first?.id) }
                }
            }

            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 10) {
                GridRow {
                    Stat(label: "Done today", value: today.done)
                    Stat(label: "Open", value: board.openCount)
                    Stat(label: "Streak", value: board.streak(endingOn: now, calendar: calendar), unit: "d")
                }
                GridRow {
                    Stat(label: "7 days", value: days.suffix(7).reduce(0, +))
                    Stat(label: "30 days", value: days.reduce(0, +))
                    Stat(label: "Projects", value: projects.count)
                }
            }
            .docMarker("stats")

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    MonoLabel(text: "Done per day · 30 days", size: 9, color: Ink.dim)
                    Spacer()
                    MonoLabel(text: "max \(days.max() ?? 0)", size: 9, color: Ink.dim)
                }
                DotColumns(counts: days, rows: 8, dot: 4, gap: 2, highlight: days.count - 1).docMarker("chart")
            }
        }
    }
}

/// A project's name, today's count and a dotted progress bar. Click opens its tab.
struct ProjectBar: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var ui: WidgetController
    let project: Project

    var body: some View {
        let count = store.board.count(in: project.id, since: store.dayStart)
        Button {
            ui.select(.project(project.id))
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(project.name.uppercased())
                        .font(Typeface.mono(12, weight: 600)).tracking(1).lineLimit(1)
                    Spacer(minLength: 8)
                    MonoLabel(text: "\(count.done)/\(count.total) · \(count.total - count.done) left", size: 9)
                }
                DotBar(done: count.done, total: count.total)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button("Open") { ui.select(.project(project.id)) }
            Button("Archive") { store.archiveProject(project.id) }
            Divider()
            Button("Delete Project…") { ui.confirmDeleteProject(project.id) }
        }
    }
}

/// Inverted ERROR label when anything failed; click lists the problems.
struct ProblemSummary: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var ui: WidgetController

    var body: some View {
        if let first = store.problems.first {
            Button(action: ui.showProblems) {
                HStack(alignment: .top, spacing: 8) {
                    Text("ERROR").font(Typeface.mono(9, weight: 700)).tracking(1).foregroundStyle(Ink.bg)
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(RoundedRectangle(cornerRadius: 4).fill(Ink.ink)).padding(.top, 1)
                    Text("\(first)\(store.problems.count > 1 ? " (+\(store.problems.count - 1) more)" : ""). Click for details.")
                        .font(Typeface.mono(10)).foregroundStyle(Ink.ink).lineLimit(3)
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
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        MonoLabel(
                            text: "Project · since \(project.map { Format.shortDate($0.createdAt) } ?? "")",
                            size: 9, color: Ink.dim)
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
                    if ui.editingID == projectID {
                        RenameField(initial: project?.name ?? "", font: Typeface.mono(14)) { name in
                            if store.renameProject(projectID, to: name) { ui.editingID = nil }
                        }
                        .frame(height: 26)
                    } else {
                        Text((project?.name ?? "").uppercased()).font(Typeface.doto(22)).lineLimit(1)
                            .onTapGesture(count: 2) { ui.editingID = projectID }
                    }
                }
                Spacer(minLength: 8)
                Text("\(count.done)/\(count.total)").font(Typeface.doto(30))
            }
            DotBar(done: count.done, total: count.total)
            ProblemSummary()
            AddField(prompt: "Add task", autofocus: true) { title in store.addTask(title, to: projectID) != nil }
                .docMarker("addTask")
            if open.isEmpty {
                MonoLabel(text: completed.isEmpty ? "Nothing here yet" : "All done", size: 10, color: Ink.dim)
                    .frame(maxWidth: .infinity, minHeight: Metrics.taskRow, alignment: .leading)
            }
            TaskList(tasks: open)
            if !completed.isEmpty {
                CompletedToggle(count: completed.count).docMarker("completed")
                if ui.showCompleted { TaskList(tasks: completed) }
            }
        }
    }
}

/// The Completed section's header: a clear button with an arrow that turns when it opens.
struct CompletedToggle: View {
    @EnvironmentObject var ui: WidgetController
    let count: Int
    @State private var hovering = false

    var body: some View {
        Button {
            ui.showCompleted.toggle()
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .bold))
                    .rotationEffect(.degrees(ui.showCompleted ? 90 : 0))
                    .frame(width: 14)
                Text("COMPLETED").font(Typeface.mono(10, weight: 600)).tracking(1.2)
                Text("\(count)")
                    .font(Typeface.mono(10, weight: 600))
                    .foregroundStyle(Ink.bg)
                    .padding(.horizontal, 7).padding(.vertical, 2)
                    .background(Capsule().fill(Ink.muted))
                Spacer()
                MonoLabel(text: ui.showCompleted ? "Hide" : "Show", size: 9, color: Ink.dim)
            }
            .foregroundStyle(Ink.ink)
            .padding(.horizontal, 12)
            .frame(height: Metrics.completedToggle)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(hovering ? Ink.hover : Ink.surface)
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Ink.hairline, lineWidth: 1))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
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
