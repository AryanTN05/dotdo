import Foundation

/// A log line that was skipped on read, kept so the app can say so out loud.
public struct LogIssue: Equatable, Sendable, CustomStringConvertible {
    public let line: Int
    public let reason: String
    public var description: String { "line \(line): \(reason)" }
}

/// Append-only JSONL file. Lines are only ever added, never rewritten, so a bug or a crash
/// can at worst leave one bad line at the end, which `read()` reports and skips.
public final class EventLog {
    public let url: URL
    private let codec: EventCodec

    public init(url: URL, codec: EventCodec = EventCodec()) {
        self.url = url
        self.codec = codec
    }

    public struct Contents {
        public var events: [(line: Int, event: Event)]
        public var issues: [LogIssue]
    }

    /// A missing file is an empty log. Any other read failure throws: the caller must not write
    /// until it is fixed, or the screen would show a state that is not what the file holds.
    public func read() throws -> Contents {
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            return Contents(events: [], issues: [])
        }
        var contents = Contents(events: [], issues: [])
        for (index, slice) in data.split(separator: 0x0A, omittingEmptySubsequences: false).enumerated() {
            if slice.allSatisfy({ $0 == 0x20 || $0 == 0x09 || $0 == 0x0D }) { continue }
            switch codec.decode(Data(slice)) {
            case .success(let event): contents.events.append((index + 1, event))
            case .failure(let error): contents.issues.append(LogIssue(line: index + 1, reason: error.description))
            }
        }
        return contents
    }

    public func append(_ event: Event) throws {
        let fm = FileManager.default
        try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        if !fm.fileExists(atPath: url.path), !fm.createFile(atPath: url.path, contents: nil) {
            throw CocoaError(.fileWriteUnknown, userInfo: [NSFilePathErrorKey: url.path])
        }
        let handle = try FileHandle(forUpdating: url)
        defer { try? handle.close() }  // data is already synced below; a close error loses nothing
        var line = codec.encode(event) + "\n"
        let end = try handle.seekToEnd()
        if end > 0 {
            try handle.seek(toOffset: end - 1)
            // A crash mid-write leaves a partial last line: start on a fresh line so this event stays readable.
            if try handle.read(upToCount: 1) != Data([0x0A]) { line = "\n" + line }
            try handle.seekToEnd()
        }
        do {
            try handle.write(contentsOf: Data(line.utf8))
            try handle.synchronize()
        } catch {
            // A failed write must not leave half an event (or an event the screen says was not saved).
            do {
                try handle.truncate(atOffset: end)
            } catch {
                throw PartialWrite(underlying: error)
            }
            throw error
        }
    }

    /// The write failed and the file could not be cut back, so it may now hold part of the event.
    public struct PartialWrite: Error {
        public let underlying: Error
    }
}
