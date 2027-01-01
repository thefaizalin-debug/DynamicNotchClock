import AppKit
import SwiftUI

struct DashboardView: View {
    @ObservedObject var manager: ClockManager

    // Ruler Timer Picker state
    @State private var rulerUnit: RulerTimeUnit = .minutes
    @State private var rulerValue: Int = 5

    // Alarm creation inputs
    @State private var alarmTime: Date = Calendar.current.date(bySettingHour: 8, minute: 0, second: 0, of: Date()) ?? Date()
    @State private var alarmLabel: String = "Alarm"
    @State private var alarmRepeatDays: Set<Weekday> = []
    @State private var alarmUseSpecificDate: Bool = false
    @State private var alarmSpecificDate: Date = Date()
    @State private var alarmSound: String = "Ping"
    @State private var alarmSnoozeMinutes: Int = 9

    // Tab animation state
    @Namespace private var tabNamespace
    @Namespace private var unitNamespace
    @State private var tabTransitionForward: Bool = true

    @Environment(\.colorScheme) private var colorScheme

    private var reduceMotion: Bool {
        manager.system.reduceMotionEnabled
    }

    private var isLightDashboard: Bool {
        switch manager.appearanceMode {
        case .dark: return false
        case .light: return true
        case .system: return colorScheme == .light
        }
    }

    private var primaryText: Color { isLightDashboard ? Color(white: 0.08) : .white }
    private var secondaryText: Color { isLightDashboard ? Color(white: 0.40) : Color.white.opacity(0.60) }
    private var cardBackground: Color { isLightDashboard ? Color.black.opacity(0.05) : Color.white.opacity(0.07) }
    private var subtleBorder: Color { isLightDashboard ? Color.black.opacity(0.09) : Color.white.opacity(0.10) }

    private var preferredScheme: ColorScheme? {
        switch manager.appearanceMode {
        case .dark: return .dark
        case .light: return .light
        case .system: return nil
        }
    }

    private var selectedRulerDuration: TimeInterval {
        switch rulerUnit {
        case .minutes: return TimeInterval(rulerValue * 60)
        case .seconds: return TimeInterval(rulerValue)
        }
    }

    private var tabContentTransition: AnyTransition {
        if reduceMotion {
            return .opacity
        }
        let insertionEdge: Edge = tabTransitionForward ? .trailing : .leading
        let removalEdge: Edge = tabTransitionForward ? .leading : .trailing
        return .asymmetric(
            insertion: .move(edge: insertionEdge)
                .combined(with: .opacity)
                .combined(with: .scale(scale: 0.96)),
            removal: .move(edge: removalEdge)
                .combined(with: .opacity)
                .combined(with: .scale(scale: 0.96))
        )
    }

