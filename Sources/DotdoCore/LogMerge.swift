import Foundation

/// Combines two copies of the event log, for when the Mac and the iPhone both changed it before
/// iCloud could sync. Each copy is already in the order it was written, so they are merged like two
/// sorted lists (by time, the first copy winning ties), and an event in both copies is kept once. An
/// event repeated inside one copy (the same change twice in one second) is kept as many times.
public enum LogMerge {
    public struct Result: Equatable {
        public var events: [Event]
        /// Events that no longer make sense together, such as a task added on one device to a project
        /// deleted on the other. They are left out so the merged log replays cleanly.
        public var dropped: Int
    }

    public static func merge(_ first: [Event], _ second: [Event], codec: EventCodec = EventCodec()) -> Result {
        // How many times each line occurs in the first copy; the second copy's matching lines are the shared ones.
        var inFirst: [String: Int] = [:]
        for event in first { inFirst[codec.encode(event), default: 0] += 1 }
        var merged: [Event] = []
        var i = 0
        var j = 0
        while i < first.count || j < second.count {
            if j >= second.count || (i < first.count && first[i].ts <= second[j].ts) {
                merged.append(first[i])
                i += 1
            } else {
                let line = codec.encode(second[j])
                if let left = inFirst[line], left > 0 {
                    inFirst[line] = left - 1  // shared with the first copy: already kept
                } else {
                    merged.append(second[j])
                }
                j += 1
            }
        }
        var board = Board()
        var kept: [Event] = []
        for event in merged where board.apply(event) == nil { kept.append(event) }
        return Result(events: kept, dropped: merged.count - kept.count)
    }
}

/// When a file last changed, to notice that the other device updated it.
public struct FileStamp: Equatable, Sendable {
    public let modified: Date
    public let size: Int
}

extension EventLog {
    /// The log's modification time and size, or nil when there is no file yet.
    public func stamp() -> FileStamp? {
        guard let attributes = try? FileManager.default.attributesOfItem(atPath: url.path),
            let modified = attributes[.modificationDate] as? Date,
            let size = attributes[.size] as? NSNumber
        else { return nil }
        return FileStamp(modified: modified, size: size.intValue)
    }

    /// Rewrites the whole log with `events`, in one coordinated, atomic write.
    public func replace(with events: [Event]) throws {
        let text = events.map { codec.encode($0) + "\n" }.joined()
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try coordinate(writing: true, options: .forReplacing) { url in
            try Data(text.utf8).write(to: url, options: .atomic)
        }
    }

    /// Merges the log at `other` into this one (both kept in order, duplicates once), for moving
    /// tasks from one place to another without losing any. Returns how many events were added.
    @discardableResult
    public func mergeIn(from other: URL) throws -> Int {
        let theirs = try EventLog(url: other, codec: codec).read().events.map(\.event)
        guard !theirs.isEmpty else { return 0 }
        let mine = try read().events.map(\.event)
        let result = LogMerge.merge(mine, theirs, codec: codec)
        if result.events.count != mine.count { try replace(with: result.events) }
        return result.events.count - mine.count
    }

    /// Other copies of this log that iCloud made when two devices changed it at once: file versions
    /// it marked as conflicts, and copies beside the log named like "events 2.jsonl".
    public var hasConflicts: Bool { !conflictCopies().isEmpty || !conflictVersions().isEmpty }

    /// Folds every conflicting copy into the log, then clears them. Returns how many were merged.
    @discardableResult
    public func resolveConflicts() throws -> Int {
        let versions = conflictVersions()
        let copies = conflictCopies()
        guard !versions.isEmpty || !copies.isEmpty else { return 0 }
        var events = try read().events.map(\.event)
        var dropped = 0
        for source in versions.map(\.url) + copies {
            let theirs = try EventLog(url: source, codec: codec).read().events.map(\.event)
            let result = LogMerge.merge(events, theirs, codec: codec)
            events = result.events
            dropped += result.dropped
        }
        // Keep what the merge replaces, so an event it drops or a line it can't parse is never lost for good.
        let backup = url.deletingPathExtension().appendingPathExtension("before-merge.jsonl")
        try? FileManager.default.removeItem(at: backup)
        try FileManager.default.copyItem(at: url, to: backup)
        if dropped > 0 { NSLog("dotdo: merge left out %d events that no longer fit; the old log is in %@", dropped, backup.path) }
        try replace(with: events)
        for version in versions { version.isResolved = true }
        if !versions.isEmpty { try NSFileVersion.removeOtherVersionsOfItem(at: url) }
        for copy in copies {
            try coordinate(at: copy, writing: true, options: .forDeleting) { try FileManager.default.removeItem(at: $0) }
        }
        return versions.count + copies.count
    }

    private func conflictVersions() -> [NSFileVersion] {
        NSFileVersion.unresolvedConflictVersionsOfItem(at: url) ?? []
    }

    private func conflictCopies() -> [URL] {
        let folder = url.deletingLastPathComponent()
        let base = url.deletingPathExtension().lastPathComponent
        let ext = url.pathExtension
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        return names.filter { name in
            // iCloud's "events 2.jsonl"; never the log itself or a file the user made, like "events backup.jsonl".
            guard name != url.lastPathComponent, name.hasPrefix(base + " "), name.hasSuffix("." + ext) else { return false }
            let middle = name.dropFirst(base.count + 1).dropLast(ext.count + 1)
            return !middle.isEmpty && middle.allSatisfy(\.isNumber)
        }
        .sorted()
        .map { folder.appendingPathComponent($0) }
    }
}
