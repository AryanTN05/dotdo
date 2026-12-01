import Foundation

/// Every change is one event. The log of events is the source of truth; `Board` is rebuilt from it.
public enum EventKind: String, Sendable, CaseIterable {
    case projectAdd = "project.add"
    case projectRename = "project.rename"
    case projectArchive = "project.archive"
    case taskAdd = "task.add"
    case taskRename = "task.rename"
    case taskDone = "task.done"
    case taskUndo = "task.undo"
    case taskDelete = "task.delete"
    case taskFlag = "task.flag"
    case taskUnflag = "task.unflag"
    case projectDelete = "project.delete"
}

public struct Event: Equatable, Sendable {
    public var ts: Date
    public var kind: EventKind
    public var id: String
    /// Project name, for `project.add` and `project.rename`.
    public var name: String?
    /// Owning project id, for `task.add`.
    public var project: String?
    /// Task title, for `task.add` and `task.rename`.
    public var title: String?
    /// Parent task id, for a `task.add` that adds a subtask.
    public var parent: String?

    public init(
        ts: Date, kind: EventKind, id: String,
        name: String? = nil, project: String? = nil, title: String? = nil, parent: String? = nil
    ) {
        self.ts = ts
        self.kind = kind
        self.id = id
        self.name = name
        self.project = project
        self.title = title
        self.parent = parent
    }
}

/// Why a log line could not be turned into an event.
public enum LineError: Error, Equatable, CustomStringConvertible {
    case notEventObject
    case missing(String)
    case badTimestamp(String)
    case unknownEvent(String)

    public var description: String {
        switch self {
        case .notEventObject: "not a JSON event object"
        case .missing(let field): "missing \"\(field)\""
        case .badTimestamp(let ts): "bad timestamp \"\(ts)\""
        case .unknownEvent(let ev): "unknown event \"\(ev)\""
        }
    }
}

/// One event per JSON line. Keys are written in a fixed order, `ts` first, so the file reads well
/// with grep; timestamps are ISO 8601 with the local UTC offset, to the second.
public struct EventCodec {
    private let time: ISO8601DateFormatter
    private let decoder = JSONDecoder()

    public init(timeZone: TimeZone = .autoupdatingCurrent) {
        time = ISO8601DateFormatter()
        time.formatOptions = [.withInternetDateTime]
        time.timeZone = timeZone
    }

    public func encode(_ event: Event) -> String {
        var fields = [("ts", time.string(from: event.ts)), ("ev", event.kind.rawValue), ("id", event.id)]
        if let name = event.name { fields.append(("name", name)) }
        if let project = event.project { fields.append(("project", project)) }
        if let title = event.title { fields.append(("title", title)) }
        if let parent = event.parent { fields.append(("parent", parent)) }
        return "{" + fields.map { "\(Self.quote($0.0)):\(Self.quote($0.1))" }.joined(separator: ",") + "}"
    }

    public func decode(_ line: Data) -> Result<Event, LineError> {
        guard let raw = try? decoder.decode(Raw.self, from: line) else { return .failure(.notEventObject) }
        guard let ts = raw.ts else { return .failure(.missing("ts")) }
        guard let date = time.date(from: ts) else { return .failure(.badTimestamp(ts)) }
        guard let ev = raw.ev else { return .failure(.missing("ev")) }
        guard let kind = EventKind(rawValue: ev) else { return .failure(.unknownEvent(ev)) }
        guard let id = raw.id, !id.isEmpty else { return .failure(.missing("id")) }
        switch kind {
        case .projectAdd, .projectRename:
            if raw.name == nil { return .failure(.missing("name")) }
        case .taskAdd:
            if raw.project == nil { return .failure(.missing("project")) }
            if raw.title == nil { return .failure(.missing("title")) }
        case .taskRename:
            if raw.title == nil { return .failure(.missing("title")) }
        case .projectArchive, .projectDelete, .taskDone, .taskUndo, .taskDelete, .taskFlag, .taskUnflag:
            break
        }
        return .success(
            Event(ts: date, kind: kind, id: id, name: raw.name, project: raw.project, title: raw.title, parent: raw.parent))
    }

    /// JSON string escaping: quote, backslash and control characters are the only ones JSON requires.
    static func quote(_ s: String) -> String {
        var out = "\""
        for scalar in s.unicodeScalars {
            switch scalar {
            case "\"": out += "\\\""
            case "\\": out += "\\\\"
            case "\n": out += "\\n"
            case "\r": out += "\\r"
            case "\t": out += "\\t"
            case _ where scalar.value < 0x20: out += String(format: "\\u%04x", scalar.value)
            default: out.unicodeScalars.append(scalar)
            }
        }
        return out + "\""
    }

    private struct Raw: Decodable {
        let ts: String?
        let ev: String?
        let id: String?
        let name: String?
        let project: String?
        let title: String?
        let parent: String?
    }
}
