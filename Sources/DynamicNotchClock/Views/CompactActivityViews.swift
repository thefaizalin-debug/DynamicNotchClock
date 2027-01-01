import SwiftUI

// MARK: - Compact Timer Live Activity (Authentic macOS 27.3 Live Activity Pill: Circular Progress Ring + Tabular Amber Countdown)

struct CompactTimerView: View {
    @ObservedObject var manager: ClockManager

    var body: some View {
        if let timer = manager.primaryTimer {
            let remaining = timer.remainingTime(at: manager.currentDate)
            let fractionRemaining = max(0.0, min(1.0, 1.0 - timer.progress(at: manager.currentDate)))

            HStack(spacing: 0) {
                // macOS 27.3 Live Activity circular countdown ring badge
                ZStack {
                    Circle()
                        .fill(
                            timer.isRunning
                                ? NotchTheme.accentOrange.opacity(0.18)
                                : Color.white.opacity(0.10)
                        )

                    Circle()
                        .stroke(
                            NotchTheme.accentOrange.opacity(timer.isRunning ? 0.24 : 0.14),
                            lineWidth: 2.0
                        )

                    Circle()
                        .trim(from: 0, to: max(0.03, fractionRemaining))
                        .stroke(
                            LinearGradient(
                                colors: [NotchTheme.accentAmberBright, NotchTheme.accentOrange],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            style: StrokeStyle(lineWidth: 2.0, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                        .animation(manager.system.reduceMotionEnabled ? nil : .linear(duration: 0.25), value: fractionRemaining)
                        .opacity(timer.isRunning ? 1.0 : 0.48)

                    Image(systemName: timer.isRunning ? "timer" : "pause.fill")
                        .font(.system(size: timer.isRunning ? 9.5 : 8.0, weight: .bold))
                        .foregroundColor(timer.isRunning ? NotchTheme.accentAmberBright : NotchTheme.accentOrange.opacity(0.75))
                }
                .frame(width: 20, height: 20)

                Spacer(minLength: 8)

                AnimatedRollingDigitsView(
                    text: ClockFormatters.formatCompactDuration(remaining, roundUp: true),
                    font: .system(size: 13.5, weight: .semibold, design: .rounded),
                    fontSize: 13.5,
                    color: timer.isRunning ? NotchTheme.accentAmberBright : NotchTheme.accentOrange.opacity(0.68),
                    direction: .down,
                    reduceMotionOverride: manager.system.reduceMotionEnabled
                )
            }
            .padding(.horizontal, 9)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

// MARK: - Compact Stopwatch Live Activity (Sleek capsule, orange stopwatch icon left, rolling orange time right)

struct CompactStopwatchView: View {
    @ObservedObject var manager: ClockManager

    var body: some View {
        HStack(spacing: 0) {
            Image(systemName: manager.stopwatchRunning ? "stopwatch" : "pause.circle.fill")
                .font(.system(size: 14.5, weight: .semibold))
                .foregroundColor(NotchTheme.accentOrange)
                .frame(width: 20, height: 20)

            Spacer(minLength: 8)

            AnimatedRollingDigitsView(
                text: ClockFormatters.formatCompactDuration(manager.stopwatchElapsed, roundUp: false),
                font: .system(size: 13.5, weight: .semibold, design: .rounded),
                fontSize: 13.5,
                color: manager.stopwatchRunning ? NotchTheme.accentOrange : NotchTheme.accentOrange.opacity(0.70),
                direction: .up,
                reduceMotionOverride: manager.system.reduceMotionEnabled
            )
        }
        .padding(.horizontal, 11)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - iPhone Face ID Style Liquid Glass Ringing Alarm / Finished Timer Alert

struct AlarmRingingBannerView: View {
    @ObservedObject var manager: ClockManager
    @State private var bellSwing: Bool = false
    @State private var pulseRing1: Bool = false
    @State private var pulseRing2: Bool = false
    @State private var orbBreath: Bool = false

    var body: some View {
        if let alert = manager.ringingAlert {
            let isTimerAlert: Bool = {
                if case .timer = alert.kind { return true }
                return false
            }()
            let badgeText = isTimerAlert ? "TIME'S UP" : "ALARM"
            let heroIcon = isTimerAlert ? "timer" : "bell.and.waves.left.and.right.fill"
            let snoozeLabel = isTimerAlert ? "+1 min" : "Snooze"
            let snoozeIcon = isTimerAlert ? "plus.circle.fill" : "zzz"
            let reduceMotion = manager.system.reduceMotionEnabled

            VStack(spacing: 0) {
                // Top Live Badge Pill
                HStack(spacing: 5) {
                    Circle()
                        .fill(NotchTheme.accentAmberBright)
                        .frame(width: 6, height: 6)
                        .opacity(orbBreath ? 1.0 : 0.35)
                    Text(badgeText)
                        .font(.system(size: 10, weight: .heavy, design: .rounded))
                        .tracking(1.1)
                        .foregroundColor(NotchTheme.accentAmberBright)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(
                    Capsule()
                        .fill(NotchTheme.accentOrange.opacity(0.18))
                        .overlay(Capsule().stroke(NotchTheme.accentAmberBright.opacity(0.32), lineWidth: 0.8))
                )
                .padding(.top, 16)

                Spacer(minLength: 6)

                // Centerpiece Animated Hero Icon (iPhone Face ID Style Concentric Sonar Rings + Glowing Liquid Orb)
                ZStack {
                    if !reduceMotion {
                        // Outer sonar ring 1
                        Circle()
                            .stroke(
                                LinearGradient(
                                    colors: [NotchTheme.accentAmberBright.opacity(0.75), NotchTheme.accentOrange.opacity(0.15)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                ),
                                lineWidth: 2.0
                            )
                            .frame(width: 66, height: 66)
                            .scaleEffect(pulseRing1 ? 1.56 : 0.96)
                            .opacity(pulseRing1 ? 0.0 : 0.72)

                        // Outer sonar ring 2 (staggered)
                        Circle()
                            .stroke(NotchTheme.accentOrange.opacity(0.65), lineWidth: 1.6)
                            .frame(width: 66, height: 66)
                            .scaleEffect(pulseRing2 ? 1.56 : 0.96)
                            .opacity(pulseRing2 ? 0.0 : 0.55)
                    }

                    // Glowing translucent amber Liquid Glass orb
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [
                                    NotchTheme.accentAmberBright.opacity(0.45),
                                    NotchTheme.accentOrange.opacity(0.22),
                                    NotchTheme.accentOrangeDarkFill.opacity(0.55)
                                ],
                                center: .topLeading,
                                startRadius: 4,
                                endRadius: 42
                            )
                        )
                        .frame(width: 68, height: 68)
                        .overlay(
                            Circle()
                                .stroke(
                                    LinearGradient(
                                        colors: [Color.white.opacity(0.48), NotchTheme.accentOrange.opacity(0.35)],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    ),
                                    lineWidth: 1.2
                                )
                        )
                        .scaleEffect(orbBreath ? 1.05 : 0.97)

                    // Crisp animated hero symbol
                    Image(systemName: heroIcon)
                        .font(.system(size: 30, weight: .bold))
                        .foregroundStyle(
                            LinearGradient(
                                colors: [.white, NotchTheme.accentAmberBright],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .rotationEffect(.degrees(bellSwing ? (isTimerAlert ? 11 : 17) : (isTimerAlert ? -11 : -17)))
                        .offset(y: bellSwing ? -1.5 : 1.0)
                }
                .frame(width: 96, height: 96)

                Spacer(minLength: 4)

                // Crisp Title + Time / Status
                VStack(spacing: 2.5) {
                    Text(alert.title)
                        .font(.system(size: 16.5, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                        .lineLimit(1)
                        .truncationMode(.tail)

                    Text(alert.subtitle)
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundColor(NotchTheme.accentAmberBright.opacity(0.95))
                        .lineLimit(1)
                }
                .padding(.horizontal, 16)

                Spacer(minLength: 10)

                // Bottom Tactile Action Pills (0ms InstantClickOverlay)
                HStack(spacing: 9) {
                    if alert.canSnooze {
                        HStack(spacing: 5) {
                            Image(systemName: snoozeIcon)
                                .font(.system(size: 11.5, weight: .bold))
                            Text(snoozeLabel)
                                .font(.system(size: 13, weight: .bold, design: .rounded))
                        }
                        .foregroundColor(.white.opacity(0.95))
                        .frame(maxWidth: .infinity)
                        .frame(height: 38)
                        .background(
                            Capsule()
                                .fill(Color.white.opacity(0.16))
                                .overlay(Capsule().stroke(Color.white.opacity(0.24), lineWidth: 0.9))
                        )
                        .contentShape(Capsule())
                        .overlay(
                            InstantClickOverlay {
                                manager.snoozeRingingAlert()
                            }
                        )
                    }

                    HStack(spacing: 5) {
                        Image(systemName: "stop.fill")
                            .font(.system(size: 10.5, weight: .black))
                        Text("Stop")
                            .font(.system(size: 13.5, weight: .bold, design: .rounded))
                    }
                    .foregroundColor(.black.opacity(0.92))
                    .frame(maxWidth: .infinity)
                    .frame(height: 38)
                    .background(
                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [Color(red: 1.0, green: 0.80, blue: 0.24), NotchTheme.accentOrange],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .overlay(Capsule().stroke(Color.white.opacity(0.45), lineWidth: 0.85))
                    )
                    .contentShape(Capsule())
                    .overlay(
                        InstantClickOverlay {
                            manager.dismissRingingAlert()
                        }
                    )
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 16)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 0.26).repeatForever(autoreverses: true)) {
                    bellSwing = true
                }
                withAnimation(.easeInOut(duration: 0.72).repeatForever(autoreverses: true)) {
                    orbBreath = true
                }
                withAnimation(.easeOut(duration: 1.35).repeatForever(autoreverses: false)) {
                    pulseRing1 = true
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.68) {
                    withAnimation(.easeOut(duration: 1.35).repeatForever(autoreverses: false)) {
                        pulseRing2 = true
                    }
                }
            }
            .onDisappear {
                bellSwing = false
                orbBreath = false
                pulseRing1 = false
                pulseRing2 = false
            }
        }
    }
}
