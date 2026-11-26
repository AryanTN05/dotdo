#if DEBUG
    import AppKit
    import DotdoCore

    /// Debug builds only. Drives the real widget with synthetic mouse and key events sent to its own
    /// window (no Accessibility permission needed), checks each result, captures the window, exits 0 or 1.
    @MainActor
    final class SelfTest {
        private let ui: WidgetController
        private let store: Store
        private let outDir: URL
        private var failures: [String] = []
        private var lines: [String] = []

        init(ui: WidgetController, store: Store, outDir: URL) {
            self.ui = ui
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

            check(ui.screen == .pill, "starts as a pill")
            check(ui.panel.frame.size == Metrics.pill, "pill is \(Metrics.pill.width)x\(Metrics.pill.height)")
            capture("1-pill")

            click(at: center())
            await settle()
            check(ui.screen == .projects, "click on the pill opens the project list")
            check(ui.panel.frame.size == Metrics.size(for: .projects, store: store), "panel is sized to its rows")
            capture("2-projects")

            click(at: rowPoint(0, rowHeight: Metrics.projectRow, x: Metrics.width / 2))
            await settle()
            check(ui.screen == .project(duplex), "click on a project row opens its tasks")

            type("Write Experiments note")
            key(36, "\r")
            await settle()
            let titles = store.board.visibleTasks(in: duplex, since: store.dayStart).map(\.title)
            check(titles.last == "Write Experiments note", "typing + Return adds a task (focus was already in the field)")
            check(
                ui.panel.frame.height == Metrics.size(for: .project(duplex), store: store).height,
                "panel grows by one row")

            let first = store.board.visibleTasks(in: duplex, since: store.dayStart)[0]
            let box = rowPoint(0, rowHeight: Metrics.taskRow, x: Metrics.pad + 14)
            click(at: box)
            await settle()
            check(store.board.tasks[first.id]?.isDone == true, "click on a checkbox completes the task")
            click(at: box)
            await settle()
            check(store.board.tasks[first.id]?.isDone == false, "a second click undoes it")
            click(at: box)
            await settle()
            capture("3-tasks")

            key(53, "\u{1b}")
            await settle()
            check(ui.screen == .projects, "Esc goes back to the project list, even with the add field focused")
            key(53, "\u{1b}")
            await settle()
            check(ui.screen == .pill, "Esc again collapses to the pill")

            let before = ui.panel.frame.origin
            drag(from: center(), by: CGSize(width: -150, height: -90))
            await settle()
            let after = ui.panel.frame.origin
            check(ui.screen == .pill, "dragging the pill does not open it")
            check(
                abs(after.x - (before.x - 150)) < 1 && abs(after.y - (before.y - 90)) < 1,
                "dragging moves the pill by the drag distance")
            UserDefaults.standard.removeObject(forKey: ui.positionKey)  // don't leave test positions behind

            do {
                let contents = try store.log.read()
                let kinds = contents.events.map(\.event.kind.rawValue)
                check(contents.issues.isEmpty, "log has no bad lines")
                let expected = [
                    "project.add", "project.add", "task.add", "task.add", "task.add", "task.done", "task.add",
                    "task.add", "task.done", "task.undo", "task.done",
                ]
                check(kinds == expected, "log holds every change in order: \(kinds.joined(separator: " "))")
            } catch {
                check(false, "log is readable: \(error.localizedDescription)")
            }
            check(store.problems.isEmpty, "no problems reported \(store.problems)")

            // A save that fails must keep what was typed, add nothing, and say so.
            click(at: center())
            await settle()
            click(at: rowPoint(1, rowHeight: Metrics.projectRow, x: Metrics.width / 2))
            await settle()
            check(ui.screen == .project(falcon), "second project row opens Falcon")
            setMode(0o400)
            type("Will not save")
            key(36, "\r")
            await settle()
            let field = (ui.panel.firstResponder as? NSTextView)?.string
            check(field == "Will not save", "a failed save keeps the typed text (field: \(field ?? "nil"))")
            check(!store.board.tasks.values.contains { $0.title == "Will not save" }, "a failed save adds nothing")
            check(store.problems.contains { $0.hasPrefix("Couldn't save") }, "a failed save is reported in red")
            setMode(0o600)
            key(53, "\u{1b}")
            await settle()
            key(53, "\u{1b}")
            await settle()

            // A busy day with the red dot showing must still show the whole count.
            for i in 1...9 { store.addTask("Extra \(i)", to: falcon) }
            await settle()
            check(ui.screen == .pill, "back to the pill")
            capture("4-pill-busy")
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

        private func center() -> CGPoint {
            CGPoint(x: ui.panel.frame.width / 2, y: ui.panel.frame.height / 2)
        }

        /// Row `index` of the list, in window coordinates (origin bottom-left).
        private func rowPoint(_ index: Int, rowHeight: CGFloat, x: CGFloat) -> CGPoint {
            let banner = store.problems.isEmpty ? 0 : Metrics.banner
            let fromTop = Metrics.pad + Metrics.header + Metrics.divider + banner + rowHeight * (CGFloat(index) + 0.5)
            return CGPoint(x: x, y: ui.panel.frame.height - fromTop)
        }

        private func mouse(_ type: NSEvent.EventType, _ point: CGPoint) {
            guard
                let event = NSEvent.mouseEvent(
                    with: type, location: point, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                    windowNumber: ui.panel.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)
            else { return check(false, "make \(type) event") }
            ui.panel.sendEvent(event)
        }

        private func click(at point: CGPoint) {
            mouse(.leftMouseDown, point)
            mouse(.leftMouseUp, point)
        }

        private func drag(from point: CGPoint, by delta: CGSize) {
            mouse(.leftMouseDown, point)
            mouse(.leftMouseDragged, CGPoint(x: point.x + delta.width, y: point.y + delta.height))
            mouse(.leftMouseUp, point)  // the window moved with the mouse, so it is back under the same spot
        }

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

        private func type(_ text: String) {
            for ch in text { key(0, String(ch)) }
        }

        private func settle() async {
            try? await Task.sleep(nanoseconds: 400_000_000)
        }

        // MARK: - Results

        private func check(_ ok: Bool, _ what: String) {
            let line = "\(ok ? "PASS" : "FAIL")  \(what)"
            lines.append(line)
            print(line)
            if !ok { failures.append(what) }
        }

        private func capture(_ name: String) {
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
