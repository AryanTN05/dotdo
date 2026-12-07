import AppKit
import Combine
import DotdoCore

/// dotdo in the menu bar: a dot-grid icon with today's done/total. Left-click drops the panel down
/// under the icon (click again to close); right-click shows the app menu.
@MainActor
final class MenuBarIcon: NSObject {
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let ui: WidgetController
    private var subscription: AnyCancellable?

    init(ui: WidgetController) {
        self.ui = ui
        super.init()
        guard let button = item.button else {
            NSLog("dotdo: the menu bar gave no button for the icon")
            return
        }
        button.image = Self.dotGrid()
        button.imagePosition = .imageLeading
        button.target = self
        button.action = #selector(clicked)
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        button.toolTip = "dotdo"
        updateTitle()
        subscription = ui.store.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.updateTitle() }
    }

    /// The icon's frame on screen, which the panel drops down from.
    var frameOnScreen: CGRect { item.button?.window?.frame ?? .zero }

    /// Opens the drop-down without a click on the icon: for when dotdo is opened again from Spotlight,
    /// Finder or Launchpad. macOS hides menu bar icons that don't fit (behind the notch, or with many
    /// icons), and then this is the only way in. Without a usable icon frame it drops from the top
    /// right of the main screen, where menu bar icons sit.
    func open() {
        guard ui.screen == .hidden else { return ui.takeKeyboardIfOpen() }
        var anchor = frameOnScreen
        let onScreen = NSScreen.screens.contains { $0.frame.intersects(anchor) }
        if anchor.isEmpty || !onScreen, let screen = NSScreen.main {
            let visible = screen.visibleFrame
            anchor = CGRect(x: visible.maxX - MenuBarView.width / 2 - 8, y: visible.maxY, width: 1, height: 1)
        }
        ui.toggle(below: anchor)
    }

    @objc private func clicked() {
        if NSApp.currentEvent?.type == .rightMouseUp {
            item.menu = ui.appMenu()  // shown for this click only, so a left click still toggles
            item.button?.performClick(nil)
            item.menu = nil
            return
        }
        ui.toggle(below: frameOnScreen)
    }

    private func updateTitle() {
        let store = ui.store
        let count = store.board.count(in: nil, since: store.dayStart)
        let warning = store.problems.isEmpty ? "" : " !"
        item.button?.attributedTitle = NSAttributedString(
            string: " \(count.done)/\(count.total)\(warning)",
            attributes: [.font: NSFont.monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)])
    }

    /// A 3×3 grid of dots, drawn as a template image so macOS tints it for light and dark menu bars.
    private static func dotGrid() -> NSImage {
        let image = NSImage(size: NSSize(width: 14, height: 14), flipped: false) { rect in
            NSColor.black.setFill()
            let dot: CGFloat = 3
            let step = (rect.width - dot) / 2
            for row in 0..<3 {
                for column in 0..<3 {
                    NSBezierPath(ovalIn: CGRect(x: CGFloat(column) * step, y: CGFloat(row) * step, width: dot, height: dot))
                        .fill()
                }
            }
            return true
        }
        image.isTemplate = true
        return image
    }
}