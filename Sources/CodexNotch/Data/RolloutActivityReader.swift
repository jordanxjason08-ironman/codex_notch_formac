import Foundation

struct RolloutActivityReader: Sendable {
    private let maximumTailBytes: UInt64

    init(maximumTailBytes: UInt64 = 192 * 1024) {
        self.maximumTailBytes = maximumTailBytes
    }

    func activity(at fileURL: URL) throws -> CodexThreadActivity {
        let attributes = try FileManager.default.attributesOfItem(atPath: fileURL.path)
        let fileSize = (attributes[.size] as? NSNumber)?.uint64Value ?? 0
        let modificationDate = attributes[.modificationDate] as? Date
        guard fileSize > 0 else { return .unknown }

        let handle = try FileHandle(forReadingFrom: fileURL)
        defer { try? handle.close() }

        let offset = fileSize > maximumTailBytes ? fileSize - maximumTailBytes : 0
        try handle.seek(toOffset: offset)
        var data = try handle.readToEnd() ?? Data()

        if offset > 0, let firstNewline = data.firstIndex(of: 0x0A) {
            let nextIndex = data.index(after: firstNewline)
            data = Data(data[nextIndex...])
        }

        let lines = String(decoding: data, as: UTF8.self)
            .split(separator: "\n", omittingEmptySubsequences: true)

        var sawProgressAfterPotentialWait = false

        for line in lines.reversed() {
            guard
                let lineData = line.data(using: .utf8),
                let root = try? JSONSerialization.jsonObject(with: lineData) as? [String: Any],
                let payload = root["payload"] as? [String: Any],
                let payloadType = payload["type"] as? String
            else {
                continue
            }

            switch payloadType {
            case "task_complete":
                return .completed
            case "turn_aborted", "task_failed":
                return .failed
            case "exec_approval_request", "apply_patch_approval_request", "request_user_input":
                if !sawProgressAfterPotentialWait {
                    return .waiting
                }
            case "task_started":
                return .running
            case "agent_reasoning", "reasoning", "agent_message", "message",
                 "custom_tool_call", "custom_tool_call_output", "function_call",
                 "function_call_output", "mcp_tool_call_end", "patch_apply_end":
                sawProgressAfterPotentialWait = true
            default:
                continue
            }
        }

        // Very long turns can push `task_started` outside the bounded tail. A
        // recently changing rollout with agent/tool progress is still active;
        // the freshness limit avoids treating abandoned sessions as running
        // forever if Codex was force-quit before writing a terminal event.
        if sawProgressAfterPotentialWait,
           let modificationDate,
           Date().timeIntervalSince(modificationDate) < 10 * 60 {
            return .running
        }

        return .unknown
    }
}
