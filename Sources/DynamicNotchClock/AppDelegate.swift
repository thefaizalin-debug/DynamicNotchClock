import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let clockManager = ClockManager()
    private(set) var notchController: NotchWindowController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Keep the app as a clean utility without cluttering the Dock
        NSApp.setActivationPolicy(.accessory)
        clockManager.system.refreshSystemStates()
        clockManager.startSystemMonitors()

        let controller = NotchWindowController(clockManager: clockManager)
        self.notchController = controller
        controller.show()
    }

    func applicationWillTerminate(_ notification: Notification) {
        notchController?.shutdown()
        clockManager.shutdown()
    }

    func toggleNotchVisibility() {
        guard let notchController else { return }
        if notchController.isVisible {
            notchController.hide()
        } else {
            notchController.show()
        }
    }
}
