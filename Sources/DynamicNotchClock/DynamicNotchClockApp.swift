import SwiftUI

@main
struct DynamicNotchClockApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        MenuBarExtra("Dynamic Notch Clock", systemImage: "clock.fill") {
            Button("Open Clock Dashboard") {
                appDelegate.notchController?.show()
                appDelegate.clockManager.openDashboard()
            }

            Divider()

            Button(appDelegate.clockManager.stopwatchRunning ? "Pause Stopwatch" : "Start Stopwatch") {
                appDelegate.notchController?.show()
                appDelegate.clockManager.toggleStopwatch()
            }

            Menu("Quick Timer") {
                ForEach(TimerPreset.defaults) { preset in
                    Button(preset.title) {
                        appDelegate.notchController?.show()
                        appDelegate.clockManager.startNewTimer(duration: preset.duration, label: "\(preset.title) Timer")
                    }
                }
            }

            Button("Alarms…") {
                appDelegate.notchController?.show()
                appDelegate.clockManager.openDashboard(tab: .alarm)
            }

            Divider()

            Button(appDelegate.clockManager.isCaffeineEnabled ? "Disable Keep Awake (Caffeine)" : "Enable Keep Awake (Caffeine)") {
                appDelegate.clockManager.toggleCaffeine()
            }

            Button("Toggle Notch Visibility") {
                appDelegate.toggleNotchVisibility()
            }

            Divider()

            Button("Quit Dynamic Notch Clock") {
                NSApp.terminate(nil)
            }
        }
    }
}
