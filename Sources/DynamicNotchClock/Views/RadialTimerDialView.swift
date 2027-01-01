import AppKit
import SwiftUI

/// Compact Apple Watch / Braun-inspired glowing radial dial for the Timer tab:
/// - Drag clockwise/counter-clockwise around the ring OR scroll mouse/trackpad wheel over the dial to set time
/// - Supports both Minutes/Hours (1m -> 12h with smooth multi-turn wrapping) and Seconds (1s -> 60s)
/// - When a timer is active, transforms seamlessly into a live draining macOS Liquid Glass countdown ring
struct RadialTimerDialView: View {
    @Binding var value: Int
    @Binding var unit: RulerTimeUnit
    let activeTimer: TimerItem?
    let currentDate: Date
    let isLight: Bool
    let reduceMotion: Bool
    let onToggleUnit: () -> Void

    @State private var lastDragAngle: Double?
    @State private var accumulatedAngle: Double = 0
    @State private var isDragging: Bool = false

    private let dialSize: CGFloat = 154

    private var activeRemaining: TimeInterval {
        activeTimer?.remainingTime(at: currentDate) ?? 0
    }

    private var activeFractionRemaining: Double {
        guard let timer = activeTimer else { return 0 }
        return max(0.0, min(1.0, 1.0 - timer.progress(at: currentDate)))
    }

    private var settingFraction: Double {
        if unit == .seconds {
            return max(0.02, min(1.0, Double(value) / 60.0))
        } else {
            if value <= 60 {
                return max(0.02, min(1.0, Double(value) / 60.0))
            }
            // Above 60m, show full warm ring wrapping smoothly per hour
            let mod = value % 60
            return mod == 0 ? 1.0 : max(0.08, Double(mod) / 60.0)
        }
    }

    private var displayFraction: Double {
        activeTimer != nil ? activeFractionRemaining : settingFraction
    }

    private var formattedSettingTime: String {
        if unit == .seconds {
            return String(format: "00:%02d", value)
        }
        if value < 60 {
            return String(format: "%02d:00", value)
        }
        let hrs = value / 60
        let mins = value % 60
        return String(format: "%d:%02d:00", hrs, mins)
    }

    private var primaryText: Color {
        isLight ? Color(white: 0.08) : .white
    }

    private var secondaryText: Color {
        isLight ? Color(white: 0.42) : Color.white.opacity(0.56)
    }

