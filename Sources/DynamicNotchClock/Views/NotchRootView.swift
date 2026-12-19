import SwiftUI

struct NotchRootView: View {
    @ObservedObject var manager: ClockManager
    @Environment(\.colorScheme) private var colorScheme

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

    private var cornerRadius: CGFloat {
        switch state {
        case .dashboard:
            return 28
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

    private var borderStrokeColor: Color {
        if isLightDashboard {
            return Color.black.opacity(0.12)
        }
        if state == .compactTimer || state == .compactStopwatch {
            return NotchTheme.accentOrange.opacity(0.28)
        }
        return Color.white.opacity(state == .idle ? 0.10 : 0.15)
    }

    private var shellMorphAnimation: Animation {
        state == .dashboard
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

        ZStack(alignment: .top) {
            ZStack(alignment: .top) {
                // Morphing Capsule Shell
                shape
                    .fill(surfaceFill)
                    .overlay(
                        shape
                            .stroke(borderStrokeColor, lineWidth: state == .idle ? 0.8 : 1.0)
                    )
                    .shadow(
                        color: Color.black.opacity(0.40),
                        radius: 11,
                        x: 0,
                        y: 5
                    )

                // Pre-warmed GPU-composited layers:
                // 0ms view creation/destruction mid-animation -> ZERO stutter/hitch on click or close!
                // Fast fade-out (0.06s) + delayed fade-in (0.06s) -> ZERO overlapping text!
                ZStack(alignment: .top) {
                    // 1. Pre-warmed Dashboard Layer
                    DashboardView(manager: manager)
                        .frame(width: dashboardTargetSize.width, height: dashboardTargetSize.height, alignment: .top)
                        .compositingGroup()
                        .opacity(isDashboard ? 1.0 : 0.0)
                        .scaleEffect(isDashboard ? 1.0 : (reduceMotion ? 1.0 : 0.88), anchor: .top)
                        .allowsHitTesting(isDashboard)
                        .animation(
                            isDashboard
                                ? .easeOut(duration: 0.16).delay(0.06)
                                : .easeIn(duration: 0.06),
                            value: isDashboard
                        )

                    // 2. Pre-warmed Hover Preview Layer
                    HoverPreviewView(manager: manager)
                        .frame(width: hoverTargetSize.width, height: hoverTargetSize.height, alignment: .top)
                        .compositingGroup()
                        .opacity(isHover ? 1.0 : 0.0)
                        .scaleEffect(isHover ? 1.0 : (reduceMotion ? 1.0 : 0.90), anchor: .top)
                        .allowsHitTesting(isHover)
                        .animation(
                            isHover
                                ? .easeOut(duration: 0.14).delay(0.05)
                                : .easeIn(duration: 0.05),
                            value: isHover
                        )

                    // 3. Compact Timer Layer
                    if isCompactTimer {
                        CompactTimerView(manager: manager)
                            .frame(width: NotchMetrics.compactTimerSize.width, height: NotchMetrics.compactTimerSize.height)
                            .transition(.opacity.animation(.easeOut(duration: 0.12)))
                    }

                    // 4. Compact Stopwatch Layer
                    if isCompactStopwatch {
                        CompactStopwatchView(manager: manager)
                            .frame(width: NotchMetrics.compactStopwatchSize.width, height: NotchMetrics.compactStopwatchSize.height)
                            .transition(.opacity.animation(.easeOut(duration: 0.12)))
                    }

                    // 5. Alarm Ringing Layer
                    if isAlarmRinging {
                        AlarmRingingBannerView(manager: manager)
                            .frame(width: NotchMetrics.alarmRingingSize.width, height: NotchMetrics.alarmRingingSize.height)
                            .transition(.opacity.animation(.easeOut(duration: 0.12)))
                    }
                }
                .frame(width: capsuleSize.width, height: capsuleSize.height, alignment: .top)
                .clipShape(shape)
            }
            .frame(width: capsuleSize.width, height: capsuleSize.height)
            .contentShape(shape)
            .onTapGesture {
                if state != .dashboard {
                    manager.openDashboard()
                }
            }
            .padding(.top, NotchMetrics.topMargin)
            .animation(shellMorphAnimation, value: capsuleSize)
            .animation(shellMorphAnimation, value: cornerRadius)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}
