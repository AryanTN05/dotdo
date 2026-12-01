import DotdoCore
import SwiftUI

struct RootView: View {
    @EnvironmentObject var ui: WidgetController

    var body: some View {
        Group {
            switch ui.screen {
            case .hidden: EmptyView()
            case .menu(let tab): MenuBarView(tab: tab, bodyHeight: ui.bodyHeight)
            }
        }
        .environment(\.colorScheme, .dark)
        .tint(Ink.ink)  // white caret and focus, no system accent colour
    }
}

/// A main task: priority bar, tick circle, title (double-click or menu to rename), subtask progress,
/// and on hover: priority, add subtask, delete. Its subtasks sit indented underneath.
struct TaskRow: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var ui: WidgetController
    let task: TaskItem
    @State private var hovering = false
    @Environment(\.docShowActionsFor) private var docRow

    var body: some View {
        let subtasks = store.board.subtasks(of: task.id)
        let isDocRow = docRow == task.id
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                // Priority: a solid bar at the left edge.
                RoundedRectangle(cornerRadius: 1.5)
                    .fill(task.flagged ? Ink.ink : .clear)
                    .frame(width: 3, height: 18)
                    .docMarker("priority", at: .leading, if: isDocRow)
                CheckDot(done: task.isDone, hitSize: 24)
                    .onTapGesture { store.toggleTask(task.id) }
                    .docMarker("complete", at: .leading, if: isDocRow)
                if ui.editingID == task.id {
                    RenameField(initial: task.title, font: Typeface.sans(13)) { title in
                        if store.renameTask(task.id, to: title) { ui.editingID = nil }
                    }
                } else {
                    Text(task.title)
                        .font(Typeface.sans(13, weight: task.flagged ? 600 : 400))
                        .foregroundStyle(task.isDone ? Ink.dim : Ink.ink)
                        .lineLimit(1).truncationMode(.tail)
                        .help(task.title)
                        .onTapGesture(count: 2) { ui.editingID = task.id }
                }
                if !subtasks.isEmpty {
                    MonoLabel(text: "\(subtasks.filter(\.isDone).count)/\(subtasks.count)", size: 9, color: Ink.dim)
                }
                Spacer(minLength: 6)
                if (hovering || isDocRow) && ui.editingID != task.id {
                    HStack(spacing: 8) {  // same gap as before they were grouped
                        IconButton(symbol: task.flagged ? "exclamationmark.circle.fill" : "exclamationmark.circle",
                                   help: task.flagged ? "Remove priority" : "Mark as priority") { store.toggleFlag(task.id) }
                        if !task.isDone {
                            IconButton(symbol: "plus.circle", help: "Add a subtask") { ui.addingSubtaskTo = task.id }
                        }
                        IconButton(symbol: "trash", help: "Delete task and its subtasks") { store.deleteTask(task.id) }
                    }
                    .docMarker("hover", if: isDocRow)
                } else if let done = task.completedAt {
                    Text(OverviewPage.when(done, now: Date())).font(Typeface.mono(10)).foregroundStyle(Ink.dim)
                }
            }
            .frame(height: Metrics.taskRow)
            .contentShape(Rectangle())
            .onHover { hovering = $0 }
            .contextMenu {
                Button(task.flagged ? "Remove Priority" : "Mark as Priority") { store.toggleFlag(task.id) }
                if !task.isDone { Button("Add Subtask") { ui.addingSubtaskTo = task.id } }
                Button("Rename") { ui.editingID = task.id }
                Divider()
                Button("Delete") { store.deleteTask(task.id) }
            }

            VStack(spacing: 0) { ForEach(subtasks) { SubtaskRow(task: $0) } }
                .docMarker("subtasks", at: UnitPoint(x: 0.1, y: 0.5), if: isDocRow && !subtasks.isEmpty)
            if ui.addingSubtaskTo == task.id {
                SubtaskField(parentID: task.id)
            }
        }
        .animation(.easeOut(duration: 0.15), value: task.isDone)
    }
}

/// A subtask: indented, smaller, stays under its main task whether done or not.
struct SubtaskRow: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var ui: WidgetController
    let task: TaskItem
    @State private var hovering = false

    var body: some View {
        HStack(spacing: 8) {
            CheckDot(done: task.isDone, size: 12, hitSize: 20)
                .onTapGesture { store.toggleTask(task.id) }
            if ui.editingID == task.id {
                RenameField(initial: task.title, font: Typeface.sans(12)) { title in
                    if store.renameTask(task.id, to: title) { ui.editingID = nil }
                }
            } else {
                Text(task.title)
                    .font(Typeface.sans(12))
                    .foregroundStyle(task.isDone ? Ink.dim : Ink.muted)
                    .lineLimit(1).truncationMode(.tail)
                    .help(task.title)
                    .onTapGesture(count: 2) { ui.editingID = task.id }
            }
            Spacer(minLength: 6)
            if hovering && ui.editingID != task.id {
                IconButton(symbol: "trash", help: "Delete subtask") { store.deleteTask(task.id) }
            }
        }
        .padding(.leading, 39)  // under the main task's title
        .frame(height: Metrics.subtaskRow)
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
        .contextMenu {
            Button("Rename") { ui.editingID = task.id }
            Divider()
            Button("Delete") { store.deleteTask(task.id) }
        }
    }
}

/// The inline field a main task's "+" opens. Return adds and stays open for the next; Esc closes it.
struct SubtaskField: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var ui: WidgetController
    let parentID: String
    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "arrow.turn.down.right").font(.system(size: 10)).foregroundStyle(Ink.dim)
            ZStack(alignment: .leading) {
                if text.isEmpty { MonoLabel(text: "Subtask", size: 10, color: Ink.dim).allowsHitTesting(false) }
                TextField("", text: $text)
                    .textFieldStyle(.plain)
                    .font(Typeface.sans(12))
                    .focused($focused)
                    .onSubmit {
                        if store.addSubtask(text, to: parentID) != nil { text = "" }
                        focused = true
                    }
            }
        }
        .padding(.horizontal, 10)
        .frame(height: Metrics.subtaskRow)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Ink.muted, lineWidth: 1))
        .padding(.leading, 33)
        .padding(.bottom, 4)
        .onAppear { DispatchQueue.main.async { focused = true } }
    }
}

/// A small icon button for row actions.
struct IconButton: View {
    let symbol: String
    let help: String
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 12))
                .foregroundStyle(hovering ? Ink.ink : Ink.muted)
                .frame(width: 22, height: 22)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help(help)
    }
}
