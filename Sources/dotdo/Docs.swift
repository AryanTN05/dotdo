import DotdoCore
import SwiftUI

// Hooks for the README screenshots (scripts/make-docs.sh). In normal use they do nothing: docMode is
// false and a marker only records where its view is.

private struct DocModeKey: EnvironmentKey { static let defaultValue = false }
private struct DocActionsKey: EnvironmentKey { static let defaultValue: String? = nil }

extension EnvironmentValues {
    /// Rendering for the docs: text fields and pop-up menus draw as static look-alikes, because the
    /// off-screen renderer can't draw AppKit-backed controls.
    var docMode: Bool {
        get { self[DocModeKey.self] }
        set { self[DocModeKey.self] = newValue }
    }

    /// The task whose hover icons are drawn in the docs (there is no mouse to hover).
    var docShowActionsFor: String? {
        get { self[DocActionsKey.self] }
        set { self[DocActionsKey.self] = newValue }
    }
}

/// Where a numbered callout's arrow ends, or where its legend entry sits.
struct DocAnchor {
    let bounds: Anchor<CGRect>
    let point: UnitPoint
}

enum DocAnchorID: Hashable {
    case target(String)
    case legend(String)
}

struct DocAnchors: PreferenceKey {
    static let defaultValue: [DocAnchorID: DocAnchor] = [:]
    static func reduce(value: inout [DocAnchorID: DocAnchor], nextValue: () -> [DocAnchorID: DocAnchor]) {
        value.merge(nextValue()) { $1 }
    }
}

extension View {
    /// Marks this view as the target of the README callout named `id`. Adds to markers inside it
    /// rather than replacing them (a marked tab bar still holds the marked settings button).
    func docMarker(_ id: String, at point: UnitPoint = .trailing, if active: Bool = true) -> some View {
        transformAnchorPreference(key: DocAnchors.self, value: .bounds) { value, anchor in
            if active { value[.target(id)] = DocAnchor(bounds: anchor, point: point) }
        }
    }
}

