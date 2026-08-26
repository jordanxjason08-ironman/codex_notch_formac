import Foundation

@MainActor
final class CodexTaskStore: ObservableObject {
    @Published private(set) var threads: [CodexThread] = []
    @Published private(set) var errorMessage: String?
    @Published private(set) var isRefreshing = false

    private let repository: CodexThreadRepository
    private var pollingTask: Task<Void, Never>?

    init(repository: CodexThreadRepository = CodexThreadRepository()) {
        self.repository = repository
    }

    var runningCount: Int {
        threads.filter(\.activity.isActive).count
    }

    var visibleThreads: [CodexThread] {
        CodexThreadSelection.visibleThreads(from: threads)
    }

    func start() {
        guard pollingTask == nil else { return }

        pollingTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                await self.refresh()
                try? await Task.sleep(for: .seconds(2))
            }
        }
    }

    func stop() {
        pollingTask?.cancel()
        pollingTask = nil
    }

    func refreshNow() {
        Task { [weak self] in
            await self?.refresh()
        }
    }

    private func refresh() async {
        guard !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }

        do {
            threads = try await repository.loadThreads()
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
