import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var taskStore: CodexTaskStore?
    private var panelController: NotchPanelController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApplication.shared.setActivationPolicy(.accessory)

        let taskStore = CodexTaskStore()
        let panelController = NotchPanelController(taskStore: taskStore)

        self.taskStore = taskStore
        self.panelController = panelController

        taskStore.start()
        panelController.start()
    }

    func applicationWillTerminate(_ notification: Notification) {
        taskStore?.stop()
        panelController?.stop()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }
}
