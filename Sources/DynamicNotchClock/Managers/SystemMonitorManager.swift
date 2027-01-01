import AppKit
import Foundation
import IOBluetooth
import IOKit.ps
import IOKit
import IOKit.pwr_mgt

// MARK: - Objective-C Bridge for IOBluetooth Connect / Disconnect Notifications

private final class BluetoothNotificationBridge: NSObject {
    var onEvent: ((String, String, Bool, Int?) -> Void)?
    private var connectNotification: IOBluetoothUserNotification?
    private var disconnectNotifications: [String: IOBluetoothUserNotification] = [:]

    func start() {
        stop()
        connectNotification = IOBluetoothDevice.register(
            forConnectNotifications: self,
            selector: #selector(handleConnect(_:device:))
        )

        // Also register disconnect notifications for already-connected devices
        if let paired = IOBluetoothDevice.pairedDevices() as? [IOBluetoothDevice] {
            for device in paired where device.isConnected() {
                registerDisconnect(for: device)
            }
        }
    }

    func stop() {
        connectNotification?.unregister()
        connectNotification = nil
        for (_, notif) in disconnectNotifications {
            notif.unregister()
        }
        disconnectNotifications.removeAll()
    }

    private func registerDisconnect(for device: IOBluetoothDevice) {
        let key = device.addressString ?? device.name ?? UUID().uuidString
        guard disconnectNotifications[key] == nil else { return }
        if let notif = device.register(forDisconnectNotification: self, selector: #selector(handleDisconnect(_:device:))) {
            disconnectNotifications[key] = notif
        }
    }

