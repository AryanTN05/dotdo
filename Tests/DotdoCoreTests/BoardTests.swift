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

        #expect(b.count(in: "p-1", since: dayStart) == DayCount(done: 1, total: 2))
        #expect(b.count(in: nil, since: dayStart) == DayCount(done: 1, total: 3))

        _ = b.apply(Event(ts: dayStart + 20, kind: .projectArchive, id: "p-2"))
        #expect(b.activeProjects.map(\.id) == ["p-1"])
        #expect(b.count(in: nil, since: dayStart) == DayCount(done: 1, total: 2), "archived projects leave the total")
    }

    @Test func priorityTasksComeFirstThenCreationOrder() {
        var b = Board()
        _ = b.apply(Event(ts: t0, kind: .projectAdd, id: "p-1", name: "A"))
        for i in 1...4 { _ = b.apply(Event(ts: t0, kind: .taskAdd, id: "t-\(i)", project: "p-1", title: "\(i)")) }
        #expect(b.apply(Event(ts: t0, kind: .taskFlag, id: "t-3")) == nil)
        #expect(b.openTasks(in: "p-1").map(\.id) == ["t-3", "t-1", "t-2", "t-4"])
        #expect(b.apply(Event(ts: t0, kind: .taskUnflag, id: "t-3")) == nil)
        #expect(b.openTasks(in: "p-1").map(\.id) == ["t-1", "t-2", "t-3", "t-4"])
        #expect(b.apply(Event(ts: t0, kind: .taskFlag, id: "t-404")) == "unknown task t-404")
    }

    @Test func subtasksStayUnderTheirTaskAndOutOfCounts() {
        var b = Board()
        _ = b.apply(Event(ts: t0, kind: .projectAdd, id: "p-1", name: "A"))
        _ = b.apply(Event(ts: t0, kind: .projectAdd, id: "p-2", name: "B"))
        _ = b.apply(Event(ts: t0, kind: .taskAdd, id: "t-1", project: "p-1", title: "main"))
        #expect(b.apply(Event(ts: t0, kind: .taskAdd, id: "s-1", project: "p-1", title: "sub", parent: "t-1")) == nil)
        #expect(b.apply(Event(ts: t0, kind: .taskAdd, id: "s-2", project: "p-1", title: "sub", parent: "t-1")) == nil)
        _ = b.apply(Event(ts: t0 + 1, kind: .taskDone, id: "s-1"))

        #expect(b.subtasks(of: "t-1").map(\.id) == ["s-1", "s-2"], "done subtasks stay under their task")
        #expect(b.openTasks(in: "p-1").map(\.id) == ["t-1"])
        #expect(b.completedTasks(in: "p-1").isEmpty, "a done subtask isn't a completed main task")
        #expect(b.count(in: "p-1", since: t0) == DayCount(done: 0, total: 1))

        #expect(b.apply(Event(ts: t0, kind: .taskAdd, id: "x", project: "p-1", title: "x", parent: "s-1"))
            == "subtasks can't have subtasks (s-1)")
        #expect(b.apply(Event(ts: t0, kind: .taskAdd, id: "x", project: "p-2", title: "x", parent: "t-1"))
            == "parent t-1 is in another project")
        #expect(b.apply(Event(ts: t0, kind: .taskAdd, id: "x", project: "p-1", title: "x", parent: "t-404"))
            == "unknown parent task t-404")
    }

    @Test func deletingATaskOrProjectTakesWhatBelongsToIt() {
        var b = Board()
        _ = b.apply(Event(ts: t0, kind: .projectAdd, id: "p-1", name: "A"))
        _ = b.apply(Event(ts: t0, kind: .projectAdd, id: "p-2", name: "B"))
        _ = b.apply(Event(ts: t0, kind: .taskAdd, id: "t-1", project: "p-1", title: "main"))
        _ = b.apply(Event(ts: t0, kind: .taskAdd, id: "s-1", project: "p-1", title: "sub", parent: "t-1"))
        _ = b.apply(Event(ts: t0, kind: .taskAdd, id: "t-2", project: "p-2", title: "other"))

        #expect(b.apply(Event(ts: t0, kind: .taskDelete, id: "t-1")) == nil)
        #expect(b.tasks["s-1"] == nil, "its subtasks go with it")
        #expect(b.apply(Event(ts: t0, kind: .projectDelete, id: "p-2")) == nil)
        #expect(b.projects["p-2"] == nil && b.tasks["t-2"] == nil)
        #expect(b.apply(Event(ts: t0, kind: .projectAdd, id: "p-2", name: "again")) == "id p-2 already used")
        #expect(b.apply(Event(ts: t0, kind: .projectDelete, id: "p-2")) == "unknown project p-2")
    }
}
