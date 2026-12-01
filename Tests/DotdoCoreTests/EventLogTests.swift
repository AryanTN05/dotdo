import Foundation
import Testing

@testable import DotdoCore

func tempDir() throws -> URL {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent("dotdo-tests-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    return dir
}

let kolkata = TimeZone(identifier: "Asia/Kolkata")!
let t0 = Date(timeIntervalSince1970: 1_795_000_000)  // whole seconds, so encode/decode is exact

struct EventLogTests {
    @Test func linesHaveFixedKeyOrderAndLocalOffset() {
        let codec = EventCodec(timeZone: kolkata)
        let line = codec.encode(Event(ts: t0, kind: .taskAdd, id: "t-1", project: "p-1", title: "Ship it"))
        #expect(line == #"{"ts":"2026-11-18T16:36:40+05:30","ev":"task.add","id":"t-1","project":"p-1","title":"Ship it"}"#)
    }

    @Test func subtaskParentIsWrittenAfterTheOtherKeys() throws {
        let codec = EventCodec(timeZone: kolkata)
        let line = codec.encode(Event(ts: t0, kind: .taskAdd, id: "s-1", project: "p-1", title: "x", parent: "t-1"))
        #expect(line == #"{"ts":"2026-11-18T16:36:40+05:30","ev":"task.add","id":"s-1","project":"p-1","title":"x","parent":"t-1"}"#)
        #expect(try codec.decode(Data(line.utf8)).get().parent == "t-1")
    }

    @Test func roundTripKeepsAwkwardText() throws {
        let log = EventLog(url: try tempDir().appendingPathComponent("events.jsonl"))
        let awkward = "say \"hi\" \\ tab\there\nnew line ✓ 日本 \u{1}"
        let events = [
            Event(ts: t0, kind: .projectAdd, id: "p-1", name: awkward),
            Event(ts: t0 + 1, kind: .taskAdd, id: "t-1", project: "p-1", title: awkward),
            Event(ts: t0 + 2, kind: .taskDone, id: "t-1"),
        ]
        for event in events { try log.append(event) }
        let read = try log.read()
        #expect(read.issues.isEmpty)
        #expect(read.events.map(\.event) == events)
        #expect(read.events.map(\.line) == [1, 2, 3])
    }

    @Test func missingFileIsEmptyAndNotCreated() throws {
        let url = try tempDir().appendingPathComponent("events.jsonl")
        let read = try EventLog(url: url).read()
        #expect(read.events.isEmpty && read.issues.isEmpty)
        #expect(!FileManager.default.fileExists(atPath: url.path))
    }

    @Test func badLinesAreSkippedAndReportedWithLineNumbers() throws {
        let url = try tempDir().appendingPathComponent("events.jsonl")
        let good = EventCodec().encode(Event(ts: t0, kind: .projectAdd, id: "p-1", name: "A"))
        let lines = [
            good,
            "garbage",
            #"{"ts":"2026-11-18T16:56:40Z","ev":"task.explode","id":"x"}"#,
            #"{"ts":"yesterday","ev":"task.done","id":"x"}"#,
            #"{"ts":"2026-11-18T16:56:40Z","ev":"task.add","id":"t-9","project":"p-1"}"#,
            "",
            good.replacingOccurrences(of: "p-1", with: "p-2"),
        ]
        try (lines.joined(separator: "\n") + "\n").write(to: url, atomically: true, encoding: .utf8)
        let read = try EventLog(url: url).read()
        #expect(read.events.map(\.line) == [1, 7])
        #expect(read.issues.map(\.description) == [
            "line 2: not a JSON event object",
            "line 3: unknown event \"task.explode\"",
            "line 4: bad timestamp \"yesterday\"",
            "line 5: missing \"title\"",
        ])
    }

    @Test func appendAfterCrashTruncatedLineStartsOnFreshLine() throws {
        let url = try tempDir().appendingPathComponent("events.jsonl")
        let codec = EventCodec()
        let good = codec.encode(Event(ts: t0, kind: .projectAdd, id: "p-1", name: "A"))
        try (good + "\n" + #"{"ts":"2026-11"#).write(to: url, atomically: true, encoding: .utf8)  // no trailing newline

        let log = EventLog(url: url)
        try log.append(Event(ts: t0 + 5, kind: .projectAdd, id: "p-2", name: "B"))

        let read = try log.read()
        #expect(read.events.map(\.event.id) == ["p-1", "p-2"])
        #expect(read.issues == [LogIssue(line: 2, reason: "not a JSON event object")])
    }

    @Test func unreadableOrUnwritablePathThrows() throws {
        let dir = try tempDir()  // a directory where the file should be
        let log = EventLog(url: dir)
        #expect(throws: (any Error).self) { try log.read() }
        #expect(throws: (any Error).self) { try log.append(Event(ts: t0, kind: .taskDone, id: "t-1")) }
    }
}
