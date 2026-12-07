import AppKit
import Combine
import DotdoCore
import SwiftUI

enum Screen: Equatable {
    /// Nothing on screen; only the menu bar icon shows.
    case hidden
    /// The drop-down under the menu bar icon.
    case menu(MenuTab)
}

/// Borderless, floats above other windows on every Space and over full-screen apps.
final class WidgetPanel: NSPanel {
    var onEscape: (() -> Void)?

    init() {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: MenuBarView.width, height: 100),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered, defer: false)
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        isMovable = false
        animationBehavior = .none
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    /// Esc is caught before any text field sees it (a text field would otherwise open autocomplete).
    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown, event.keyCode == 53, let onEscape {
            // An input method (Hindi, Japanese, ...) gets Esc first to cancel what it is composing.
            if let editor = firstResponder as? NSTextView, editor.hasMarkedText() {
                return super.sendEvent(event)
            }
            onEscape()
            return
        }
        super.sendEvent(event)
    }
}

/// Owns the drop-down panel: whether it shows, which tab, and where (under the menu bar icon).
@MainActor
final class WidgetController: ObservableObject {
    @Published private(set) var screen: Screen = .hidden
    /// Row being renamed inline, if any.
    @Published var editingID: String?
    /// Whether a project's Completed section is expanded. Collapsed by default.
    @Published var showCompleted = false
    /// The main task whose subtask field is open, if any.
    @Published var addingSubtaskTo: String?
    /// Main tasks whose subtasks are showing. Subtasks start folded under their task.
    @Published var expandedTasks: Set<String> = []
    /// What is typed in the open subtask field, so a click elsewhere can tell an empty one from a started one.
    var subtaskDraft = ""
    /// Set when the page is taller than the screen: the page body's scrollable height.
    @Published private(set) var bodyHeight: CGFloat?

    let store: Store
    let panel = WidgetPanel()
    private var outsideClicks: Any?
    private var insideClicks: Any?
    /// The menu bar icon's frame on screen, which the panel drops down from.
    private var icon: CGRect = .zero
    /// The app that had the keyboard before dotdo took it; it gets it back on close.
    private var previousApp: NSRunningApplication?
    private var subscriptions = Set<AnyCancellable>()

    init(store: Store) {
        self.store = store
        // One view for the app's life: rebuilding it on every open churned the allocator and kept growing.
        let hosting = NSHostingView(rootView: RootView().environmentObject(store).environmentObject(self))
        hosting.sizingOptions = []  // the controller sets the frame; SwiftUI must not fight it
        panel.contentView = hosting
        panel.onEscape = { [weak self] in self?.escape() }

        // Data changes (rows added or removed) and UI changes (Completed, a subtask field, a rename) both
        // change the height. One action often publishes several changes; measuring is the costly part,
        // so they are merged into one layout pass.
        store.objectWillChange.merge(with: objectWillChange)
            .debounce(for: .milliseconds(1), scheduler: RunLoop.main)
            .sink { [weak self] _ in self?.layout() }
            .store(in: &subscriptions)
    }

    // MARK: - Navigation

