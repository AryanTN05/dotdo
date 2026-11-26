import AppKit
import DotdoCore
import SwiftUI

/// One dot per task: filled when done. Above `maxDots` the row shows the same ratio in `maxDots` dots.
struct DotRow: View {
    let count: DayCount
    let maxDots: Int
    var size: CGFloat = 5

    var body: some View {
        let shown = min(count.total, maxDots)
        let filled =
            count.total <= maxDots
            ? count.done : Int((Double(count.done) / Double(count.total) * Double(maxDots)).rounded(.down))
        HStack(spacing: size * 0.8) {
            ForEach(0..<shown, id: \.self) { i in
                Circle().fill(i < filled ? Ink.ink : Ink.faint).frame(width: size, height: size)
            }
        }
    }
}

/// A dotted rule, the dot-matrix stand-in for a divider line.
struct DotDivider: View {
    var body: some View {
        Canvas { context, size in
            var x: CGFloat = 0
            while x < size.width {
                context.fill(
                    Path(ellipseIn: CGRect(x: x, y: size.height / 2 - 0.75, width: 1.5, height: 1.5)),
                    with: .color(Ink.faint))
                x += 5
            }
        }
        .frame(height: Metrics.divider)
    }
}

/// Ring when open, ring with a dot inside when done. The hit area is larger than the drawing.
struct CheckDot: View {
    let done: Bool

    var body: some View {
        ZStack {
            Circle().strokeBorder(done ? Ink.ink : Ink.muted, lineWidth: 1.5)
            if done { Circle().fill(Ink.ink).padding(4) }
        }
        .frame(width: 16, height: 16)
        .frame(width: 28, height: 28)
        .contentShape(Rectangle())
    }
}

/// Uppercase mono label with Nothing-style letter spacing.
struct MonoLabel: View {
    let text: String
    var size: CGFloat = 11
    var color: Color = Ink.muted

    var body: some View {
        Text(text.uppercased()).font(Typeface.mono(size)).tracking(1.1).foregroundStyle(color)
    }
}

/// "+ ADD TASK" style input. Return adds and keeps the cursor for the next one.
/// `onSubmit` returns whether it saved; on failure the typed text stays so nothing is lost.
struct AddField: View {
    let prompt: String
    var autofocus = false
    let onSubmit: (String) -> Bool
    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 10) {
            Text("+").font(Typeface.mono(14)).foregroundStyle(Ink.muted).frame(width: 28)
            ZStack(alignment: .leading) {
                if text.isEmpty { MonoLabel(text: prompt, color: Ink.dim).allowsHitTesting(false) }
                TextField("", text: $text)
                    .textFieldStyle(.plain)
                    .font(Typeface.sans(13))
                    .foregroundStyle(Ink.ink)
                    .focused($focused)
                    .onSubmit {
                        if onSubmit(text) { text = "" }
                        focused = true
                    }
            }
        }
        .frame(height: Metrics.add)
        .onAppear {
            if autofocus { DispatchQueue.main.async { focused = true } }
        }
    }
}

/// Inline rename. Return saves; Esc (handled by the panel) cancels.
struct RenameField: View {
    let initial: String
    let font: Font
    let onCommit: (String) -> Void
    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        TextField("", text: $text)
            .textFieldStyle(.plain)
            .font(font)
            .foregroundStyle(Ink.ink)
            .focused($focused)
            .onSubmit { onCommit(text) }
            .onAppear {
                text = initial
                DispatchQueue.main.async { focused = true }
            }
    }
}

/// Click opens, drag moves the window, right-click shows the app menu. AppKit-level so the
/// first click on the inactive panel counts and a drag never registers as a click.
struct ClickDragArea: NSViewRepresentable {
    let onClick: () -> Void
    let onDragEnd: () -> Void
    let menu: () -> NSMenu

    func makeNSView(context: Context) -> ClickDragView { ClickDragView() }

    func updateNSView(_ view: ClickDragView, context: Context) {
        view.onClick = onClick
        view.onDragEnd = onDragEnd
        view.makeMenu = menu
    }
}

final class ClickDragView: NSView {
    var onClick: (() -> Void)?
    var onDragEnd: (() -> Void)?
    var makeMenu: (() -> NSMenu)?
    private var startMouse: NSPoint?
    private var startOrigin = NSPoint.zero
    private var moved = false

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        guard let window else { return }
        startMouse = window.convertPoint(toScreen: event.locationInWindow)
        startOrigin = window.frame.origin
        moved = false
    }

    override func mouseDragged(with event: NSEvent) {
        guard let window, let start = startMouse else { return }
        let now = window.convertPoint(toScreen: event.locationInWindow)
        let dx = now.x - start.x
        let dy = now.y - start.y
        if !moved && hypot(dx, dy) < 3 { return }  // tiny jitter is still a click
        moved = true
        window.setFrameOrigin(NSPoint(x: startOrigin.x + dx, y: startOrigin.y + dy))
    }

    override func mouseUp(with event: NSEvent) {
        guard startMouse != nil else { return }
        startMouse = nil
        if moved { onDragEnd?() } else { onClick?() }
    }

    override func menu(for event: NSEvent) -> NSMenu? { makeMenu?() }
}
