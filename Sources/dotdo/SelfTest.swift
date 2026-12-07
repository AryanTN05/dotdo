#if DEBUG
    import AppKit
    import DotdoCore
    import SwiftUI

    /// Debug builds only. Drives the real menu bar drop-down with its icon and synthetic key events sent
    /// to its own window (no Accessibility permission needed), checks each result, exits 0 or 1.
    @MainActor
    final class SelfTest {
        private let ui: WidgetController
        private let icon: MenuBarIcon
        private let store: Store
        private let outDir: URL
        private var failures: [String] = []
        private var lines: [String] = []

        init(ui: WidgetController, icon: MenuBarIcon, store: Store, outDir: URL) {
            self.ui = ui
            self.icon = icon
            self.store = store
            self.outDir = outDir
        }

        func start() {
            Task { @MainActor in await self.run() }
        }

        private func run() async {
            do {
                try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
            } catch {
                check(false, "create \(outDir.path): \(error.localizedDescription)")
            }
            guard let duplex = store.addProject("Duplex"), let falcon = store.addProject("Falcon") else {
                check(false, "seed projects through the store")
                return finish()
            }
            store.addTask("Fix VAD timeout on dev", to: duplex)
            store.addTask("Bench 8-user concurrency", to: duplex)
            if let t = store.addTask("Update Duplex topic note", to: duplex) { store.toggleTask(t) }
            store.addTask("Review cold-start PR", to: falcon)
            await settle()
            check(ui.screen == .hidden && !ui.panel.isVisible, "starts with nothing on screen but the icon")

            // Memory: what opening the drop-down costs, and what closing gives back.
            let atStart = footprintMB()
            icon.item.button?.performClick(nil)
            _ = await until(ui.screen == .menu(.overview))
            await settle()
            let whileOpen = footprintMB()
            icon.item.button?.performClick(nil)
            _ = await until(ui.screen == .hidden)
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            let afterClose = footprintMB()
            for _ in 1...5 {
                icon.item.button?.performClick(nil)
                _ = await until(ui.screen == .menu(.overview))
                icon.item.button?.performClick(nil)
                _ = await until(ui.screen == .hidden)
            }
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            let afterCycles = footprintMB()
            let memory = String(
                format: "MEM  start %.1f MB · open %.1f MB · 1 s after close %.1f MB · after 5 more cycles %.1f MB",
                atStart, whileOpen, afterClose, afterCycles)
            lines.append(memory)
            print(memory)

            // Open from the icon: sized to content, right under the icon, holding the keyboard.
            icon.item.button?.performClick(nil)
            check(await until(ui.screen == .menu(.overview)), "icon opens the overview")
            check(
                ui.panel.frame.size == MenuBarView.fittingSize(tab: .overview, bodyHeight: ui.bodyHeight, store: store, ui: ui),
                "drop-down is sized to its content (\(ui.panel.frame.size))")
            let iconFrame = icon.frameOnScreen
            let drop = ui.panel.frame
            check(
                drop.maxY == iconFrame.minY - 8 && drop.minX <= iconFrame.midX && iconFrame.midX <= drop.maxX,
                "drop-down sits right under the icon (icon \(iconFrame), panel \(drop))")
            check(await until(ui.panel.isKeyWindow), "drop-down takes the keyboard")
            capture("1-overview")

            // Create a project by typing; its tab opens with the cursor in Add task.
            await settle()
            type("Menu project")
            key(36, "\r")
            check(await until(store.board.activeProjects.contains { $0.name == "Menu project" }), "typing a name + Return creates a project")
            guard let made = store.board.activeProjects.first(where: { $0.name == "Menu project" }) else { return finish() }
            check(await until(ui.screen == .menu(.project(made.id))), "the new project's tab opens")
            await settle()
            type("First task")
            key(36, "\r")
            check(await until(store.board.openTasks(in: made.id).map(\.title) == ["First task"]), "typing + Return adds a task")

            // Completed tasks leave the open list and wait, collapsed, under Completed.
            ui.select(.project(duplex))
            _ = await until(ui.screen == .menu(.project(duplex)))
            check(!ui.showCompleted, "Completed starts collapsed")
            let collapsed = ui.panel.frame.height
            ui.showCompleted = true
            check(
                await until(
                    ui.panel.frame.height > collapsed + Metrics.taskRow - 1
                        && ui.panel.frame.size
                            == MenuBarView.fittingSize(
                                tab: .project(duplex), bodyHeight: ui.bodyHeight, store: store, ui: ui)),
                "opening Completed resizes the drop-down to fit (height \(collapsed) → \(ui.panel.frame.height))")
            capture("2-project-completed-open")
            if let first = store.board.openTasks(in: duplex).first {
                store.toggleTask(first.id)
                check(
                    await until(store.board.completedTasks(in: duplex).first?.id == first.id
                        && !store.board.openTasks(in: duplex).contains { $0.id == first.id }),
                    "a ticked task moves from the open list to the top of Completed")
            }

            // Priority goes to the top; a subtask typed into its field sits under its task.
            if let bench = store.board.openTasks(in: duplex).first(where: { $0.title.hasPrefix("Bench") }) {
                store.toggleFlag(bench.id)
                check(await until(store.board.openTasks(in: duplex).first?.id == bench.id), "a priority task moves to the top")
                let before = ui.panel.frame.height
                ui.addingSubtaskTo = bench.id
                await settle()  // let the subtask field take focus
                type("Step one")
                key(36, "\r")
                check(await until(store.board.subtasks(of: bench.id).map(\.title) == ["Step one"]), "typing + Return adds a subtask")
                check(await until(ui.panel.frame.height > before), "the drop-down grows for the subtask")
                key(53, "\u{1b}")
                check(await until(ui.addingSubtaskTo == nil), "Esc closes the subtask field")

                // Subtasks fold under their task: the "+" unfolds them, the chevron folds them.
                check(!ui.expandedTasks.contains(bench.id), "subtasks start folded")
                let folded = ui.panel.frame.height
                ui.beginSubtask(for: bench.id)
                check(ui.expandedTasks.contains(bench.id), "adding a subtask unfolds the task's subtasks")
                await settle()
                // An empty subtask field closes on a click anywhere else; one with text stays.
                click(at: CGPoint(x: 8, y: 8))
                check(await until(ui.addingSubtaskTo == nil), "a click elsewhere closes an empty subtask field")
                ui.beginSubtask(for: bench.id)
                await settle()
                type("half a thought")
                await settle()  // the field's binding catches up with the typed keys
                click(at: CGPoint(x: 8, y: 8))
                await settle()
                check(ui.addingSubtaskTo == bench.id, "a click elsewhere keeps a subtask field that has text")
                key(53, "\u{1b}")
                _ = await until(ui.addingSubtaskTo == nil)
                ui.expandedTasks.remove(bench.id)
                check(await until(ui.panel.frame.height <= folded), "folding the task hides its subtasks and shrinks the drop-down")
                ui.expandedTasks.insert(bench.id)
                capture("3-priority-subtasks")
                render(MenuBarView(tab: .project(duplex)), "3-project-render")
            }
            ui.showCompleted = false

            // A project far taller than the screen stays on screen and scrolls instead of being cut off.
            for i in 1...40 {
                if let t = store.addTask("Old task \(i)", to: made.id) { store.toggleTask(t) }
            }
            ui.select(.project(made.id))
            ui.showCompleted = true
            let screenFrame = (ui.panel.screen ?? NSScreen.main)?.visibleFrame ?? .zero
            check(
                await until(ui.bodyHeight != nil && screenFrame.contains(ui.panel.frame)),
                "a very long Completed list stays on screen and scrolls (panel \(ui.panel.frame), screen \(screenFrame))")
            capture("4-long-completed")
            ui.showCompleted = false
            check(await until(ui.bodyHeight == nil), "closing Completed goes back to the natural height")

            // Deleting a project takes it off the tabs and the board.
            store.deleteProject(made.id)
            check(await until(store.board.projects[made.id] == nil), "a deleted project is gone")

            // Esc walks back; the icon closes it.
            key(53, "\u{1b}")
            check(await until(ui.screen == .menu(.overview)), "Esc on a project goes back to the overview")
            key(53, "\u{1b}")
            check(await until(ui.screen == .hidden && !ui.panel.isVisible), "Esc on the overview closes the drop-down")
            icon.item.button?.performClick(nil)
            _ = await until(ui.screen == .menu(.overview))
            icon.item.button?.performClick(nil)
            check(await until(ui.screen == .hidden), "a second click on the icon closes it")

            // A real click on the icon can also arrive as an outside click (the system draws menu bar
            // items), right before the icon's own action. It must still close, not close and reopen.
            icon.item.button?.performClick(nil)
            _ = await until(ui.screen == .menu(.overview))
            let iconFrame2 = icon.frameOnScreen
            ui.outsideClick(at: CGPoint(x: iconFrame2.midX, y: iconFrame2.midY))
            icon.item.button?.performClick(nil)
            await settle()
            check(ui.screen == .hidden && !ui.panel.isVisible, "clicking the icon again closes it, even when it also counts as an outside click")
            icon.item.button?.performClick(nil)
            _ = await until(ui.screen == .menu(.overview))
            ui.outsideClick(at: CGPoint(x: iconFrame2.minX - 300, y: iconFrame2.minY - 300))
            check(await until(ui.screen == .hidden), "a click elsewhere still closes it")

            // A save that fails keeps what was typed and says so.
            icon.item.button?.performClick(nil)
            _ = await until(ui.screen == .menu(.overview))
            ui.select(.project(falcon))
            await settle()
            setMode(0o400)
            type("Will not save")
            key(36, "\r")
            _ = await until(store.problems.contains { $0.hasPrefix("Couldn't save") })
            let field = (ui.panel.firstResponder as? NSTextView)?.string
            check(field == "Will not save", "a failed save keeps the typed text (field: \(field ?? "nil"))")
            check(!store.board.tasks.values.contains { $0.title == "Will not save" }, "a failed save adds nothing")
            check(store.problems.contains { $0.hasPrefix("Couldn't save") }, "a failed save is reported in red")
            setMode(0o600)
            render(MenuBarView(tab: .overview), "3-overview-render")
            ui.close()

            do {
                let contents = try store.log.read()
                check(contents.issues.isEmpty, "log has no bad lines")
                let kinds = contents.events.map(\.event.kind.rawValue)
                let expected = [
                    "project.add", "project.add", "task.add", "task.add", "task.add", "task.done", "task.add",
                    "project.add", "task.add", "task.done", "task.flag", "task.add",
                ] + Array(repeating: ["task.add", "task.done"], count: 40).flatMap { $0 } + ["project.delete"]
                check(kinds == expected, "log holds every change in order: \(kinds.joined(separator: " "))")
            } catch {
                check(false, "log is readable: \(error.localizedDescription)")
            }

            // Many projects: every one is a tab, the row scrolls sideways, and the open one is brought into view.
            if ui.screen == .hidden { icon.item.button?.performClick(nil) }
            _ = await until(ui.screen != .hidden)
            for name in ["Marketing site", "Home renovation", "Reading list", "Travel plans"] { _ = store.addProject(name) }
            if let last = store.board.activeProjects.last {
                ui.select(.project(last.id))
                await settle()
                capture("5-many-tabs")
                ui.select(.insights)
                await settle()
                capture("6-insights-from-menu")
            }
            finish()
        }

        private func setMode(_ mode: Int) {
            do {
                try FileManager.default.setAttributes([.posixPermissions: mode], ofItemAtPath: store.log.url.path)
            } catch {
                check(false, "chmod \(String(mode, radix: 8)) on the log: \(error.localizedDescription)")
            }
        }

        // MARK: - Synthetic input

        private func key(_ code: UInt16, _ characters: String) {
            for type in [NSEvent.EventType.keyDown, .keyUp] {
                guard
                    let event = NSEvent.keyEvent(
                        with: type, location: .zero, modifierFlags: [],
                        timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: ui.panel.windowNumber,
                        context: nil, characters: characters, charactersIgnoringModifiers: characters,
                        isARepeat: false, keyCode: code)
                else { return check(false, "make key event") }
                ui.panel.sendEvent(event)
            }
        }

        /// A left click at `point` (window coordinates) sent through the app, so event monitors see it.
        private func click(at point: CGPoint) {
            guard
                let event = NSEvent.mouseEvent(
                    with: .leftMouseDown, location: point, modifierFlags: [],
                    timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: ui.panel.windowNumber,
                    context: nil, eventNumber: 0, clickCount: 1, pressure: 1)
            else { return check(false, "make mouse event") }
            NSApp.sendEvent(event)
        }

        private func type(_ text: String) {
            for ch in text { key(0, String(ch)) }
        }

        /// This process's memory as Activity Monitor and `footprint` report it (phys_footprint).
        private func footprintMB() -> Double {
            var info = task_vm_info_data_t()
            var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
            let result = withUnsafeMutablePointer(to: &info) {
                $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                    task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
                }
            }
            return result == KERN_SUCCESS ? Double(info.phys_footprint) / 1_048_576 : -1
        }

        private func settle() async {
            try? await Task.sleep(nanoseconds: 400_000_000)
        }

        /// Waits up to 2 s for `condition`, so a busy Mac doesn't fail a check that would pass a moment later.
        private func until(_ condition: @autoclosure () -> Bool) async -> Bool {
            for _ in 0..<40 {
                if condition() { return true }
                try? await Task.sleep(nanoseconds: 50_000_000)
            }
            return condition()
        }

        // MARK: - Results

        private func check(_ ok: Bool, _ what: String) {
            let line = "\(ok ? "PASS" : "FAIL")  \(what)"
            lines.append(line)
            print(line)
            if !ok { failures.append(what) }
        }

        private func capture(_ name: String) {
            // Without Screen Recording permission there is nothing to capture; say so instead of failing.
            guard CGPreflightScreenCaptureAccess() else {
                let line = "SKIP  \(name).png: no Screen Recording permission for this process"
                lines.append(line)
                print(line)
                return
            }
            let path = outDir.appendingPathComponent("\(name).png").path
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
            process.arguments = ["-x", "-o", "-l\(ui.panel.windowNumber)", path]
            do {
                try process.run()
                process.waitUntilExit()
                check(
                    process.terminationStatus == 0 && FileManager.default.fileExists(atPath: path),
                    "captured \(name).png")
            } catch {
                check(false, "capture \(name): \(error.localizedDescription)")
            }
        }

        /// Draws a view to a PNG inside this process, which needs no Screen Recording permission.
        /// Text fields come out as placeholder boxes; everything else is drawn as on screen.
        private func render<V: View>(_ view: V, _ name: String) {
            let renderer = ImageRenderer(
                content: view.environmentObject(store).environmentObject(ui).environment(\.colorScheme, .dark))
            renderer.scale = 2
            guard let image = renderer.cgImage,
                let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
            else { return check(false, "render \(name)") }
            do {
                try png.write(to: outDir.appendingPathComponent("\(name).png"))
            } catch {
                check(false, "save \(name): \(error.localizedDescription)")
            }
        }

        private func finish() {
            let summary = failures.isEmpty ? "SELFTEST OK" : "SELFTEST FAILED (\(failures.count))"
            lines.append(summary)
            print(summary)
            do {
                try lines.joined(separator: "\n").write(
                    to: outDir.appendingPathComponent("results.txt"), atomically: true, encoding: .utf8)
            } catch {
                print("could not write results.txt: \(error.localizedDescription)")
            }
            fflush(stdout)
            exit(failures.isEmpty ? 0 : 1)
        }
    }
#endif
