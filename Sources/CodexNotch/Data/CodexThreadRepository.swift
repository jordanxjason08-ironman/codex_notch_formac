import CSQLite
import Foundation

enum CodexDataError: LocalizedError, Sendable {
    case missingDatabase(String)
    case openFailed(String)
    case queryFailed(String)

    var errorDescription: String? {
        switch self {
        case .missingDatabase(let path):
            "找不到 Codex 数据库：\(path)"
        case .openFailed(let message):
            "无法读取 Codex 数据库：\(message)"
        case .queryFailed(let message):
            "Codex 数据查询失败：\(message)"
        }
    }
}

actor CodexThreadRepository {
    private struct ActivityCacheEntry {
        let fileSize: UInt64
        let modificationDate: Date
        let activity: CodexThreadActivity
    }

    private let databaseURL: URL
    private let activityReader: RolloutActivityReader
    private var activityCache: [String: ActivityCacheEntry] = [:]

    init(
        databaseURL: URL = CodexPaths.stateDatabase,
        activityReader: RolloutActivityReader = RolloutActivityReader()
    ) {
        self.databaseURL = databaseURL
        self.activityReader = activityReader
    }

    func loadThreads(limit: Int = 24) throws -> [CodexThread] {
        guard FileManager.default.fileExists(atPath: databaseURL.path) else {
            throw CodexDataError.missingDatabase(databaseURL.path)
        }

        var database: OpaquePointer?
        let flags = SQLITE_OPEN_READONLY | SQLITE_OPEN_FULLMUTEX
        let openResult = sqlite3_open_v2(databaseURL.path, &database, flags, nil)

        guard openResult == SQLITE_OK, let database else {
            let message = database.map { String(cString: sqlite3_errmsg($0)) } ?? "未知错误"
            if let database { sqlite3_close(database) }
            throw CodexDataError.openFailed(message)
        }
        defer { sqlite3_close(database) }

        sqlite3_busy_timeout(database, 250)

        let query = """
            SELECT
                id,
                COALESCE(NULLIF(name, ''), NULLIF(title, ''), NULLIF(preview, ''), '未命名任务') AS display_title,
                cwd,
                rollout_path,
                CASE
                    WHEN recency_at_ms > 0 THEN recency_at_ms
                    WHEN updated_at_ms > 0 THEN updated_at_ms
                    ELSE updated_at * 1000
                END AS display_updated_at_ms
            FROM threads
            WHERE archived = 0
              AND (thread_source IS NULL OR thread_source != 'subagent')
              AND source NOT LIKE '%subagent%'
            ORDER BY display_updated_at_ms DESC
            LIMIT ?1
            """

        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(database, query, -1, &statement, nil) == SQLITE_OK, let statement else {
            throw CodexDataError.queryFailed(String(cString: sqlite3_errmsg(database)))
        }
        defer { sqlite3_finalize(statement) }

        sqlite3_bind_int(statement, 1, Int32(max(1, limit)))

        var threads: [CodexThread] = []
        while true {
            let result = sqlite3_step(statement)
            if result == SQLITE_DONE { break }
            guard result == SQLITE_ROW else {
                throw CodexDataError.queryFailed(String(cString: sqlite3_errmsg(database)))
            }

            let id = stringColumn(statement, index: 0)
            let title = normalizedTitle(stringColumn(statement, index: 1))
            let workingDirectory = stringColumn(statement, index: 2)
            let rolloutPath = stringColumn(statement, index: 3)
            let updatedMilliseconds = sqlite3_column_int64(statement, 4)
            let rolloutURL = URL(fileURLWithPath: rolloutPath, isDirectory: false)

            threads.append(
                CodexThread(
                    id: id,
                    title: title,
                    projectName: projectName(for: workingDirectory),
                    workingDirectory: workingDirectory,
                    rolloutPath: rolloutPath,
                    updatedAt: Date(timeIntervalSince1970: Double(updatedMilliseconds) / 1_000),
                    activity: cachedActivity(for: rolloutURL)
                )
            )
        }

        return threads
    }

    private func cachedActivity(for fileURL: URL) -> CodexThreadActivity {
        guard
            let attributes = try? FileManager.default.attributesOfItem(atPath: fileURL.path),
            let fileSize = (attributes[.size] as? NSNumber)?.uint64Value,
            let modificationDate = attributes[.modificationDate] as? Date
        else {
            return .unknown
        }

        if let cached = activityCache[fileURL.path],
           cached.fileSize == fileSize,
           cached.modificationDate == modificationDate {
            return cached.activity
        }

        let activity = (try? activityReader.activity(at: fileURL)) ?? .unknown
        activityCache[fileURL.path] = ActivityCacheEntry(
            fileSize: fileSize,
            modificationDate: modificationDate,
            activity: activity
        )
        return activity
    }

    private func stringColumn(_ statement: OpaquePointer, index: Int32) -> String {
        guard let value = sqlite3_column_text(statement, index) else { return "" }
        return String(cString: value)
    }

    private func normalizedTitle(_ rawTitle: String) -> String {
        let singleLine = rawTitle
            .replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: "\r", with: " ")
            .split(whereSeparator: { $0.isWhitespace })
            .joined(separator: " ")

        guard singleLine.count > 42 else { return singleLine }
        return String(singleLine.prefix(41)) + "…"
    }

    private func projectName(for workingDirectory: String) -> String {
        let name = URL(fileURLWithPath: workingDirectory, isDirectory: true).lastPathComponent
        return name.isEmpty ? "Codex" : name
    }
}
