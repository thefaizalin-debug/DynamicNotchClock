import AppKit
import Combine
import SwiftUI

// MARK: - Dynamic Capsule Layout Metrics

enum NotchMetrics {
    /// Flush near the top edge of the display so the capsule sits cleanly inside the menu bar band
    static let topMargin: CGFloat = 2

    /// Sleek idle pill when nothing is running
    static let idleSize = CGSize(width: 82, height: 28)

    /// Compact live activities (matches Reference Screenshot 1)
    static let compactTimerSize = CGSize(width: 152, height: 32)
    static let compactStopwatchSize = CGSize(width: 152, height: 32)

    /// Larger, balanced horizontal capsule hover previews
    static let hoverPreviewIdleSize = CGSize(width: 288, height: 74)
    static let hoverPreviewActiveSize = CGSize(width: 316, height: 74)

    /// Ringing alarm/timer capsule
    static let alarmRingingSize = CGSize(width: 324, height: 64)

    /// Dashboard width
    static let dashboardWidth: CGFloat = 424

    /// Fixed transparent canvas padding so the panel NEVER resizes during SwiftUI spring animations
    static let shadowPaddingHorizontal: CGFloat = 34
    static let shadowPaddingBottom: CGFloat = 34
    static let maxCanvasHeight: CGFloat = 456

    @MainActor
    static func contentSize(for state: NotchDisplayState, manager: ClockManager) -> CGSize {
        switch state {
        case .idle:
            return idleSize
        case .compactTimer:
            let remaining = manager.primaryTimer?.remainingTime(at: manager.currentDate) ?? 0
            let extra: CGFloat = remaining >= 36000 ? 28 : (remaining >= 3600 ? 20 : 0)
            return CGSize(width: compactTimerSize.width + extra, height: compactTimerSize.height)
        case .compactStopwatch:
            let extra: CGFloat = manager.stopwatchElapsed >= 36000 ? 28 : (manager.stopwatchElapsed >= 3600 ? 20 : 0)
            return CGSize(width: compactStopwatchSize.width + extra, height: compactStopwatchSize.height)
        case .alarmRinging:
            return alarmRingingSize
        case .hoverPreview:
            if manager.stopwatchRunning || (manager.hasActiveStopwatch && !manager.hasActiveTimer) {
                let extra: CGFloat = manager.stopwatchElapsed >= 36000 ? 58 : (manager.stopwatchElapsed >= 3600 ? 40 : 0)
                return CGSize(width: hoverPreviewActiveSize.width + extra, height: hoverPreviewActiveSize.height)
            } else if let timer = manager.primaryTimer {
                let remaining = timer.remainingTime(at: manager.currentDate)
                let extra: CGFloat = remaining >= 36000 ? 58 : (remaining >= 3600 ? 40 : 0)
                return CGSize(width: hoverPreviewActiveSize.width + extra, height: hoverPreviewActiveSize.height)
            }
            return hoverPreviewIdleSize
        case .dashboard:
            let extraBanner: CGFloat = (manager.ringingAlert != nil) ? 54 : 0
            switch manager.selectedTab {
            case .stopwatch:
                let height: CGFloat = manager.stopwatchLaps.isEmpty ? 204 : 334
                return CGSize(width: dashboardWidth, height: height + extraBanner)
            case .timer:
                let height: CGFloat = manager.timers.isEmpty ? 246 : min(388, 256 + CGFloat(manager.timers.count) * 66)
                return CGSize(width: dashboardWidth, height: height + extraBanner)
            case .alarm:
                let base: CGFloat = manager.isNewAlarmEditorOpen ? 364 : (manager.alarms.isEmpty ? 156 : min(344, 120 + CGFloat(manager.alarms.count) * 62))
                return CGSize(width: dashboardWidth, height: base + extraBanner)
            }
        }
    }
}

// MARK: - Borderless Floating Capsule Panel

final class NotchPanel: NSPanel {
    var allowsKeyWindow: Bool = false

    override var canBecomeKey: Bool {
        allowsKeyWindow
    }

    override var canBecomeMain: Bool {
        false
    }

    init(contentRect: NSRect) {
        super.init(
            contentRect: contentRect,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        isFloatingPanel = true
        level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.statusWindow)) + 1)
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        backgroundColor = .clear
        isOpaque = false
        hasShadow = false
        isMovable = false
        isMovableByWindowBackground = false
        hidesOnDeactivate = false
        acceptsMouseMovedEvents = true
        ignoresMouseEvents = true
    }
}