    var body: some View {
        VStack(spacing: 12) {
            headerBar

            if let alert = manager.ringingAlert {
                ringingInlineBanner(alert)
                    .transition(.opacity.combined(with: .scale(scale: 0.96)))
            }

            ZStack {
                switch manager.selectedTab {
                case .stopwatch:
                    stopwatchTab
                        .id("tab-stopwatch")
                        .transition(tabContentTransition)
                case .timer:
                    timerTab
                        .id("tab-timer")
                        .transition(tabContentTransition)
                case .alarm:
                    alarmTab
                        .id("tab-alarm")
                        .transition(tabContentTransition)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .clipped()
            .animation(NotchTheme.tabBounceSpring(reduceMotion: reduceMotion), value: manager.selectedTab)
        }
        .padding(.horizontal, 16)
        .padding(.top, 24)
        .padding(.bottom, 15)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .preferredColorScheme(preferredScheme)
    }

    // MARK: - Header Bar (Obsidian Liquid-Amber Segmented Dock + Glass Utility Cluster)

    private var headerBar: some View {
        HStack(spacing: 8) {
            HStack(spacing: 3) {
                ForEach(DashboardTab.allCases) { tab in
                    let isSelected = manager.selectedTab == tab
                    Button {
                        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
                        selectTab(tab)
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: tab.symbolName)
                                .font(.system(size: 11.5, weight: .semibold))
                            Text(tab.rawValue)
                                .font(.system(size: 12.5, weight: .semibold))
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                        }
                        .allowsHitTesting(false)
                        .foregroundColor(isSelected ? (isLightDashboard ? .white : .black) : secondaryText)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6.5)
                        .background {
                            ZStack {
                                Capsule()
                                    .fill(Color.white.opacity(0.001))
                                if isSelected {
                                    Capsule()
                                        .fill(
                                            LinearGradient(
                                                colors: [Color(red: 1.0, green: 0.72, blue: 0.16), NotchTheme.accentOrange],
                                                startPoint: .top,
                                                endPoint: .bottom
                                            )
                                        )
                                        .matchedGeometryEffect(id: "activeTabPill", in: tabNamespace)
                                }
                            }
                            .allowsHitTesting(false)
                        }
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .simultaneousGesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { _ in
                                if manager.selectedTab != tab {
                                    NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
                                    selectTab(tab)
                                }
                            }
                    )
                }
            }
            .padding(3.5)
            .background(
                Capsule()
                    .fill(cardBackground)
                    .overlay(Capsule().stroke(subtleBorder, lineWidth: 0.85))
            )

            Spacer(minLength: 4)

            HStack(spacing: 7) {
                Image(systemName: manager.isCaffeineEnabled ? "cup.and.saucer.fill" : "cup.and.saucer")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(manager.isCaffeineEnabled ? NotchTheme.accentOrange : secondaryText)
                    .frame(width: 30, height: 30)
                    .background(
                        Circle()
                            .fill(manager.isCaffeineEnabled ? NotchTheme.accentOrangeSoft : cardBackground)
                            .overlay(
                                Circle()
                                    .stroke(manager.isCaffeineEnabled ? NotchTheme.accentOrange.opacity(0.50) : subtleBorder, lineWidth: 0.85)
                            )
                    )
                    .contentShape(Circle())
                    .overlay(
                        InstantClickOverlay {
                            manager.toggleCaffeine()
                        }
                    )
                    .help(manager.isCaffeineEnabled ? "Keep Awake: On (Click to disable)" : "Keep Mac Awake (Caffeine)")

                Button {
                    manager.system.refreshSystemStates()
                    manager.showSettingsPopover.toggle()
                } label: {
                    Image(systemName: "gearshape.fill")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundColor(secondaryText)
                        .frame(width: 30, height: 30)
                        .background(
                            Circle()
                                .fill(cardBackground)
                                .overlay(Circle().stroke(subtleBorder, lineWidth: 0.85))
                        )
                        .contentShape(Circle())
                }
                .buttonStyle(BouncyPressButtonStyle(scale: 0.90))
                .popover(isPresented: $manager.showSettingsPopover, arrowEdge: .bottom) {
                    SettingsPopoverView(manager: manager, system: manager.system)
                }
                .help("Settings")

                Image(systemName: "chevron.up")
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundColor(secondaryText)
                    .frame(width: 30, height: 30)
                    .background(
                        Circle()
                            .fill(cardBackground)
                            .overlay(Circle().stroke(subtleBorder, lineWidth: 0.85))
                    )
                    .contentShape(Circle())
                    .overlay(
                        InstantClickOverlay {
                            manager.closeDashboard()
                        }
                    )
                    .help("Collapse to Capsule")
            }
        }
    }

    private func selectTab(_ newTab: DashboardTab) {
        guard newTab != manager.selectedTab else { return }
        let tabs = DashboardTab.allCases
        if let oldIdx = tabs.firstIndex(of: manager.selectedTab),
           let newIdx = tabs.firstIndex(of: newTab) {
            tabTransitionForward = newIdx > oldIdx
        }
        withAnimation(NotchTheme.tabBounceSpring(reduceMotion: reduceMotion)) {
            manager.selectedTab = newTab
        }
    }

    private func ringingInlineBanner(_ alert: RingingAlert) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "bell.and.waves.left.and.right.fill")
                .foregroundColor(NotchTheme.accentOrange)
            VStack(alignment: .leading, spacing: 1) {
                Text(alert.title)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(primaryText)
                Text(alert.subtitle)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(NotchTheme.accentOrange)
            }
            Spacer()
            if alert.canSnooze {
                Button("Snooze") { manager.snoozeRingingAlert() }
                    .buttonStyle(BouncyPressButtonStyle())
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(NotchTheme.accentOrange)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(NotchTheme.accentOrangeSoft))
            }
            Button("Dismiss") { manager.dismissRingingAlert() }
                .buttonStyle(BouncyPressButtonStyle())
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundColor(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Capsule().fill(NotchTheme.accentRed))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(NotchTheme.accentOrange.opacity(0.12))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(NotchTheme.accentOrange.opacity(0.35), lineWidth: 1)
                )
        )
    }

    // MARK: - 1. Stopwatch Tab (Flagship Chronograph Stage)

    private var stopwatchTab: some View {
        VStack(spacing: 14) {
            VStack(spacing: 6) {
                HStack {
                    HStack(spacing: 5) {
                        Circle()
                            .fill(manager.stopwatchRunning ? NotchTheme.accentOrange : (manager.hasActiveStopwatch ? Color.white.opacity(0.45) : secondaryText.opacity(0.35)))
                            .frame(width: 6, height: 6)
                        Text(manager.stopwatchRunning ? "RUNNING" : (manager.hasActiveStopwatch ? "PAUSED" : "CHRONOGRAPH"))
                            .font(.system(size: 9.5, weight: .bold, design: .rounded))
                            .tracking(0.8)
                            .foregroundColor(manager.stopwatchRunning ? NotchTheme.accentOrange : secondaryText)
                    }
                    Spacer()
                    if !manager.stopwatchLaps.isEmpty {
                        Text("\(manager.stopwatchLaps.count) LAPS")
                            .font(.system(size: 9.5, weight: .bold, design: .rounded))
                            .tracking(0.6)
                            .foregroundColor(secondaryText)
                    }
                }
                .padding(.horizontal, 14)

                AnimatedRollingDigitsView(
                    text: ClockFormatters.formatStopwatch(manager.stopwatchElapsed, includeCentiseconds: true),
                    font: .system(size: 54, weight: .semibold, design: .rounded),
                    fontSize: 54,
                    color: manager.stopwatchRunning ? NotchTheme.accentOrange : primaryText,
                    direction: .up,
                    animateFractionalDigits: false,
                    reduceMotionOverride: reduceMotion
                )
                .padding(.vertical, 8)
            }
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(cardBackground)
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(
                                manager.stopwatchRunning ? NotchTheme.accentOrange.opacity(0.32) : subtleBorder,
                                lineWidth: 0.9
                            )
                    )
            )

            HStack(spacing: 12) {
                Button {
                    NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
                    if manager.stopwatchRunning {
                        withAnimation(NotchTheme.quickSpring(reduceMotion: reduceMotion)) {
                            manager.recordLap()
                        }
                    } else {
                        withAnimation(NotchTheme.quickSpring(reduceMotion: reduceMotion)) {
                            manager.stopAndResetStopwatch()
                        }
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: manager.stopwatchRunning ? "flag.fill" : "arrow.counterclockwise")
                            .font(.system(size: 11.5, weight: .bold))
                        Text(manager.stopwatchRunning ? "Lap" : "Reset")
                            .font(.system(size: 13.5, weight: .semibold))
                    }
                    .foregroundColor(manager.hasActiveStopwatch ? primaryText : secondaryText.opacity(0.42))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .background(
                        Capsule()
                            .fill(cardBackground)
                            .overlay(Capsule().stroke(subtleBorder, lineWidth: 0.85))
                    )
                    .contentShape(Capsule())
                }
                .buttonStyle(BouncyPressButtonStyle())
                .disabled(!manager.hasActiveStopwatch)

                Button {
                    NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
                    manager.toggleStopwatch()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: manager.stopwatchRunning ? "pause.fill" : "play.fill")
                            .font(.system(size: 11.5, weight: .bold))
                        Text(manager.stopwatchRunning ? "Pause" : (manager.hasActiveStopwatch ? "Resume" : "Start"))
                            .font(.system(size: 13.5, weight: .bold))
                    }
                    .foregroundColor(manager.stopwatchRunning ? NotchTheme.accentOrange : .black)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .background(
                        Capsule()
                            .fill(
                                manager.stopwatchRunning
                                    ? LinearGradient(colors: [NotchTheme.accentOrangeSoft, NotchTheme.accentOrangeSoft.opacity(0.75)], startPoint: .top, endPoint: .bottom)
                                    : LinearGradient(colors: [Color(red: 1.0, green: 0.72, blue: 0.16), NotchTheme.accentOrange], startPoint: .top, endPoint: .bottom)
                            )
                            .overlay(
                                Capsule()
                                    .stroke(manager.stopwatchRunning ? NotchTheme.accentOrange.opacity(0.45) : Color.white.opacity(0.22), lineWidth: 0.9)
                            )
                    )
                    .contentShape(Capsule())
                }
                .buttonStyle(BouncyPressButtonStyle())
            }

            if !manager.stopwatchLaps.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Laps")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(secondaryText)
                        Spacer()
                        Text("\(manager.stopwatchLaps.count)")
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundColor(secondaryText)
                    }

                    ScrollView(.vertical, showsIndicators: false) {
                        LazyVStack(spacing: 5) {
                            ForEach(manager.stopwatchLaps) { lap in
                                let isFastest = lap.id == manager.fastestLapID
                                let isSlowest = lap.id == manager.slowestLapID
                                let accent: Color = isFastest ? NotchTheme.accentGreen : (isSlowest ? NotchTheme.accentRed : primaryText)

                                HStack {
                                    Text("Lap \(lap.index)")
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundColor(accent)
                                    if isFastest {
                                        Text("Best")
                                            .font(.system(size: 9.5, weight: .bold))
                                            .foregroundColor(NotchTheme.accentGreen)
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(Capsule().fill(NotchTheme.accentGreen.opacity(0.16)))
                                    } else if isSlowest {
                                        Text("Slowest")
                                            .font(.system(size: 9.5, weight: .bold))
                                            .foregroundColor(NotchTheme.accentRed)
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(Capsule().fill(NotchTheme.accentRed.opacity(0.16)))
                                    }
                                    Spacer()
                                    Text(ClockFormatters.formatStopwatch(lap.lapDuration))
                                        .font(.system(size: 12.5, weight: .semibold, design: .rounded).monospacedDigit())
                                        .foregroundColor(accent)
                                    Text(ClockFormatters.formatStopwatch(lap.totalElapsed))
                                        .font(.system(size: 11, weight: .regular, design: .rounded).monospacedDigit())
                                        .foregroundColor(secondaryText)
                                        .frame(width: 68, alignment: .trailing)
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(cardBackground))
                            }
                        }
                    }
                }
                .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
        }
    }

    // MARK: - 2. Timer Tab (Compact Layout Giving Full Room to the Tall Bold Yellow Ruler)

    @ViewBuilder
    private var timerTopReadout: some View {
        if rulerUnit == .seconds {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                AnimatedRollingDigitsView(
                    text: "\(rulerValue)",
                    font: .system(size: 28, weight: .bold, design: .rounded),
                    fontSize: 28,
                    color: primaryText,
                    direction: .up,
                    reduceMotionOverride: reduceMotion
                )
                Text("sec")
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundColor(RulerTimerPickerView.rulerYellow)
            }
        } else if rulerValue < 60 {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                AnimatedRollingDigitsView(
                    text: "\(rulerValue)",
                    font: .system(size: 28, weight: .bold, design: .rounded),
                    fontSize: 28,
                    color: primaryText,
                    direction: .up,
                    reduceMotionOverride: reduceMotion
                )
                Text("min")
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundColor(RulerTimerPickerView.rulerYellow)
            }
        } else {
            let hrs = rulerValue / 60
            let mins = rulerValue % 60
            let hrUnit = hrs == 1 ? "hr" : "hrs"
            let digitSize: CGFloat = 28

            HStack(alignment: .firstTextBaseline, spacing: 3) {
                AnimatedRollingDigitsView(
                    text: "\(hrs)",
                    font: .system(size: digitSize, weight: .bold, design: .rounded),
                    fontSize: digitSize,
                    color: primaryText,
                    direction: .up,
                    reduceMotionOverride: reduceMotion
                )
                Text(hrUnit)
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundColor(RulerTimerPickerView.rulerYellow)

                if mins > 0 {
                    AnimatedRollingDigitsView(
                        text: "\(mins)",
                        font: .system(size: digitSize, weight: .bold, design: .rounded),
                        fontSize: digitSize,
                        color: primaryText,
                        direction: .up,
                        reduceMotionOverride: reduceMotion
                    )
                    .padding(.leading, 3)

                    Text("min")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundColor(RulerTimerPickerView.rulerYellow)
                }
            }
            .fixedSize(horizontal: true, vertical: false)
        }
    }

    private var timerTab: some View {
        let primary = manager.primaryTimer
        let extraTimers = manager.timers.filter { $0.id != primary?.id }

        return VStack(spacing: 12) {
            HStack(spacing: 20) {
                // Left: Glowing Apple Watch / Braun-style Interactive Radial Dial
                RadialTimerDialView(
                    value: $rulerValue,
                    unit: $rulerUnit,
                    activeTimer: primary,
                    currentDate: manager.currentDate,
                    isLight: isLightDashboard,
                    reduceMotion: reduceMotion,
                    onToggleUnit: {
                        withAnimation(NotchTheme.quickSpring(reduceMotion: reduceMotion)) {
                            rulerUnit = (rulerUnit == .minutes) ? .seconds : .minutes
                            let stops = RulerScale.stops(for: rulerUnit)
                            let idx = RulerScale.nearestIndex(for: rulerValue, unit: rulerUnit)
                            rulerValue = stops[idx]
                        }
                    }
                )

                // Right: Ultra-Minimal Control Column (Start + 4 Presets, or Live Controls when active)
                VStack(spacing: 12) {
                    if let active = primary {
                        // Active Timer Header
                        HStack(spacing: 6) {
                            Circle()
                                .fill(active.isRunning ? NotchTheme.accentAmberBright : secondaryText)
                                .frame(width: 6, height: 6)
                            Text(active.label)
                                .font(.system(size: 13, weight: .semibold, design: .rounded))
                                .foregroundColor(primaryText)
                                .lineLimit(1)
                            Spacer(minLength: 0)
                        }

                        // Primary Pause / Resume Pill
                        Button {
                            NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
                            manager.toggleTimer(id: active.id)
                        } label: {
                            HStack(spacing: 7) {
                                Image(systemName: active.isRunning ? "pause.fill" : "play.fill")
                                    .font(.system(size: 12.5, weight: .bold))
                                Text(active.isRunning ? "Pause" : "Resume")
                                    .font(.system(size: 14.5, weight: .bold, design: .rounded))
                            }
                            .foregroundColor(.black.opacity(0.92))
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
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
                        }
                        .buttonStyle(BouncyPressButtonStyle())

                        // Secondary +1m & Cancel Pills
                        HStack(spacing: 8) {
                            Button {
                                NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
                                manager.addOneMinuteToTimer(id: active.id)
                            } label: {
                                Text("+1 min")
                                    .font(.system(size: 12.5, weight: .bold, design: .rounded))
                                    .foregroundColor(primaryText.opacity(0.92))
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 34)
                                    .background(
                                        Capsule()
                                            .fill(isLightDashboard ? Color.black.opacity(0.07) : Color.white.opacity(0.12))
                                            .overlay(
                                                Capsule()
                                                    .stroke(isLightDashboard ? Color.black.opacity(0.10) : Color.white.opacity(0.20), lineWidth: 0.85)
                                            )
                                    )
                                    .contentShape(Capsule())
                            }
                            .buttonStyle(BouncyPressButtonStyle(scale: 0.94))

                            Button {
                                NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
                                withAnimation(NotchTheme.quickSpring(reduceMotion: reduceMotion)) {
                                    manager.cancelTimer(id: active.id)
                                }
                            } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: "xmark")
                                        .font(.system(size: 10.5, weight: .bold))
                                    Text("Cancel")
                                        .font(.system(size: 12.5, weight: .bold, design: .rounded))
                                }
                                .foregroundColor(isLightDashboard ? NotchTheme.accentRed : .white.opacity(0.88))
                                .frame(maxWidth: .infinity)
                                .frame(height: 34)
                                .background(
                                    Capsule()
                                        .fill(isLightDashboard ? NotchTheme.accentRed.opacity(0.14) : Color.white.opacity(0.12))
                                        .overlay(
                                            Capsule()
                                                .stroke(isLightDashboard ? NotchTheme.accentRed.opacity(0.22) : Color.white.opacity(0.18), lineWidth: 0.85)
                                        )
                                )
                                .contentShape(Capsule())
                            }
                            .buttonStyle(BouncyPressButtonStyle(scale: 0.94))
                        }
                    } else {
                        // Hero Glowing Amber Start Pill
                        Button {
                            NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
                            let duration = selectedRulerDuration
                            let title = RulerScale.friendlyTitle(value: rulerValue, unit: rulerUnit)
                            withAnimation(NotchTheme.quickSpring(reduceMotion: reduceMotion)) {
                                manager.startNewTimer(duration: duration, label: title)
                            }
                        } label: {
                            HStack(spacing: 7) {
                                Image(systemName: "play.fill")
                                    .font(.system(size: 12.5, weight: .bold))
                                Text("Start")
                                    .font(.system(size: 15, weight: .bold, design: .rounded))
                            }
                            .foregroundColor(.black.opacity(0.92))
                            .frame(maxWidth: .infinity)
                            .frame(height: 46)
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
                        }
                        .buttonStyle(BouncyPressButtonStyle())

                        // 4 Airy Minimal Glass Presets
                        HStack(spacing: 6) {
                            let quickMarks = rulerUnit == .minutes ? [1, 5, 15, 30] : [10, 20, 30, 60]
                            let suffix = rulerUnit == .minutes ? "m" : "s"
                            ForEach(quickMarks, id: \.self) { mark in
                                let isSelected = rulerValue == mark
                                Button {
                                    NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
                                    withAnimation(NotchTheme.quickSpring(reduceMotion: reduceMotion)) {
                                        rulerValue = mark
                                    }
                                } label: {
                                    Text("\(mark)\(suffix)")
                                        .font(.system(size: 11.5, weight: .bold, design: .rounded))
                                        .foregroundColor(isSelected ? NotchTheme.accentAmberBright : primaryText.opacity(0.80))
                                        .frame(maxWidth: .infinity)
                                        .frame(height: 30)
                                        .background(
                                            Capsule()
                                                .fill(
                                                    isSelected
                                                        ? NotchTheme.accentOrange.opacity(0.24)
                                                        : (isLightDashboard ? Color.black.opacity(0.06) : Color.white.opacity(0.09))
                                                )
                                                .overlay(
                                                    Capsule()
                                                        .stroke(
                                                            isSelected
                                                                ? NotchTheme.accentAmberBright.opacity(0.65)
                                                                : (isLightDashboard ? Color.black.opacity(0.08) : Color.white.opacity(0.16)),
                                                            lineWidth: 0.85
                                                        )
                                                )
                                        )
                                        .contentShape(Capsule())
                                }
                                .buttonStyle(BouncyPressButtonStyle(scale: 0.92))
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, 6)
            .padding(.top, 4)

            // Secondary Active Timers (only if 2+ timers exist simultaneously)
            if !extraTimers.isEmpty {
                ScrollView(.vertical, showsIndicators: false) {
                    LazyVStack(spacing: 8) {
                        ForEach(extraTimers) { timer in
                            timerRow(timer)
                        }
                    }
                }
                .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
        }
    }

    private func timerRow(_ timer: TimerItem) -> some View {
        let remaining = timer.remainingTime(at: manager.currentDate)
        let progress = timer.progress(at: manager.currentDate)
        let fractionRemaining = max(0.0, min(1.0, 1.0 - progress))
        let isFocused = manager.primaryTimer?.id == timer.id

        return VStack(spacing: 8) {
            HStack(spacing: 10) {
                // Left macOS 27.3 Live Activity circular progress ring Pause/Play button
                Button {
                    NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
                    manager.toggleTimer(id: timer.id)
                } label: {
                    ZStack {
                        Circle()
                            .fill(NotchTheme.accentOrange.opacity(timer.isRunning ? 0.20 : 0.10))
                        Circle()
                            .stroke(NotchTheme.accentOrange.opacity(0.24), lineWidth: 2.4)
                            .padding(1.5)
                        Circle()
                            .trim(from: 0, to: max(0.02, fractionRemaining))
                            .stroke(
                                LinearGradient(
                                    colors: [NotchTheme.accentAmberBright, NotchTheme.accentOrange],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                style: StrokeStyle(lineWidth: 2.4, lineCap: .round)
                            )
                            .rotationEffect(.degrees(-90))
                            .animation(reduceMotion ? nil : .linear(duration: 0.25), value: fractionRemaining)
                            .opacity(timer.isRunning ? 1.0 : 0.45)
                            .padding(1.5)
                        Image(systemName: timer.isRunning ? "pause.fill" : "play.fill")
                            .font(.system(size: 12.5, weight: .bold))
                            .foregroundColor(timer.isRunning ? NotchTheme.accentAmberBright : NotchTheme.accentOrange.opacity(0.80))
                    }
                    .frame(width: 36, height: 36)
                }
                .buttonStyle(BouncyPressButtonStyle(scale: 0.90))
                .help(timer.isRunning ? "Pause Timer" : "Resume Timer")

                // Center Label + Live Activity Badge + Crisp Tabular Countdown
                VStack(alignment: .leading, spacing: 1.5) {
                    HStack(spacing: 5) {
                        Text(timer.label)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(primaryText)
                            .lineLimit(1)

                        if isFocused {
                            HStack(spacing: 3) {
                                Circle()
                                    .fill(timer.isRunning ? NotchTheme.accentAmberBright : secondaryText)
                                    .frame(width: 5, height: 5)
                                Text(timer.isRunning ? "Live" : "Paused")
                                    .font(.system(size: 9, weight: .bold, design: .rounded))
                                    .foregroundColor(timer.isRunning ? NotchTheme.accentAmberBright : secondaryText)
                            }
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1.5)
                            .background(
                                Capsule()
                                    .fill(timer.isRunning ? NotchTheme.accentOrange.opacity(0.18) : cardBackground)
                            )
                        }
                    }

                    AnimatedRollingDigitsView(
                        text: ClockFormatters.formatTimer(remaining),
                        font: .system(size: 21, weight: .semibold, design: .rounded),
                        fontSize: 21,
                        color: timer.isRunning ? NotchTheme.accentAmberBright : secondaryText,
                        direction: .down,
                        reduceMotionOverride: reduceMotion
                    )
                }

                Spacer(minLength: 4)

                // Right macOS 27.3 Live Activity Controls: +1m Glass Pill, Pin (if multi), Cancel
                HStack(spacing: 6) {
                    Button {
                        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
                        manager.addOneMinuteToTimer(id: timer.id)
                    } label: {
                        Text("+1m")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundColor(primaryText.opacity(0.92))
                            .padding(.horizontal, 9)
                            .padding(.vertical, 6)
                            .background(
                                Capsule()
                                    .fill(isLightDashboard ? Color.black.opacity(0.08) : Color.white.opacity(0.13))
                                    .overlay(
                                        Capsule()
                                            .stroke(isLightDashboard ? Color.black.opacity(0.10) : Color.white.opacity(0.20), lineWidth: 0.8)
                                    )
                            )
                    }
                    .buttonStyle(BouncyPressButtonStyle(scale: 0.90))
                    .help("Add 1 Minute")

                    if !isFocused {
                        Button {
                            manager.focusTimer(id: timer.id)
                        } label: {
                            Image(systemName: "pin.fill")
                                .font(.system(size: 10.5))
                                .foregroundColor(secondaryText)
                                .frame(width: 28, height: 28)
                                .background(Circle().fill(cardBackground))
                        }
                        .buttonStyle(BouncyPressButtonStyle(scale: 0.90))
                        .help("Show in Live Activity Pill")
                    }

                    Button {
                        withAnimation(NotchTheme.quickSpring(reduceMotion: reduceMotion)) {
                            manager.cancelTimer(id: timer.id)
                        }
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 10.5, weight: .bold))
                            .foregroundColor(isLightDashboard ? NotchTheme.accentRed : .white.opacity(0.88))
                            .frame(width: 28, height: 28)
                            .background(
                                Circle()
                                    .fill(isLightDashboard ? NotchTheme.accentRed.opacity(0.14) : Color.white.opacity(0.13))
                                    .overlay(
                                        Circle()
                                            .stroke(isLightDashboard ? NotchTheme.accentRed.opacity(0.22) : Color.white.opacity(0.16), lineWidth: 0.8)
                                    )
                            )
                    }
                    .buttonStyle(BouncyPressButtonStyle(scale: 0.90))
                    .help("Cancel Timer")
                }
            }

            // Slim macOS 27.3 Liquid Glass countdown bar
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(isLightDashboard ? Color.black.opacity(0.08) : Color.white.opacity(0.11))
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [NotchTheme.accentOrange, NotchTheme.accentAmberBright],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: max(4, geo.size.width * fractionRemaining))
                        .opacity(timer.isRunning ? 0.95 : 0.45)
                }
            }
            .frame(height: 3.5)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: isLightDashboard
                            ? [Color.black.opacity(0.05), Color.black.opacity(0.03)]
                            : [Color.white.opacity(timer.isRunning ? 0.11 : 0.065), Color.white.opacity(0.04)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(
                            isFocused && timer.isRunning
                                ? NotchTheme.liveActivityGlassRim(isRunning: true)
                                : LinearGradient(colors: [subtleBorder, subtleBorder.opacity(0.5)], startPoint: .top, endPoint: .bottom),
                            lineWidth: isFocused && timer.isRunning ? 1.05 : 0.85
                        )
                )
        )
    }

    // MARK: - 3. Alarm Tab

    private var alarmTab: some View {
        VStack(spacing: 10) {
            HStack {
                if let next = manager.nextUpcomingAlarm {
                    HStack(spacing: 6) {
                        Image(systemName: "alarm.fill")
                            .font(.system(size: 11))
                            .foregroundColor(NotchTheme.accentOrange)
                        Text("Next: \(next.alarm.label) • \(next.alarm.formattedTime)")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundColor(secondaryText)
                            .lineLimit(1)
                    }
                } else {
                    Text("Alarms")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(secondaryText)
                }

                Spacer()

                Button {
                    withAnimation(NotchTheme.quickSpring(reduceMotion: reduceMotion)) {
                        manager.isNewAlarmEditorOpen.toggle()
                    }
                } label: {
                    Label(manager.isNewAlarmEditorOpen ? "Close" : "New Alarm", systemImage: manager.isNewAlarmEditorOpen ? "xmark" : "plus")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(.black)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(NotchTheme.accentOrange))
                }
                .buttonStyle(BouncyPressButtonStyle())
            }

            if manager.isNewAlarmEditorOpen {
                newAlarmEditorCard
                    .transition(.opacity.combined(with: .scale(scale: 0.96, anchor: .top)))
            }

            if !manager.alarms.isEmpty {
                ScrollView(.vertical, showsIndicators: false) {
                    LazyVStack(spacing: 8) {
                        ForEach(manager.alarms) { alarm in
                            alarmRow(alarm)
                        }
                    }
                }
            } else if !manager.isNewAlarmEditorOpen {
                VStack(spacing: 8) {
                    Image(systemName: "alarm.waves.left.and.right.fill")
                        .font(.system(size: 22, weight: .medium))
                        .foregroundColor(NotchTheme.accentOrange)
                        .frame(width: 44, height: 44)
                        .background(
                            Circle()
                                .fill(NotchTheme.accentOrangeSoft)
                                .overlay(Circle().stroke(NotchTheme.accentOrange.opacity(0.32), lineWidth: 0.9))
                        )

                    Text("No Alarms Scheduled")
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundColor(primaryText)

                    Text("Tap New Alarm above to schedule a wake-up or daily reminder.")
                        .font(.system(size: 11.5))
                        .foregroundColor(secondaryText)
                        .multilineTextAlignment(.center)
                }
                .padding(.vertical, 16)
                .padding(.horizontal, 20)
                .frame(maxWidth: .infinity)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(cardBackground)
                        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(subtleBorder, lineWidth: 0.85))
                )
            }
        }
    }

    private var newAlarmEditorCard: some View {
        VStack(spacing: 9) {
            HStack(spacing: 10) {
                DatePicker("Time", selection: $alarmTime, displayedComponents: .hourAndMinute)
                    .labelsHidden()
                    .datePickerStyle(.stepperField)

                TextField("Alarm label", text: $alarmLabel)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12))
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(cardBackground))
                    .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).stroke(subtleBorder, lineWidth: 1))
            }

            HStack(spacing: 5) {
                ForEach(Weekday.allCases) { day in
                    let active = alarmRepeatDays.contains(day)
                    Button {
                        if active {
                            alarmRepeatDays.remove(day)
                        } else {
                            alarmRepeatDays.insert(day)
                            alarmUseSpecificDate = false
                        }
                    } label: {
                        Text(day.shortSymbol)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(active ? .black : secondaryText)
                            .frame(width: 28, height: 24)
                            .background(Capsule().fill(active ? NotchTheme.accentOrange : cardBackground))
                    }
                    .buttonStyle(BouncyPressButtonStyle(scale: 0.90))
                }

                Spacer()

                Toggle("Date", isOn: $alarmUseSpecificDate)
                    .toggleStyle(.checkbox)
                    .font(.system(size: 11))
                    .foregroundColor(secondaryText)
                    .onChange(of: alarmUseSpecificDate) { enabled in
                        if enabled { alarmRepeatDays.removeAll() }
                    }
            }

            if alarmUseSpecificDate {
                DatePicker("Date", selection: $alarmSpecificDate, in: Date()..., displayedComponents: .date)
                    .font(.system(size: 11.5))
                    .datePickerStyle(.compact)
            }

            HStack(spacing: 8) {
                Picker("Sound", selection: $alarmSound) {
                    ForEach(manager.system.availableSounds, id: \.self) { sound in
                        Text(sound).tag(sound)
                    }
                }
                .labelsHidden()
                .frame(width: 104)

                Button {
                    manager.system.previewSound(named: alarmSound)
                } label: {
                    Image(systemName: "speaker.wave.2.fill")
                        .font(.system(size: 11))
                        .foregroundColor(NotchTheme.accentOrange)
                        .frame(width: 26, height: 24)
                        .background(Circle().fill(NotchTheme.accentOrangeSoft))
                }
                .buttonStyle(BouncyPressButtonStyle(scale: 0.90))
                .help("Preview Sound")

                Spacer()

                Button("Save Alarm") {
                    let comps = Calendar.current.dateComponents([.hour, .minute], from: alarmTime)
                    let newAlarm = AlarmItem(
                        hour: comps.hour ?? 8,
                        minute: comps.minute ?? 0,
                        label: alarmLabel.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Alarm" : alarmLabel,
                        isEnabled: true,
                        repeatDays: alarmRepeatDays,
                        specificDate: alarmUseSpecificDate ? alarmSpecificDate : nil,
                        soundName: alarmSound,
                        snoozeMinutes: alarmSnoozeMinutes
                    )
                    manager.addAlarm(newAlarm)
                    alarmLabel = "Alarm"
                    alarmRepeatDays = []
                    alarmUseSpecificDate = false
                    withAnimation(NotchTheme.quickSpring(reduceMotion: reduceMotion)) {
                        manager.isNewAlarmEditorOpen = false
                    }
                }
                .buttonStyle(BouncyPressButtonStyle())
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(.black)
                .padding(.horizontal, 14)
                .padding(.vertical, 5)
                .background(Capsule().fill(NotchTheme.accentOrange))
            }
        }
        .padding(11)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(cardBackground)
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(NotchTheme.accentOrange.opacity(0.30), lineWidth: 1))
        )
    }

    private func alarmRow(_ alarm: AlarmItem) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 7) {
                    Text(alarm.formattedTime)
                        .font(.system(size: 19, weight: .semibold, design: .rounded).monospacedDigit())
                        .foregroundColor(alarm.isEnabled ? primaryText : secondaryText.opacity(0.6))

                    Text(alarm.label)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(alarm.isEnabled ? secondaryText : secondaryText.opacity(0.5))
                        .lineLimit(1)
                }

                HStack(spacing: 6) {
                    Text(alarm.scheduleDescription)
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundColor(alarm.snoozeUntil != nil ? NotchTheme.accentOrange : secondaryText.opacity(0.8))
                    Text("• \(alarm.soundName)")
                        .font(.system(size: 10.5))
                        .foregroundColor(secondaryText.opacity(0.65))
                }
            }

            Spacer()

            Toggle("", isOn: Binding(
                get: { alarm.isEnabled },
                set: { _ in manager.toggleAlarm(id: alarm.id) }
            ))
            .labelsHidden()
            .toggleStyle(.switch)
            .controlSize(.small)

            Button {
                withAnimation(NotchTheme.quickSpring(reduceMotion: reduceMotion)) {
                    manager.deleteAlarm(id: alarm.id)
                }
            } label: {
                Image(systemName: "trash")
                    .font(.system(size: 11))
                    .foregroundColor(secondaryText.opacity(0.8))
                    .frame(width: 24, height: 24)
            }
            .buttonStyle(BouncyPressButtonStyle(scale: 0.88))
            .help("Delete Alarm")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(cardBackground))
    }

}

