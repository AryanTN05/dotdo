import AppKit
import Combine
import DotdoCore
import SwiftUI

enum Screen: Equatable {
    case pill
    case projects
    case project(String)
}

/// Borderless, never activates the app, floats above other windows on every Space.
final class WidgetPanel: NSPanel {
    var onEscape: (() -> Void)?

    init() {
        super.init(
            contentRect: NSRect(origin: .zero, size: Metrics.pill),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered, defer: false)
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        isMovable = false  // only the pill moves, by our own drag handling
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

/// Owns the panel and which screen it shows: pill, project list, or one project's tasks.
@MainActor
final class WidgetController: ObservableObject {
    @Published private(set) var screen: Screen = .pill
    /// Row being renamed inline, if any.
    @Published var editingID: String?

    let store: Store
    let panel = WidgetPanel()
    let positionKey: String
    private var pillOrigin: CGPoint
    private var outsideClicks: Any?
    private var subscriptions = Set<AnyCancellable>()

    init(store: Store, positionKey: String) {
        self.store = store
        self.positionKey = positionKey
        if let saved = UserDefaults.standard.string(forKey: positionKey) {
            pillOrigin = NSPointFromString(saved)
        } else {
            let visible = NSScreen.main?.visibleFrame ?? CGRect(x: 0, y: 0, width: 1440, height: 900)
            pillOrigin = CGPoint(x: visible.maxX - Metrics.pill.width - 16, y: visible.maxY - Metrics.pill.height - 16)
        }

        let hosting = NSHostingView(rootView: RootView().environmentObject(store).environmentObject(self))
        hosting.sizingOptions = []  // the controller sets the frame; SwiftUI must not fight it
        panel.contentView = hosting
        panel.onEscape = { [weak self] in self?.escape() }

        // Rows added or removed change the expanded height.
        store.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.layout() }
            .store(in: &subscriptions)
    }

    func show() {
        layout()
        panel.orderFrontRegardless()
    }

    // MARK: - Navigation

    func expand() {
        guard screen == .pill else { return }
        screen = .projects
        layout()
        panel.makeKey()
        outsideClicks = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) {
            [weak self] _ in
            MainActor.assumeIsolated { self?.collapse() }
        }
    }

    func collapse() {
        guard screen != .pill else { return }
        screen = .pill
        editingID = nil
        if let outsideClicks { NSEvent.removeMonitor(outsideClicks) }
        outsideClicks = nil
        layout()
        releaseKeyboard()
    }

    /// Hands keyboard focus back to the app the user was in, keeping the pill on screen.
    private func releaseKeyboard() {
        guard panel.isKeyWindow else { return }
        panel.orderOut(nil)
        panel.orderFrontRegardless()
    }

    func open(_ projectID: String) {
        editingID = nil
        screen = .project(projectID)
        layout()
        panel.makeKey()  // so the add field can take typing straight away
    }

    func back() {
        editingID = nil
        screen = .projects
        layout()
    }

    func escape() {
        if editingID != nil {
            editingID = nil
            return
        }
        switch screen {
        case .project: back()
        case .projects: collapse()
        case .pill: break
        }
    }

    // MARK: - Position

    func pillMoved() {
        pillOrigin = panel.frame.origin
        layout()  // clamps it back on screen if dropped half off
        UserDefaults.standard.set(NSStringFromPoint(pillOrigin), forKey: positionKey)
        releaseKeyboard()  // a drag must not leave the pill holding the user's typing
    }

    func screensChanged() { layout() }

    func layout() {
        if case .project(let id) = screen, store.board.projects[id].map({ $0.archivedAt != nil }) ?? true {
            screen = .projects
        }
        let size = Metrics.size(for: screen, store: store)
        let pillRect = CGRect(origin: pillOrigin, size: Metrics.pill)
        let visible = screenContaining(pillRect)
        let frame: CGRect
        if screen == .pill {
            frame = PanelGeometry.clamp(pillRect, to: visible)
            pillOrigin = frame.origin
        } else {
            frame = PanelGeometry.expanded(from: pillRect, size: size, in: visible)
        }
        if panel.frame != frame { panel.setFrame(frame, display: true) }
    }

    private func screenContaining(_ rect: CGRect) -> CGRect {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let screen = NSScreen.screens.first { $0.frame.contains(center) } ?? NSScreen.main ?? NSScreen.screens.first
        return screen?.visibleFrame ?? CGRect(x: 0, y: 0, width: 1440, height: 900)
    }

    // MARK: - App menu (right-click)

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
