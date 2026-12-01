import AppKit
import DotdoCore

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var controller: WidgetController?
    private var menuBarIcon: MenuBarIcon?
    private var lockFD: Int32 = -1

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
        Fonts.register()
        #if DEBUG
            if let out = env["DOTDO_DOCS"] {  // README screenshots: render and quit (scripts/make-docs.sh)
                return DocsRenderer.run(home: home, outDir: URL(fileURLWithPath: out))
            }
        #endif

        let store = Store(log: EventLog(url: home.appendingPathComponent("events.jsonl")))
        for problem in startupProblems { store.report(problem) }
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

    /// `DOTDO_HOME` points a test copy at its own folder; the real app uses Application Support.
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
