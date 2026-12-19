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
        .padding(.horizontal, 18)
        .padding(.top, 14)
        .padding(.bottom, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .preferredColorScheme(preferredScheme)
    }

    // MARK: - Header Bar (Single-line tabs + Bouncy matchedGeometryEffect Pill)

    private var headerBar: some View {
        HStack(spacing: 8) {
            HStack(spacing: 2) {
                ForEach(DashboardTab.allCases) { tab in
                    let isSelected = manager.selectedTab == tab
                    Button {
                        selectTab(tab)
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: tab.symbolName)
                                .font(.system(size: 11, weight: .semibold))
                            Text(tab.rawValue)
                                .font(.system(size: 12, weight: .semibold))
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                        }
                        .foregroundColor(isSelected ? (isLightDashboard ? .white : .black) : secondaryText)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background {
                            if isSelected {
                                Capsule()
                                    .fill(NotchTheme.accentOrange)
                                    .matchedGeometryEffect(id: "activeTabPill", in: tabNamespace)
                                    .shadow(color: NotchTheme.accentOrange.opacity(0.32), radius: 6, x: 0, y: 2)
                            }
                        }
                        .contentShape(Capsule())
                    }
                    .buttonStyle(BouncyPressButtonStyle(scale: 0.93))
                }
            }
            .padding(3)
            .background(Capsule().fill(cardBackground))

            Spacer(minLength: 4)

            Button {
                manager.system.refreshSystemStates()
                manager.showSettingsPopover.toggle()
            } label: {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(secondaryText)
                    .frame(width: 28, height: 28)
                    .background(Circle().fill(cardBackground))
            }
            .buttonStyle(BouncyPressButtonStyle(scale: 0.90))
            .popover(isPresented: $manager.showSettingsPopover, arrowEdge: .bottom) {
                SettingsPopoverView(manager: manager, system: manager.system)
            }
            .help("Settings")

            Button {
                manager.closeDashboard()
            } label: {
                Image(systemName: "chevron.up")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(secondaryText)
                    .frame(width: 28, height: 28)
                    .background(Circle().fill(cardBackground))
            }
            .buttonStyle(BouncyPressButtonStyle(scale: 0.90))
            .help("Collapse to Capsule")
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

    // MARK: - 1. Stopwatch Tab

    private var stopwatchTab: some View {
        VStack(spacing: 14) {
            AnimatedRollingDigitsView(
                text: ClockFormatters.formatStopwatch(manager.stopwatchElapsed, includeCentiseconds: true),
                font: .system(size: 44, weight: .semibold, design: .rounded),
                fontSize: 44,
                color: manager.stopwatchRunning ? NotchTheme.accentOrange : primaryText,
                direction: .up,
                animateFractionalDigits: false,
                reduceMotionOverride: reduceMotion
            )
            .padding(.top, 6)
            .padding(.bottom, 2)

            HStack(spacing: 12) {
                Button {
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
                    Text(manager.stopwatchRunning ? "Lap" : "Reset")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(manager.hasActiveStopwatch ? primaryText : secondaryText.opacity(0.45))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(Capsule().fill(cardBackground))
                }
                .buttonStyle(BouncyPressButtonStyle())
                .disabled(!manager.hasActiveStopwatch)

                Button {
                    manager.toggleStopwatch()
                } label: {
                    Text(manager.stopwatchRunning ? "Pause" : (manager.hasActiveStopwatch ? "Resume" : "Start"))
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(manager.stopwatchRunning ? NotchTheme.accentOrange : .black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(
                            Capsule().fill(
                                manager.stopwatchRunning
                                    ? NotchTheme.accentOrangeSoft
                                    : NotchTheme.accentOrange
                            )
                        )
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
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                AnimatedRollingDigitsView(
                    text: "\(rulerValue)",
                    font: .system(size: 32, weight: .bold, design: .rounded),
                    fontSize: 32,
                    color: primaryText,
                    direction: .up,
                    reduceMotionOverride: reduceMotion
                )
                Text("sec")
                    .font(.system(size: 13.5, weight: .semibold, design: .rounded))
                    .foregroundColor(RulerTimerPickerView.rulerYellow)
            }
        } else if rulerValue < 60 {
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                AnimatedRollingDigitsView(
                    text: "\(rulerValue)",
                    font: .system(size: 32, weight: .bold, design: .rounded),
                    fontSize: 32,
                    color: primaryText,
                    direction: .up,
                    reduceMotionOverride: reduceMotion
                )
                Text("min")
                    .font(.system(size: 13.5, weight: .semibold, design: .rounded))
                    .foregroundColor(RulerTimerPickerView.rulerYellow)
            }
        } else {
            let hrs = rulerValue / 60
            let mins = rulerValue % 60
            let hrUnit = hrs == 1 ? "hr" : "hrs"
            let digitSize: CGFloat = mins == 0 ? 32 : 28

            HStack(alignment: .firstTextBaseline, spacing: 4) {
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
        }
    }

    private var timerTab: some View {
        VStack(spacing: 8) {
            // Compact Top Bar: Live Time Left | Min/Hr-Sec Toggle + Yellow Start Right
            HStack(spacing: 8) {
                timerTopReadout

                Spacer(minLength: 4)

                HStack(spacing: 2) {
                    ForEach(RulerTimeUnit.allCases) { unit in
                        let selected = rulerUnit == unit
                        Button {
                            withAnimation(NotchTheme.tabBounceSpring(reduceMotion: reduceMotion)) {
                                rulerUnit = unit
                                let stops = RulerScale.stops(for: unit)
                                let idx = RulerScale.nearestIndex(for: rulerValue, unit: unit)
                                rulerValue = stops[idx]
                            }
                        } label: {
                            Text(unit.rawValue)
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundColor(selected ? .black : secondaryText)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 5)
                                .background {
                                    if selected {
                                        Capsule()
                                            .fill(RulerTimerPickerView.rulerYellow)
                                            .matchedGeometryEffect(id: "rulerUnitPill", in: unitNamespace)
                                    }
                                }
                        }
                        .buttonStyle(BouncyPressButtonStyle(scale: 0.92))
                    }
                }
                .padding(2)
                .background(Capsule().fill(cardBackground))

                Button {
                    let duration = selectedRulerDuration
                    let title = RulerScale.friendlyTitle(value: rulerValue, unit: rulerUnit)
                    withAnimation(NotchTheme.quickSpring(reduceMotion: reduceMotion)) {
                        manager.startNewTimer(duration: duration, label: title)
                    }
                } label: {
                    Text("Start")
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundColor(.black)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 7)
                        .background(Capsule().fill(RulerTimerPickerView.rulerYellow))
                }
                .buttonStyle(BouncyPressButtonStyle())
            }

            // Hero Tall Bold Yellow Ruler Picker (82pt tall, fits exact same dashboard height!)
            RulerTimerPickerView(
                value: $rulerValue,
                unit: rulerUnit,
                isLight: isLightDashboard,
                reduceMotion: reduceMotion
            )

            // Sleek Quick Preset Row
            HStack(spacing: 6) {
                let quickMarks = rulerUnit == .minutes ? [5, 15, 30, 60, 90] : [10, 20, 30, 45, 60]
                ForEach(quickMarks, id: \.self) { mark in
                    let isSelected = rulerValue == mark
                    Button {
                        withAnimation(NotchTheme.quickSpring(reduceMotion: reduceMotion)) {
                            rulerValue = mark
                        }
                    } label: {
                        Text("\(mark)")
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundColor(isSelected ? RulerTimerPickerView.rulerYellow : secondaryText)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                            .background(
                                Capsule()
                                    .fill(isSelected ? RulerTimerPickerView.rulerYellow.opacity(0.18) : cardBackground)
                                    .overlay(
                                        Capsule()
                                            .stroke(
                                                isSelected ? RulerTimerPickerView.rulerYellow.opacity(0.45) : subtleBorder,
                                                lineWidth: 0.8
                                            )
                                    )
                            )
                    }
                    .buttonStyle(BouncyPressButtonStyle(scale: 0.92))
                }
            }

            // Active Timers (Shown ONLY when at least one timer is running)
            if !manager.timers.isEmpty {
                ScrollView(.vertical, showsIndicators: false) {
                    LazyVStack(spacing: 7) {
                        ForEach(manager.timers) { timer in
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
        let isFocused = manager.primaryTimer?.id == timer.id

        return VStack(spacing: 6) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 5) {
                        Text(timer.label)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(primaryText)
                            .lineLimit(1)
                        if isFocused && manager.timers.count > 1 {
                            Text("In Capsule")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundColor(NotchTheme.accentOrange)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1.5)
                                .background(Capsule().fill(NotchTheme.accentOrangeSoft))
                        }
                    }

                    AnimatedRollingDigitsView(
                        text: ClockFormatters.formatTimer(remaining),
                        font: .system(size: 20, weight: .semibold, design: .rounded),
                        fontSize: 20,
                        color: timer.isRunning ? NotchTheme.accentOrange : secondaryText,
                        direction: .down,
                        reduceMotionOverride: reduceMotion
                    )
                }

                Spacer()

                HStack(spacing: 6) {
                    if !isFocused {
                        Button {
                            manager.focusTimer(id: timer.id)
                        } label: {
                            Image(systemName: "pin.fill")
                                .font(.system(size: 10.5))
                                .foregroundColor(secondaryText)
                                .frame(width: 26, height: 26)
                                .background(Circle().fill(cardBackground))
                        }
                        .buttonStyle(BouncyPressButtonStyle(scale: 0.90))
                        .help("Show in Capsule")
                    }

                    Button {
                        manager.toggleTimer(id: timer.id)
                    } label: {
                        Image(systemName: timer.isRunning ? "pause.fill" : "play.fill")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(NotchTheme.accentOrange)
                            .frame(width: 28, height: 28)
                            .background(Circle().fill(NotchTheme.accentOrangeSoft))
                    }
                    .buttonStyle(BouncyPressButtonStyle(scale: 0.90))

                    Button {
                        withAnimation(NotchTheme.quickSpring(reduceMotion: reduceMotion)) {
                            manager.cancelTimer(id: timer.id)
                        }
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(NotchTheme.accentRed)
                            .frame(width: 28, height: 28)
                            .background(Circle().fill(NotchTheme.accentRed.opacity(0.16)))
                    }
                    .buttonStyle(BouncyPressButtonStyle(scale: 0.90))
                }
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(subtleBorder)
                    Capsule()
                        .fill(NotchTheme.accentOrange)
                        .frame(width: max(3, geo.size.width * (1.0 - progress)))
                }
            }
            .frame(height: 3.5)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(cardBackground)
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(isFocused ? NotchTheme.accentOrange.opacity(0.35) : subtleBorder, lineWidth: 1)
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
                    LazyVStack(spacing: 7) {
                        ForEach(manager.alarms) { alarm in
                            alarmRow(alarm)
                        }
                    }
                }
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

            Divider()

            HStack {
                Image(systemName: system.isAccessibilityTrusted ? "checkmark.shield.fill" : "exclamationmark.shield")
                    .foregroundColor(system.isAccessibilityTrusted ? .green : .orange)
                Text(system.isAccessibilityTrusted ? "Accessibility Granted" : "Accessibility Optional")
                    .font(.system(size: 11.5))
                Spacer()
                if !system.isAccessibilityTrusted {
                    Button("Open Settings") {
                        system.openAccessibilitySettings()
                    }
                    .controlSize(.small)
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