    var body: some View {
        let isLive = (activeTimer != nil)
        let isRunning = activeTimer?.isRunning ?? false
        let ringColorOpacity: Double = isLive ? (isRunning ? 1.0 : 0.48) : 1.0

        ZStack {
            // Subtle dark translucent inner disc
            Circle()
                .fill(
                    RadialGradient(
                        colors: isLight
                            ? [Color.black.opacity(0.04), Color.black.opacity(0.08)]
                            : [Color.white.opacity(0.06), Color.black.opacity(0.28)],
                        center: .center,
                        startRadius: 6,
                        endRadius: dialSize * 0.5
                    )
                )
                .overlay(
                    Circle()
                        .stroke(
                            isLight ? Color.black.opacity(0.10) : Color.white.opacity(0.14),
                            lineWidth: 1.0
                        )
                )

            // 60 precision micro-ticks drawn via fast 60fps Canvas
            Canvas { ctx, size in
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                let outerR = (min(size.width, size.height) / 2) - 13.5
                let tickCount = 60

                for i in 0..<tickCount {
                    let frac = Double(i) / Double(tickCount)
                    let angle = (frac * 2.0 * .pi) - (.pi / 2.0)
                    let isMajor = (i % 5 == 0)
                    let tickLen: CGFloat = isMajor ? 7.5 : 4.0
                    let innerR = outerR - tickLen

                    let p1 = CGPoint(
                        x: center.x + cos(angle) * innerR,
                        y: center.y + sin(angle) * innerR
                    )
                    let p2 = CGPoint(
                        x: center.x + cos(angle) * outerR,
                        y: center.y + sin(angle) * outerR
                    )

                    var path = Path()
                    path.move(to: p1)
                    path.addLine(to: p2)

                    let isLit = frac <= displayFraction
                    let color: Color = {
                        if isLit {
                            return isMajor
                                ? NotchTheme.accentAmberBright.opacity(0.92 * ringColorOpacity)
                                : NotchTheme.accentOrange.opacity(0.42 * ringColorOpacity)
                        }
                        return isLight
                            ? Color.black.opacity(isMajor ? 0.24 : 0.11)
                            : Color.white.opacity(isMajor ? 0.28 : 0.12)
                    }()

                    ctx.stroke(
                        path,
                        with: .color(color),
                        style: StrokeStyle(lineWidth: isMajor ? 1.5 : 0.9, lineCap: .round)
                    )
                }
            }
            .allowsHitTesting(false)

            // Background ring groove
            Circle()
                .stroke(
                    isLight ? Color.black.opacity(0.08) : Color.white.opacity(0.10),
                    lineWidth: 6.0
                )
                .padding(5.5)
                .allowsHitTesting(false)

            // Soft luminous amber halo behind the active arc
            Circle()
                .trim(from: 0, to: max(0.02, displayFraction))
                .stroke(
                    NotchTheme.accentOrange.opacity(0.24 * ringColorOpacity),
                    style: StrokeStyle(lineWidth: 11.5, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .padding(5.5)
                .animation(
                    reduceMotion ? nil : (isLive ? .linear(duration: 0.25) : (isDragging ? nil : NotchTheme.quickSpring(reduceMotion: false))),
                    value: displayFraction
                )
                .allowsHitTesting(false)

            // Main glowing amber-gold progress arc
            Circle()
                .trim(from: 0, to: max(0.02, displayFraction))
                .stroke(
                    LinearGradient(
                        colors: [Color(red: 1.0, green: 0.80, blue: 0.26), NotchTheme.accentOrange],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    style: StrokeStyle(lineWidth: 6.0, lineCap: .round)
                )
                .opacity(ringColorOpacity)
                .rotationEffect(.degrees(-90))
                .padding(5.5)
                .animation(
                    reduceMotion ? nil : (isLive ? .linear(duration: 0.25) : (isDragging ? nil : NotchTheme.quickSpring(reduceMotion: false))),
                    value: displayFraction
                )
                .allowsHitTesting(false)

            // Center Readout
            if let timer = activeTimer {
                let formatted = ClockFormatters.formatCompactDuration(activeRemaining, roundUp: true)
                let centerDigitSize: CGFloat = formatted.count >= 7 ? 22 : 26

                VStack(spacing: 3) {
                    AnimatedRollingDigitsView(
                        text: formatted,
                        font: .system(size: centerDigitSize, weight: .semibold, design: .rounded),
                        fontSize: centerDigitSize,
                        color: timer.isRunning ? primaryText : secondaryText,
                        direction: .down,
                        reduceMotionOverride: reduceMotion
                    )
                    .fixedSize(horizontal: true, vertical: false)

                    if timer.isRunning, let endDate = timer.endDate {
                        HStack(spacing: 3) {
                            Image(systemName: "bell.fill")
                                .font(.system(size: 8, weight: .bold))
                                .foregroundColor(NotchTheme.accentAmberBright)
                            Text(ClockFormatters.shortTime.string(from: endDate))
                                .font(.system(size: 10, weight: .semibold, design: .rounded))
                                .foregroundColor(secondaryText)
                        }
                    } else {
                        Text("PAUSED")
                            .font(.system(size: 9.5, weight: .bold, design: .rounded))
                            .tracking(0.8)
                            .foregroundColor(NotchTheme.accentAmberBright.opacity(0.85))
                    }
                }
                .allowsHitTesting(false)
            } else {
                let settingDigitSize: CGFloat = formattedSettingTime.count >= 7 ? 22 : 26

                VStack(spacing: 4) {
                    Text(formattedSettingTime)
                        .font(.system(size: settingDigitSize, weight: .semibold, design: .rounded).monospacedDigit())
                        .foregroundColor(primaryText)
                        .fixedSize(horizontal: true, vertical: false)
                        .allowsHitTesting(false)

                    // Clickable MIN / SEC toggle pill inside the dial
                    Button {
                        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
                        onToggleUnit()
                    } label: {
                        Text(unit == .minutes ? (value >= 60 ? "HR : MIN" : "MIN") : "SEC")
                            .font(.system(size: 9.5, weight: .bold, design: .rounded))
                            .tracking(1.1)
                            .foregroundColor(NotchTheme.accentAmberBright)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2.5)
                            .background(
                                Capsule()
                                    .fill(NotchTheme.accentOrange.opacity(0.16))
                                    .overlay(Capsule().stroke(NotchTheme.accentAmberBright.opacity(0.32), lineWidth: 0.7))
                            )
                    }
                    .buttonStyle(.plain)
                    .help("Click to switch between Minutes and Seconds")
                }
            }

            // Mouse / Trackpad scroll-wheel capture (only when setting a timer)
            if activeTimer == nil {
                DialScrollWheelOverlay { delta in
                    stepValue(by: delta)
                }
            }
        }
        .frame(width: dialSize, height: dialSize)
        .contentShape(Circle())
        .gesture(
            DragGesture(minimumDistance: 3)
                .onChanged { gesture in
                    guard activeTimer == nil else { return }
                    isDragging = true
                    let center = CGPoint(x: dialSize / 2, y: dialSize / 2)
                    let dx = gesture.location.x - center.x
                    let dy = gesture.location.y - center.y
                    // Ignore drags right on the center MIN/SEC button
                    guard hypot(dx, dy) > 22 else { return }

                    var angle = atan2(dy, dx) + (.pi / 2.0)
                    if angle < 0 { angle += 2.0 * .pi }

                    if let prev = lastDragAngle {
                        var delta = angle - prev
                        if delta > .pi { delta -= 2.0 * .pi }
                        if delta < -.pi { delta += 2.0 * .pi }
                        accumulatedAngle += delta

                        let stepAngle = (2.0 * .pi) / 60.0
                        while accumulatedAngle >= stepAngle {
                            accumulatedAngle -= stepAngle
                            stepValue(by: 1)
                        }
                        while accumulatedAngle <= -stepAngle {
                            accumulatedAngle += stepAngle
                            stepValue(by: -1)
                        }
                    }
                    lastDragAngle = angle
                }
                .onEnded { _ in
                    lastDragAngle = nil
                    accumulatedAngle = 0
                    isDragging = false
                }
        )
    }

    private func stepValue(by delta: Int) {
        guard delta != 0 else { return }
        let stops = RulerScale.stops(for: unit)
        let currentIdx = RulerScale.nearestIndex(for: value, unit: unit)
        let nextIdx = max(0, min(stops.count - 1, currentIdx + delta))
        let nextVal = stops[nextIdx]
        if nextVal != value {
            value = nextVal
            NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
        }
    }
}

/// Lightweight local scroll-wheel monitor scoped strictly to the dial bounds (zero click interference!)
private struct DialScrollWheelOverlay: NSViewRepresentable {
    let onStep: (Int) -> Void

    func makeNSView(context: Context) -> DialScrollNSView {
        let view = DialScrollNSView()
        view.onStep = onStep
        return view
    }

    func updateNSView(_ nsView: DialScrollNSView, context: Context) {
        nsView.onStep = onStep
    }

    final class DialScrollNSView: NSView {
        var onStep: ((Int) -> Void)?
        private nonisolated(unsafe) var scrollMonitor: Any?
        private var scrollAccumulator: CGFloat = 0

        override func hitTest(_ point: NSPoint) -> NSView? {
            nil
        }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if window != nil, scrollMonitor == nil {
                scrollMonitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] event in
                    guard let self, let win = self.window, event.window === win else { return event }
                    let localPt = self.convert(event.locationInWindow, from: nil)
                    guard self.bounds.contains(localPt) else { return event }

                    let rawDelta = event.scrollingDeltaY
                    let threshold: CGFloat = event.hasPreciseScrollingDeltas ? 14.0 : 0.8
                    self.scrollAccumulator += rawDelta
                    var steps = 0
                    while self.scrollAccumulator >= threshold {
                        self.scrollAccumulator -= threshold
                        steps += 1
                    }
                    while self.scrollAccumulator <= -threshold {
                        self.scrollAccumulator += threshold
                        steps -= 1
                    }
                    if steps != 0 {
                        self.onStep?(steps)
                    }
                    return nil
                }
            } else if window == nil, let monitor = scrollMonitor {
                NSEvent.removeMonitor(monitor)
                scrollMonitor = nil
            }
        }

        deinit {
            if let monitor = scrollMonitor {
                NSEvent.removeMonitor(monitor)
            }
        }
    }
}
