import AppKit
import QuartzCore
import SwiftUI

@MainActor
final class NotchPanelController: NSObject {
    private let taskStore: CodexTaskStore
    private let presentation: PanelPresentation

    private var panel: NotchPanel!
    private var geometry: NotchGeometry
    private var localNotchClickMonitor: Any?
    private var globalNotchClickMonitor: Any?
    private var globalMouseMonitor: Any?
    private var localMouseMonitor: Any?

    init(taskStore: CodexTaskStore) {
        self.taskStore = taskStore

        let screen = NotchGeometry.preferredScreen()
        let fallbackFrame = NSScreen.main?.frame ?? CGRect(x: 0, y: 0, width: 1512, height: 982)
        let geometry = screen.map(NotchGeometry.init(screen:)) ?? NotchGeometry(
            screenFrame: fallbackFrame,
            leftAuxiliaryFrame: nil,
            rightAuxiliaryFrame: nil
        )
        self.geometry = geometry
        self.presentation = PanelPresentation(notchHeight: geometry.notchHeight)

        super.init()
        configurePanel()
    }

    func start() {
        panel.setFrame(geometry.collapsedFrame, display: true)
        panel.orderFrontRegardless()
        installPhysicalNotchClickMonitors()

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(screenConfigurationDidChange),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )
        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(screenConfigurationDidChange),
            name: NSWorkspace.didWakeNotification,
            object: nil
        )
    }

    func stop() {
        removePhysicalNotchClickMonitors()
        removeOutsideClickMonitors()
        NotificationCenter.default.removeObserver(self)
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        panel.orderOut(nil)
    }

    private func configurePanel() {
        let panel = NotchPanel(
            contentRect: geometry.collapsedFrame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 1)
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false
        panel.isMovable = false
        panel.isMovableByWindowBackground = false
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.isFloatingPanel = true
        panel.becomesKeyOnlyIfNeeded = true
        panel.acceptsMouseMovedEvents = false
        panel.animationBehavior = .none
        panel.collectionBehavior = [
            .canJoinAllSpaces,
            .fullScreenAuxiliary,
            .stationary,
            .ignoresCycle
        ]

        let rootView = NotchRootView(
            taskStore: taskStore,
            presentation: presentation,
            togglePanel: { [weak self] in self?.toggle() },
            openThread: { [weak self] thread in self?.open(thread) },
            refresh: { [weak self] in self?.taskStore.refreshNow() },
            quit: { NSApplication.shared.terminate(nil) }
        )
        let hostingView = FirstMouseHostingView(rootView: rootView)
        hostingView.sizingOptions = []
        let contentFrame = NSRect(origin: .zero, size: geometry.collapsedFrame.size)
        hostingView.frame = contentFrame
        hostingView.autoresizingMask = [.width, .height]
        hostingView.layer?.masksToBounds = true

        // Keep SwiftUI's ideal content size from becoming the NSPanel's minimum
        // size. The panel must be able to compress all the way into the 32 pt
        // physical notch while the task UI remains laid out offscreen.
        let containerView = NSView(frame: contentFrame)
        containerView.autoresizesSubviews = true
        containerView.addSubview(hostingView)
        panel.contentView = containerView
        panel.minSize = .zero
        panel.contentMinSize = .zero

        self.panel = panel
    }

    private func toggle() {
        switch presentation.phase {
        case .collapsed:
            openPanel()
        case .expanded:
            closePanel()
        case .opening, .closing:
            break
        }
    }

    private func openPanel() {
        updateGeometry()
        taskStore.refreshNow()
        presentation.phase = .opening
        presentation.isContentVisible = false
        panel.orderFrontRegardless()

        animateFrame(to: geometry.wideStripFrame, duration: 0.13) { [weak self] in
            self?.openPanelVertically()
        }
    }

    private func openPanelVertically() {
        guard presentation.phase == .opening else { return }
        presentation.isContentVisible = true

        animateFrame(to: geometry.expandedFrame, duration: 0.17) { [weak self] in
            guard let self, self.presentation.phase == .opening else { return }
            self.presentation.phase = .expanded
            self.installOutsideClickMonitors()
        }
    }

    private func closePanel() {
        guard presentation.phase == .expanded else { return }
        presentation.phase = .closing
        presentation.isContentVisible = false
        removeOutsideClickMonitors()

        animateFrame(to: geometry.wideStripFrame, duration: 0.12) { [weak self] in
            self?.closePanelHorizontally()
        }
    }

    private func closePanelHorizontally() {
        guard presentation.phase == .closing else { return }

        animateFrame(to: geometry.collapsedFrame, duration: 0.14) { [weak self] in
            guard let self, self.presentation.phase == .closing else { return }
            self.presentation.phase = .collapsed
        }
    }

    private func animateFrame(
        to targetFrame: CGRect,
        duration: TimeInterval,
        completion: @escaping @MainActor () -> Void
    ) {
        let shouldReduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        guard !shouldReduceMotion else {
            panel.setFrame(targetFrame, display: true)
            completion()
            return
        }

        NSAnimationContext.runAnimationGroup { context in
            context.duration = duration
            context.timingFunction = CAMediaTimingFunction(controlPoints: 0.22, 1, 0.36, 1)
            context.allowsImplicitAnimation = true
            panel.animator().setFrame(targetFrame, display: true)
        } completionHandler: {
            Task { @MainActor in
                completion()
            }
        }
    }

    private func open(_ thread: CodexThread) {
        _ = CodexDeepLink.openThread(thread)
        closePanel()
    }

    private func installOutsideClickMonitors() {
        removeOutsideClickMonitors()

        localMouseMonitor = NSEvent.addLocalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown]
        ) { [weak self] event in
            guard let self else { return event }
            if !self.panel.frame.contains(NSEvent.mouseLocation) {
                self.closePanel()
            }
            return event
        }

        globalMouseMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown]
        ) { [weak self] _ in
            Task { @MainActor in
                guard let self, !self.panel.frame.contains(NSEvent.mouseLocation) else { return }
                self.closePanel()
            }
        }
    }

    private func installPhysicalNotchClickMonitors() {
        removePhysicalNotchClickMonitors()

        // The camera cutout is not a drawable screen region, so accessibility
        // clients can consider it "offscreen" even though macOS still reports
        // mouse events there. Listen at the event level and require an actual
        // click inside the exact physical-notch rectangle; movement alone does
        // nothing.
        localNotchClickMonitor = NSEvent.addLocalMonitorForEvents(
            matching: [.leftMouseDown]
        ) { [weak self] event in
            guard let self else { return event }
            guard self.geometry.physicalNotchFrame.contains(NSEvent.mouseLocation) else {
                return event
            }

            self.toggle()
            return nil
        }

        globalNotchClickMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown]
        ) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                guard self.geometry.physicalNotchFrame.contains(NSEvent.mouseLocation) else {
                    return
                }
                self.toggle()
            }
        }
    }

    private func removePhysicalNotchClickMonitors() {
        if let localNotchClickMonitor {
            NSEvent.removeMonitor(localNotchClickMonitor)
            self.localNotchClickMonitor = nil
        }
        if let globalNotchClickMonitor {
            NSEvent.removeMonitor(globalNotchClickMonitor)
            self.globalNotchClickMonitor = nil
        }
    }

    private func removeOutsideClickMonitors() {
        if let localMouseMonitor {
            NSEvent.removeMonitor(localMouseMonitor)
            self.localMouseMonitor = nil
        }
        if let globalMouseMonitor {
            NSEvent.removeMonitor(globalMouseMonitor)
            self.globalMouseMonitor = nil
        }
    }

    private func updateGeometry() {
        guard let screen = NotchGeometry.preferredScreen() else { return }
        geometry = NotchGeometry(screen: screen)
        presentation.notchHeight = geometry.notchHeight
    }

    @objc
    private func screenConfigurationDidChange() {
        updateGeometry()

        switch presentation.phase {
        case .collapsed, .closing:
            panel.setFrame(geometry.collapsedFrame, display: true)
            presentation.phase = .collapsed
            presentation.isContentVisible = false
        case .opening, .expanded:
            panel.setFrame(geometry.expandedFrame, display: true)
            presentation.phase = .expanded
            presentation.isContentVisible = true
            installOutsideClickMonitors()
        }
        panel.orderFrontRegardless()
    }
}