    @objc private func handleConnect(_ notification: IOBluetoothUserNotification, device: IOBluetoothDevice) {
        registerDisconnect(for: device)
        let name = Self.cleanDeviceName(device)
        let symbol = Self.symbolName(for: device)
        let addr = device.addressString ?? ""
        let initialBattery = Self.queryIORegistryBattery(deviceName: name, address: addr)
        onEvent?(name, symbol, true, initialBattery)

        // Query system_profiler SPBluetoothDataType -json on a background queue (captures HFP/AVRCP headphones, AirPods, earbuds, speakers & HID)
        if initialBattery == nil {
            let fetchBattery: () -> Void = { [weak self] in
                DispatchQueue.global(qos: .userInitiated).async {
                    let pct = Self.queryIORegistryBattery(deviceName: name, address: addr)
                        ?? Self.queryPmsetAccessoriesBattery(deviceName: name)
                        ?? Self.querySystemProfilerBluetoothBattery(deviceName: name, address: addr)
                    if let pct {
                        DispatchQueue.main.async {
                            self?.onEvent?(name, symbol, true, pct)
                        }
                    }
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3, execute: fetchBattery)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2, execute: fetchBattery)
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.5, execute: fetchBattery)
        }
    }

    @objc private func handleDisconnect(_ notification: IOBluetoothUserNotification, device: IOBluetoothDevice) {
        let key = device.addressString ?? device.name ?? ""
        disconnectNotifications[key]?.unregister()
        disconnectNotifications.removeValue(forKey: key)
        let name = Self.cleanDeviceName(device)
        let symbol = Self.symbolName(for: device)
        onEvent?(name, symbol, false, nil)
    }

    /// Parses `pmset -g accps` for connected Bluetooth accessories (AirPods, Beats, headsets, Magic Mouse/Keyboard)
    private static func queryPmsetAccessoriesBattery(deviceName: String) -> Int? {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/pmset")
        proc.arguments = ["-g", "accps"]
        let pipe = Pipe()
        proc.standardOutput = pipe
        proc.standardError = FileHandle.nullDevice
        do { try proc.run() } catch { return nil }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        proc.waitUntilExit()
        guard proc.terminationStatus == 0,
              let text = String(data: data, encoding: .utf8) else {
            return nil
        }

        let normName = deviceName.lowercased()
        for line in text.components(separatedBy: .newlines) {
            let lower = line.lowercased()
            // Match device name tokens (some headsets shorten names in pmset)
            let tokens = normName.split(separator: " ").filter { $0.count >= 3 }
            let matched = (!normName.isEmpty && lower.contains(normName))
                || (!tokens.isEmpty && tokens.allSatisfy { lower.contains($0) })
            guard matched else { continue }

            if let range = line.range(of: #"[0-9]{1,3}%"#, options: .regularExpression) {
                let digits = line[range].dropLast()
                if let val = Int(digits), val >= 0, val <= 100 {
                    return val
                }
            }
        }
        return nil
    }

    /// Parses macOS `system_profiler SPBluetoothDataType -json` for any connected Bluetooth audio/HID battery level
    private static func querySystemProfilerBluetoothBattery(deviceName: String, address: String) -> Int? {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/sbin/system_profiler")
        proc.arguments = ["SPBluetoothDataType", "-json"]
        let pipe = Pipe()
        proc.standardOutput = pipe
        proc.standardError = FileHandle.nullDevice

        do {
            try proc.run()
        } catch {
            return nil
        }

        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        proc.waitUntilExit()
        guard proc.terminationStatus == 0,
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let btList = root["SPBluetoothDataType"] as? [[String: Any]] else {
            return nil
        }

        let normAddr = address.lowercased().replacingOccurrences(of: "-", with: ":")
        let normName = deviceName.lowercased()

        func parsePercent(_ raw: Any?) -> Int? {
            if let num = raw as? Int, num >= 0, num <= 100 { return num }
            if let str = raw as? String {
                let digits = str.trimmingCharacters(in: CharacterSet.decimalDigits.inverted)
                if let val = Int(digits), val >= 0, val <= 100 { return val }
            }
            return nil
        }

        for section in btList {
            guard let connectedArr = section["device_connected"] as? [[String: Any]] else { continue }
            for deviceDict in connectedArr {
                for (keyName, rawProps) in deviceDict {
                    guard let props = rawProps as? [String: Any] else { continue }
                    let entryName = keyName.lowercased()
                    let entryAddr = ((props["device_address"] as? String) ?? "")
                        .lowercased()
                        .replacingOccurrences(of: "-", with: ":")

                    let addrMatch = !normAddr.isEmpty && !entryAddr.isEmpty && entryAddr == normAddr
                    let nameMatch = !normName.isEmpty && (entryName.contains(normName) || normName.contains(entryName))
                    guard addrMatch || nameMatch else { continue }

                    // Check standard Apple keys first
                    for key in ["device_batteryLevelMain", "device_batteryLevel", "device_batteryLevelSingle"] {
                        if let val = parsePercent(props[key]) {
                            return val
                        }
                    }
                    let left = parsePercent(props["device_batteryLevelLeft"])
                    let right = parsePercent(props["device_batteryLevelRight"])
                    if let l = left, let r = right {
                        return min(l, r)
                    }
                    if let single = left ?? right {
                        return single
                    }
                    if let casePct = parsePercent(props["device_batteryLevelCase"]) {
                        return casePct
                    }
                    // Fallback: any key containing "battery"
                    for (k, v) in props where k.lowercased().contains("battery") {
                        if let val = parsePercent(v) {
                            return val
                        }
                    }
                }
            }
        }
        return nil
    }

    /// Reads native macOS IORegistry Bluetooth battery level (instant for HID / Apple peripherals)
    private static func queryIORegistryBattery(deviceName: String, address: String) -> Int? {
        let normAddr = address.lowercased().replacingOccurrences(of: "-", with: ":")
        let normName = deviceName.lowercased()
        let serviceClasses = [
            "AppleDeviceManagementHIDEventService",
            "IOBluetoothHIDDriver",
            "AppleHSBluetoothDevice",
            "BNBTrackpadDevice"
        ]

        for className in serviceClasses {
            guard let matching = IOServiceMatching(className) else { continue }
            var iterator: io_iterator_t = 0
            guard IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iterator) == KERN_SUCCESS else {
                continue
            }
            defer { IOObjectRelease(iterator) }

            while case let entry = IOIteratorNext(iterator), entry != 0 {
                defer { IOObjectRelease(entry) }

                let prod = (IORegistryEntryCreateCFProperty(entry, "Product" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() as? String ?? "").lowercased()
                let entryAddr = (IORegistryEntryCreateCFProperty(entry, "DeviceAddress" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() as? String ?? "").lowercased().replacingOccurrences(of: "-", with: ":")

                let addrMatch = !normAddr.isEmpty && !entryAddr.isEmpty && entryAddr == normAddr
                let nameMatch = !normName.isEmpty && !prod.isEmpty && (prod.contains(normName) || normName.contains(prod))
                guard addrMatch || nameMatch else { continue }

                for key in ["BatteryPercent", "BatteryPercentSingle", "BatteryPercentLeft", "BatteryPercentRight"] {
                    if let val = IORegistryEntryCreateCFProperty(entry, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() as? Int,
                       val >= 0 && val <= 100 {
                        return val
                    }
                }
            }
        }
        return nil
    }

    private static func cleanDeviceName(_ device: IOBluetoothDevice) -> String {
        let raw = (device.name ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return raw.isEmpty ? "Bluetooth Device" : raw
    }

    private static func symbolName(for device: IOBluetoothDevice) -> String {
        let lower = (device.name ?? "").lowercased()
        if lower.contains("airpods max") { return "airpodsmax" }
        if lower.contains("airpods pro") { return "airpodspro" }
        if lower.contains("airpods") { return "airpods" }
        if lower.contains("beats") || lower.contains("headphone") || lower.contains("buds") || lower.contains("earbud") || lower.contains("xm") || lower.contains("qc") {
            return "headphones"
        }
        if lower.contains("speaker") || lower.contains("homepod") || lower.contains("jbl") || lower.contains("bose") || lower.contains("marshall") {
            return "hifispeaker.fill"
        }
        if lower.contains("keyboard") { return "keyboard" }
        if lower.contains("trackpad") { return "rectangle.and.hand.point.up.left.filled" }
        if lower.contains("mouse") { return "computermouse.fill" }
        if lower.contains("controller") || lower.contains("dualshock") || lower.contains("dualsense") || lower.contains("xbox") {
            return "gamecontroller.fill"
        }

        // Fallback to Bluetooth Major Device Class
        let major = device.deviceClassMajor
        switch major {
        case 0x04: // Audio/Video
            return "headphones"
        case 0x05: // Peripheral (HID)
            let minor = device.deviceClassMinor
            if (minor & 0x20) != 0 { return "computermouse.fill" }
            if (minor & 0x10) != 0 { return "keyboard" }
            if (minor & 0x03) == 0x01 || (minor & 0x03) == 0x02 { return "gamecontroller.fill" }
            return "keyboard"
        default:
            return "dot.radiowaves.left.and.right"
        }
    }
}

// MARK: - Native macOS System Monitor (Battery, Bluetooth, Caffeine, Fullscreen)

@MainActor
final class SystemMonitorManager: ObservableObject {
    @Published var isCaffeineEnabled: Bool = false
    @Published var batteryPercentage: Int?
    @Published var isCharging: Bool = false
    @Published var isPluggedIn: Bool = false
    @Published var isFullscreenActive: Bool = false

    var onBannerEvent: ((SystemBannerEvent) -> Void)?

    private var powerRunLoopSource: CFRunLoopSource?
    private var lastKnownPluggedIn: Bool?
    private var lastKnownPercentage: Int?
    private var notifiedLow20: Bool = false
    private var notifiedLow10: Bool = false
    private var notifiedFull100: Bool = false

    private let bluetoothBridge = BluetoothNotificationBridge()
    private var caffeineAssertionID: IOPMAssertionID = 0
    private var hasCaffeineAssertion: Bool = false

    private var fullscreenTimer: Timer?
    private var spaceObserver: NSObjectProtocol?
    private var appActivateObserver: NSObjectProtocol?
    private var isStarted: Bool = false

    func start() {
        guard !isStarted else { return }
        isStarted = true
        startBatteryMonitor()
        startBluetoothMonitor()
        startFullscreenMonitor()
    }

    func shutdown() {
        stopBatteryMonitor()
        bluetoothBridge.stop()
        setCaffeine(false, notify: false)
        stopFullscreenMonitor()
        isStarted = false
    }

    // MARK: - 1. Caffeine (Native IOKit No-Display-Sleep Assertion)

    func toggleCaffeine() {
        setCaffeine(!isCaffeineEnabled, notify: true)
    }

    func setCaffeine(_ enabled: Bool, notify: Bool = true) {
        if enabled {
            if !hasCaffeineAssertion {
                var id: IOPMAssertionID = 0
                let result = IOPMAssertionCreateWithName(
                    kIOPMAssertionTypeNoDisplaySleep as CFString,
                    IOPMAssertionLevel(kIOPMAssertionLevelOn),
                    "DynamicNotchClock Keep Awake" as CFString,
                    &id
                )
                if result == kIOReturnSuccess {
                    caffeineAssertionID = id
                    hasCaffeineAssertion = true
                    isCaffeineEnabled = true
                } else {
                    isCaffeineEnabled = false
                }
            }
        } else {
            if hasCaffeineAssertion {
                IOPMAssertionRelease(caffeineAssertionID)
                caffeineAssertionID = 0
                hasCaffeineAssertion = false
            }
            isCaffeineEnabled = false
        }

        if notify {
            onBannerEvent?(.caffeine(enabled: isCaffeineEnabled))
        }
    }

    // MARK: - 2. Native macOS Battery Monitor (IOKit.ps)

    private func startBatteryMonitor() {
        // Seed initial state silently (no banner on app launch)
        readBatteryState(emitBanner: false)

        let context = Unmanaged.passUnretained(self).toOpaque()
        if let source = IOPSNotificationCreateRunLoopSource({ ctx in
            guard let ctx else { return }
            let monitor = Unmanaged<SystemMonitorManager>.fromOpaque(ctx).takeUnretainedValue()
            Task { @MainActor in
                monitor.readBatteryState(emitBanner: true)
            }
        }, context)?.takeRetainedValue() {
            powerRunLoopSource = source
            CFRunLoopAddSource(CFRunLoopGetMain(), source, .defaultMode)
        }
    }

    private func stopBatteryMonitor() {
        if let source = powerRunLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .defaultMode)
            powerRunLoopSource = nil
        }
    }

    private func readBatteryState(emitBanner: Bool) {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef],
              !list.isEmpty else {
            batteryPercentage = nil
            return
        }

        for ps in list {
            guard let desc = IOPSGetPowerSourceDescription(info, ps)?.takeUnretainedValue() as? [String: Any] else {
                continue
            }
            // Only track internal battery sources
            if let type = desc[kIOPSTypeKey as String] as? String,
               type != kIOPSInternalBatteryType as String {
                continue
            }

            let current = desc[kIOPSCurrentCapacityKey as String] as? Int ?? 0
            let maxCap = max(1, desc[kIOPSMaxCapacityKey as String] as? Int ?? 100)
            let pct = min(100, max(0, Int((Double(current) / Double(maxCap) * 100.0).rounded())))
            let charging = (desc[kIOPSIsChargingKey as String] as? Bool) ?? false
            let sourceState = desc[kIOPSPowerSourceStateKey as String] as? String
            let pluggedIn = (sourceState == (kIOPSACPowerValue as String)) || charging

            batteryPercentage = pct
            isCharging = charging
            isPluggedIn = pluggedIn

            defer {
                lastKnownPluggedIn = pluggedIn
                lastKnownPercentage = pct
            }

            guard emitBanner else {
                notifiedLow20 = pct <= 20
                notifiedLow10 = pct <= 10
                notifiedFull100 = (pluggedIn && pct >= 100)
                return
            }

            // Reset thresholds as battery moves back out of range
            if pct > 22 { notifiedLow20 = false }
            if pct > 12 { notifiedLow10 = false }
            if pct < 99 || !pluggedIn { notifiedFull100 = false }

            // 1. Charger plugged or unplugged
            if let prevPlugged = lastKnownPluggedIn, prevPlugged != pluggedIn {
                onBannerEvent?(.battery(
                    percentage: pct,
                    isCharging: charging,
                    isPluggedIn: pluggedIn,
                    isLow: !pluggedIn && pct <= 20
                ))
                return
            }

            // 2. Reached 100% charged
            if pluggedIn && pct >= 100 && !notifiedFull100 {
                notifiedFull100 = true
                onBannerEvent?(.battery(percentage: 100, isCharging: false, isPluggedIn: true, isLow: false))
                return
            }

            // 3. Low battery thresholds (20% and 10%) while unplugged
            if !pluggedIn {
                if pct <= 10 && !notifiedLow10 {
                    notifiedLow10 = true
                    notifiedLow20 = true
                    onBannerEvent?(.battery(percentage: pct, isCharging: false, isPluggedIn: false, isLow: true))
                    return
                } else if pct <= 20 && !notifiedLow20 {
                    notifiedLow20 = true
                    onBannerEvent?(.battery(percentage: pct, isCharging: false, isPluggedIn: false, isLow: true))
                    return
                }
            }
            return
        }
    }

    // MARK: - 3. Native macOS Bluetooth Monitor (IOBluetooth)

    private func startBluetoothMonitor() {
        guard Bundle.main.object(forInfoDictionaryKey: "NSBluetoothAlwaysUsageDescription") != nil else {
            return
        }
        bluetoothBridge.onEvent = { [weak self] name, symbol, connected, battery in
            Task { @MainActor in
                self?.onBannerEvent?(.bluetooth(deviceName: name, symbolName: symbol, isConnected: connected, batteryPercent: battery))
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            self?.bluetoothBridge.start()
        }
    }

    // MARK: - 4. Fullscreen App Detection (Zero Accessibility Permission Required)

    private func startFullscreenMonitor() {
        let ws = NSWorkspace.shared.notificationCenter
        spaceObserver = ws.addObserver(
            forName: NSWorkspace.activeSpaceDidChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.refreshFullscreenState()
            }
        }

        appActivateObserver = ws.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.refreshFullscreenState()
            }
        }

        fullscreenTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.refreshFullscreenState()
            }
        }
        if let fullscreenTimer {
            RunLoop.main.add(fullscreenTimer, forMode: .common)
        }
        refreshFullscreenState()
    }

    private func stopFullscreenMonitor() {
        fullscreenTimer?.invalidate()
        fullscreenTimer = nil
        let ws = NSWorkspace.shared.notificationCenter
        if let spaceObserver {
            ws.removeObserver(spaceObserver)
            self.spaceObserver = nil
        }
        if let appActivateObserver {
            ws.removeObserver(appActivateObserver)
            self.appActivateObserver = nil
        }
    }

    func refreshFullscreenState(for screen: NSScreen? = nil) {
        let activeScreen = screen ?? NSScreen.main ?? NSScreen.screens.first
        guard let activeScreen else {
            if isFullscreenActive { isFullscreenActive = false }
            return
        }

        let detected = Self.isFrontmostAppFullscreen(on: activeScreen)
        if isFullscreenActive != detected {
            isFullscreenActive = detected
        }
    }

    private static func isFrontmostAppFullscreen(on screen: NSScreen) -> Bool {
        guard let frontApp = NSWorkspace.shared.frontmostApplication,
              frontApp.bundleIdentifier != Bundle.main.bundleIdentifier,
              frontApp.bundleIdentifier != "com.apple.finder" else {
            return false
        }

        let frontPID = frontApp.processIdentifier
        let screenW = screen.frame.width
        let screenH = screen.frame.height

        guard let infoList = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else {
            return false
        }

        for info in infoList {
            guard let pid = info[kCGWindowOwnerPID as String] as? pid_t,
                  pid == frontPID,
                  let layer = info[kCGWindowLayer as String] as? Int,
                  layer == 0,
                  let boundsDict = info[kCGWindowBounds as String] as? [String: CGFloat],
                  let w = boundsDict["Width"],
                  let h = boundsDict["Height"] else {
                continue
            }

            // Native macOS fullscreen window fills the entire display frame (height covers menu bar area too)
            if w >= screenW - 2 && h >= screenH - 2 {
                return true
            }
        }

        return false
    }
}
