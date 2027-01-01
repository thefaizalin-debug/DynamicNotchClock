import SwiftUI

/// Balanced horizontal capsule hover previews:
/// - 0 active activities -> Idle clock + quick launch buttons
/// - 1 active activity -> Full single-row Stopwatch or Timer capsule
/// - 2+ active activities -> Ultra-compact stacked rows showing ALL active items (running on top, paused below)
struct HoverPreviewView: View {
    @ObservedObject var manager: ClockManager

    private struct ActivityRowModel: Identifiable {
        let id: String
        let icon: String
        let title: String
        let formattedTime: String
        let isRunning: Bool
        let isAlarm: Bool
        let progressRemaining: Double?
        let targetTab: DashboardTab
        let direction: DigitRollDirection
        let onToggle: () -> Void
        let onAddOneMinute: (() -> Void)?
        let onStop: () -> Void
    }

    private var allActiveRows: [ActivityRowModel] {
        var rows: [ActivityRowModel] = []

        if manager.hasActiveStopwatch {
            rows.append(
                ActivityRowModel(
                    id: "stopwatch",
                    icon: "stopwatch.fill",
                    title: "Stopwatch",
                    formattedTime: ClockFormatters.formatCompactDuration(manager.stopwatchElapsed, roundUp: false),
                    isRunning: manager.stopwatchRunning,
                    isAlarm: false,
                    progressRemaining: nil,
                    targetTab: .stopwatch,
                    direction: .up,
                    onToggle: { manager.toggleStopwatch() },
                    onAddOneMinute: nil,
                    onStop: { manager.stopAndResetStopwatch() }
                )
            )
        }

        for timer in manager.timers where !timer.isCompleted {
            let remaining = timer.remainingTime(at: manager.currentDate)
            let fractionRemaining = max(0.0, min(1.0, 1.0 - timer.progress(at: manager.currentDate)))
            rows.append(
                ActivityRowModel(
                    id: "timer-\(timer.id.uuidString)",
                    icon: "timer",
                    title: timer.label,
                    formattedTime: ClockFormatters.formatCompactDuration(remaining, roundUp: true),
                    isRunning: timer.isRunning,
                    isAlarm: false,
                    progressRemaining: fractionRemaining,
                    targetTab: .timer,
                    direction: .down,
                    onToggle: { manager.toggleTimer(id: timer.id) },
                    onAddOneMinute: { manager.addOneMinuteToTimer(id: timer.id) },
                    onStop: { manager.cancelTimer(id: timer.id) }
                )
            )
        }

        // If at least one Stopwatch/Timer is active AND an Alarm is armed, show the upcoming Alarm too
        if !rows.isEmpty, let upcoming = manager.nextUpcomingAlarm {
            let alarm = upcoming.alarm
            rows.append(
                ActivityRowModel(
                    id: "alarm-\(alarm.id.uuidString)",
                    icon: "alarm.fill",
                    title: alarm.label,
                    formattedTime: alarm.formattedTime,
                    isRunning: true,
                    isAlarm: true,
                    progressRemaining: nil,
                    targetTab: .alarm,
                    direction: .up,
                    onToggle: { manager.toggleAlarm(id: alarm.id) },
                    onAddOneMinute: nil,
                    onStop: { manager.toggleAlarm(id: alarm.id) }
                )
            )
        }

        // Running timers/stopwatch ALWAYS stay on top; paused items & armed alarms neatly below
        return rows.sorted { lhs, rhs in
            if lhs.isAlarm != rhs.isAlarm {
                return !lhs.isAlarm && rhs.isAlarm
            }
            if lhs.isRunning != rhs.isRunning {
                return lhs.isRunning && !rhs.isRunning
            }
            return false
        }
    }

