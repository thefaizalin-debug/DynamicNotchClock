import SwiftUI
import UniformTypeIdentifiers

struct NotchRootView: View {
    @ObservedObject var manager: ClockManager
    @Environment(\.colorScheme) private var colorScheme
    @State private var cachedBannerEvent: SystemBannerEvent?

    private var state: NotchDisplayState {
        manager.displayState
    }

    private var reduceMotion: Bool {
        manager.system.reduceMotionEnabled
    }

    private var capsuleSize: CGSize {
        NotchMetrics.contentSize(for: state, manager: manager)
    }

    private var dashboardTargetSize: CGSize {
        NotchMetrics.contentSize(for: .dashboard, manager: manager)
    }

    private var hoverTargetSize: CGSize {
        NotchMetrics.contentSize(for: .hoverPreview, manager: manager)
    }

    private var compactTimerTargetSize: CGSize {
        NotchMetrics.contentSize(for: .compactTimer, manager: manager)
    }

    private var compactStopwatchTargetSize: CGSize {
        NotchMetrics.contentSize(for: .compactStopwatch, manager: manager)
    }

    private var systemBannerTargetSize: CGSize {
        switch cachedBannerEvent ?? manager.activeSystemBanner {
        case .battery:
            return CGSize(width: 228, height: 38)
        case .bluetooth:
            return CGSize(width: 238, height: 40)
        case .caffeine:
            return CGSize(width: 172, height: 34)
        case nil:
            return CGSize(width: 228, height: 38)
        }
    }

    private var isSingleTimerHover: Bool {
        state == .hoverPreview
            && manager.activeHoverActivityCount < 2
            && !manager.hasActiveStopwatch
            && manager.primaryTimer != nil
    }

    private var isTimerDashboardGlass: Bool {
        state == .dashboard && manager.selectedTab == .timer && !isLightDashboard
    }

    private var isTimerLiveActivityShell: Bool {
        state == .compactTimer || isSingleTimerHover
    }

    private var isPrimaryTimerRunning: Bool {
        manager.primaryTimer?.isRunning ?? false
    }

    private var cornerRadius: CGFloat {
        switch state {
        case .dashboard:
            return 28
        case .alarmRinging:
            return 44
        case .dropTray:
            return 24
        case .hoverPreview:
            if manager.activeHoverActivityCount >= 2 {
                return 32
            }
            return isSingleTimerHover ? 26 : (capsuleSize.height / 2.0)
        default:
            return capsuleSize.height / 2.0
        }
    }

    private var isLightDashboard: Bool {
        guard state == .dashboard else { return false }
        switch manager.appearanceMode {
        case .dark: return false
        case .light: return true
        case .system: return colorScheme == .light
        }
    }

    private var surfaceFill: Color {
        isLightDashboard ? Color(white: 0.96) : Color.black
    }

