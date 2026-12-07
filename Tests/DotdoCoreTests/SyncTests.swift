import Foundation
import Testing

@testable import DotdoCore

/// Two devices sharing one log through iCloud Drive.
@MainActor
struct SyncTests {
    func at(_ seconds: Int) -> Date { Date(timeIntervalSince1970: 1_800_000_000 + Double(seconds)) }

    @Test func mergeKeepsBothSidesInTimeOrderAndSharedEventsOnce() {
        let shared = [Event(ts: at(0), kind: .projectAdd, id: "p", name: "P")]
        let mac = shared + [
            Event(ts: at(10), kind: .taskAdd, id: "t1", project: "p", title: "on Mac"),
            Event(ts: at(30), kind: .taskDone, id: "t1"),
        ]
        let phone = shared + [Event(ts: at(20), kind: .taskAdd, id: "t2", project: "p", title: "on iPhone")]
        let result = LogMerge.merge(mac, phone)
        #expect(result.events.map(\.id) == ["p", "t1", "t2", "t1"])
        #expect(result.dropped == 0)
        #expect(LogMerge.merge(phone, mac).events == result.events, "the same whichever copy comes first")
    }

    @Test func mergeKeepsAnEventRepeatedInOneCopy() {
        let add = Event(ts: at(0), kind: .projectAdd, id: "p", name: "P")
        let task = Event(ts: at(1), kind: .taskAdd, id: "t", project: "p", title: "T")
        // done, undone, done again inside one second: three identical lines on the Mac
        let mac = [add, task, Event(ts: at(2), kind: .taskDone, id: "t"), Event(ts: at(2), kind: .taskUndo, id: "t"), Event(ts: at(2), kind: .taskDone, id: "t")]
        let result = LogMerge.merge(mac, [add, task])
        #expect(result.events == mac)
        #expect(LogMerge.merge([add, task], mac).events == mac, "also when the repeats are in the second copy")
    }

    @Test func mergeDropsEventsThatNoLongerFit() {
        let shared = [Event(ts: at(0), kind: .projectAdd, id: "p", name: "P")]
        let mac = shared + [Event(ts: at(10), kind: .projectDelete, id: "p")]
        let phone = shared + [Event(ts: at(20), kind: .taskAdd, id: "t", project: "p", title: "into a deleted project")]
        let result = LogMerge.merge(mac, phone)
        #expect(result.events.map(\.kind) == [.projectAdd, .projectDelete])
        #expect(result.dropped == 1)
    }

    @Test func conflictCopyBesideTheLogIsMergedAndRemoved() throws {
        let dir = try tempDir()
        let log = EventLog(url: dir.appendingPathComponent("events.jsonl"))
        let copy = EventLog(url: dir.appendingPathComponent("events 2.jsonl"))
        try log.append(Event(ts: at(0), kind: .projectAdd, id: "p", name: "P"))
        try copy.append(Event(ts: at(0), kind: .projectAdd, id: "p", name: "P"))
        try copy.append(Event(ts: at(5), kind: .taskAdd, id: "t", project: "p", title: "from the other device"))
        let other = EventLog(url: dir.appendingPathComponent("other.jsonl"))
        try other.append(Event(ts: at(1), kind: .projectAdd, id: "x", name: "not a copy"))
        let backup = EventLog(url: dir.appendingPathComponent("events backup.jsonl"))
        try backup.append(Event(ts: at(1), kind: .projectAdd, id: "y", name: "the user's own file"))

        #expect(log.hasConflicts)
        #expect(try log.resolveConflicts() == 1)
        #expect(try log.read().events.map(\.event.id) == ["p", "t"])
        #expect(!FileManager.default.fileExists(atPath: copy.url.path))
        #expect(FileManager.default.fileExists(atPath: other.url.path), "unrelated files are left alone")
        #expect(FileManager.default.fileExists(atPath: backup.url.path), "a file the user named is not an iCloud copy")
        #expect(FileManager.default.fileExists(atPath: dir.appendingPathComponent("events.before-merge.jsonl").path), "the old log is kept")
        #expect(!log.hasConflicts)
    }

    @Test func storeSeesChangesTheOtherDeviceWrote() throws {
        let url = try tempDir().appendingPathComponent("events.jsonl")
        let mac = Store(log: EventLog(url: url))
        let p = try #require(mac.addProject("Shared"))
        let phone = Store(log: EventLog(url: url))
        let t = try #require(phone.addTask("added on iPhone", to: p))

        #expect(mac.board.tasks[t] == nil, "not seen until it syncs")
        mac.syncIfChanged()
        #expect(mac.board.tasks[t]?.title == "added on iPhone")
        #expect(mac.problems.isEmpty)
    }

    @Test func savingFirstPicksUpTheOtherDevicesChanges() throws {
        let url = try tempDir().appendingPathComponent("events.jsonl")
        let mac = Store(log: EventLog(url: url))
        let p = try #require(mac.addProject("Shared"))
        let phone = Store(log: EventLog(url: url))
        let fromPhone = try #require(phone.addTask("from iPhone", to: p))
        let fromMac = try #require(mac.addTask("from Mac", to: p))
        #expect(mac.board.tasks[fromPhone] != nil && mac.board.tasks[fromMac] != nil)
        #expect(Store(log: EventLog(url: url)).board == mac.board)
    }

    @Test func mergeInMovesTasksWithoutDuplicates() throws {
        let dir = try tempDir()
        let local = EventLog(url: dir.appendingPathComponent("local.jsonl"))
        let cloud = EventLog(url: dir.appendingPathComponent("cloud.jsonl"))
        try local.append(Event(ts: at(0), kind: .projectAdd, id: "p", name: "P"))
        try cloud.append(Event(ts: at(3), kind: .projectAdd, id: "q", name: "Q"))
        #expect(try cloud.mergeIn(from: local.url) == 1)
        #expect(try cloud.mergeIn(from: local.url) == 0, "merging again adds nothing")
        #expect(try cloud.read().events.map(\.event.id) == ["p", "q"])
    }
}
