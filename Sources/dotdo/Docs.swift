import AppKit
import DotdoCore
import SwiftUI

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
            // History for the charts: busier lately, at different hours of the day.
            let history = [130, 121, 118, 104, 99, 92, 90, 84, 77, 75, 70, 63, 61, 56, 49, 47, 44, 42, 37, 35, 33,
                           28, 27, 21, 20, 18, 18, 15, 14, 12, 12, 12, 9, 8, 7, 6, 6, 4, 3, 3, 3, 1, 1]
            for (i, daysAgo) in history.enumerated() {
                clock = now.addingTimeInterval(-Double(daysAgo) * 86_400 - Double((i * 5) % 9) * 3_600)
                if let t = store.addTask("Earlier work", to: [falcon, home][i % 2]) { store.toggleTask(t) }
            }
            clock = now.addingTimeInterval(-9 * 86_400)
            store.addTask("Renew passport", to: home)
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
                        (2, "tabs", "Tabs", "Overview, Insights, then a tab for each of your first projects, in their colours."),
                        (3, "settings", "Settings ⚙", "Reveal Log in Finder, Reload Log, About, Quit."),
                        (4, "newProject", "New project", "Type a name, press Return or Add. Its tab opens."),
                        (5, "projectBar", "A project", "Today's progress. Click to open it; right-click to archive or delete."),
                        (6, "stats", "Stats", "Done today, open tasks, streak, last 7 and 30 days."),
                        (7, "chart", "30 days", "One bar per day: tasks completed. Today is the amber bar."),
                        (8, "insightsLink", "Insights", "Charts and trends on their own tab."),
                    ],
                    legendTop: 40
                ), store: store, ui: ui, name: "overview")

            save(
                DocPage(
                    panel: MenuBarView(tab: .insights),
                    right: [
                        (1, "hero", "This week", "Tasks done, the change from last week, your streak and the last 14 days."),
                        (2, "rates", "Key numbers", "Completion rate, daily average, best day and open priority tasks."),
                        (3, "calendar", "Activity", "Twenty weeks, one square per day. Darker means more done; today has an outline."),
                        (4, "rhythm", "Rhythm", "Your best weekday and peak hour, from the last 8 weeks and 30 days."),
                        (5, "breakdown", "By project", "Open tasks per project, in its colour, and how much of each is done. Click to open."),
                        (6, "waiting", "Waiting longest", "The oldest open tasks; orange after a week. Click to open the project."),
                    ],
                    legendTop: 60
                ), store: store, ui: ui, name: "insights")

            ui.showCompleted = true
            save(
                DocPage(
                    panel: MenuBarView(tab: .project(duplex)),
                    left: [
                        (4, "complete", "Complete", "Click the circle. The task moves to Completed."),
                        (6, "subtasks", "Subtasks", "One level under a task, with their own circles and a 1/2 count."),
                    ],
                    right: [
                        (1, "projectMenu", "Project menu ⋯", "Rename, Archive, or Delete Project (asks first, then removes its tasks)."),
                        (2, "addTask", "Add task", "Type and press Return or Add; the cursor stays for the next one."),
                        (3, "priority", "Priority", "The orange flag. Priority tasks stay at the top."),
                        (5, "hover", "Hover a task", "Flag priority · + add a subtask · trash delete (with its subtasks)."),
                        (7, "completed", "Completed", "Click to show or hide every completed task, newest first."),
                    ],
                    legendTop: 110,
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
        static var accent: Color { Color(red: 0.84, green: 0.1, blue: 0.13) }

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
            .background(Color(white: 0.09))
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
                            .font(.system(size: 12, weight: .bold)).foregroundStyle(.white)
                            .frame(width: 24, height: 24)
                            .background(Circle().fill(Self.accent))
                            // Right-hand notes: the arrow leaves from the badge, towards the panel.
                            .transformAnchorPreference(key: DocAnchors.self, value: .bounds) { value, anchor in
                                if side == .leading { value[.legend(note.id)] = DocAnchor(bounds: anchor, point: .leading) }
                            }
                        VStack(alignment: .leading, spacing: 3) {
                            Text(note.title).font(.system(size: 14, weight: .semibold)).foregroundStyle(Ink.ink)
                            Text(note.text).font(.system(size: 12)).foregroundStyle(Ink.muted)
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
                Image(systemName: "wifi").font(.system(size: 13)).foregroundStyle(.white)
                Image(systemName: "battery.75percent").font(.system(size: 15)).foregroundStyle(.white)
                HStack(spacing: 5) {
                    Image(nsImage: MenuBarGlyph.image()).renderingMode(.template).foregroundStyle(.white)
                    Text("\(count.done)/\(count.total)").font(.system(size: 13).monospacedDigit())
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 6).padding(.vertical, 2)
                .background(RoundedRectangle(cornerRadius: 5).fill(Color.white.opacity(0.2)))
                .docMarker("icon", at: .bottom)
                Text("Wed 2 Dec  14:30").font(.system(size: 13)).foregroundStyle(.white)
            }
            .padding(.horizontal, 12)
            .frame(width: MenuBarView.width + 120, height: 26)
            .background(RoundedRectangle(cornerRadius: 6).fill(Color(white: 0.16)))
        }
    }
#endif
