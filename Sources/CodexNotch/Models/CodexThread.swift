import Foundation

enum CodexThreadActivity: String, Sendable {
    case running
    case waiting
    case completed
    case failed
    case unknown

    var isActive: Bool {
        self == .running || self == .waiting
    }

    fileprivate var displayPriority: Int {
        switch self {
        case .waiting: 0
        case .running: 1
        case .failed: 2
        case .completed: 3
        case .unknown: 4
        }
    }
}

struct CodexThread: Identifiable, Equatable, Sendable {
    let id: String
    let title: String
    let projectName: String
    let workingDirectory: String
    let rolloutPath: String
    let updatedAt: Date
    let activity: CodexThreadActivity
}

enum CodexThreadSelection {
    static func visibleThreads(from threads: [CodexThread], maximumCount: Int = 3) -> [CodexThread] {
        guard maximumCount > 0 else { return [] }

        let active = threads
            .filter(\.activity.isActive)
            .sorted { lhs, rhs in
                if lhs.activity.displayPriority != rhs.activity.displayPriority {
                    return lhs.activity.displayPriority < rhs.activity.displayPriority
                }
                return lhs.updatedAt > rhs.updatedAt
            }

        if active.count >= maximumCount {
            return Array(active.prefix(maximumCount))
        }

        let activeIDs = Set(active.map(\.id))
        let recent = threads
            .filter { !activeIDs.contains($0.id) }
            .sorted { $0.updatedAt > $1.updatedAt }

        return active + recent.prefix(maximumCount - active.count)
    }
}