    private var borderStrokeGradient: LinearGradient {
        if isLightDashboard {
            return LinearGradient(
                colors: [Color.black.opacity(0.14), Color.black.opacity(0.06)],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        if isTimerLiveActivityShell {
            return NotchTheme.liveActivityGlassRim(isRunning: isPrimaryTimerRunning)
        }
        if state == .compactStopwatch {
            return LinearGradient(
                colors: [NotchTheme.accentOrange.opacity(0.42), NotchTheme.accentOrange.opacity(0.14)],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        if state == .systemBanner, let banner = manager.activeSystemBanner {
            switch banner {
            case let .battery(_, isCharging, isPluggedIn, isLow):
                let tint: Color = (isCharging || isPluggedIn)
                    ? Color(red: 0.19, green: 0.84, blue: 0.36)
                    : (isLow ? Color(red: 1.0, green: 0.27, blue: 0.23) : .white)
                return LinearGradient(
                    colors: [tint.opacity(0.40), tint.opacity(0.12)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            case let .bluetooth(_, _, isConnected, _):
                let tint: Color = isConnected ? Color(red: 0.20, green: 0.62, blue: 1.0) : .white
                return LinearGradient(
                    colors: [tint.opacity(0.38), tint.opacity(0.10)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            case let .caffeine(enabled):
                let tint: Color = enabled ? NotchTheme.accentOrange : .white
                return LinearGradient(
                    colors: [tint.opacity(0.38), tint.opacity(0.10)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
        }
        if state == .dropTray {
            return LinearGradient(
                colors: [NotchTheme.accentOrange.opacity(0.42), Color.white.opacity(0.10)],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        let topOp: Double = state == .idle ? 0.14 : 0.22
        let botOp: Double = state == .idle ? 0.05 : 0.07
        return LinearGradient(
            colors: [Color.white.opacity(topOp), Color.white.opacity(botOp)],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    private var shellMorphAnimation: Animation {
        (state == .dashboard || state == .alarmRinging)
            ? NotchTheme.dashboardSpring(reduceMotion: reduceMotion)
            : NotchTheme.capsuleSpring(reduceMotion: reduceMotion)
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let isDashboard = (state == .dashboard)
        let isHover = (state == .hoverPreview)
        let isCompactTimer = (state == .compactTimer)
        let isCompactStopwatch = (state == .compactStopwatch)
        let isAlarmRinging = (state == .alarmRinging)
        let isSystemBanner = (state == .systemBanner)
        let isDropTray = (state == .dropTray)
        let isSplitMultiHover = isHover && manager.activeHoverActivityCount >= 2

        ZStack(alignment: .top) {
            ZStack(alignment: .top) {
                let isLiquidGlassShell = isDashboard || isAlarmRinging

                // Pure pitch-black Apple Notch for Idle / Compact / Hover / Banners;
                // Silky opacity cross-dissolve into translucent Liquid Glass for Dashboard & Face-ID style Alarm/Timer Alert!
                ZStack {
                    LiquidGlassBackdrop(material: .hudWindow, isLight: isLightDashboard)
                        .clipShape(shape)
                        .opacity(isLiquidGlassShell ? 1.0 : 0.0)
                        .allowsHitTesting(false)

                    shape
                        .fill(Color.black.opacity(isLiquidGlassShell ? (isLightDashboard ? 0.0 : (isAlarmRinging ? 0.32 : 0.36)) : 1.0))

                    shape
                        .fill(Color.white.opacity(isLightDashboard ? 0.56 : 0.0))
                        .allowsHitTesting(false)

                    // Subtle warm amber ambient glow inside the Liquid Glass when Alarm/Timer is ringing
                    shape
                        .fill(
                            RadialGradient(
                                colors: [
                                    NotchTheme.accentOrange.opacity(isAlarmRinging ? 0.24 : 0.0),
                                    Color.clear
                                ],
                                center: .center,
                                startRadius: 8,
                                endRadius: 135
                            )
                        )
                        .allowsHitTesting(false)
                }
                .animation(shellMorphAnimation, value: isLiquidGlassShell)
                .animation(shellMorphAnimation, value: isAlarmRinging)
                .animation(shellMorphAnimation, value: isLightDashboard)
                .overlay(
                    shape
                        .stroke(
                            isAlarmRinging
                                ? LinearGradient(
                                    colors: [
                                        NotchTheme.accentAmberBright.opacity(0.24),
                                        NotchTheme.accentOrange.opacity(0.45)
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                                : (isDashboard
                                    ? LinearGradient(
                                        colors: isLightDashboard
                                            ? [Color.black.opacity(0.06), Color.black.opacity(0.12)]
                                            : [Color.white.opacity(0.08), Color.white.opacity(0.14)],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                    : LinearGradient(
                                        colors: [
                                            Color.clear,
                                            Color.white.opacity(state == .idle ? 0.04 : 0.10)
                                        ],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )),
                            lineWidth: isAlarmRinging ? 1.15 : (isDashboard ? 0.9 : 0.85)
                        )
                )
                    .opacity(isSplitMultiHover ? 0.0 : 1.0)
                    .animation(.easeOut(duration: 0.14), value: isSplitMultiHover)
                    .contentShape(shape)
                    .allowsHitTesting(!isSplitMultiHover)
                    .onTapGesture {
                        if state != .dashboard && state != .dropTray && state != .alarmRinging {
                            NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
                            manager.openDashboard()
                        }
                    }

                // Lightweight conditional layers with velvety crossfades synced to the Apple Glide shell
                ZStack(alignment: .top) {
                    if isDashboard {
                        DashboardView(manager: manager)
                            .frame(width: dashboardTargetSize.width, height: dashboardTargetSize.height, alignment: .top)
                            .transition(.opacity.animation(.easeInOut(duration: 0.28)))
                    }

                    if isHover {
                        HoverPreviewView(manager: manager)
                            .frame(width: hoverTargetSize.width, height: hoverTargetSize.height, alignment: .top)
                            .transition(.opacity.animation(.easeOut(duration: 0.20)))
                    }

                    if isCompactTimer {
                        CompactTimerView(manager: manager)
                            .frame(width: compactTimerTargetSize.width, height: compactTimerTargetSize.height)
                            .allowsHitTesting(false)
                            .transition(.opacity.animation(.easeOut(duration: 0.18)))
                    }

                    if isCompactStopwatch {
                        CompactStopwatchView(manager: manager)
                            .frame(width: compactStopwatchTargetSize.width, height: compactStopwatchTargetSize.height)
                            .allowsHitTesting(false)
                            .transition(.opacity.animation(.easeOut(duration: 0.18)))
                    }

                    if isAlarmRinging {
                        AlarmRingingBannerView(manager: manager)
                            .frame(width: NotchMetrics.alarmRingingSize.width, height: NotchMetrics.alarmRingingSize.height)
                            .transition(.opacity.combined(with: .scale(scale: 0.86)).animation(.easeOut(duration: 0.28)))
                    }

                    if isSystemBanner, let event = manager.activeSystemBanner ?? cachedBannerEvent {
                        SystemBannerCapsuleView(event: event, reduceMotion: reduceMotion)
                            .frame(width: systemBannerTargetSize.width, height: systemBannerTargetSize.height)
                            .allowsHitTesting(false)
                            .transition(.opacity.animation(.easeOut(duration: 0.20)))
                    }

                    if isDropTray {
                        DropTrayView(manager: manager)
                            .frame(width: 314, height: 98, alignment: .top)
                            .transition(.opacity.animation(.easeOut(duration: 0.20)))
                    }

                    // 8. Minimal Idle Tray Indicator (only when files are stored in Drop Tray)
                    if state == .idle && !manager.dropTrayItems.isEmpty {
                        HStack(spacing: 5) {
                            Image(systemName: "tray.full.fill")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundColor(NotchTheme.accentOrange)
                            Text("\(manager.dropTrayItems.count)")
                                .font(.system(size: 10.5, weight: .bold, design: .rounded))
                                .foregroundColor(.white.opacity(0.88))
                        }
                        .frame(width: capsuleSize.width, height: capsuleSize.height)
                        .transition(.opacity.animation(.easeOut(duration: 0.12)))
                    }
                }
                .frame(width: capsuleSize.width, height: capsuleSize.height, alignment: .top)
                .clipShape(shape)
            }
            .frame(width: capsuleSize.width, height: capsuleSize.height)
            .onDrop(of: [UTType.fileURL], isTargeted: $manager.isFileDragOverNotch) { providers in
                handleFileDrop(providers)
            }
            .padding(.top, NotchMetrics.topMargin)
            .opacity(manager.shouldHideInFullscreen ? 0.0 : 1.0)
            .animation(.easeInOut(duration: 0.22), value: manager.shouldHideInFullscreen)
            .animation(shellMorphAnimation, value: capsuleSize)
            .animation(shellMorphAnimation, value: cornerRadius)
            .onChange(of: manager.activeSystemBanner) { newBanner in
                if let newBanner {
                    cachedBannerEvent = newBanner
                } else {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) {
                        if manager.activeSystemBanner == nil {
                            cachedBannerEvent = nil
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private func handleFileDrop(_ providers: [NSItemProvider]) -> Bool {
        let clockManager = manager
        var accepted = false
        for provider in providers where provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
            accepted = true
            provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                var resolvedURL: URL?
                if let data = item as? Data {
                    resolvedURL = URL(dataRepresentation: data, relativeTo: nil)
                } else if let url = item as? URL {
                    resolvedURL = url
                } else if let str = item as? String {
                    resolvedURL = URL(string: str)
                }
                if let url = resolvedURL {
                    Task { @MainActor in
                        clockManager.addDropTrayURLs([url])
                        clockManager.isFileDragOverNotch = false
                    }
                }
            }
        }
        return accepted
    }
}