// MARK: - Reactive Settings Popover (directly observes SystemIntegrationManager)

private struct SettingsPopoverView: View {
    @ObservedObject var manager: ClockManager
    @ObservedObject var system: SystemIntegrationManager

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Dynamic Notch Clock")
                .font(.system(size: 13, weight: .semibold))

            VStack(alignment: .leading, spacing: 5) {
                Text("Dashboard Appearance")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(.secondary)
                Picker("Appearance", selection: $manager.appearanceMode) {
                    ForEach(AppAppearanceMode.allCases) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }
                .labelsHidden()
                .pickerStyle(.segmented)
            }

            Toggle("Launch at Login", isOn: Binding(
                get: { system.launchAtLoginEnabled },
                set: { system.setLaunchAtLogin($0) }
            ))
            .font(.system(size: 12))

            if let msg = system.launchAtLoginMessage {
                Text(msg)
                    .font(.system(size: 10.5))
                    .foregroundColor(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Toggle("Follow Cursor Display", isOn: $manager.followCursorScreen)
                .font(.system(size: 12))

            Toggle("Auto-Hide in Fullscreen", isOn: $manager.autoHideInFullscreen)
                .font(.system(size: 12))

            Toggle("Battery & Bluetooth Pills", isOn: $manager.showSystemBanners)
                .font(.system(size: 12))

            Toggle("Keep Mac Awake (Caffeine)", isOn: Binding(
                get: { manager.isCaffeineEnabled },
                set: { manager.setCaffeine($0) }
            ))
            .font(.system(size: 12))

            Divider()

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Image(systemName: system.isAccessibilityTrusted ? "checkmark.shield.fill" : "exclamationmark.shield")
                        .foregroundColor(system.isAccessibilityTrusted ? .green : .orange)
                    Text(system.isAccessibilityTrusted ? "Accessibility Granted" : "Accessibility Optional")
                        .font(.system(size: 11.5))
                    Spacer()
                    if !system.isAccessibilityTrusted {
                        Button("Open") {
                            system.openAccessibilitySettings()
                        }
                        .controlSize(.small)
                    }
                }
                if !system.isAccessibilityTrusted {
                    Text("Not required for clock or fullscreen hide. After rebuilding, macOS may require removing & re-adding this app in Accessibility.")
                        .font(.system(size: 9.5))
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            HStack {
                Text("Reduce Motion: \(system.reduceMotionEnabled ? "On" : "Off")")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
                Spacer()
                Button("Quit App") {
                    NSApp.terminate(nil)
                }
                .controlSize(.small)
            }
        }
        .padding(14)
        .frame(width: 260)
        .onAppear {
            system.startAccessibilityPolling(durationSeconds: 60)
        }
        .onDisappear {
            system.stopAccessibilityPolling()
        }
    }
}
