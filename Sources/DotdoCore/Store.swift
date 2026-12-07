import Combine
import Foundation

/// What the UI reads and calls. Every change is written to the log first; the board only changes
/// once the write succeeded. Every failure lands in `problems`, which the UI shows in red.
@MainActor
public final class Store: ObservableObject {
    @Published public private(set) var board = Board()
    @Published public private(set) var problems: [String] = []
    @Published public private(set) var dayStart: Date
    /// False when the log could not be read: writing then would build on a state we never saw.
    public private(set) var canWrite = true
    public let log: EventLog
    /// The log file as last read or written here. A different stamp means another device changed it.
    private var seen: FileStamp?
    private let now: () -> Date
    private let calendar: Calendar

    public init(log: EventLog, now: @escaping () -> Date = Date.init, calendar: Calendar = .autoupdatingCurrent) {
        self.log = log
        self.now = now
        self.calendar = calendar
        dayStart = calendar.startOfDay(for: now())
        reload()
    }

    /// Rebuilds the board from the file. Also clears old save errors: if the cause remains, the next save reports it again.
    public func reload() {
        let stampBefore = log.stamp()  // taken before reading, so a change landing mid-read is seen next time
        var rebuilt = Board()
        var found: [String] = []
        do {
            let contents = try log.read()
            found += contents.issues.map { "Log \($0)" }
            for (line, event) in contents.events {
                if let why = rebuilt.apply(event) { found.append("Log line \(line): \(why)") }
            }
            canWrite = true
        } catch {
            found.append("Can't read \(log.url.path): \(error.localizedDescription)")
            canWrite = false
        }
        board = rebuilt
        problems = found
        seen = stampBefore
        for problem in found { NSLog("dotdo: %@", problem) }
        refreshDay()
    }

    /// Picks up changes another device made through iCloud: merges any conflicting copies, then
    /// reloads if the file changed since this app last read or wrote it. Cheap when nothing changed.
    public func syncIfChanged() {
        if log.hasConflicts {
            do {
                let merged = try log.resolveConflicts()
                NSLog("dotdo: merged %d conflicting cop%@ of the log", merged, merged == 1 ? "y" : "ies")
            } catch {
                report("Couldn't merge iCloud's copies of the log: \(error.localizedDescription)")
                return
            }
        }
        if log.stamp() != seen { reload() }
    }

    /// Call when the date may have changed (midnight, wake from sleep).
    public func refreshDay() {
        let start = calendar.startOfDay(for: now())
        if start != dayStart { dayStart = start }
    }

    // MARK: - Intents

    @discardableResult
    public func addProject(_ raw: String) -> String? {
        guard let name = Self.clean(raw) else { return nil }
        let id = newID(prefix: "p")
        return record(Event(ts: stamp(), kind: .projectAdd, id: id, name: name)) ? id : nil
    }

    /// False only when a change was needed and could not be saved; blank or unchanged input is a no-op.
    @discardableResult
    public func renameProject(_ id: String, to raw: String) -> Bool {
        guard let name = Self.clean(raw), board.projects[id]?.name != name else { return true }
        return record(Event(ts: stamp(), kind: .projectRename, id: id, name: name))
    }

    public func archiveProject(_ id: String) {
        record(Event(ts: stamp(), kind: .projectArchive, id: id))
    }

    @discardableResult
    public func addTask(_ raw: String, to projectID: String) -> String? {
        guard let title = Self.clean(raw) else { return nil }
        let id = newID(prefix: "t")
        return record(Event(ts: stamp(), kind: .taskAdd, id: id, project: projectID, title: title)) ? id : nil
    }

    /// False only when a change was needed and could not be saved; blank or unchanged input is a no-op.
    @discardableResult
    public func renameTask(_ id: String, to raw: String) -> Bool {
        guard let title = Self.clean(raw), board.tasks[id]?.title != title else { return true }
        return record(Event(ts: stamp(), kind: .taskRename, id: id, title: title))
    }

    public func toggleTask(_ id: String) {
        guard let task = board.tasks[id] else { return }
        record(Event(ts: stamp(), kind: task.isDone ? .taskUndo : .taskDone, id: id))
    }

    /// Adds a subtask under a main task, in the same project.
    @discardableResult
    public func addSubtask(_ raw: String, to parentID: String) -> String? {
        guard let title = Self.clean(raw), let parent = board.tasks[parentID] else { return nil }
        let id = newID(prefix: "t")
        let event = Event(ts: stamp(), kind: .taskAdd, id: id, project: parent.projectID, title: title, parent: parentID)
        return record(event) ? id : nil
    }

    /// Marks a task as priority, or clears it.
    public func toggleFlag(_ id: String) {
        guard let task = board.tasks[id] else { return }
        record(Event(ts: stamp(), kind: task.flagged ? .taskUnflag : .taskFlag, id: id))
    }

    /// Removes a project and all its tasks from the app. The log keeps their history.
    public func deleteProject(_ id: String) {
        record(Event(ts: stamp(), kind: .projectDelete, id: id))
    }

    public func deleteTask(_ id: String) {
        record(Event(ts: stamp(), kind: .taskDelete, id: id))
    }

    // MARK: - Private

    @discardableResult
    private func record(_ event: Event) -> Bool {
        syncIfChanged()  // build on the other device's latest changes, not an old screen
        guard canWrite else {
            report("Not saved: the log could not be read. Fix it, then choose Reload Log.")
            return false
        }
        var next = board
        if let why = next.apply(event) {
            report("Not saved (\(event.kind.rawValue)): \(why)")
            return false
        }
        do {
            try log.append(event)
        } catch let partial as EventLog.PartialWrite {
            reload()  // the file may now differ from the screen: show what it really holds
            report("Save failed and may have left a broken line in \(log.url.path): \(partial.underlying.localizedDescription)")
            return false
        } catch {
            report("Couldn't save to \(log.url.path): \(error.localizedDescription)")
            return false
        }
        board = next
        seen = log.stamp()
        refreshDay()
        return true
    }

    /// Adds a problem to the red list in the UI and to the system log.
    public func report(_ problem: String) {
        guard !problems.contains(problem) else { return }  // a failure that repeats every sync shows once
        problems.append(problem)
        NSLog("dotdo: %@", problem)
    }

    /// Whole seconds, so what is on screen equals what the log replays to after a restart.
    private func stamp() -> Date {
        Date(timeIntervalSince1970: now().timeIntervalSince1970.rounded(.down))
    }

    private func newID(prefix: String) -> String {
        while true {
            let hex = UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased()
            let id = "\(prefix)-\(hex.prefix(10))"
            if !board.contains(id) { return id }
        }
    }

    /// One line, trimmed; nil when nothing is left.
    static func clean(_ raw: String) -> String? {
        let oneLine = raw.components(separatedBy: .newlines).joined(separator: " ")
        let trimmed = oneLine.trimmingCharacters(in: .whitespaces)
        return trimmed.isEmpty ? nil : trimmed
    }
}
