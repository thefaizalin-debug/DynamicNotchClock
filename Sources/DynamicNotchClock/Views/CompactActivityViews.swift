import SwiftUI

// MARK: - Compact Timer Live Activity (Matches Reference Screenshot 1: sleek capsule, orange icon left, rolling orange time right)

struct CompactTimerView: View {
    @ObservedObject var manager: ClockManager

    var body: some View {
        if let timer = manager.primaryTimer {
            let remaining = timer.remainingTime(at: manager.currentDate)

            HStack(spacing: 0) {
                Image(systemName: timer.isRunning ? "timer" : "pause.circle.fill")
                    .font(.system(size: 14.5, weight: .semibold))
                    .foregroundColor(NotchTheme.accentOrange)
                    .frame(width: 20, height: 20)

                Spacer(minLength: 8)

                AnimatedRollingDigitsView(
                    text: ClockFormatters.formatCompactDuration(remaining, roundUp: true),
                    font: .system(size: 13.5, weight: .semibold, design: .rounded),
                    fontSize: 13.5,
                    color: timer.isRunning ? NotchTheme.accentOrange : NotchTheme.accentOrange.opacity(0.70),
                    direction: .down,
                    reduceMotionOverride: manager.system.reduceMotionEnabled
                )
            }
            .padding(.horizontal, 11)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

// MARK: - Compact Stopwatch Live Activity (Matches Reference Screenshot 1: sleek capsule, orange stopwatch icon left, rolling orange time right)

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

// MARK: - Ringing Alarm / Timer Alert Banner in Capsule

struct AlarmRingingBannerView: View {
    @ObservedObject var manager: ClockManager
    @State private var bellSwing: Bool = false

    var body: some View {
        if let alert = manager.ringingAlert {
            HStack(spacing: 10) {
                ZStack {
                    Circle()
                        .fill(NotchTheme.accentOrangeDarkFill)
                        .frame(width: 34, height: 34)

                    Image(systemName: "bell.and.waves.left.and.right.fill")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(NotchTheme.accentOrange)
                        .rotationEffect(.degrees(bellSwing ? 12 : -12))
                        .animation(
                            manager.system.reduceMotionEnabled
                                ? .default
                                : .easeInOut(duration: 0.30).repeatForever(autoreverses: true),
                            value: bellSwing
                        )
                }

                VStack(alignment: .leading, spacing: 1) {
                    Text(alert.title)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(.white)
                        .lineLimit(1)

                    Text(alert.subtitle)
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundColor(NotchTheme.accentOrange)
                }

                Spacer(minLength: 4)

                HStack(spacing: 6) {
                    if alert.canSnooze {
                        Button {
                            manager.snoozeRingingAlert()
                        } label: {
                            Text("Snooze")
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundColor(NotchTheme.accentOrange)
                                .padding(.horizontal, 11)
                                .padding(.vertical, 6)
                                .background(Capsule().fill(NotchTheme.accentOrangeDarkFill))
                        }
                        .buttonStyle(.plain)
                    }

                    Button {
                        manager.dismissRingingAlert()
                    } label: {
                        Text("Dismiss")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(NotchTheme.accentRed.opacity(0.90)))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .onAppear {
                if !manager.system.reduceMotionEnabled {
                    bellSwing = true
                }
            }
            .onDisappear {
                bellSwing = false
            }
        }
    }
}
