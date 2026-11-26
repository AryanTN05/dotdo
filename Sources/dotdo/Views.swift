import DotdoCore
import SwiftUI

struct RootView: View {
    @EnvironmentObject var ui: WidgetController

    var body: some View {
        Group {
            switch ui.screen {
            case .pill: PillView()
            case .projects: ProjectsScreen()
            case .project(let id): TasksScreen(projectID: id)
            }
        }
        .environment(\.colorScheme, .dark)
        .tint(Ink.ink)  // white caret and focus, no system accent colour
    }
}

// MARK: - Pill

struct PillView: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var ui: WidgetController

    var body: some View {
        let count = store.board.count(in: nil, since: store.dayStart)
        HStack(spacing: 8) {
            if !store.problems.isEmpty {
                Circle().fill(Ink.alert).frame(width: 6, height: 6)
            }
            if count.total == 0 {
                MonoLabel(text: "Nothing today", size: 10, color: Ink.dim)
            } else {
                DotRow(count: count, maxDots: 8)
            }
            Spacer(minLength: 6)
            Text("\(count.done)/\(count.total)").font(Typeface.doto()).foregroundStyle(Ink.ink).fixedSize()
        }
        .padding(.horizontal, 16)
        .frame(width: Metrics.pill.width, height: Metrics.pill.height)
        .background(Capsule().fill(Ink.bg).overlay(Capsule().strokeBorder(Ink.hairline, lineWidth: 1)))
        .overlay(ClickDragArea(onClick: ui.expand, onDragEnd: ui.pillMoved, menu: ui.appMenu))
    }
}

// MARK: - Shared chrome

/// Black rounded card: header, dotted rule, optional problem line, rows, add field.
struct Card<Header: View, Rows: View>: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var ui: WidgetController
    let header: Header
    let rows: Rows
    let addPrompt: String
    let autofocusAdd: Bool
    /// Scrolled into view when it changes, so a task added below the fold is seen.
    var newest: String? = nil
    let onAdd: (String) -> Bool

    var body: some View {
        VStack(spacing: 0) {
            header.frame(height: Metrics.header)
            DotDivider()
            if !store.problems.isEmpty { ProblemLine() }
            ScrollViewReader { proxy in
                ScrollView { rows }
                    .scrollIndicators(.never)
                    .onChange(of: newest) { _, id in
                        if let id { proxy.scrollTo(id, anchor: .bottom) }
                    }
            }
            .frame(maxHeight: .infinity, alignment: .top)
            AddField(prompt: addPrompt, autofocus: autofocusAdd, onSubmit: onAdd)
        }
        .padding(Metrics.pad)
        .frame(width: Metrics.width, height: Metrics.size(for: ui.screen, store: store).height)
        .background(
            RoundedRectangle(cornerRadius: Metrics.corner, style: .continuous).fill(Ink.bg)
                .overlay(
                    RoundedRectangle(cornerRadius: Metrics.corner, style: .continuous)
                        .strokeBorder(Ink.hairline, lineWidth: 1))
        )
    }
}

/// Red, shown while anything has failed. Click opens the log; hover lists the problems.
struct ProblemLine: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var ui: WidgetController

    var body: some View {
        let n = store.problems.count
        Button(action: ui.showProblems) {
            HStack(spacing: 8) {
                Circle().fill(Ink.alert).frame(width: 6, height: 6)
                MonoLabel(text: "\(n) problem\(n == 1 ? "" : "s") · see log", size: 10, color: Ink.alert)
                Spacer()
            }
        }
        .buttonStyle(.plain)
        .frame(height: Metrics.banner)
        .help(store.problems.joined(separator: "\n"))
    }
}

struct AppMenuItems: View {
    @EnvironmentObject var ui: WidgetController
    @EnvironmentObject var store: Store

    var body: some View {
        Button("Reveal Log in Finder") { ui.revealLog() }
        Button("Reload Log") { store.reload() }
        Divider()
        Button("Quit dotdo") { NSApp.terminate(nil) }
    }
}

private let dayFormat: DateFormatter = {
    let f = DateFormatter()
    f.locale = Locale(identifier: "en_US_POSIX")
    f.dateFormat = "EEE d MMM"
    return f
}()

private let timeFormat: DateFormatter = {
    let f = DateFormatter()
    f.locale = Locale(identifier: "en_US_POSIX")
    f.dateFormat = "HH:mm"
    return f
}()

// MARK: - Projects

