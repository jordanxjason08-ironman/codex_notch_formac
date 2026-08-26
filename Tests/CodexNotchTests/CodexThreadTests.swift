import Foundation
import Testing
@testable import CodexNotch

struct CodexThreadTests {
    @Test
    func prioritizesWaitingThenRunningTasks() {
        let threads = [
            thread(id: "recent", activity: .completed, secondsAgo: 1),
            thread(id: "running", activity: .running, secondsAgo: 20),
            thread(id: "waiting", activity: .waiting, secondsAgo: 30),
            thread(id: "older", activity: .completed, secondsAgo: 50)
        ]

        let visible = CodexThreadSelection.visibleThreads(from: threads)

        #expect(visible.map(\.id) == ["waiting", "running", "recent"])
    }

    @Test
    func createsTheExactCodexTaskDeepLink() {
        let url = CodexDeepLink.threadURL(for: "01abc-task-id")

        #expect(url?.absoluteString == "codex://threads/01abc-task-id")
        #expect(CodexDeepLink.threadURL(for: "") == nil)
    }

    private func thread(
        id: String,
        activity: CodexThreadActivity,
        secondsAgo: TimeInterval
    ) -> CodexThread {
        CodexThread(
            id: id,
            title: id,
            projectName: "project",
            workingDirectory: "/tmp/project",
            rolloutPath: "/tmp/\(id).jsonl",
            updatedAt: Date().addingTimeInterval(-secondsAgo),
            activity: activity
        )
    }
}
