import AppKit
import Foundation

enum CodexDeepLink {
    static func threadURL(for threadID: String) -> URL? {
        guard !threadID.isEmpty else { return nil }

        var components = URLComponents()
        components.scheme = "codex"
        components.host = "threads"
        components.path = "/\(threadID)"
        return components.url
    }

    @MainActor
    @discardableResult
    static func openThread(_ thread: CodexThread) -> Bool {
        guard let url = threadURL(for: thread.id) else { return false }
        return NSWorkspace.shared.open(url)
    }
}
