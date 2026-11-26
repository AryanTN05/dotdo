import Foundation
import Testing

@testable import DotdoCore

struct BoardTests {
    @Test func taskLifecycle() {
        var b = Board()
        #expect(b.apply(Event(ts: t0, kind: .projectAdd, id: "p-1", name: "Duplex")) == nil)
        #expect(b.apply(Event(ts: t0 + 1, kind: .taskAdd, id: "t-1", project: "p-1", title: "Bench")) == nil)
        #expect(b.tasks["t-1"]?.createdAt == t0 + 1)

        #expect(b.apply(Event(ts: t0 + 2, kind: .taskDone, id: "t-1")) == nil)
        #expect(b.tasks["t-1"]?.completedAt == t0 + 2)
        #expect(b.apply(Event(ts: t0 + 3, kind: .taskDone, id: "t-1")) == nil)
        #expect(b.tasks["t-1"]?.completedAt == t0 + 2, "a repeated done keeps the first time")

        #expect(b.apply(Event(ts: t0 + 4, kind: .taskUndo, id: "t-1")) == nil)
        #expect(b.tasks["t-1"]?.isDone == false)

        #expect(b.apply(Event(ts: t0 + 5, kind: .taskRename, id: "t-1", title: "Bench 8 users")) == nil)
        #expect(b.tasks["t-1"]?.title == "Bench 8 users")

        #expect(b.apply(Event(ts: t0 + 6, kind: .taskDelete, id: "t-1")) == nil)
        #expect(b.tasks["t-1"] == nil)
    }

    @Test func rejectsInconsistentEventsWithoutChangingAnything() {
        var b = Board()
        _ = b.apply(Event(ts: t0, kind: .projectAdd, id: "p-1", name: "A"))
        _ = b.apply(Event(ts: t0, kind: .taskAdd, id: "t-1", project: "p-1", title: "x"))
        _ = b.apply(Event(ts: t0, kind: .taskDelete, id: "t-1"))
        let before = b

        #expect(b.apply(Event(ts: t0, kind: .taskAdd, id: "t-2", project: "p-404", title: "x")) == "unknown project p-404")
        #expect(b.apply(Event(ts: t0, kind: .projectAdd, id: "p-1", name: "again")) == "id p-1 already used")
        #expect(b.apply(Event(ts: t0, kind: .taskAdd, id: "t-1", project: "p-1", title: "reuse")) == "id t-1 already used")
        #expect(b.apply(Event(ts: t0, kind: .taskDone, id: "t-404")) == "unknown task t-404")
        #expect(b.apply(Event(ts: t0, kind: .projectRename, id: "p-404", name: "x")) == "unknown project p-404")
        #expect(b == before)
    }

    @Test func todayShowsOpenTasksAndTodaysDoneOnes() {
        let dayStart = t0 + 86_400
        var b = Board()
        _ = b.apply(Event(ts: t0, kind: .projectAdd, id: "p-1", name: "A"))
        _ = b.apply(Event(ts: t0, kind: .projectAdd, id: "p-2", name: "B"))
        _ = b.apply(Event(ts: t0, kind: .taskAdd, id: "old-open", project: "p-1", title: "1"))
        _ = b.apply(Event(ts: t0, kind: .taskAdd, id: "done-yesterday", project: "p-1", title: "2"))
        _ = b.apply(Event(ts: t0, kind: .taskAdd, id: "done-today", project: "p-1", title: "3"))
        _ = b.apply(Event(ts: t0, kind: .taskAdd, id: "other", project: "p-2", title: "4"))
        _ = b.apply(Event(ts: dayStart - 1, kind: .taskDone, id: "done-yesterday"))
        _ = b.apply(Event(ts: dayStart + 10, kind: .taskDone, id: "done-today"))

        #expect(b.visibleTasks(in: "p-1", since: dayStart).map(\.id) == ["old-open", "done-today"])
        #expect(b.count(in: "p-1", since: dayStart) == DayCount(done: 1, total: 2))
        #expect(b.count(in: nil, since: dayStart) == DayCount(done: 1, total: 3))

        _ = b.apply(Event(ts: dayStart + 20, kind: .projectArchive, id: "p-2"))
        #expect(b.activeProjects.map(\.id) == ["p-1"])
        #expect(b.count(in: nil, since: dayStart) == DayCount(done: 1, total: 2), "archived projects leave the total")
    }

    @Test func orderIsCreationOrderSoTickedRowsDoNotJump() {
        var b = Board()
        _ = b.apply(Event(ts: t0, kind: .projectAdd, id: "p-1", name: "A"))
        for i in 1...4 { _ = b.apply(Event(ts: t0, kind: .taskAdd, id: "t-\(i)", project: "p-1", title: "\(i)")) }
        _ = b.apply(Event(ts: t0 + 1, kind: .taskDone, id: "t-2"))
        #expect(b.visibleTasks(in: "p-1", since: t0).map(\.id) == ["t-1", "t-2", "t-3", "t-4"])
    }
}