#if DEBUG
    /// Renders the README screenshots from sample data, then quits. Run by scripts/make-docs.sh.
    @MainActor
    enum DocsRenderer {
        static func run(home: URL, outDir: URL) {
            outDirURL = outDir
            do {
                try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
            } catch {
                fail("create \(outDir.path): \(error.localizedDescription)")
            }
            var clock = Date()
            let store = Store(log: EventLog(url: home.appendingPathComponent("events.jsonl")), now: { clock })
            let ui = WidgetController(store: store)
            let now = clock

            // Sample data: three projects, some history for the 30-day chart, a priority task with subtasks.
            guard let duplex = store.addProject("Duplex"), let falcon = store.addProject("Falcon"),
                let home = store.addProject("Home")
            else { return fail("seed projects") }
            for daysAgo in [21, 18, 18, 15, 12, 12, 12, 9, 8, 6, 6, 4, 3, 3, 3, 1, 1] {
                clock = now.addingTimeInterval(-Double(daysAgo) * 86_400)
                if let t = store.addTask("Earlier work", to: falcon) { store.toggleTask(t) }
            }
            clock = now.addingTimeInterval(-3_600)
            store.addTask("Review cold-start PR", to: falcon)
            store.addTask("Bench B200 kernels", to: falcon)
            store.addTask("Pay electricity bill", to: home)
            if let t = store.addTask("Update Duplex topic note", to: duplex) { store.toggleTask(t) }
            if let t = store.addTask("Fix VAD timeout on dev", to: duplex) { store.toggleTask(t) }
            clock = now
            store.addTask("Reply to review comments", to: duplex)
            guard let bench = store.addTask("Bench 8 users", to: duplex) else { return fail("seed tasks") }
            store.toggleFlag(bench)
            if let s = store.addSubtask("Warm up the GPU", to: bench) { store.toggleTask(s) }
            store.addSubtask("Run 8 users for 10 minutes", to: bench)

            save(
                DocPage(
                    panel: MenuBarView(tab: .overview),
                    right: [
                        (1, "icon", "Menu bar icon", "Click to open the drop-down; click again or press Esc to close. Shows today's done/total."),
                        (2, "tabs", "Tabs", "Overview, then one tab per project."),
                        (3, "settings", "Settings ≡", "Reveal Log in Finder, Reload Log, About, Quit."),
                        (4, "newProject", "New project", "Type a name, press Return or ADD. Its tab opens."),
                        (5, "projectBar", "A project", "Today's progress. Click to open it; right-click to archive or delete."),
                        (6, "stats", "Stats", "Done today, open tasks, streak, last 7 and 30 days."),
                        (7, "chart", "30 days", "One column of dots per day: tasks completed."),
                    ],
                    legendTop: 40
                ), store: store, ui: ui, name: "overview")

            ui.showCompleted = true
            save(
                DocPage(
                    panel: MenuBarView(tab: .project(duplex)),
                    left: [
                        (3, "priority", "Priority", "The bar and bold title. Priority tasks stay at the top."),
                        (4, "complete", "Complete", "Click the circle. The task moves to Completed."),
                        (6, "subtasks", "Subtasks", "One level under a task, with their own circles and a 1/2 count."),
                    ],
                    right: [
                        (1, "projectMenu", "Project menu ⋯", "Rename, Archive, or Delete Project (asks first, then removes its tasks)."),
                        (2, "addTask", "Add task", "Type and press Return or ADD; the cursor stays for the next one."),
                        (5, "hover", "Hover a task", "! priority · + add a subtask · trash delete (with its subtasks)."),
                        (7, "completed", "Completed", "Click to show or hide every completed task, newest first."),
                    ],
                    legendTop: 150,
                    showActionsFor: bench
                ), store: store, ui: ui, name: "project")
            exit(0)
        }

        private static func save<V: View>(_ page: V, store: Store, ui: WidgetController, name: String) {
            let renderer = ImageRenderer(
                content: page.environmentObject(store).environmentObject(ui).environment(\.colorScheme, .dark))
            renderer.scale = 2
            guard let image = renderer.cgImage,
                let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
            else { return fail("render \(name)") }
            do {
                try png.write(to: outDirURL.appendingPathComponent("\(name).png"))
                print("wrote \(name).png (\(image.width)x\(image.height))")
            } catch {
                fail("save \(name): \(error.localizedDescription)")
            }
        }

        nonisolated(unsafe) static var outDirURL = URL(fileURLWithPath: ".")

        private static func fail(_ what: String) {
            print("docs: failed to \(what)")
            exit(1)
        }
    }

    /// One README screenshot: a mock menu bar and the drop-down on the left, numbered notes on the
    /// right, and an arrow from each note to what it describes.
    struct DocPage<Panel: View>: View {
        /// `id` names the docMarker the arrow points at; `number` is what the reader sees.
        typealias Note = (number: Int, id: String, title: String, text: String)
        let panel: Panel
        /// Notes for things on the panel's left edge sit on the left, so no arrow crosses the panel.
        var left: [Note] = []
        let right: [Note]
        /// How far down the notes start, to keep arrows short for this page's layout.
        var legendTop: CGFloat = 40
        var showActionsFor: String? = nil
        static var accent: Color { Ink.alert }

        var body: some View {
            HStack(alignment: .top, spacing: 80) {
                if !left.isEmpty { legend(left, arrowFrom: .trailing) }
                VStack(alignment: .trailing, spacing: 8) {
                    MockMenuBar()
                    panel
                        .environment(\.docMode, true)
                        .environment(\.docShowActionsFor, showActionsFor)
                }
                legend(right, arrowFrom: .leading)
            }
            .padding(36)
            .background(Color(white: 0.13))
            .overlayPreferenceValue(DocAnchors.self) { anchors in
                GeometryReader { proxy in
                    ForEach(left + right, id: \.id) { note in
                        if let target = anchors[.target(note.id)], let legend = anchors[.legend(note.id)] {
                            Arrow(from: point(proxy[legend.bounds], legend.point), to: point(proxy[target.bounds], target.point))
                        }
                    }
                }
            }
        }

        private func legend(_ notes: [Note], arrowFrom side: UnitPoint) -> some View {
            VStack(alignment: .leading, spacing: 18) {
                ForEach(notes, id: \.id) { note in
                    HStack(alignment: .top, spacing: 12) {
                        Text("\(note.number)")
                            .font(Typeface.mono(12, weight: 700)).foregroundStyle(.white)
                            .frame(width: 24, height: 24)
                            .background(Circle().fill(Self.accent))
                            // Right-hand notes: the arrow leaves from the badge, towards the panel.
                            .transformAnchorPreference(key: DocAnchors.self, value: .bounds) { value, anchor in
                                if side == .leading { value[.legend(note.id)] = DocAnchor(bounds: anchor, point: .leading) }
                            }
                        VStack(alignment: .leading, spacing: 3) {
                            Text(note.title).font(Typeface.sans(14, weight: 600)).foregroundStyle(Ink.ink)
                            Text(note.text).font(Typeface.sans(12)).foregroundStyle(Ink.muted)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    // Left-hand notes: the arrow leaves from the end of the text, so it never crosses it.
                    .transformAnchorPreference(key: DocAnchors.self, value: .bounds) { value, anchor in
                        if side == .trailing { value[.legend(note.id)] = DocAnchor(bounds: anchor, point: .trailing) }
                    }
                }
            }
            .frame(width: 280)
            .padding(.top, legendTop)
        }

        private func point(_ rect: CGRect, _ unit: UnitPoint) -> CGPoint {
            CGPoint(x: rect.minX + rect.width * unit.x, y: rect.minY + rect.height * unit.y)
        }
    }

    /// A line with an arrowhead and a dot where it lands.
    struct Arrow: View {
        let from: CGPoint
        let to: CGPoint

        var body: some View {
            let angle = atan2(to.y - from.y, to.x - from.x)
            let head: CGFloat = 9
            ZStack {
                Path { p in
                    p.move(to: from)
                    p.addLine(to: to)
                }
                .stroke(DocPage<EmptyView>.accent, style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
                Path { p in
                    p.move(to: to)
                    p.addLine(to: CGPoint(x: to.x - head * cos(angle - 0.45), y: to.y - head * sin(angle - 0.45)))
                    p.addLine(to: CGPoint(x: to.x - head * cos(angle + 0.45), y: to.y - head * sin(angle + 0.45)))
                    p.closeSubpath()
                }
                .fill(DocPage<EmptyView>.accent)
            }
        }
    }

    /// A strip of menu bar with dotdo's icon and count, as it looks on the right of the real menu bar.
    struct MockMenuBar: View {
        @EnvironmentObject var store: Store

        var body: some View {
            let count = store.board.count(in: nil, since: store.dayStart)
            HStack(spacing: 14) {
                Spacer()
                Text("Wi-Fi  ·  Battery").font(.system(size: 11)).foregroundStyle(Ink.dim)
                HStack(spacing: 5) {
                    Grid(horizontalSpacing: 2.5, verticalSpacing: 2.5) {
                        ForEach(0..<3, id: \.self) { _ in
                            GridRow { ForEach(0..<3, id: \.self) { _ in Circle().fill(.white).frame(width: 3, height: 3) } }
                        }
                    }
                    Text("\(count.done)/\(count.total)").font(.system(size: 12, weight: .medium).monospacedDigit())
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 6).padding(.vertical, 2)
                .background(RoundedRectangle(cornerRadius: 5).fill(Color(white: 0.3)))
                .docMarker("icon", at: .bottom)
                Text("Wed 2 Dec  14:30").font(.system(size: 12)).foregroundStyle(.white)
            }
            .padding(.horizontal, 12)
            .frame(width: MenuBarView.width + 120, height: 26)
            .background(RoundedRectangle(cornerRadius: 6).fill(Color(white: 0.06)))
        }
    }
#endif
