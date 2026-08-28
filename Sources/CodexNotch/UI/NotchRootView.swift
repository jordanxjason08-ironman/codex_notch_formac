import AppKit
import SwiftUI

struct NotchRootView: View {
    @ObservedObject var taskStore: CodexTaskStore
    @ObservedObject var presentation: PanelPresentation

    let togglePanel: () -> Void
    let openThread: (CodexThread) -> Void
    let refresh: () -> Void
    let quit: () -> Void

    var body: some View {
        ZStack(alignment: .top) {
            NotchPanelShape()
                .fill(Color.black)
                .opacity(presentation.phase.surfaceOpacity)
                .animation(
                    .timingCurve(0.22, 1, 0.36, 1, duration: 0.1),
                    value: presentation.phase
                )

            VStack(spacing: 0) {
                Color.clear
                    .frame(height: presentation.notchHeight)
                    .contentShape(Rectangle())
                    .onTapGesture(perform: togglePanel)
                    .accessibilityLabel("展开或收起 Codex 任务")

                panelContent
                    .opacity(presentation.isContentVisible ? 1 : 0)
                    .offset(y: presentation.isContentVisible ? 0 : -5)
                    .allowsHitTesting(presentation.isContentVisible)
                    .animation(
                        .timingCurve(0.22, 1, 0.36, 1, duration: 0.14),
                        value: presentation.isContentVisible
                    )
            }
        }
        .compositingGroup()
        .clipped()
        .contextMenu {
            Button("立即刷新", action: refresh)
            Divider()
            Button("退出 Codex Notch", action: quit)
        }
    }

    private var panelContent: some View {
        VStack(spacing: 0) {
            header
                .frame(height: 35)

            Rectangle()
                .fill(Color.white.opacity(0.09))
                .frame(height: 1)
                .padding(.horizontal, 16)

            taskList
                .frame(maxHeight: .infinity)
        }
    }

    private var header: some View {
        HStack(spacing: 9) {
            Image(systemName: "terminal.fill")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Color.white.opacity(0.92))

            Text("CODEX")
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .tracking(1.2)
                .foregroundStyle(.white)

            Circle()
                .fill(taskStore.runningCount > 0 ? Color.statusBlue : Color.white.opacity(0.22))
                .frame(width: 5, height: 5)
                .shadow(
                    color: taskStore.runningCount > 0 ? Color.statusBlue.opacity(0.75) : .clear,
                    radius: 4
                )

            Text(headerStatus)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Color.white.opacity(0.48))

            Spacer(minLength: 8)

            if taskStore.isRefreshing {
                ProgressView()
                    .controlSize(.mini)
                    .tint(Color.white.opacity(0.5))
                    .scaleEffect(0.72)
            }

            Button(action: refresh) {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Color.white.opacity(0.5))
                    .frame(width: 22, height: 22)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("立即刷新")
        }
        .padding(.horizontal, 18)
    }

    private var headerStatus: String {
        if taskStore.errorMessage != nil {
            return "暂时无法读取任务"
        }

        switch taskStore.runningCount {
        case 0: return "当前没有活动任务"
        case 1: return "1 个活动任务"
        default: return "\(taskStore.runningCount) 个活动任务"
        }
    }

    @ViewBuilder
    private var taskList: some View {
        let threads = taskStore.visibleThreads

        if threads.isEmpty {
            HStack(spacing: 8) {
                Image(systemName: "checkmark.circle")
                    .foregroundStyle(Color.white.opacity(0.28))
                Text(taskStore.errorMessage ?? "还没有可显示的 Codex 任务")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Color.white.opacity(0.38))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.horizontal, 18)
        } else {
            HStack(spacing: 0) {
                ForEach(Array(threads.enumerated()), id: \.element.id) { index, thread in
                    if index > 0 {
                        Rectangle()
                            .fill(Color.white.opacity(0.08))
                            .frame(width: 1)
                            .padding(.vertical, 13)
                    }

                    TaskCard(thread: thread) {
                        openThread(thread)
                    }
                }
            }
            .padding(.horizontal, 8)
        }
    }
}

private struct TaskCard: View {
    let thread: CodexThread
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .center, spacing: 7) {
                    Circle()
                        .fill(thread.activity.color)
                        .frame(width: 7, height: 7)
                        .shadow(color: thread.activity.color.opacity(0.7), radius: 4)

                    Text(thread.projectName)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Color.white.opacity(0.5))
                        .lineLimit(1)

                    Spacer(minLength: 6)

                    Text(thread.activity.label)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(thread.activity.color.opacity(0.95))
                        .lineLimit(1)
                }

                Text(thread.title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color.white.opacity(0.92))
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .padding(.top, 7)

                Spacer(minLength: 3)

                HStack(spacing: 4) {
                    Text("在 Codex 中打开")
                    Image(systemName: "arrow.up.right")
                }
                .font(.system(size: 9, weight: .medium))
                .foregroundStyle(Color.white.opacity(0.28))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(thread.projectName)，\(thread.title)，\(thread.activity.label)")
    }
}

private extension CodexThreadActivity {
    var label: String {
        switch self {
        case .running: "运行中"
        case .waiting: "等待确认"
        case .completed: "已完成"
        case .failed: "已中止"
        case .unknown: "最近"
        }
    }

    var color: Color {
        switch self {
        case .running: .statusBlue
        case .waiting: .statusAmber
        case .completed: .statusGreen
        case .failed: .statusRed
        case .unknown: Color.white.opacity(0.35)
        }
    }
}

private extension Color {
    static let statusBlue = Color(red: 0.24, green: 0.56, blue: 1.0)
    static let statusAmber = Color(red: 1.0, green: 0.67, blue: 0.24)
    static let statusGreen = Color(red: 0.36, green: 0.84, blue: 0.43)
    static let statusRed = Color(red: 1.0, green: 0.36, blue: 0.38)
}