    /// The menu bar icon: opens the drop-down under `icon`, or closes it if it is open.
    func toggle(below icon: CGRect) {
        guard screen == .hidden else { return close() }
        store.syncIfChanged()  // show the iPhone's latest changes the moment it opens
        self.icon = icon
        screen = .menu(.overview)
        layout()
        takeKeyboard()
        outsideClicks = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) {
            [weak self] _ in
            MainActor.assumeIsolated { self?.outsideClick(at: NSEvent.mouseLocation) }
        }
        insideClicks = NSEvent.addLocalMonitorForEvents(matching: .leftMouseDown) { [weak self] event in
            MainActor.assumeIsolated { self?.insideClick(event) }
            return event
        }
    }

    /// Opens a main task's subtask field and unfolds its subtasks, so the new one is seen where it lands.
    func beginSubtask(for taskID: String) {
        expandedTasks.insert(taskID)
        subtaskDraft = ""
        addingSubtaskTo = taskID
    }

    /// A click inside the panel closes an empty subtask field, unless the click is in the field itself.
    /// (A SwiftUI field keeps the keyboard when a plain area is clicked, so focus alone can't tell.)
    private func insideClick(_ event: NSEvent) {
        guard addingSubtaskTo != nil, subtaskDraft.isEmpty, event.window === panel else { return }
        if let field = panel.firstResponder as? NSTextView,
            field.convert(field.bounds, to: nil).insetBy(dx: -6, dy: -6).contains(event.locationInWindow)
        {
            return
        }
        addingSubtaskTo = nil
    }

    /// Brings an open drop-down to the front with the keyboard.
    func takeKeyboardIfOpen() {
        guard screen != .hidden else { return }
        takeKeyboard()
    }

    /// A click that went to another app. A click on our own menu bar icon can arrive here too (the
    /// system draws menu bar items): closing on it let the icon's action reopen the drop-down at once,
    /// so a second click on the icon never closed it. The icon's own action handles those clicks.
    func outsideClick(at point: CGPoint) {
        if icon.insetBy(dx: -2, dy: -2).contains(point) { return }
        close()
    }

    /// A tab in the drop-down.
    func select(_ tab: MenuTab) {
        guard screen != .hidden else { return }
        editingID = nil
        addingSubtaskTo = nil
        screen = .menu(tab)
        layout()
        takeKeyboard()  // so a project's add field can take typing straight away
    }

    func close() {
        guard screen != .hidden else { return }
        screen = .hidden
        editingID = nil
        if let outsideClicks { NSEvent.removeMonitor(outsideClicks) }
        outsideClicks = nil
        if let insideClicks { NSEvent.removeMonitor(insideClicks) }
        insideClicks = nil
        addingSubtaskTo = nil
        layout()
        releaseKeyboard()
        // Closed is the usual state: hand the allocator's free pages back to macOS so they stop
        // counting against dotdo.
        DispatchQueue.main.async { malloc_zone_pressure_relief(nil, 0) }
    }

    func escape() {
        if editingID != nil || addingSubtaskTo != nil {
            editingID = nil
            addingSubtaskTo = nil
            return
        }
        switch screen {
        case .menu(.project), .menu(.insights): select(.overview)
        case .menu(.overview): close()
        case .hidden: break
        }
    }

    /// Makes the panel take typing. A non-activating panel opened from the menu bar icon is not given
    /// the keyboard by macOS, so typed text went to the app behind it; activating dotdo fixes that.
    /// The app the user was in is remembered and gets the keyboard back in `releaseKeyboard`.
    private func takeKeyboard() {
        if !NSApp.isActive {
            let front = NSWorkspace.shared.frontmostApplication
            previousApp = front?.processIdentifier == ProcessInfo.processInfo.processIdentifier ? nil : front
            NSApp.activate()
        }
        panel.makeKeyAndOrderFront(nil)
    }

    /// Hands keyboard focus back to the app the user was in.
    private func releaseKeyboard() {
        if let previousApp {
            NSApp.yieldActivation(to: previousApp)
            previousApp.activate(from: .current, options: [])
            self.previousApp = nil
        }
    }

    // MARK: - Position

    func screensChanged() { layout() }

    func layout() {
        guard case .menu(let tab) = screen else {
            panel.orderOut(nil)
            return
        }
        if case .project(let id) = tab, store.board.projects[id].map({ $0.archivedAt != nil }) ?? true {
            screen = .menu(.overview)
            return layout()
        }
        // Taller than the screen: cap it and let the page body scroll (tabs stay put).
        let visible = visibleFrame(containing: icon)
        let available = visible.height - 16
        var size = MenuBarView.fittingSize(tab: tab, bodyHeight: nil, store: store, ui: self)
        var body: CGFloat? = nil
        if size.height > available {
            let page = MenuBarView.pageHeight(tab: tab, store: store, ui: self)
            body = max(page - (size.height - available), 120)
            size.height = MenuBarView.fittingSize(tab: tab, bodyHeight: body, store: store, ui: self).height
        }
        if bodyHeight != body { bodyHeight = body }  // publishes; the next layout pass finds nothing to change
        let frame = PanelGeometry.below(icon, size: size, in: visible)
        if panel.frame != frame { panel.setFrame(frame, display: true) }
        if !panel.isVisible { panel.orderFrontRegardless() }
    }

    private func visibleFrame(containing rect: CGRect) -> CGRect {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let screen = NSScreen.screens.first { $0.frame.contains(center) } ?? NSScreen.main ?? NSScreen.screens.first
        return screen?.visibleFrame ?? CGRect(x: 0, y: 0, width: 1440, height: 900)
    }

    // MARK: - App menu

    func revealLog() {
        let url = store.log.url
        if FileManager.default.fileExists(atPath: url.path) {
            NSWorkspace.shared.activateFileViewerSelecting([url])
        } else {
            NSWorkspace.shared.open(url.deletingLastPathComponent())
        }
    }

    /// The red line's click: the full problem list, since save errors are not in the event log.
    func showProblems() {
        let alert = NSAlert()
        let n = store.problems.count
        alert.messageText = "dotdo: \(n) problem\(n == 1 ? "" : "s")"
        alert.informativeText = store.problems.joined(separator: "\n\n")
        alert.addButton(withTitle: "OK")
        alert.addButton(withTitle: "Reveal Log in Finder")
        alert.addButton(withTitle: "Reload Log")
        NSApp.activate()
        switch alert.runModal() {
        case .alertSecondButtonReturn: revealLog()
        case .alertThirdButtonReturn: store.reload()
        default: break
        }
    }

    /// Deleting a project removes all its tasks, so it asks first and says how many.
    func confirmDeleteProject(_ id: String) {
        guard let project = store.board.projects[id] else { return }
        let tasks = store.board.tasks.values.filter { $0.projectID == id }.count
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "Delete “\(project.name)”?"
        alert.informativeText =
            "Its \(tasks) task\(tasks == 1 ? "" : "s") go with it. dotdo can't undo this; the log file keeps the history."
        alert.addButton(withTitle: "Delete")
        alert.addButton(withTitle: "Cancel")
        alert.buttons[0].hasDestructiveAction = true
        NSApp.activate()
        if alert.runModal() == .alertFirstButtonReturn {
            store.deleteProject(id)
            if screen == .menu(.project(id)) { select(.overview) }
        }
    }

    func showAbout() {
        NSApp.activate()
        NSApp.orderFrontStandardAboutPanel(nil)
    }

    /// The menu bar icon's right-click menu.
    func appMenu() -> NSMenu {
        let menu = NSMenu()
        menu.addItem(ClosureMenuItem("Reveal Log in Finder") { [weak self] in self?.revealLog() })
        menu.addItem(ClosureMenuItem("Reload Log") { [weak self] in self?.store.reload() })
        menu.addItem(.separator())
        menu.addItem(ClosureMenuItem("Quit dotdo") { NSApp.terminate(nil) })
        return menu
    }
}

final class ClosureMenuItem: NSMenuItem {
    private let handler: () -> Void

    init(_ title: String, _ handler: @escaping () -> Void) {
        self.handler = handler
        super.init(title: title, action: #selector(run), keyEquivalent: "")
        target = self
    }

    required init(coder: NSCoder) { fatalError("not used") }

    @objc private func run() { handler() }
}
