import AppKit
import Combine
import SwiftUI

// MARK: - Dynamic Capsule Layout Metrics

enum NotchMetrics {
    /// Flush near the top edge of the display so the capsule sits cleanly inside the menu bar band
    static let topMargin: CGFloat = 2

    /// Ultra-sleek compact idle pill when nothing is running
    static let idleSize = CGSize(width: 68, height: 24)

    /// Compact live activities (macOS 27.3 Liquid Glass Live Activity circular ring pill + crisp digits)
    static let compactTimerSize = CGSize(width: 150, height: 32)
    static let compactStopwatchSize = CGSize(width: 138, height: 29)

    /// Luxurious, spacious horizontal hover previews (macOS 27.3 2-row Live Activity Timer card)
    static let hoverPreviewIdleSize = CGSize(width: 332, height: 74)
    static let hoverPreviewActiveSize = CGSize(width: 352, height: 68)
    static let hoverPreviewTimerSize = CGSize(width: 388, height: 118)

    /// iPhone Face ID Dynamic Island style square-squircle alert for ringing Alarm / finished Timer
    static let alarmRingingSize = CGSize(width: 246, height: 252)

    /// Spacious flagship dashboard width
    static let dashboardWidth: CGFloat = 436

    /// Fixed transparent canvas padding so the panel NEVER resizes during SwiftUI animations
    static let shadowPaddingHorizontal: CGFloat = 34
    static let shadowPaddingBottom: CGFloat = 34
    static let maxCanvasHeight: CGFloat = 532

    @MainActor
    static func contentSize(for state: NotchDisplayState, manager: ClockManager) -> CGSize {
        switch state {
        case .idle:
            if !manager.dropTrayItems.isEmpty {
                return CGSize(width: 90, height: 24)
            }
            return idleSize
        case .systemBanner:
            switch manager.activeSystemBanner {
            case .battery:
                return CGSize(width: 228, height: 38)
            case .bluetooth:
                return CGSize(width: 238, height: 40)
            case .caffeine:
                return CGSize(width: 172, height: 34)
            case nil:
                return idleSize
            }
        case .dropTray:
            return CGSize(width: 314, height: 98)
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
            let activeCount = manager.activeHoverActivityCount
            if activeCount >= 2 {
                let visibleCards = min(3, activeCount)
                let hasLongDuration = manager.stopwatchElapsed >= 3600
                    || manager.activeTimers.contains { $0.remainingTime(at: manager.currentDate) >= 3600 }
                let width: CGFloat = hasLongDuration ? 416 : 378
                let height: CGFloat = CGFloat(visibleCards) * 64.0 + CGFloat(visibleCards - 1) * 9.0
                return CGSize(width: width, height: height)
            }
            if manager.stopwatchRunning || (manager.hasActiveStopwatch && !manager.hasActiveTimer) {
                let extra: CGFloat = manager.stopwatchElapsed >= 36000 ? 58 : (manager.stopwatchElapsed >= 3600 ? 40 : 0)
                return CGSize(width: hoverPreviewActiveSize.width + extra, height: hoverPreviewActiveSize.height)
            } else if let timer = manager.primaryTimer {
                let remaining = timer.remainingTime(at: manager.currentDate)
                let extra: CGFloat = remaining >= 36000 ? 64 : (remaining >= 3600 ? 44 : 0)
                return CGSize(width: hoverPreviewTimerSize.width + extra, height: hoverPreviewTimerSize.height)
            }
            if !manager.dropTrayItems.isEmpty {
                return CGSize(width: hoverPreviewIdleSize.width + 42, height: hoverPreviewIdleSize.height)
            }
            return hoverPreviewIdleSize
        case .dashboard:
            let extraBanner: CGFloat = (manager.ringingAlert != nil) ? 54 : 0
            switch manager.selectedTab {
            case .stopwatch:
                let height: CGFloat = manager.stopwatchLaps.isEmpty ? 276 : 412
                return CGSize(width: dashboardWidth, height: height + extraBanner)
            case .timer:
                let height: CGFloat = manager.timers.count <= 1 ? 248 : min(454, 256 + CGFloat(manager.timers.count - 1) * 84)
                return CGSize(width: dashboardWidth, height: height + extraBanner)
            case .alarm:
                let base: CGFloat = manager.isNewAlarmEditorOpen ? 412 : (manager.alarms.isEmpty ? 250 : min(404, 154 + CGFloat(manager.alarms.count) * 68))
                return CGSize(width: dashboardWidth, height: base + extraBanner)
            }
        }
    }
}

