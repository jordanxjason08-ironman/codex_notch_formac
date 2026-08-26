import Foundation

enum CodexPaths {
    static var homeDirectory: URL {
        if let configured = ProcessInfo.processInfo.environment["CODEX_HOME"], !configured.isEmpty {
            return URL(fileURLWithPath: configured, isDirectory: true)
        }

        return FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".codex", isDirectory: true)
    }

    static var stateDatabase: URL {
        homeDirectory.appendingPathComponent("state_5.sqlite", isDirectory: false)
    }
}