// MARK: - Notch Window Controller (Fixed-Frame Panel + Exact Mouse Passthrough for Silky 60fps Morphs)

@MainActor
final class NotchWindowController: NSObject {
    private let clockManager: ClockManager
    private let panel: NotchPanel
    private var cancellables = Set<AnyCancellable>()
    private var globalMouseMoveMonitor: Any?
    private var localMouseMoveMonitor: Any?
    private var globalClickMonitor: Any?
    private var localClickMonitor: Any?
    private var localKeyMonitor: Any?
    private var screenObserver: NSObjectProtocol?
    private var lastMouseInside: Bool = false

    init(clockManager: ClockManager) {
        self.clockManager = clockManager
        let fixedWidth = NotchMetrics.dashboardWidth + (NotchMetrics.shadowPaddingHorizontal * 2)
        let initialFrame = NSRect(x: 0, y: 0, width: fixedWidth, height: NotchMetrics.maxCanvasHeight)
        self.panel = NotchPanel(contentRect: initialFrame)
        super.init()

        let rootView = NotchRootView(manager: clockManager)
        let hostingView = NSHostingView(rootView: rootView)
        hostingView.wantsLayer = true
        hostingView.layer?.backgroundColor = NSColor.clear.cgColor
        panel.contentView = hostingView

        observeStateChanges()
        observeScreenChanges()
        installInteractionMonitors()
        positionFixedPanel()
    }

    func shutdown() {
        for monitor in [globalMouseMoveMonitor, localMouseMoveMonitor, globalClickMonitor, localClickMonitor, localKeyMonitor] {
            if let monitor {
                NSEvent.removeMonitor(monitor)
            }
        }
        globalMouseMoveMonitor = nil
        localMouseMoveMonitor = nil
        globalClickMonitor = nil
        localClickMonitor = nil
        localKeyMonitor = nil

        if let screenObserver {
            NotificationCenter.default.removeObserver(screenObserver)
            self.screenObserver = nil
        }
    }

    func show() {
        positionFixedPanel()
        panel.orderFrontRegardless()
        updateMousePassthrough(for: NSEvent.mouseLocation)
    }

    func hide() {
        panel.orderOut(nil)
    }

    var isVisible: Bool {
        panel.isVisible
    }

    // MARK: - State & Screen Observation

    private func observeStateChanges() {
        Publishers.CombineLatest(
            clockManager.$isDashboardOpen,
            clockManager.$ringingAlert
        )
        .receive(on: RunLoop.main)
        .sink { [weak self] _ in
            guard let self else { return }
            let state = self.clockManager.displayState
            self.updateKeyWindowPolicy(for: state)
            self.updateMousePassthrough(for: NSEvent.mouseLocation)
        }
        .store(in: &cancellables)
    }

