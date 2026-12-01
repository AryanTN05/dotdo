import Foundation

public struct Project: Identifiable, Equatable, Sendable {
    public let id: String
    public var name: String
    public let createdAt: Date
    public var archivedAt: Date?
    let seq: Int
}

public struct TaskItem: Identifiable, Equatable, Sendable {
    public let id: String
    public let projectID: String
    public var title: String
    public let createdAt: Date
    public var completedAt: Date?
    /// The main task this one is a subtask of; nil for a main task. One level only.
    public var parentID: String? = nil
    /// Marked as priority: listed first, with a marker.
    public var flagged = false
    let seq: Int

    public var isDone: Bool { completedAt != nil }
}

/// Tasks shown for one day: `done` of `total`.
public struct DayCount: Equatable, Sendable {
    public var done: Int
    public var total: Int

    public init(done: Int, total: Int) {
        self.done = done
        self.total = total
    }
}

/// The current state, rebuilt by applying the log's events in order.
public struct Board: Equatable, Sendable {
    public private(set) var projects: [String: Project] = [:]
    public private(set) var tasks: [String: TaskItem] = [:]
    /// Every id ever used, including deleted tasks, so an id never means two things in the log.
    private var usedIDs: Set<String> = []
    private var seq = 0

    public init() {}

    public func contains(_ id: String) -> Bool { usedIDs.contains(id) }

    /// Applies one event and returns nil, or returns why it was rejected and changes nothing.
    public mutating func apply(_ e: Event) -> String? {
        switch e.kind {
        case .projectAdd:
            if usedIDs.contains(e.id) { return "id \(e.id) already used" }
            guard let name = e.name else { return "missing name" }
            seq += 1
            usedIDs.insert(e.id)
            projects[e.id] = Project(id: e.id, name: name, createdAt: e.ts, archivedAt: nil, seq: seq)
        case .projectRename:
            guard projects[e.id] != nil else { return "unknown project \(e.id)" }
            guard let name = e.name else { return "missing name" }
            projects[e.id]?.name = name
        case .projectArchive:
            guard let project = projects[e.id] else { return "unknown project \(e.id)" }
            if project.archivedAt == nil { projects[e.id]?.archivedAt = e.ts }
        case .taskAdd:
            if usedIDs.contains(e.id) { return "id \(e.id) already used" }
            guard let projectID = e.project, projects[projectID] != nil else {
                return "unknown project \(e.project ?? "(none)")"
            }
            guard let title = e.title else { return "missing title" }
            if let parentID = e.parent {
                guard let parent = tasks[parentID] else { return "unknown parent task \(parentID)" }
                guard parent.projectID == projectID else { return "parent \(parentID) is in another project" }
                guard parent.parentID == nil else { return "subtasks can't have subtasks (\(parentID))" }
            }
            seq += 1
            usedIDs.insert(e.id)
            tasks[e.id] = TaskItem(
                id: e.id, projectID: projectID, title: title, createdAt: e.ts, completedAt: nil,
                parentID: e.parent, seq: seq)
        case .taskRename:
            guard tasks[e.id] != nil else { return "unknown task \(e.id)" }
            guard let title = e.title else { return "missing title" }
            tasks[e.id]?.title = title
        case .taskDone:
            guard let task = tasks[e.id] else { return "unknown task \(e.id)" }
            if task.completedAt == nil { tasks[e.id]?.completedAt = e.ts }
        case .taskUndo:
            guard tasks[e.id] != nil else { return "unknown task \(e.id)" }
            tasks[e.id]?.completedAt = nil
        case .taskDelete:
            guard tasks[e.id] != nil else { return "unknown task \(e.id)" }
            tasks[e.id] = nil
            tasks = tasks.filter { $0.value.parentID != e.id }  // its subtasks go with it
        case .taskFlag, .taskUnflag:
            guard tasks[e.id] != nil else { return "unknown task \(e.id)" }
            tasks[e.id]?.flagged = e.kind == .taskFlag
        case .projectDelete:
            guard projects[e.id] != nil else { return "unknown project \(e.id)" }
            projects[e.id] = nil
            tasks = tasks.filter { $0.value.projectID != e.id }  // its tasks go with it
        }
        return nil
    }

    /// Projects that are not archived, oldest first.
    public var activeProjects: [Project] {
        projects.values.filter { $0.archivedAt == nil }.sorted { $0.seq < $1.seq }
    }

    /// Today's count of main tasks (open, or done since `dayStart`) for one project, or across all
    /// active projects when `projectID` is nil. Subtasks show their own progress on their main task.
    public func count(in projectID: String?, since dayStart: Date) -> DayCount {
        let scope: Set<String> = projectID.map { [$0] } ?? Set(activeProjects.map(\.id))
        var count = DayCount(done: 0, total: 0)
        for task in tasks.values
        where task.parentID == nil && scope.contains(task.projectID) && Self.isVisible(task, since: dayStart) {
            count.total += 1
            if task.isDone { count.done += 1 }
        }
        return count
    }

    private static func isVisible(_ task: TaskItem, since dayStart: Date) -> Bool {
        guard let done = task.completedAt else { return true }
        return done >= dayStart
    }
}