// MARK: - First-Mouse Hosting View (Ensures buttons work on the very first click even in non-activating panels)

final class FirstMouseHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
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

    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        frameRect
    }

    init(contentRect: NSRect) {
        super.init(
            contentRect: contentRect,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        isFloatingPanel = true
        level = .popUpMenu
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
    private var screenObserver: NSObjectProtocol?
    private var lastMouseInside: Bool = false
    private var idleDragPasteboardChangeCount: Int = NSPasteboard(name: .drag).changeCount
    private var dashboardAutoCloseWorkItem: DispatchWorkItem?

    init(clockManager: ClockManager) {
        self.clockManager = clockManager
        let fixedWidth = NotchMetrics.dashboardWidth + (NotchMetrics.shadowPaddingHorizontal * 2)
        let initialFrame = NSRect(x: 0, y: 0, width: fixedWidth, height: NotchMetrics.maxCanvasHeight)
        self.panel = NotchPanel(contentRect: initialFrame)
        super.init()

        let rootView = NotchRootView(manager: clockManager)
        let hostingView = FirstMouseHostingView(rootView: rootView)
        hostingView.wantsLayer = true
        hostingView.layer?.backgroundColor = NSColor.clear.cgColor
        panel.contentView = hostingView

        observeStateChanges()
        observeScreenChanges()
        installInteractionMonitors()
        positionFixedPanel()
    }

    func shutdown() {
        for monitor in [globalMouseMoveMonitor, localMouseMoveMonitor, globalClickMonitor, localClickMonitor] {
            if let monitor {
                NSEvent.removeMonitor(monitor)
            }
        }
        globalMouseMoveMonitor = nil
        localMouseMoveMonitor = nil
        globalClickMonitor = nil
        localClickMonitor = nil

        dashboardAutoCloseWorkItem?.cancel()
        dashboardAutoCloseWorkItem = nil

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
        Publishers.CombineLatest4(
            clockManager.$isDashboardOpen,
            clockManager.$ringingAlert,
            clockManager.$isFullscreenAppActive,
            clockManager.$isDropTrayPinned
        )
        .receive(on: RunLoop.main)
        .sink { [weak self] _ in
            guard let self else { return }
            let state = self.clockManager.displayState
            if state != .dashboard {
                self.dashboardAutoCloseWorkItem?.cancel()
                self.dashboardAutoCloseWorkItem = nil
                self.lastMouseInside = false
            }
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

        // Detect ONLY real Finder/Desktop file drags (drag pasteboard changeCount must increment during this drag;
        // dragging an app window never changes the drag pasteboard, so window drags will NEVER trigger Drop Tray!)
        let isDragging = (NSEvent.pressedMouseButtons & 1) != 0
        let dragPB = NSPasteboard(name: .drag)
        if !isDragging {
            idleDragPasteboardChangeCount = dragPB.changeCount
            if clockManager.isFileDragOverNotch {
                clockManager.isFileDragOverNotch = false
            }
        } else if !clockManager.isDashboardOpen {
            let isFreshFileDrag = (dragPB.changeCount != idleDragPasteboardChangeCount)
                && (dragPB.types?.contains(.fileURL) == true)
            if isFreshFileDrag {
                let dropZone = NSRect(
                    x: panel.frame.midX - 172,
                    y: panel.frame.maxY - 118,
                    width: 344,
                    height: 118
                )
                let inDropZone = dropZone.contains(screenPoint)
                if clockManager.isFileDragOverNotch != inDropZone {
                    clockManager.isFileDragOverNotch = inDropZone
                }
                panel.ignoresMouseEvents = !inDropZone
                return
            }
        }

        // Stay completely click-through when auto-hidden in a fullscreen app
        if clockManager.shouldHideInFullscreen {
            if lastMouseInside {
                lastMouseInside = false
                clockManager.setHovering(false)
            }
            panel.ignoresMouseEvents = true
            return
        }

        if clockManager.isDashboardOpen {
            let inside = currentCapsuleScreenRect(expandedPadding: 4).contains(screenPoint)
            panel.ignoresMouseEvents = !(inside || clockManager.showSettingsPopover)

            // Fast-path: cancel any pending close immediately when cursor is in safe zone
            if currentCapsuleScreenRect(expandedPadding: 44).contains(screenPoint)
                || clockManager.showSettingsPopover
                || (panel.firstResponder is NSTextView)
                || isDragging {
                if dashboardAutoCloseWorkItem != nil {
                    dashboardAutoCloseWorkItem?.cancel()
                    dashboardAutoCloseWorkItem = nil
                }
                return
            }

            let isHoveringChildWindow = NSApp.windows.contains { win in
                win !== panel && win.isVisible && win.frame.insetBy(dx: -16, dy: -16).contains(screenPoint)
            }
            if isHoveringChildWindow {
                dashboardAutoCloseWorkItem?.cancel()
                dashboardAutoCloseWorkItem = nil
            } else if dashboardAutoCloseWorkItem == nil {
                let work = DispatchWorkItem { [weak self] in
                    guard let self else { return }
                    self.dashboardAutoCloseWorkItem = nil
                    guard self.clockManager.isDashboardOpen,
                          !self.clockManager.showSettingsPopover,
                          !(self.panel.firstResponder is NSTextView),
                          NSEvent.pressedMouseButtons == 0 else { return }
                    let currentPoint = NSEvent.mouseLocation
                    let hoveringChild = NSApp.windows.contains { win in
                        win !== self.panel && win.isVisible && win.frame.insetBy(dx: -16, dy: -16).contains(currentPoint)
                    }
                    if !self.currentCapsuleScreenRect(expandedPadding: 44).contains(currentPoint) && !hoveringChild {
                        self.clockManager.closeDashboard()
                    }
                }
                dashboardAutoCloseWorkItem = work
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.22, execute: work)
            }
            return
        }

        if clockManager.ringingAlert != nil {
            let inside = currentCapsuleScreenRect(expandedPadding: 8).contains(screenPoint)
            panel.ignoresMouseEvents = !inside
            return
        }

        if clockManager.isDropTrayPinned {
            let inside = currentCapsuleScreenRect(expandedPadding: 10).contains(screenPoint)
            panel.ignoresMouseEvents = !inside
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
        if clockManager.shouldHideInFullscreen {
            panel.ignoresMouseEvents = true
            return
        }
        if clockManager.isFileDragOverNotch || clockManager.isDropTrayPinned {
            let inside = currentCapsuleScreenRect(expandedPadding: 10).contains(screenPoint)
            panel.ignoresMouseEvents = !inside
            return
        }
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
        if clockManager.isDropTrayPinned && !currentCapsuleScreenRect(expandedPadding: 6).contains(screenPoint) {
            clockManager.isDropTrayPinned = false
        }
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
            // Activate AFTER the 0.42s morph glide completes so WindowServer NEVER stalls mid-animation
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { [weak self] in
                guard let self, self.clockManager.displayState == .dashboard else { return }
                self.panel.makeKeyAndOrderFront(nil)
                NSApp.activate(ignoringOtherApps: true)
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