    private func observeScreenChanges() {
        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.positionFixedPanel()
            }
        }
    }

    private func installInteractionMonitors() {
        // Track mouse position across all apps so the fixed panel never blocks clicks outside the capsule
        // AND never calls panel.setFrame() during hover/click animations (eliminates AppKit frame-snap jhatka!)
        globalMouseMoveMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved, .leftMouseDragged]) { [weak self] _ in
            Task { @MainActor in
                self?.handleMouseMove(at: NSEvent.mouseLocation)
            }
        }

        localMouseMoveMonitor = NSEvent.addLocalMonitorForEvents(matching: [.mouseMoved, .leftMouseDragged]) { [weak self] event in
            Task { @MainActor in
                self?.handleMouseMove(at: NSEvent.mouseLocation)
            }
            return event
        }

        globalClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            Task { @MainActor in
                self?.handleOutsideClickIfNeeded(at: NSEvent.mouseLocation)
            }
        }

        localClickMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] event in
            Task { @MainActor in
                self?.handleOutsideClickIfNeeded(at: NSEvent.mouseLocation)
            }
            return event
        }

        localKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return event }
            if event.keyCode == 53, self.clockManager.isDashboardOpen {
                Task { @MainActor in
                    self.clockManager.closeDashboard()
                }
                return nil
            }
            return event
        }
    }

    // MARK: - Exact Screen-Space Capsule Hit Rect & Passthrough

    private func currentCapsuleScreenRect(expandedPadding: CGFloat = 0) -> NSRect {
        let size = NotchMetrics.contentSize(for: clockManager.displayState, manager: clockManager)
        let minX = panel.frame.midX - (size.width / 2.0) - expandedPadding
        let maxY = panel.frame.maxY - NotchMetrics.topMargin + expandedPadding
        let minY = maxY - size.height - (expandedPadding * 2)
        return NSRect(
            x: minX,
            y: minY,
            width: size.width + (expandedPadding * 2),
            height: size.height + (expandedPadding * 2)
        )
    }

    private func handleMouseMove(at screenPoint: NSPoint) {
        if clockManager.followCursorScreen, !clockManager.isDashboardOpen {
            if let screenUnderCursor = NSScreen.screens.first(where: { $0.frame.contains(screenPoint) }),
               abs(screenUnderCursor.frame.midX - panel.frame.midX) > 2 {
                positionFixedPanel(on: screenUnderCursor)
            }
        }

        if clockManager.isDashboardOpen {
            let inside = currentCapsuleScreenRect(expandedPadding: 4).contains(screenPoint)
            panel.ignoresMouseEvents = !(inside || clockManager.showSettingsPopover)
            return
        }

        let pad: CGFloat = clockManager.isHovering ? 10 : 4
        let inside = currentCapsuleScreenRect(expandedPadding: pad).contains(screenPoint)
        if inside != lastMouseInside {
            lastMouseInside = inside
            panel.ignoresMouseEvents = !inside
            clockManager.setHovering(inside)
        }
    }

    private func updateMousePassthrough(for screenPoint: NSPoint) {
        if clockManager.isDashboardOpen {
            let inside = currentCapsuleScreenRect(expandedPadding: 4).contains(screenPoint)
            panel.ignoresMouseEvents = !(inside || clockManager.showSettingsPopover)
        } else if clockManager.ringingAlert != nil {
            let inside = currentCapsuleScreenRect(expandedPadding: 6).contains(screenPoint)
            panel.ignoresMouseEvents = !inside
        } else {
            let pad: CGFloat = clockManager.isHovering ? 10 : 4
            let inside = currentCapsuleScreenRect(expandedPadding: pad).contains(screenPoint)
            panel.ignoresMouseEvents = !inside
        }
    }

    private func handleOutsideClickIfNeeded(at screenPoint: NSPoint) {
        guard clockManager.isDashboardOpen, !clockManager.showSettingsPopover else { return }
        if !currentCapsuleScreenRect(expandedPadding: 4).contains(screenPoint) {
            clockManager.closeDashboard()
        }
    }

    // MARK: - Key Window Policy

    private func updateKeyWindowPolicy(for state: NotchDisplayState) {
        if state == .dashboard {
            panel.allowsKeyWindow = true
            panel.orderFrontRegardless()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.55) { [weak self] in
                guard let self, self.clockManager.displayState == .dashboard else { return }
                self.panel.makeKeyAndOrderFront(nil)
                NSApp.activate(ignoringOtherApps: false)
            }
        } else {
            panel.allowsKeyWindow = false
            if panel.isKeyWindow {
                panel.resignKey()
            }
        }
    }

    // MARK: - Fixed Top-Center Panel Positioning (Never resizes during animations!)

    private func targetScreen() -> NSScreen? {
        if clockManager.followCursorScreen {
            let mouse = NSEvent.mouseLocation
            if let screenUnderCursor = NSScreen.screens.first(where: { $0.frame.contains(mouse) }) {
                return screenUnderCursor
            }
        }
        return NSScreen.main ?? NSScreen.screens.first
    }

    private func positionFixedPanel(on explicitScreen: NSScreen? = nil) {
        guard let screen = explicitScreen ?? targetScreen() else { return }

        let fixedWidth = NotchMetrics.dashboardWidth + (NotchMetrics.shadowPaddingHorizontal * 2)
        let fixedHeight = NotchMetrics.maxCanvasHeight
        let screenFrame = screen.frame
        let originX = (screenFrame.midX - (fixedWidth / 2.0)).rounded()
        let originY = (screenFrame.maxY - fixedHeight).rounded()

        let frame = NSRect(x: originX, y: originY, width: fixedWidth, height: fixedHeight)
        panel.setFrame(frame, display: true, animate: false)
    }
}