struct ProjectsScreen: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var ui: WidgetController

    var body: some View {
        let projects = store.board.activeProjects
        let total = store.board.count(in: nil, since: store.dayStart)
        Card(
            header: HStack {
                Text(dayFormat.string(from: store.dayStart).uppercased()).font(Typeface.doto())
                Spacer()
                Text("\(total.done)/\(total.total)").font(Typeface.doto())
            }
            .foregroundStyle(Ink.ink)
            .contentShape(Rectangle())
            .onTapGesture { ui.collapse() }
            .contextMenu { AppMenuItems() },
            rows: VStack(spacing: 0) {
                if projects.isEmpty {
                    MonoLabel(text: "No projects yet", color: Ink.dim)
                        .frame(maxWidth: .infinity, minHeight: Metrics.projectRow, alignment: .leading)
                }
                ForEach(projects) { ProjectRow(project: $0) }
            },
            addPrompt: "New project",
            autofocusAdd: projects.isEmpty,
            onAdd: { name in
                guard let id = store.addProject(name) else { return false }
                ui.open(id)
                return true
            })
    }
}

struct ProjectRow: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var ui: WidgetController
    let project: Project
    @State private var hovering = false

    var body: some View {
        let count = store.board.count(in: project.id, since: store.dayStart)
        HStack(spacing: 10) {
            if ui.editingID == project.id {
                RenameField(initial: project.name, font: Typeface.mono(12)) { name in
                    if store.renameProject(project.id, to: name) { ui.editingID = nil }
                }
            } else {
                Text(project.name.uppercased())
                    .font(Typeface.mono(12, weight: 600)).tracking(1.1)
                    .foregroundStyle(Ink.ink).lineLimit(1).truncationMode(.tail)
                    .help(project.name)
            }
            Spacer(minLength: 8)
            DotRow(count: count, maxDots: 8, size: 5)
            Text("\(count.done)/\(count.total)")
                .font(Typeface.mono(11)).foregroundStyle(Ink.muted)
                .frame(width: 38, alignment: .trailing)
        }
        .padding(.horizontal, 8)
        .frame(height: Metrics.projectRow)
        .background(RoundedRectangle(cornerRadius: 8).fill(hovering ? Ink.hover : .clear))
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
        .onTapGesture { if ui.editingID != project.id { ui.open(project.id) } }
        .contextMenu {
            Button("Rename") { ui.editingID = project.id }
            Button("Archive") { store.archiveProject(project.id) }
        }
    }
}

// MARK: - Tasks

struct TasksScreen: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var ui: WidgetController
    let projectID: String

    var body: some View {
        let tasks = store.board.visibleTasks(in: projectID, since: store.dayStart)
        let count = store.board.count(in: projectID, since: store.dayStart)
        let name = store.board.projects[projectID]?.name ?? ""
        Card(
            header: HStack(spacing: 10) {
                Text("←").font(Typeface.mono(15)).foregroundStyle(Ink.muted).frame(width: 28)
                Text(name.uppercased()).font(Typeface.doto()).lineLimit(1).truncationMode(.tail)
                Spacer(minLength: 8)
                Text("\(count.done)/\(count.total)").font(Typeface.doto())
            }
            .foregroundStyle(Ink.ink)
            .contentShape(Rectangle())
            .onTapGesture { ui.back() }
            .contextMenu { AppMenuItems() },
            rows: VStack(spacing: 0) {
                if tasks.isEmpty {
                    MonoLabel(text: "Nothing here yet", color: Ink.dim)
                        .padding(.leading, 38)
                        .frame(maxWidth: .infinity, minHeight: Metrics.taskRow, alignment: .leading)
                }
                ForEach(tasks) { TaskRow(task: $0).id($0.id) }
            },
            addPrompt: "Add task",
            autofocusAdd: true,
            newest: tasks.last?.id,
            onAdd: { title in store.addTask(title, to: projectID) != nil })
    }
}

struct TaskRow: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var ui: WidgetController
    let task: TaskItem

    var body: some View {
        HStack(spacing: 10) {
            CheckDot(done: task.isDone)
                .onTapGesture { store.toggleTask(task.id) }
            if ui.editingID == task.id {
                RenameField(initial: task.title, font: Typeface.sans(13)) { title in
                    if store.renameTask(task.id, to: title) { ui.editingID = nil }
                }
            } else {
                Text(task.title)
                    .font(Typeface.sans(13))
                    .foregroundStyle(task.isDone ? Ink.dim : Ink.ink)
                    .lineLimit(1).truncationMode(.tail)
                    .help(task.title)
            }
            Spacer(minLength: 8)
            if let done = task.completedAt {
                Text(timeFormat.string(from: done)).font(Typeface.mono(11)).foregroundStyle(Ink.dim)
            }
        }
        .frame(height: Metrics.taskRow)
        .animation(.easeOut(duration: 0.15), value: task.isDone)
        .contextMenu {
            Button("Rename") { ui.editingID = task.id }
            Button("Delete") { store.deleteTask(task.id) }
        }
    }
}