    var body: some View {
        let rows = allActiveRows

        Group {
            if rows.count >= 2 {
                multiActivityHoverCards(rows: Array(rows.prefix(3)))
            } else if manager.hasActiveStopwatch {
                stopwatchHoverCapsule
                    .padding(.horizontal, 11)
            } else if let timer = manager.primaryTimer {
                timerHoverCapsule(timer)
            } else {
                idleHoverCapsule
                    .padding(.horizontal, 11)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Separate Floating Live Activity Cards (Above-Apple Specular Capsule Design)

    private func multiActivityHoverCards(rows: [ActivityRowModel]) -> some View {
        VStack(spacing: 9) {
            ForEach(rows) { row in
                floatingActivityCard(row)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .animation(
            NotchTheme.capsuleSpring(reduceMotion: manager.system.reduceMotionEnabled),
            value: rows.map { "\($0.id)-\($0.isRunning)" }
        )
    }

    private func floatingActivityCard(_ row: ActivityRowModel) -> some View {
        let isTimerCard = (row.progressRemaining != nil)
        let cardRimGradient: LinearGradient = {
            if isTimerCard {
                return NotchTheme.liveActivityGlassRim(isRunning: row.isRunning)
            } else if row.isAlarm {
                return LinearGradient(
                    colors: [NotchTheme.accentOrange.opacity(0.38), Color.white.opacity(0.08)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            } else if row.isRunning {
                return LinearGradient(
                    colors: [NotchTheme.accentOrange.opacity(0.54), NotchTheme.accentOrange.opacity(0.14)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            } else {
                return LinearGradient(
                    colors: [Color.white.opacity(0.24), Color.white.opacity(0.06)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
        }()

        let glassSheenGradient = LinearGradient(
            colors: [
                Color.white.opacity(row.isRunning ? 0.08 : 0.04),
                Color.clear
            ],
            startPoint: .top,
            endPoint: .center
        )

        return ZStack {
            // Independent pure pitch-black Apple Notch floating capsule (zero white top line)
            Capsule()
                .fill(Color.black)
                .overlay(
                    Capsule()
                        .stroke(
                            LinearGradient(
                                colors: [
                                    Color.clear,
                                    row.isRunning ? NotchTheme.accentOrange.opacity(0.24) : Color.white.opacity(0.12)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            ),
                            lineWidth: 0.9
                        )
                )
            .contentShape(Capsule())
            .onTapGesture {
                NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
                manager.openDashboard(tab: row.targetTab)
            }

            HStack(spacing: 10) {
                // Left Action Controls (AppKit InstantClickOverlay for 0ms first-click response)
                if row.isAlarm {
                    HStack(spacing: 7) {
                        Image(systemName: "alarm.fill")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(NotchTheme.accentOrange)
                            .frame(width: 38, height: 38)
                            .background(Circle().fill(NotchTheme.accentOrangeDarkFill))

                        Image(systemName: "bell.slash.fill")
                            .font(.system(size: 13.5, weight: .bold))
                            .foregroundColor(.white.opacity(0.90))
                            .frame(width: 38, height: 38)
                            .background(Circle().fill(NotchTheme.darkGrayControl))
                            .contentShape(Circle())
                            .overlay(InstantClickOverlay { row.onStop() })
                            .help("Turn Off Alarm")
                    }
                } else {
                    HStack(spacing: 7) {
                        ZStack {
                            Circle()
                                .fill(
                                    isTimerCard
                                        ? NotchTheme.accentOrange.opacity(row.isRunning ? 0.22 : 0.12)
                                        : NotchTheme.accentOrangeDarkFill.opacity(row.isRunning ? 1.0 : 0.65)
                                )

                            if let progressRemaining = row.progressRemaining {
                                Circle()
                                    .stroke(NotchTheme.accentOrange.opacity(0.24), lineWidth: 2.3)
                                    .padding(1.5)
                                Circle()
                                    .trim(from: 0, to: max(0.02, progressRemaining))
                                    .stroke(
                                        LinearGradient(
                                            colors: [NotchTheme.accentAmberBright, NotchTheme.accentOrange],
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        ),
                                        style: StrokeStyle(lineWidth: 2.3, lineCap: .round)
                                    )
                                    .rotationEffect(.degrees(-90))
                                    .animation(manager.system.reduceMotionEnabled ? nil : .linear(duration: 0.25), value: progressRemaining)
                                    .opacity(row.isRunning ? 1.0 : 0.48)
                                    .padding(1.5)
                            }

                            Image(systemName: row.isRunning ? "pause.fill" : "play.fill")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundColor(row.isRunning ? NotchTheme.accentAmberBright : NotchTheme.accentOrange.opacity(0.80))
                        }
                        .frame(width: 38, height: 38)
                        .contentShape(Circle())
                        .overlay(InstantClickOverlay { row.onToggle() })
                        .help(row.isRunning ? "Pause" : "Resume")

                        if let addOneMin = row.onAddOneMinute {
                            Text("+1m")
                                .font(.system(size: 11.5, weight: .bold, design: .rounded))
                                .foregroundColor(.white.opacity(0.92))
                                .frame(width: 38, height: 34)
                                .background(
                                    Capsule()
                                        .fill(Color.white.opacity(0.14))
                                        .overlay(Capsule().stroke(Color.white.opacity(0.22), lineWidth: 0.85))
                                )
                                .contentShape(Capsule())
                                .overlay(InstantClickOverlay { addOneMin() })
                                .help("Add 1 Minute")
                        }

                        Image(systemName: "xmark")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(.white.opacity(0.90))
                            .frame(width: 36, height: 36)
                            .background(
                                Circle()
                                    .fill(isTimerCard ? Color.white.opacity(0.14) : NotchTheme.darkGrayControl)
                                    .overlay(Circle().stroke(Color.white.opacity(isTimerCard ? 0.18 : 0.08), lineWidth: 0.8))
                            )
                            .contentShape(Circle())
                            .overlay(InstantClickOverlay { row.onStop() })
                            .help("Stop")
                    }
                }

                Spacer(minLength: 6)

                // Right Title + Status + Crisp Rolling Digits
                HStack(alignment: .center, spacing: 8) {
                    VStack(alignment: .trailing, spacing: 2) {
                        HStack(spacing: 4) {
                            Image(systemName: row.icon)
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundColor(row.isRunning ? NotchTheme.accentAmberBright.opacity(0.92) : .white.opacity(0.45))

                            Text(row.title)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(row.isRunning ? .white.opacity(0.92) : .white.opacity(0.60))
                                .lineLimit(1)
                                .truncationMode(.tail)
                        }

                        if row.isAlarm {
                            Text("NEXT ALARM")
                                .font(.system(size: 8.5, weight: .bold, design: .rounded))
                                .tracking(0.6)
                                .foregroundColor(.white.opacity(0.46))
                        } else if !row.isRunning {
                            Text("PAUSED")
                                .font(.system(size: 8.5, weight: .bold, design: .rounded))
                                .tracking(0.6)
                                .foregroundColor(.white.opacity(0.55))
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1)
                                .background(Capsule().fill(Color.white.opacity(0.12)))
                        }
                    }

                    if row.isAlarm {
                        Text(row.formattedTime)
                            .font(.system(size: 22, weight: .semibold, design: .rounded).monospacedDigit())
                            .foregroundColor(.white)
                            .fixedSize(horizontal: true, vertical: false)
                    } else {
                        let digitSize: CGFloat = row.formattedTime.count >= 8 ? 21 : (row.formattedTime.count >= 6 ? 24 : 28)
                        AnimatedRollingDigitsView(
                            text: row.formattedTime,
                            font: .system(size: digitSize, weight: .semibold, design: .rounded),
                            fontSize: digitSize,
                            color: row.isRunning ? NotchTheme.accentAmberBright : NotchTheme.accentOrange.opacity(0.65),
                            direction: row.direction,
                            reduceMotionOverride: manager.system.reduceMotionEnabled
                        )
                        .fixedSize(horizontal: true, vertical: false)
                    }
                }
                .padding(.trailing, 3)
            }
            .padding(.horizontal, 11)
        }
        .frame(height: 64)
    }

    // MARK: - Single Active Stopwatch Hover Preview (Flagship Live Activity)

    private func hoverDigitSize(for formatted: String) -> CGFloat {
        if formatted.count >= 8 { return 25 }
        if formatted.count >= 6 { return 29 }
        return 34
    }

    private var stopwatchHoverCapsule: some View {
        let formatted = ClockFormatters.formatCompactDuration(manager.stopwatchElapsed, roundUp: false)
        let digitSize = hoverDigitSize(for: formatted)

        return HStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: manager.stopwatchRunning ? "pause.fill" : "play.fill")
                    .font(.system(size: 15.5, weight: .bold))
                    .foregroundColor(NotchTheme.accentOrange)
                    .frame(width: 42, height: 42)
                    .background(
                        Circle()
                            .fill(NotchTheme.accentOrangeDarkFill)
                            .overlay(Circle().stroke(NotchTheme.accentOrange.opacity(0.32), lineWidth: 0.9))
                    )
                    .contentShape(Circle())
                    .onTapGesture {
                        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
                        manager.toggleStopwatch()
                    }
                    .help(manager.stopwatchRunning ? "Pause Stopwatch" : "Resume Stopwatch")

                Image(systemName: "xmark")
                    .font(.system(size: 14.5, weight: .bold))
                    .foregroundColor(.white.opacity(0.92))
                    .frame(width: 42, height: 42)
                    .background(
                        Circle()
                            .fill(NotchTheme.darkGrayControl)
                            .overlay(Circle().stroke(Color.white.opacity(0.10), lineWidth: 0.8))
                    )
                    .contentShape(Circle())
                    .onTapGesture {
                        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
                        manager.stopAndResetStopwatch()
                    }
                    .help("Stop Stopwatch")
            }

            Spacer(minLength: 8)

            HStack(alignment: .center, spacing: 9) {
                VStack(alignment: .trailing, spacing: 2) {
                    HStack(spacing: 4) {
                        Image(systemName: "stopwatch.fill")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundColor(manager.stopwatchRunning ? NotchTheme.accentOrange : .white.opacity(0.45))
                        Text("Stopwatch")
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundColor(manager.stopwatchRunning ? NotchTheme.accentOrange : .white.opacity(0.65))
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                    }
                    if !manager.stopwatchRunning {
                        Text("PAUSED")
                            .font(.system(size: 8.5, weight: .bold, design: .rounded))
                            .tracking(0.6)
                            .foregroundColor(.white.opacity(0.50))
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(Capsule().fill(Color.white.opacity(0.10)))
                    }
                }

                AnimatedRollingDigitsView(
                    text: formatted,
                    font: .system(size: digitSize, weight: .medium, design: .rounded),
                    fontSize: digitSize,
                    color: manager.stopwatchRunning ? NotchTheme.accentOrange : NotchTheme.accentOrange.opacity(0.68),
                    direction: .up,
                    reduceMotionOverride: manager.system.reduceMotionEnabled
                )
                .fixedSize(horizontal: true, vertical: false)
            }
            .padding(.trailing, 6)
        }
    }

    // MARK: - Single Active Timer Hover Preview (Authentic 2-Row macOS 27.3 Liquid Glass Live Activity Card)

    private func timerHoverCapsule(_ timer: TimerItem) -> some View {
        let remaining = timer.remainingTime(at: manager.currentDate)
        let fractionRemaining = max(0.0, min(1.0, 1.0 - timer.progress(at: manager.currentDate)))
        let formatted = ClockFormatters.formatCompactDuration(remaining, roundUp: true)
        let digitSize: CGFloat = formatted.count >= 8 ? 28 : (formatted.count >= 6 ? 33 : 38)
        let endTimeText: String = {
            if timer.isRunning, let endDate = timer.endDate {
                return "Ends at \(ClockFormatters.shortTime.string(from: endDate))"
            }
            return "Paused"
        }()

        return VStack(spacing: 0) {
            // Row 1: macOS 27.3 Live Activity Header (Amber Timer App Badge + Title + Ends-At + Collapse Chevron)
            HStack(spacing: 8) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [NotchTheme.accentAmberBright, NotchTheme.accentOrange],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .stroke(Color.white.opacity(0.35), lineWidth: 0.8)
                        )
                    Image(systemName: "timer")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(.black.opacity(0.88))
                }
                .frame(width: 26, height: 26)

                VStack(alignment: .leading, spacing: 0.5) {
                    Text(timer.label)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(.white)
                        .lineLimit(1)

                    HStack(spacing: 4) {
                        Image(systemName: timer.isRunning ? "bell.fill" : "pause.fill")
                            .font(.system(size: 8.5, weight: .bold))
                            .foregroundColor(timer.isRunning ? NotchTheme.accentAmberBright : .white.opacity(0.55))
                        Text(endTimeText)
                            .font(.system(size: 10.5, weight: .medium, design: .rounded))
                            .foregroundColor(.white.opacity(0.72))
                    }
                }

                Spacer(minLength: 6)

                // Authentic macOS 27.3 Live Activity collapse chevron pill
                Image(systemName: "chevron.up")
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundColor(.white.opacity(0.88))
                    .frame(width: 24, height: 24)
                    .background(
                        Circle()
                            .fill(Color.white.opacity(0.18))
                            .overlay(Circle().stroke(Color.white.opacity(0.30), lineWidth: 0.85))
                    )
                    .contentShape(Circle())
                    .overlay(
                        InstantClickOverlay {
                            manager.collapseHoverPreview()
                        }
                    )
                    .help("Collapse Live Activity")
            }
            .padding(.horizontal, 15)
            .padding(.top, 11)

            Spacer(minLength: 6)

            // Row 2: Large macOS 27.3 Liquid Glass Controls Left + Hero Tabular Countdown Right
            HStack(alignment: .center, spacing: 10) {
                HStack(spacing: 8) {
                    // Circular Progress Ring Pause/Play Button
                    ZStack {
                        Circle()
                            .fill(NotchTheme.accentOrange.opacity(timer.isRunning ? 0.28 : 0.16))
                        Circle()
                            .stroke(NotchTheme.accentOrange.opacity(0.28), lineWidth: 2.8)
                            .padding(1.5)
                        Circle()
                            .trim(from: 0, to: max(0.02, fractionRemaining))
                            .stroke(
                                LinearGradient(
                                    colors: [NotchTheme.accentAmberBright, NotchTheme.accentOrange],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                style: StrokeStyle(lineWidth: 2.8, lineCap: .round)
                            )
                            .rotationEffect(.degrees(-90))
                            .animation(manager.system.reduceMotionEnabled ? nil : .linear(duration: 0.25), value: fractionRemaining)
                            .opacity(timer.isRunning ? 1.0 : 0.45)
                            .padding(1.5)
                        Image(systemName: timer.isRunning ? "pause.fill" : "play.fill")
                            .font(.system(size: 16.5, weight: .bold))
                            .foregroundColor(timer.isRunning ? NotchTheme.accentAmberBright : .white.opacity(0.88))
                    }
                    .frame(width: 46, height: 46)
                    .contentShape(Circle())
                    .overlay(
                        InstantClickOverlay {
                            manager.toggleTimer(id: timer.id)
                        }
                    )
                    .help(timer.isRunning ? "Pause Timer" : "Resume Timer")

                    // Frosted Liquid Glass Cancel Button
                    Image(systemName: "xmark")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(.white.opacity(0.94))
                        .frame(width: 46, height: 46)
                        .background(
                            Circle()
                                .fill(Color.white.opacity(0.18))
                                .overlay(Circle().stroke(Color.white.opacity(0.28), lineWidth: 0.9))
                        )
                        .contentShape(Circle())
                        .overlay(
                            InstantClickOverlay {
                                manager.cancelTimer(id: timer.id)
                            }
                        )
                        .help("Cancel Timer")

                    // Frosted Liquid Glass +1m Boost Pill
                    Text("+1m")
                        .font(.system(size: 12.5, weight: .bold, design: .rounded))
                        .foregroundColor(.white.opacity(0.95))
                        .frame(width: 46, height: 34)
                        .background(
                            Capsule()
                                .fill(Color.white.opacity(0.18))
                                .overlay(Capsule().stroke(Color.white.opacity(0.28), lineWidth: 0.9))
                        )
                        .contentShape(Capsule())
                        .overlay(
                            InstantClickOverlay {
                                manager.addOneMinuteToTimer(id: timer.id)
                            }
                        )
                        .help("Add 1 Minute")
                }

                Spacer(minLength: 6)

                AnimatedRollingDigitsView(
                    text: formatted,
                    font: .system(size: digitSize, weight: .regular, design: .rounded),
                    fontSize: digitSize,
                    color: timer.isRunning ? NotchTheme.accentAmberBright : .white.opacity(0.72),
                    direction: .down,
                    reduceMotionOverride: manager.system.reduceMotionEnabled
                )
                .fixedSize(horizontal: true, vertical: false)
            }
            .padding(.horizontal, 15)
            .padding(.bottom, 10)

            // Bottom Liquid Glass Progress Bar
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.white.opacity(0.16))
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [NotchTheme.accentOrange, NotchTheme.accentAmberBright],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: max(8, geo.size.width * fractionRemaining))
                        .animation(manager.system.reduceMotionEnabled ? nil : .linear(duration: 0.25), value: fractionRemaining)
                        .opacity(timer.isRunning ? 1.0 : 0.48)
                }
            }
            .frame(height: 3.5)
            .padding(.horizontal, 18)
            .padding(.bottom, 9)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Idle Hover Preview (Flagship Clock + Quick Launch Dock)

    private var idleHoverCapsule: some View {
        HStack(spacing: 10) {
            HStack(alignment: .top, spacing: 5) {
                VStack(alignment: .leading, spacing: 1.5) {
                    AnimatedRollingDigitsView(
                        text: ClockFormatters.twelveHourNoSeconds.string(from: manager.currentDate),
                        font: .system(size: 30, weight: .semibold, design: .rounded),
                        fontSize: 30,
                        color: .white,
                        direction: .up,
                        reduceMotionOverride: manager.system.reduceMotionEnabled
                    )

                    HStack(spacing: 5) {
                        Text(ClockFormatters.shortDayDate.string(from: manager.currentDate))
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(NotchTheme.subtleText)
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)

                        if let pct = manager.batteryPercentage {
                            NativeMacBatteryGlyph(
                                percentage: pct,
                                isCharging: manager.isBatteryCharging,
                                isPluggedIn: manager.isBatteryPluggedIn,
                                isLow: pct <= 20 && !manager.isBatteryPluggedIn,
                                reduceMotion: manager.system.reduceMotionEnabled,
                                compact: true
                            )
                        }

                        if manager.isCaffeineEnabled {
                            Image(systemName: "cup.and.saucer.fill")
                                .font(.system(size: 9.5, weight: .semibold))
                                .foregroundColor(NotchTheme.accentOrange)
                        }

                        if let upcoming = manager.nextUpcomingAlarm {
                            HStack(spacing: 2.5) {
                                Image(systemName: "alarm.fill")
                                    .font(.system(size: 8.5, weight: .bold))
                                Text(upcoming.alarm.formattedTime)
                                    .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                            }
                            .foregroundColor(NotchTheme.accentOrange.opacity(0.92))
                            .fixedSize(horizontal: true, vertical: false)
                        }
                    }
                }

                Text(ClockFormatters.meridiem.string(from: manager.currentDate))
                    .font(.system(size: 12.5, weight: .bold, design: .rounded))
                    .foregroundColor(NotchTheme.accentOrange)
                    .fixedSize(horizontal: true, vertical: false)
                    .padding(.top, 14)
            }
            .padding(.leading, 8)

            Spacer(minLength: 6)

            HStack(spacing: 7) {
                if !manager.dropTrayItems.isEmpty {
                    ZStack(alignment: .topTrailing) {
                        Image(systemName: "tray.full.fill")
                            .font(.system(size: 14.5, weight: .semibold))
                            .foregroundColor(.white)
                            .frame(width: 38, height: 38)
                            .background(
                                Circle()
                                    .fill(NotchTheme.darkGrayControl)
                                    .overlay(Circle().stroke(Color.white.opacity(0.12), lineWidth: 0.8))
                            )

                        Text("\(manager.dropTrayItems.count)")
                            .font(.system(size: 9, weight: .bold, design: .rounded))
                            .foregroundColor(.black)
                            .padding(.horizontal, 4.5)
                            .padding(.vertical, 1)
                            .background(Capsule().fill(NotchTheme.accentOrange))
                            .offset(x: 2, y: -2)
                    }
                    .contentShape(Circle())
                    .onTapGesture {
                        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
                        withAnimation(NotchTheme.capsuleSpring(reduceMotion: manager.system.reduceMotionEnabled)) {
                            manager.isDropTrayPinned = true
                        }
                    }
                    .help("Open Quick Drop Tray")
                }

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
        Image(systemName: icon)
            .font(.system(size: 15, weight: .semibold))
            .foregroundColor(NotchTheme.accentOrange)
            .frame(width: 38, height: 38)
            .background(
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [NotchTheme.accentOrangeDarkFill, NotchTheme.accentOrangeDarkFill.opacity(0.72)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .overlay(Circle().stroke(NotchTheme.accentOrange.opacity(0.32), lineWidth: 0.9))
            )
            .contentShape(Circle())
            .overlay(
                InstantClickOverlay {
                    action()
                }
            )
            .help(helpText)
    }
}
