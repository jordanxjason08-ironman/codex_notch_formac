import Foundation
import Testing
@testable import CodexNotch

struct RolloutActivityReaderTests {
    @Test
    func reportsRunningAfterATaskStarts() throws {
        let url = try temporaryRollout(
            payloadTypes: ["task_started", "agent_reasoning", "custom_tool_call_output"]
        )
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

        #expect(try RolloutActivityReader().activity(at: url) == .running)
    }

    @Test
    func reportsRunningFromRecentProgressWhenTaskStartIsOutsideTheTail() throws {
        let url = try temporaryRollout(payloadTypes: ["agent_reasoning", "custom_tool_call"])
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

        #expect(try RolloutActivityReader().activity(at: url) == .running)
    }

    @Test
    func doesNotKeepAnAbandonedProgressOnlyRolloutRunningForever() throws {
        let url = try temporaryRollout(payloadTypes: ["agent_reasoning"])
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        try FileManager.default.setAttributes(
            [.modificationDate: Date().addingTimeInterval(-11 * 60)],
            ofItemAtPath: url.path
        )

        #expect(try RolloutActivityReader().activity(at: url) == .unknown)
    }

    @Test
    func reportsWaitingWhenTheLatestLifecycleEventNeedsInput() throws {
        let url = try temporaryRollout(
            payloadTypes: ["task_started", "agent_reasoning", "request_user_input"]
        )
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

        #expect(try RolloutActivityReader().activity(at: url) == .waiting)
    }

    @Test
    func reportsCompletedAfterTaskCompletion() throws {
        let url = try temporaryRollout(
            payloadTypes: ["task_started", "agent_reasoning", "task_complete"]
        )
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

        #expect(try RolloutActivityReader().activity(at: url) == .completed)
    }

    private func temporaryRollout(payloadTypes: [String]) throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent("rollout.jsonl")

        let contents = payloadTypes
            .map { "{\"payload\":{\"type\":\"\($0)\"}}" }
            .joined(separator: "\n") + "\n"
        try Data(contents.utf8).write(to: url)
        return url
    }
}
