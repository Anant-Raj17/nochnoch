import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var panelController: NotchPanelController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSWindow.allowsAutomaticWindowTabbing = false
        NSApp.setActivationPolicy(.accessory)

        let panelController = NotchPanelController(coordinator: AppCoordinator.shared)
        panelController.showPanel()
        self.panelController = panelController
    }
}
