import AppKit
import ApplicationServices
import Foundation
import ServiceManagement

@MainActor
final class SystemIntegrationManager: ObservableObject {
    @Published var launchAtLoginEnabled: Bool = false
    @Published var isAccessibilityTrusted: Bool = false
    @Published var reduceMotionEnabled: Bool = false
    @Published var availableSounds: [String] = []
    @Published var launchAtLoginMessage: String?

    private var activeAlertSound: NSSound?
    private var alertLoopTimer: Timer?
    private var accessibilityPollTimer: Timer?
    private var accessibilityPollRemaining: Int = 0
    private var workspaceObserver: NSObjectProtocol?
    private var distributedAXObserver: NSObjectProtocol?
    private var appActiveObserver: NSObjectProtocol?

    init() {
        // Keep init 100% crash-safe before applicationDidFinishLaunching:
        // Do NOT call UNUserNotificationCenter or SMAppService during init.
        discoverSystemSounds()
        observeAccessibilityDisplayChanges()
        observeAccessibilityTrustChanges()
    }

    func shutdown() {
        stopRingingSound()
        stopAccessibilityPolling()
        if let workspaceObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(workspaceObserver)
            self.workspaceObserver = nil
        }
        if let distributedAXObserver {
            DistributedNotificationCenter.default().removeObserver(distributedAXObserver)
            self.distributedAXObserver = nil
        }
        if let appActiveObserver {
            NotificationCenter.default.removeObserver(appActiveObserver)
            self.appActiveObserver = nil
        }
    }

    // MARK: - System State Refresh (Called safely after launch / when opening Settings)

    func refreshSystemStates() {
        reduceMotionEnabled = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let trusted = AXIsProcessTrusted()
        if isAccessibilityTrusted != trusted {
            isAccessibilityTrusted = trusted
        }
        if isProperAppBundle {
            launchAtLoginEnabled = (SMAppService.mainApp.status == .enabled)
        } else {
            launchAtLoginEnabled = false
        }
    }

    private var isProperAppBundle: Bool {
        Bundle.main.bundleURL.pathExtension == "app" && Bundle.main.bundleIdentifier != nil
    }

    private func observeAccessibilityDisplayChanges() {
        workspaceObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.reduceMotionEnabled = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
            }
        }
    }

    private func observeAccessibilityTrustChanges() {
        // macOS broadcasts com.apple.accessibility.api when TCC Accessibility toggles change
        distributedAXObserver = DistributedNotificationCenter.default().addObserver(
            forName: NSNotification.Name("com.apple.accessibility.api"),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                Task { @MainActor in
                    self?.refreshSystemStates()
                }
            }
        }

        appActiveObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.refreshSystemStates()
            }
        }
    }

    func startAccessibilityPolling(durationSeconds: Int = 60) {
        refreshSystemStates()
        if isAccessibilityTrusted {
            stopAccessibilityPolling()
            return
        }
        stopAccessibilityPolling()
        accessibilityPollRemaining = max(1, durationSeconds)
        accessibilityPollTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                let trusted = AXIsProcessTrusted()
                if self.isAccessibilityTrusted != trusted {
                    self.isAccessibilityTrusted = trusted
                }
                self.accessibilityPollRemaining -= 1
                if trusted || self.accessibilityPollRemaining <= 0 {
                    self.stopAccessibilityPolling()
                }
            }
        }
        if let accessibilityPollTimer {
            RunLoop.main.add(accessibilityPollTimer, forMode: .common)
        }
    }

    func stopAccessibilityPolling() {
        accessibilityPollTimer?.invalidate()
        accessibilityPollTimer = nil
        accessibilityPollRemaining = 0
    }

    // MARK: - Launch at Login

    func setLaunchAtLogin(_ enabled: Bool) {
        launchAtLoginMessage = nil
        guard isProperAppBundle else {
            launchAtLoginEnabled = false
            launchAtLoginMessage = "Move DynamicNotchClock.app to /Applications to enable Launch at Login."
            return
        }

        do {
            if enabled {
                if SMAppService.mainApp.status != .enabled {
                    try SMAppService.mainApp.register()
                }
            } else {
                if SMAppService.mainApp.status == .enabled {
                    try SMAppService.mainApp.unregister()
                }
            }
            launchAtLoginEnabled = (SMAppService.mainApp.status == .enabled)
        } catch {
            launchAtLoginEnabled = (SMAppService.mainApp.status == .enabled)
            launchAtLoginMessage = "Could not update login item: \(error.localizedDescription)"
        }
    }

    // MARK: - Accessibility Permission

    func openAccessibilitySettings() {
        let options: NSDictionary = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true]
        _ = AXIsProcessTrustedWithOptions(options)

        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
        startAccessibilityPolling(durationSeconds: 90)
    }

    // MARK: - Notifications (No-op: alerts display natively in the Dynamic Capsule + system sound)

    func postSystemNotification(title: String, body: String) {
        // Handled directly by AlarmRingingBannerView in the floating capsule + NSSound
        _ = (title, body)
    }

    // MARK: - System Sounds

    private func discoverSystemSounds() {
        let fallback = ["Ping", "Glass", "Hero", "Submarine", "Funk", "Purr", "Sosumi", "Basso", "Pop", "Tink"]
        let soundsDir = URL(fileURLWithPath: "/System/Library/Sounds", isDirectory: true)
        guard let urls = try? FileManager.default.contentsOfDirectory(
            at: soundsDir,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        ) else {
            availableSounds = fallback
            return
        }

        let names = urls
            .filter { ["aiff", "caf", "wav", "m4a"].contains($0.pathExtension.lowercased()) }
            .map { $0.deletingPathExtension().lastPathComponent }
            .sorted()

        availableSounds = names.isEmpty ? fallback : names
    }

    func previewSound(named name: String) {
        if let sound = loadSound(named: name) {
            sound.play()
        } else {
            NSSound.beep()
        }
    }

    func startRingingSound(named name: String) {
        stopRingingSound()

        let playOnce: () -> Void = { [weak self] in
            guard let self else { return }
            if let sound = self.loadSound(named: name) {
                self.activeAlertSound?.stop()
                self.activeAlertSound = sound
                sound.play()
            } else {
                NSSound.beep()
            }
        }

        playOnce()
        alertLoopTimer = Timer.scheduledTimer(withTimeInterval: 2.2, repeats: true) { _ in
            Task { @MainActor in
                playOnce()
            }
        }
        if let alertLoopTimer {
            RunLoop.main.add(alertLoopTimer, forMode: .common)
        }
    }

    func stopRingingSound() {
        alertLoopTimer?.invalidate()
        alertLoopTimer = nil
        activeAlertSound?.stop()
        activeAlertSound = nil
    }

    private func loadSound(named name: String) -> NSSound? {
        if let named = NSSound(named: NSSound.Name(name)) {
            return named.copy() as? NSSound ?? named
        }
        let path = "/System/Library/Sounds/\(name).aiff"
        if FileManager.default.fileExists(atPath: path), let sound = NSSound(contentsOfFile: path, byReference: true) {
            return sound
        }
        return nil
    }
}
