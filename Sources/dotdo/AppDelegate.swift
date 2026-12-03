import AppKit
import DotdoCore

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var controller: WidgetController?
    private var menuBarIcon: MenuBarIcon?
    private var lockFD: Int32 = -1
    private var syncTimer: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let env = ProcessInfo.processInfo.environment
        #if DEBUG
            if env["DOTDO_SELFTEST"] != nil, env["DOTDO_HOME"] == nil {
                NSLog("dotdo: DOTDO_SELFTEST needs DOTDO_HOME so the test never writes to your real log")
                exit(1)
            }
        #endif
        let home = Self.dataDirectory()
        var startupProblems: [String] = []
        do {
            try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
        } catch {
            startupProblems.append("Can't create \(home.path): \(error.localizedDescription)")
        }
        switch acquireLock(in: home) {
        case .acquired:
            break
        case .heldByAnotherCopy:
            NSLog("dotdo: already running for %@, exiting", home.path)
            exit(0)
        case .unavailable(let reason):
            startupProblems.append("No single-copy lock in \(home.path) (\(reason)). Don't open dotdo twice.")
        }
        #if DEBUG
            if let out = env["DOTDO_ICON"] {  // app icon PNGs: render and quit (scripts/make-icon.sh)
                return IconRenderer.run(outDir: URL(fileURLWithPath: out))
            }
            if let out = env["DOTDO_DOCS"] {  // README screenshots: render and quit (scripts/make-docs.sh)
                return DocsRenderer.run(home: home, outDir: URL(fileURLWithPath: out))
            }
        #endif

        let folder = Self.logFolder(home: home)
        let log = EventLog(url: folder.appendingPathComponent("events.jsonl"))
        if folder != home {
            if let problem = Self.moveTasks(from: home, into: log) { startupProblems.append(problem) }
        }
        let store = Store(log: log)
        for problem in startupProblems { store.report(problem) }
        // Changes made on the iPhone arrive through iCloud Drive: look for them every few seconds.
        // Nothing is read unless the file's date or size changed.
        let timer = Timer(timeInterval: 3, repeats: true) { _ in
            MainActor.assumeIsolated { store.syncIfChanged() }
        }
        timer.tolerance = 1
        RunLoop.main.add(timer, forMode: .common)
        syncTimer = timer
        let controller = WidgetController(store: store)
        self.controller = controller
        let menuBarIcon = MenuBarIcon(ui: controller)
        self.menuBarIcon = menuBarIcon

        let center = NotificationCenter.default
        for name in [Notification.Name.NSCalendarDayChanged, .NSSystemTimeZoneDidChange] {
            center.addObserver(forName: name, object: nil, queue: .main) { _ in
                MainActor.assumeIsolated { store.refreshDay() }
            }
        }
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { _ in
            MainActor.assumeIsolated { store.refreshDay() }
        }
        center.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) {
            _ in
            MainActor.assumeIsolated { controller.screensChanged() }
        }

        #if DEBUG
            if let out = env["DOTDO_SELFTEST"] {
                SelfTest(ui: controller, icon: menuBarIcon, store: store, outDir: URL(fileURLWithPath: out)).start()
            }
        #endif
    }

    /// Opening dotdo again (Spotlight, Finder, Launchpad, `open -a dotdo`) while it runs shows the
    /// drop-down, so the to-do list is reachable even when macOS hides the menu bar icon.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        menuBarIcon?.open()
        return false
    }

    /// Where the task log lives: `iCloud Drive/dotdo/`, so the iPhone app can share it, when iCloud
    /// Drive is on; otherwise `home`. A test copy (`DOTDO_HOME`) always stays in its own folder.
    static func logFolder(home: URL) -> URL {
        let env = ProcessInfo.processInfo.environment
        if let custom = env["DOTDO_HOME"], !custom.isEmpty { return home }
        let iCloudDrive = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Mobile Documents/com~apple~CloudDocs", isDirectory: true)
        guard FileManager.default.fileExists(atPath: iCloudDrive.path) else { return home }
        return iCloudDrive.appendingPathComponent("dotdo", isDirectory: true)
    }

    /// Once, when the log first moves to iCloud Drive: merges the tasks kept on this Mac into it.
    /// The old file is left where it was, as a backup. Returns a problem to show, if it failed.
    static func moveTasks(from home: URL, into log: EventLog) -> String? {
        let old = home.appendingPathComponent("events.jsonl")
        let marker = home.appendingPathComponent(".moved-to-icloud")
        let fm = FileManager.default
        guard fm.fileExists(atPath: old.path), !fm.fileExists(atPath: marker.path) else { return nil }
        do {
            let added = try log.mergeIn(from: old)
            try Data("Tasks were merged into \(log.url.path). This folder's events.jsonl is the old copy.\n".utf8)
                .write(to: marker)
            NSLog("dotdo: moved %d events from %@ to %@", added, old.path, log.url.path)
            return nil
        } catch {
            return "Couldn't move your tasks to iCloud Drive: \(error.localizedDescription). They are still in \(old.path)."
        }
    }

    /// This Mac's own folder: the single-copy lock and the pre-iCloud log. `DOTDO_HOME` points a test
    /// copy at its own folder; the real app uses Application Support.
    static func dataDirectory() -> URL {
        if let custom = ProcessInfo.processInfo.environment["DOTDO_HOME"], !custom.isEmpty {
            return URL(fileURLWithPath: custom, isDirectory: true)
        }
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return support.appendingPathComponent("dotdo", isDirectory: true)
    }

    private enum LockResult {
        case acquired
        case heldByAnotherCopy
        case unavailable(String)
    }

    /// One app per data folder, so two copies never write the same log. Only "another copy holds it"
    /// stops the launch; any other lock failure runs anyway and is shown in red.
    private func acquireLock(in home: URL) -> LockResult {
        lockFD = open(home.appendingPathComponent(".lock").path, O_CREAT | O_RDWR, 0o600)
        guard lockFD >= 0 else { return .unavailable(String(cString: strerror(errno))) }
        if flock(lockFD, LOCK_EX | LOCK_NB) == 0 { return .acquired }
        let error = errno
        return error == EWOULDBLOCK ? .heldByAnotherCopy : .unavailable(String(cString: strerror(error)))
    }
}
