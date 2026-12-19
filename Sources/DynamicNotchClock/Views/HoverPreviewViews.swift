import SwiftUI

/// Larger, balanced horizontal capsule hover previews with crisp typography and controls.
struct HoverPreviewView: View {
    @ObservedObject var manager: ClockManager

    var body: some View {
        Group {
            if manager.stopwatchRunning || (manager.hasActiveStopwatch && !manager.hasActiveTimer) {
                stopwatchHoverCapsule
            } else if let timer = manager.primaryTimer {
                timerHoverCapsule(timer)
            } else {
                idleHoverCapsule
            }
        }
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Active Stopwatch Hover Preview

    private func hoverDigitSize(for formatted: String) -> CGFloat {
        if formatted.count >= 8 { return 25 }
        if formatted.count >= 6 { return 28 }
        return 34
    }

    private var stopwatchHoverCapsule: some View {
        let formatted = ClockFormatters.formatCompactDuration(manager.stopwatchElapsed, roundUp: false)
        let digitSize = hoverDigitSize(for: formatted)

        return HStack(spacing: 10) {
            HStack(spacing: 9) {
                Button {
                    manager.toggleStopwatch()
                } label: {
                    Image(systemName: manager.stopwatchRunning ? "pause.fill" : "play.fill")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundColor(NotchTheme.accentOrange)
                        .frame(width: 46, height: 46)
                        .background(Circle().fill(NotchTheme.accentOrangeDarkFill))
                }
                .buttonStyle(BouncyPressButtonStyle())
                .help(manager.stopwatchRunning ? "Pause Stopwatch" : "Resume Stopwatch")

                Button {
                    manager.stopAndResetStopwatch()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 15.5, weight: .bold))
                        .foregroundColor(.white.opacity(0.92))
                        .frame(width: 46, height: 46)
                        .background(Circle().fill(NotchTheme.darkGrayControl))
                }
                .buttonStyle(BouncyPressButtonStyle())
                .help("Stop Stopwatch")
            }

            Spacer(minLength: 8)

            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("Stopwatch")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundColor(NotchTheme.accentOrange)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)

                AnimatedRollingDigitsView(
                    text: formatted,
                    font: .system(size: digitSize, weight: .medium, design: .rounded),
                    fontSize: digitSize,
                    color: manager.stopwatchRunning ? NotchTheme.accentOrange : NotchTheme.accentOrange.opacity(0.75),
                    direction: .up,
                    reduceMotionOverride: manager.system.reduceMotionEnabled
                )
            }
            .padding(.trailing, 6)
        }
    }

    // MARK: - Active Timer Hover Preview

    private func timerHoverCapsule(_ timer: TimerItem) -> some View {
        let remaining = timer.remainingTime(at: manager.currentDate)
        let formatted = ClockFormatters.formatCompactDuration(remaining, roundUp: true)
        let digitSize = hoverDigitSize(for: formatted)

        return HStack(spacing: 10) {
            HStack(spacing: 9) {
                Button {
                    manager.toggleTimer(id: timer.id)
                } label: {
                    Image(systemName: timer.isRunning ? "pause.fill" : "play.fill")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundColor(NotchTheme.accentOrange)
                        .frame(width: 46, height: 46)
                        .background(Circle().fill(NotchTheme.accentOrangeDarkFill))
                }
                .buttonStyle(BouncyPressButtonStyle())
                .help(timer.isRunning ? "Pause Timer" : "Resume Timer")

                Button {
                    manager.cancelTimer(id: timer.id)
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 15.5, weight: .bold))
                        .foregroundColor(.white.opacity(0.92))
                        .frame(width: 46, height: 46)
                        .background(Circle().fill(NotchTheme.darkGrayControl))
                }
                .buttonStyle(BouncyPressButtonStyle())
                .help("Cancel Timer")
            }

            Spacer(minLength: 8)

            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(timer.label)
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundColor(NotchTheme.accentOrange)
                    .lineLimit(1)

                AnimatedRollingDigitsView(
                    text: formatted,
                    font: .system(size: digitSize, weight: .medium, design: .rounded),
                    fontSize: digitSize,
                    color: timer.isRunning ? NotchTheme.accentOrange : NotchTheme.accentOrange.opacity(0.75),
                    direction: .down,
                    reduceMotionOverride: manager.system.reduceMotionEnabled
                )
            }
            .padding(.trailing, 6)
        }
    }

    // MARK: - Idle Hover Preview (Clean 12-hour time with AM/PM right beside it + date below)

    private var idleHoverCapsule: some View {
        HStack(spacing: 10) {
            HStack(alignment: .top, spacing: 4) {
                VStack(alignment: .center, spacing: 1) {
                    AnimatedRollingDigitsView(
                        text: ClockFormatters.twelveHourNoSeconds.string(from: manager.currentDate),
                        font: .system(size: 27, weight: .semibold, design: .rounded),
                        fontSize: 27,
                        color: .white,
                        direction: .up,
                        reduceMotionOverride: manager.system.reduceMotionEnabled
                    )

                    Text(ClockFormatters.shortDayDate.string(from: manager.currentDate))
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundColor(NotchTheme.subtleText)
                        .lineLimit(1)
                }

                Text(ClockFormatters.meridiem.string(from: manager.currentDate))
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundColor(NotchTheme.accentOrange)
                    .padding(.top, 13)
            }
            .padding(.leading, 8)

            Spacer(minLength: 6)

            HStack(spacing: 8) {
                circleQuickButton(icon: "stopwatch.fill", helpText: "Stopwatch") {
                    manager.openDashboard(tab: .stopwatch)
                }
                circleQuickButton(icon: "timer", helpText: "Timer") {
                    manager.openDashboard(tab: .timer)
                }
                circleQuickButton(icon: "alarm.fill", helpText: "Alarms") {
                    manager.openDashboard(tab: .alarm)
                }
            }
        }
    }

    private func circleQuickButton(icon: String, helpText: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(NotchTheme.accentOrange)
                .frame(width: 40, height: 40)
                .background(Circle().fill(NotchTheme.accentOrangeDarkFill))
        }
        .buttonStyle(BouncyPressButtonStyle())
        .help(helpText)
    }
}
