import Foundation
import Testing

@testable import DotdoCore

@MainActor
struct StoreTests {
    @Test func everyChangeSurvivesARestart() throws {
        let url = try tempDir().appendingPathComponent("events.jsonl")
        let store = Store(log: EventLog(url: url))
        let p = try #require(store.addProject("Duplex"))
        let t = try #require(store.addTask("Fix VAD timeout", to: p))
        store.toggleTask(t)
        store.renameProject(p, to: "Duplex v2")

        let reopened = Store(log: EventLog(url: url))
        #expect(reopened.board == store.board)
        #expect(reopened.problems.isEmpty)
        #expect(reopened.board.tasks[t]?.completedAt != nil)
    }

    @Test func subtasksPriorityAndDeletesSurviveARestart() throws {
        let url = try tempDir().appendingPathComponent("events.jsonl")
        let store = Store(log: EventLog(url: url))
        let p = try #require(store.addProject("A"))
        let gone = try #require(store.addProject("B"))
        store.addTask("in B", to: gone)
        let t = try #require(store.addTask("main", to: p))
        let s = try #require(store.addSubtask("step 1", to: t))
        store.toggleFlag(t)
        store.deleteProject(gone)
        #expect(store.addSubtask("nested", to: s) == nil, "one level of subtasks only")

        let reopened = Store(log: EventLog(url: url))
        #expect(reopened.board == store.board)
        #expect(reopened.board.tasks[s]?.parentID == t)
        #expect(reopened.board.tasks[t]?.flagged == true)
        #expect(reopened.board.projects[gone] == nil)
        #expect(reopened.problems.isEmpty)
    }

    @Test func timestampsAreWholeSeconds() throws {
        let url = try tempDir().appendingPathComponent("events.jsonl")
        let store = Store(log: EventLog(url: url), now: { Date(timeIntervalSince1970: 1_795_000_000.73) })
        let p = try #require(store.addProject("A"))
        #expect(store.board.projects[p]?.createdAt == Date(timeIntervalSince1970: 1_795_000_000))
    }

    @Test func badLogLinesAreReportedAndTheRestLoads() throws {
        let url = try tempDir().appendingPathComponent("events.jsonl")
        let good = EventCodec().encode(Event(ts: t0, kind: .projectAdd, id: "p-1", name: "A"))
        let orphan = EventCodec().encode(Event(ts: t0, kind: .taskDone, id: "t-404"))
        try "\(good)\nnot json\n\(orphan)\n".write(to: url, atomically: true, encoding: .utf8)

        let store = Store(log: EventLog(url: url))
        #expect(store.board.projects["p-1"] != nil)
        #expect(store.problems == ["Log line 2: not a JSON event object", "Log line 3: unknown task t-404"])
        #expect(store.canWrite)
    }

    @Test func unreadableLogBlocksWritesAndSaysSo() throws {
        let dir = try tempDir()
        let store = Store(log: EventLog(url: dir))  // a directory, so reading fails
        #expect(!store.canWrite)
        #expect(store.problems.count == 1)
        #expect(store.addProject("A") == nil)
        #expect(store.board.projects.isEmpty)
        #expect(store.problems.last?.hasPrefix("Not saved: the log could not be read") == true)
    }

    @Test func failedSaveLeavesBoardUnchangedAndIsReported() throws {
        let dir = try tempDir()
        let url = dir.appendingPathComponent("events.jsonl")
        let store = Store(log: EventLog(url: url))
        let p = try #require(store.addProject("A"))
        let before = store.board

        try FileManager.default.setAttributes([.posixPermissions: 0o400], ofItemAtPath: url.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path) }

        #expect(store.addTask("will fail", to: p) == nil)
        #expect(store.board == before)
        #expect(store.problems.last?.hasPrefix("Couldn't save to") == true)
    }

    @Test func renameSaysWhetherItSavedSoTheUIKeepsTheText() throws {
        let url = try tempDir().appendingPathComponent("events.jsonl")
        let store = Store(log: EventLog(url: url))
        let p = try #require(store.addProject("A"))
        let t = try #require(store.addTask("x", to: p))
        #expect(store.renameTask(t, to: "x"), "unchanged is a no-op, not a failure")
        #expect(store.renameTask(t, to: "  "), "blank is a no-op, not a failure")

        try FileManager.default.setAttributes([.posixPermissions: 0o400], ofItemAtPath: url.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path) }
        #expect(!store.renameTask(t, to: "y"))
        #expect(!store.renameProject(p, to: "B"))
        #expect(store.board.tasks[t]?.title == "x" && store.board.projects[p]?.name == "A")
    }

    @Test func blankInputIsIgnoredAndNewlinesFlattened() throws {
        let url = try tempDir().appendingPathComponent("events.jsonl")
        let store = Store(log: EventLog(url: url))
        #expect(store.addProject("   \n\t ") == nil)
        #expect(!FileManager.default.fileExists(atPath: url.path), "nothing written for blank input")
        let p = try #require(store.addProject("  two\nlines "))
        #expect(store.board.projects[p]?.name == "two lines")
    }

    @Test func midnightHidesYesterdaysDoneTasks() throws {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = kolkata
        let lateNight = cal.date(from: DateComponents(year: 2026, month: 11, day: 26, hour: 23, minute: 59))!
        var clock = lateNight
        let url = try tempDir().appendingPathComponent("events.jsonl")
        let store = Store(log: EventLog(url: url), now: { clock }, calendar: cal)

        let p = try #require(store.addProject("A"))
        let done = try #require(store.addTask("done late", to: p))
        let open = try #require(store.addTask("still open", to: p))
        store.toggleTask(done)
        #expect(store.board.count(in: nil, since: store.dayStart) == DayCount(done: 1, total: 2))

        clock = lateNight.addingTimeInterval(120)  // 00:01 next day
        store.refreshDay()
        #expect(store.board.openTasks(in: p).map(\.id) == [open])
        #expect(store.board.count(in: nil, since: store.dayStart) == DayCount(done: 0, total: 1))
    }
}
