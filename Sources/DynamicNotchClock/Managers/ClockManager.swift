import AppKit
import Combine
import Foundation
import SwiftUI

private struct PersistedStopwatchState: Codable {
    var accumulated: TimeInterval
    var startedAt: Date?
    var isRunning: Bool
    var laps: [StopwatchLap]
}

private struct PersistedTimersState: Codable {
    var timers: [TimerItem]
    var focusedTimerID: UUID?
}

@MainActor
final class ClockManager: ObservableObject {
    // MARK: - Appearance & Interaction State

    @Published var appearanceMode: AppAppearanceMode = .dark {
        didSet { savePreferences() }
    }
    @Published var followCursorScreen: Bool = false {
        didSet { savePreferences() }
    }
    @Published var autoHideInFullscreen: Bool = true {
        didSet { savePreferences() }
    }
    @Published var showSystemBanners: Bool = true {
        didSet { savePreferences() }
    }

    // MARK: - System Banners, Caffeine, Fullscreen & Quick Drop Tray

    @Published var activeSystemBanner: SystemBannerEvent?
    @Published var isCaffeineEnabled: Bool = false
    @Published var batteryPercentage: Int?
    @Published var isBatteryCharging: Bool = false
    @Published var isBatteryPluggedIn: Bool = false
    @Published var isFullscreenAppActive: Bool = false
    @Published var dropTrayItems: [DropTrayItem] = []
    @Published var isFileDragOverNotch: Bool = false
    @Published var isDropTrayPinned: Bool = false

    @Published var isHovering: Bool = false
    @Published var isDashboardOpen: Bool = false
    @Published var selectedTab: DashboardTab = .stopwatch {
        didSet { savePreferences() }
    }
    @Published var showSettingsPopover: Bool = false
    @Published var isNewAlarmEditorOpen: Bool = false

    // MARK: - Live Clock

    @Published var currentDate: Date = Date()

    // MARK: - Stopwatch State (Wall-clock persistent across shutdowns & reboots)

    @Published var stopwatchElapsed: TimeInterval = 0
    @Published var stopwatchRunning: Bool = false
    @Published var stopwatchLaps: [StopwatchLap] = []

    private var stopwatchAccumulated: TimeInterval = 0
    private var stopwatchStartedAt: Date?

    // MARK: - Timer State (Multiple timers, endDate-based, persistent across shutdowns)

    @Published var timers: [TimerItem] = []
    @Published var focusedTimerID: UUID?
    @Published var preferTimerOverStopwatch: Bool = false

    // MARK: - Alarm State (Persistent across shutdowns)

    @Published var alarms: [AlarmItem] = []
    @Published var ringingAlert: RingingAlert?

    // MARK: - System Integration

    let system: SystemIntegrationManager
    let monitor = SystemMonitorManager()

    // MARK: - Internal Scheduling & Observers

    private var ticker: Timer?
    private var currentTickInterval: TimeInterval = 1.0
    private var hoverExitWorkItem: DispatchWorkItem?
    private var systemBannerDismissWorkItem: DispatchWorkItem?
    private var powerOffObserver: NSObjectProtocol?
    private var wakeObserver: NSObjectProtocol?
    private var monitorCancellables = Set<AnyCancellable>()

    private let stopwatchStorageKey = "DynamicNotchClock.Stopwatch.v1"
    private let timersStorageKey = "DynamicNotchClock.Timers.v1"
    private let alarmsStorageKey = "DynamicNotchClock.Alarms.v1"
    private let appearanceStorageKey = "DynamicNotchClock.Appearance.v1"
    private let followScreenStorageKey = "DynamicNotchClock.FollowScreen.v1"
    private let selectedTabStorageKey = "DynamicNotchClock.SelectedTab.v1"
    private let autoHideFullscreenKey = "DynamicNotchClock.AutoHideFullscreen.v1"
    private let showSystemBannersKey = "DynamicNotchClock.ShowSystemBanners.v1"

    init(system: SystemIntegrationManager? = nil) {
        self.system = system ?? SystemIntegrationManager()
        loadPreferences()
        loadStopwatch()
        loadTimers()
        loadAlarms()
        observePowerEvents()
        reconfigureTicker()
    }

    func shutdown() {
        persistAllState()
        ticker?.invalidate()
        ticker = nil
        hoverExitWorkItem?.cancel()
        hoverExitWorkItem = nil
        if let powerOffObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(powerOffObserver)
            self.powerOffObserver = nil
        }
        if let wakeObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(wakeObserver)
            self.wakeObserver = nil
        }
        systemBannerDismissWorkItem?.cancel()
        systemBannerDismissWorkItem = nil
        monitor.shutdown()
        system.shutdown()
    }

    func startSystemMonitors() {
        monitor.onBannerEvent = { [weak self] event in
            self?.presentSystemBanner(event)
        }
        monitor.$isCaffeineEnabled
            .receive(on: RunLoop.main)
            .sink { [weak self] val in
                self?.isCaffeineEnabled = val
            }
            .store(in: &monitorCancellables)
        monitor.$isFullscreenActive
            .receive(on: RunLoop.main)
            .sink { [weak self] active in
                self?.isFullscreenAppActive = active
            }
            .store(in: &monitorCancellables)
        monitor.$batteryPercentage
            .receive(on: RunLoop.main)
            .sink { [weak self] pct in
                self?.batteryPercentage = pct
            }
            .store(in: &monitorCancellables)
        monitor.$isCharging
            .receive(on: RunLoop.main)
            .sink { [weak self] val in
                self?.isBatteryCharging = val
            }
            .store(in: &monitorCancellables)
        monitor.$isPluggedIn
            .receive(on: RunLoop.main)
            .sink { [weak self] val in
                self?.isBatteryPluggedIn = val
            }
            .store(in: &monitorCancellables)
        monitor.start()
    }

    func toggleCaffeine() {
        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
        monitor.toggleCaffeine()
    }

    func setCaffeine(_ enabled: Bool) {
        monitor.setCaffeine(enabled, notify: true)
    }

    func presentSystemBanner(_ event: SystemBannerEvent) {
        switch event {
        case .caffeine:
            break
        case .battery, .bluetooth:
            guard showSystemBanners else { return }
        }
        guard !isDashboardOpen, ringingAlert == nil else { return }

        systemBannerDismissWorkItem?.cancel()
        activeSystemBanner = event

        let work = DispatchWorkItem { [weak self] in
            self?.activeSystemBanner = nil
        }
        systemBannerDismissWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + event.displayDuration, execute: work)
    }

    func addDropTrayURLs(_ urls: [URL]) {
        var changed = false
        for url in urls {
            if !dropTrayItems.contains(where: { $0.url == url }) {
                dropTrayItems.append(DropTrayItem(url: url))
                changed = true
            }
        }
        if changed {
            NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
            isDropTrayPinned = true
        }
    }

    func removeDropTrayItem(id: UUID) {
        dropTrayItems.removeAll { $0.id == id }
        if dropTrayItems.isEmpty {
            isDropTrayPinned = false
        }
    }

    func clearDropTray() {
        dropTrayItems.removeAll()
        isDropTrayPinned = false
    }

    var shouldHideInFullscreen: Bool {
        autoHideInFullscreen
            && isFullscreenAppActive
            && !isDashboardOpen
            && ringingAlert == nil
            && !hasActiveTimer
            && !hasActiveStopwatch
            && !isFileDragOverNotch
            && !isDropTrayPinned
            && activeSystemBanner == nil
            && !isHovering
    }

    private func observePowerEvents() {
        let nc = NSWorkspace.shared.notificationCenter
        powerOffObserver = nc.addObserver(
            forName: NSWorkspace.willPowerOffNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.persistAllState()
            }
        }
        wakeObserver = nc.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.tick()
            }
        }
    }

    // MARK: - Computed Display State

    var hasActiveStopwatch: Bool {
        stopwatchRunning || stopwatchElapsed > 0
    }

    var activeTimers: [TimerItem] {
        timers.filter { !$0.isCompleted }
    }

    var activeHoverActivityCount: Int {
        let liveCount = (hasActiveStopwatch ? 1 : 0) + activeTimers.count
        guard liveCount > 0 else { return 0 }
        // Only split into separate floating cards when 2+ live activities (Timer/Stopwatch) are active
        // so a single running Timer ALWAYS shows the flagship macOS 27.3 Live Activity Timer card.
        if liveCount == 1 {
            return 1
        }
        let alarmBonus = (nextUpcomingAlarm != nil) ? 1 : 0
        return liveCount + alarmBonus
    }

    var hasRunningTimer: Bool {
        timers.contains { $0.isRunning && !$0.isCompleted }
    }

    var primaryTimer: TimerItem? {
        // Running timers ALWAYS take priority over paused timers
        if let focusedTimerID,
           let focusedRunning = timers.first(where: { $0.id == focusedTimerID && $0.isRunning && !$0.isCompleted }) {
            return focusedRunning
        }
        if let running = timers.first(where: { $0.isRunning && !$0.isCompleted }) {
            return running
        }
        if let focusedTimerID,
           let focused = timers.first(where: { $0.id == focusedTimerID && !$0.isCompleted }) {
            return focused
        }
        return timers.first(where: { !$0.isCompleted })
    }

    var hasActiveTimer: Bool {
        primaryTimer != nil
    }

    var displayState: NotchDisplayState {
        if isDashboardOpen {
            return .dashboard
        }
        if ringingAlert != nil {
            return .alarmRinging
        }
        if isFileDragOverNotch || isDropTrayPinned {
            return .dropTray
        }
        if isHovering {
            return .hoverPreview
        }
        if activeSystemBanner != nil {
            return .systemBanner
        }
        // Running activity ALWAYS takes the front pill over a paused activity
        if stopwatchRunning && hasRunningTimer {
            return preferTimerOverStopwatch ? .compactTimer : .compactStopwatch
        }
        if stopwatchRunning {
            return .compactStopwatch
        }
        if hasRunningTimer {
            return .compactTimer
        }
        // If nothing is running, keep the most recently interacted paused activity in front
        if hasActiveStopwatch && hasActiveTimer {
            return preferTimerOverStopwatch ? .compactTimer : .compactStopwatch
        }
        if hasActiveStopwatch {
            return .compactStopwatch
        }
        if hasActiveTimer {
            return .compactTimer
        }
        return .idle
    }

    var nextUpcomingAlarm: (alarm: AlarmItem, fireDate: Date)? {
        let now = currentDate
        return alarms
            .compactMap { alarm -> (AlarmItem, Date)? in
                guard let fireDate = alarm.nextFireDate(after: now) else { return nil }
                return (alarm, fireDate)
            }
            .sorted { $0.1 < $1.1 }
            .first
    }

    var fastestLapID: UUID? {
        guard stopwatchLaps.count >= 2 else { return nil }
        return stopwatchLaps.min(by: { $0.lapDuration < $1.lapDuration })?.id
    }

    var slowestLapID: UUID? {
        guard stopwatchLaps.count >= 2 else { return nil }
        return stopwatchLaps.max(by: { $0.lapDuration < $1.lapDuration })?.id
    }

    // MARK: - Hover & Dashboard Controls

    func setHovering(_ hovering: Bool) {
        hoverExitWorkItem?.cancel()
        hoverExitWorkItem = nil

        if hovering {
            if !isHovering {
                isHovering = true
                reconfigureTicker()
            }
        } else {
            let work = DispatchWorkItem { [weak self] in
                guard let self else { return }
                if !self.isDashboardOpen {
                    self.isHovering = false
                    self.reconfigureTicker()
                }
            }
            hoverExitWorkItem = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.16, execute: work)
        }
    }

    func collapseHoverPreview() {
        hoverExitWorkItem?.cancel()
        hoverExitWorkItem = nil
        if isHovering {
            isHovering = false
            reconfigureTicker()
        }
    }

    func openDashboard(tab: DashboardTab? = nil) {
        hoverExitWorkItem?.cancel()
        if let tab {
            selectedTab = tab
        } else if ringingAlert != nil {
            selectedTab = .alarm
        } else if stopwatchRunning {
            selectedTab = .stopwatch
        } else if hasActiveTimer {
            selectedTab = .timer
        }
        isDashboardOpen = true
        isHovering = false
        reconfigureTicker()
    }

    func closeDashboard() {
        showSettingsPopover = false
        isNewAlarmEditorOpen = false
        isDashboardOpen = false
        isHovering = false
        reconfigureTicker()
    }

    func toggleDashboard() {
        if isDashboardOpen {
            closeDashboard()
        } else {
            openDashboard()
        }
    }

    // MARK: - Stopwatch Actions

    func startStopwatch() {
        guard !stopwatchRunning else { return }
        stopwatchStartedAt = Date()
        stopwatchRunning = true
        preferTimerOverStopwatch = false
        saveStopwatch()
        reconfigureTicker()
    }

    func pauseStopwatch() {
        guard stopwatchRunning else { return }
        if let startedAt = stopwatchStartedAt {
            stopwatchAccumulated += max(0, Date().timeIntervalSince(startedAt))
        }
        stopwatchStartedAt = nil
        stopwatchElapsed = stopwatchAccumulated
        stopwatchRunning = false
        if hasRunningTimer {
            preferTimerOverStopwatch = true
        }
        saveStopwatch()
        reconfigureTicker()
    }

    func toggleStopwatch() {
        if stopwatchRunning {
            pauseStopwatch()
        } else {
            startStopwatch()
        }
    }

    func stopAndResetStopwatch() {
        stopwatchRunning = false
        stopwatchStartedAt = nil
        stopwatchAccumulated = 0
        stopwatchElapsed = 0
        stopwatchLaps.removeAll()
        saveStopwatch()
        reconfigureTicker()
    }

    func recordLap() {
        guard hasActiveStopwatch else { return }
        let currentTotal = currentStopwatchElapsed(at: Date())
        let previousTotal = stopwatchLaps.first?.totalElapsed ?? 0
        let lapDuration = max(0, currentTotal - previousTotal)
        let lap = StopwatchLap(
            index: stopwatchLaps.count + 1,
            lapDuration: lapDuration,
            totalElapsed: currentTotal
        )
        stopwatchLaps.insert(lap, at: 0)
        saveStopwatch()
    }

    private func currentStopwatchElapsed(at now: Date) -> TimeInterval {
        if stopwatchRunning, let startedAt = stopwatchStartedAt {
            return stopwatchAccumulated + max(0, now.timeIntervalSince(startedAt))
        }
        return stopwatchAccumulated
    }

    // MARK: - Timer Actions

    func startNewTimer(duration: TimeInterval, label: String = "Timer", soundName: String = "Glass") {
        let clamped = max(1, duration)
        let trimmedLabel = label.trimmingCharacters(in: .whitespacesAndNewlines)
        var item = TimerItem(
            label: trimmedLabel.isEmpty ? "Timer" : trimmedLabel,
            totalDuration: clamped,
            soundName: soundName
        )
        item.isRunning = true
        item.endDate = Date().addingTimeInterval(clamped)
        timers.insert(item, at: 0)
        focusedTimerID = item.id
        preferTimerOverStopwatch = true
        saveTimers()
        reconfigureTicker()
    }

    func toggleTimer(id: UUID) {
        guard let idx = timers.firstIndex(where: { $0.id == id }) else { return }
        var item = timers[idx]
        if item.isCompleted {
            item.isCompleted = false
            item.remainingWhenPaused = item.totalDuration
            item.endDate = Date().addingTimeInterval(item.totalDuration)
            item.isRunning = true
            preferTimerOverStopwatch = true
        } else if item.isRunning {
            item.remainingWhenPaused = item.remainingTime(at: Date())
            item.endDate = nil
            item.isRunning = false
            if stopwatchRunning {
                preferTimerOverStopwatch = false
            }
        } else {
            item.endDate = Date().addingTimeInterval(max(1, item.remainingWhenPaused))
            item.isRunning = true
            preferTimerOverStopwatch = true
        }
        timers[idx] = item
        focusedTimerID = item.id
        saveTimers()
        reconfigureTicker()
    }

    func addOneMinuteToTimer(id: UUID) {
        guard let idx = timers.firstIndex(where: { $0.id == id }) else { return }
        var item = timers[idx]
        item.totalDuration += 60
        if item.isRunning, let endDate = item.endDate {
            item.endDate = endDate.addingTimeInterval(60)
        } else {
            item.remainingWhenPaused += 60
        }
        timers[idx] = item
        saveTimers()
    }

    func cancelTimer(id: UUID) {
        timers.removeAll { $0.id == id }
        if focusedTimerID == id {
            focusedTimerID = timers.first?.id
        }
        if case .timer(let ringingID) = ringingAlert?.kind, ringingID == id {
            dismissRingingAlert()
        }
        saveTimers()
        reconfigureTicker()
    }

    func focusTimer(id: UUID) {
        focusedTimerID = id
        preferTimerOverStopwatch = true
        saveTimers()
    }

    // MARK: - Alarm Actions

    func addAlarm(_ alarm: AlarmItem) {
        alarms.append(alarm)
        sortAlarms()
        saveAlarms()
    }

    func updateAlarm(_ alarm: AlarmItem) {
        guard let idx = alarms.firstIndex(where: { $0.id == alarm.id }) else { return }
        alarms[idx] = alarm
        sortAlarms()
        saveAlarms()
    }

    func deleteAlarm(id: UUID) {
        alarms.removeAll { $0.id == id }
        if case .alarm(let ringingID) = ringingAlert?.kind, ringingID == id {
            dismissRingingAlert()
        }
        saveAlarms()
    }

    func toggleAlarm(id: UUID) {
        guard let idx = alarms.firstIndex(where: { $0.id == id }) else { return }
        alarms[idx].isEnabled.toggle()
        if !alarms[idx].isEnabled {
            alarms[idx].snoozeUntil = nil
        }
        saveAlarms()
    }

    func snoozeRingingAlert() {
        guard let alert = ringingAlert else { return }
        system.stopRingingSound()

        switch alert.kind {
        case .alarm(let alarmID):
            if let idx = alarms.firstIndex(where: { $0.id == alarmID }) {
                let snoozeDuration = TimeInterval(alarms[idx].snoozeMinutes * 60)
                alarms[idx].snoozeUntil = Date().addingTimeInterval(snoozeDuration)
                alarms[idx].isEnabled = true
                saveAlarms()
            }
        case .timer(let timerID):
            if let idx = timers.firstIndex(where: { $0.id == timerID }) {
                timers[idx].isCompleted = false
                timers[idx].totalDuration = 60
                timers[idx].remainingWhenPaused = 60
                timers[idx].endDate = Date().addingTimeInterval(60)
                timers[idx].isRunning = true
                saveTimers()
            }
        }

        ringingAlert = nil
        reconfigureTicker()
    }

    func dismissRingingAlert() {
        guard let alert = ringingAlert else { return }
        system.stopRingingSound()

        switch alert.kind {
        case .alarm(let alarmID):
            if let idx = alarms.firstIndex(where: { $0.id == alarmID }) {
                alarms[idx].snoozeUntil = nil
                if alarms[idx].repeatDays.isEmpty {
                    alarms[idx].isEnabled = false
                }
                saveAlarms()
            }
        case .timer(let timerID):
            timers.removeAll { $0.id == timerID }
            if focusedTimerID == timerID {
                focusedTimerID = timers.first?.id
            }
            saveTimers()
        }

        ringingAlert = nil
        reconfigureTicker()
    }

    private func sortAlarms() {
        alarms.sort { lhs, rhs in
            if lhs.hour != rhs.hour { return lhs.hour < rhs.hour }
            return lhs.minute < rhs.minute
        }
    }

    // MARK: - Adaptive Lightweight Ticker

    private func desiredTickInterval() -> TimeInterval {
        if stopwatchRunning {
            return 1.0 / 30.0
        }
        if timers.contains(where: { $0.isRunning }) || isHovering || isDashboardOpen || ringingAlert != nil {
            return 0.25
        }
        return 1.0
    }

    private func reconfigureTicker() {
        let interval = desiredTickInterval()
        if ticker != nil && abs(interval - currentTickInterval) < 0.001 {
            return
        }
        ticker?.invalidate()
        currentTickInterval = interval

        let newTimer = Timer(timeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.tick()
            }
        }
        RunLoop.main.add(newTimer, forMode: .common)
        ticker = newTimer
    }

    private func tick() {
        let now = Date()
        currentDate = now

        // 1. Wall-clock Stopwatch Update (survives sleep & shutdown)
        if stopwatchRunning {
            stopwatchElapsed = currentStopwatchElapsed(at: now)
        }

        // 2. Drift-free Timers Update
        var timerCompleted = false
        for idx in timers.indices {
            guard timers[idx].isRunning, !timers[idx].isCompleted else { continue }
            if timers[idx].remainingTime(at: now) <= 0.01 {
                timers[idx].isRunning = false
                timers[idx].isCompleted = true
                timers[idx].remainingWhenPaused = 0
                timers[idx].endDate = nil
                timerCompleted = true

                triggerTimerAlert(for: timers[idx])
            }
        }
        if timerCompleted {
            saveTimers()
            reconfigureTicker()
        }

        // 3. Alarm Check
        checkAlarms(at: now)
    }

    private func triggerTimerAlert(for timer: TimerItem) {
        let alert = RingingAlert(
            id: UUID(),
            kind: .timer(timer.id),
            title: timer.label,
            subtitle: "Timer Done",
            soundName: timer.soundName,
            canSnooze: true
        )
        ringingAlert = alert
        system.startRingingSound(named: timer.soundName)
        system.postSystemNotification(title: timer.label, body: "Your timer has finished.")
    }

    private func checkAlarms(at now: Date) {
        let calendar = Calendar.current
        let currentHour = calendar.component(.hour, from: now)
        let currentMinute = calendar.component(.minute, from: now)
        let currentWeekday = Weekday(rawValue: calendar.component(.weekday, from: now))
        let minuteKey = ClockFormatters.minuteKey.string(from: now)

        var didMutate = false

        for idx in alarms.indices {
            guard alarms[idx].isEnabled else { continue }

            if let snoozeUntil = alarms[idx].snoozeUntil, now >= snoozeUntil {
                alarms[idx].snoozeUntil = nil
                alarms[idx].lastFiredMinuteKey = minuteKey
                didMutate = true
                triggerAlarmAlert(for: alarms[idx])
                break
            }

            if alarms[idx].lastFiredMinuteKey == minuteKey {
                continue
            }

            guard alarms[idx].hour == currentHour && alarms[idx].minute == currentMinute else {
                continue
            }

            if !alarms[idx].repeatDays.isEmpty {
                guard let currentWeekday, alarms[idx].repeatDays.contains(currentWeekday) else {
                    continue
                }
            } else if let specificDate = alarms[idx].specificDate {
                guard calendar.isDate(specificDate, inSameDayAs: now) else {
                    continue
                }
            }

            alarms[idx].lastFiredMinuteKey = minuteKey
            didMutate = true
            triggerAlarmAlert(for: alarms[idx])
            break
        }

        if didMutate {
            saveAlarms()
        }
    }

    private func triggerAlarmAlert(for alarm: AlarmItem) {
        let alert = RingingAlert(
            id: UUID(),
            kind: .alarm(alarm.id),
            title: alarm.label.isEmpty ? "Alarm" : alarm.label,
            subtitle: alarm.formattedTime,
            soundName: alarm.soundName,
            canSnooze: true
        )
        ringingAlert = alert
        system.startRingingSound(named: alarm.soundName)
        system.postSystemNotification(title: alert.title, body: "Alarm for \(alarm.formattedTime)")
        reconfigureTicker()
    }

    // MARK: - Full Persistence Across Quit, Sleep & Mac Shutdown

    func persistAllState() {
        saveStopwatch()
        saveTimers()
        saveAlarms()
        savePreferences()
        UserDefaults.standard.synchronize()
    }

    private func saveStopwatch() {
        let state = PersistedStopwatchState(
            accumulated: stopwatchAccumulated,
            startedAt: stopwatchStartedAt,
            isRunning: stopwatchRunning,
            laps: stopwatchLaps
        )
        if let data = try? JSONEncoder().encode(state) {
            UserDefaults.standard.set(data, forKey: stopwatchStorageKey)
        }
    }

    private func loadStopwatch() {
        guard let data = UserDefaults.standard.data(forKey: stopwatchStorageKey),
              let saved = try? JSONDecoder().decode(PersistedStopwatchState.self, from: data) else {
            return
        }
        stopwatchAccumulated = max(0, saved.accumulated)
        stopwatchLaps = saved.laps

        if saved.isRunning, let startedAt = saved.startedAt {
            stopwatchStartedAt = startedAt
            stopwatchRunning = true
            stopwatchElapsed = currentStopwatchElapsed(at: Date())
        } else {
            stopwatchStartedAt = nil
            stopwatchRunning = false
            stopwatchElapsed = stopwatchAccumulated
        }
    }

    private func saveTimers() {
        let state = PersistedTimersState(timers: timers, focusedTimerID: focusedTimerID)
        if let data = try? JSONEncoder().encode(state) {
            UserDefaults.standard.set(data, forKey: timersStorageKey)
        }
    }

    private func loadTimers() {
        guard let data = UserDefaults.standard.data(forKey: timersStorageKey),
              let saved = try? JSONDecoder().decode(PersistedTimersState.self, from: data) else {
            return
        }

        let now = Date()
        var restored: [TimerItem] = []
        var completedWhileOff: TimerItem?

        for var item in saved.timers {
            if item.isCompleted {
                continue
            }
            if item.isRunning, let endDate = item.endDate {
                if endDate <= now {
                    // Timer finished while Mac was shut down or app was closed
                    item.isRunning = false
                    item.isCompleted = true
                    item.remainingWhenPaused = 0
                    item.endDate = nil
                    restored.append(item)
                    if completedWhileOff == nil {
                        completedWhileOff = item
                    }
                } else {
                    restored.append(item)
                }
            } else {
                // Paused timer resumes paused at its exact remaining duration
                restored.append(item)
            }
        }

        timers = restored
        focusedTimerID = saved.focusedTimerID ?? restored.first?.id

        if let finished = completedWhileOff {
            // Defer alert slightly until after launch window appears
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
                self?.triggerTimerAlert(for: finished)
            }
        }
    }

    private func saveAlarms() {
        if let data = try? JSONEncoder().encode(alarms) {
            UserDefaults.standard.set(data, forKey: alarmsStorageKey)
        }
    }

    private func loadAlarms() {
        if let data = UserDefaults.standard.data(forKey: alarmsStorageKey),
           let decoded = try? JSONDecoder().decode([AlarmItem].self, from: data) {
            alarms = decoded
        } else {
            alarms = [
                AlarmItem(
                    hour: 7,
                    minute: 30,
                    label: "Morning Wake Up",
                    isEnabled: false,
                    repeatDays: [.monday, .tuesday, .wednesday, .thursday, .friday],
                    soundName: "Ping"
                )
            ]
        }
    }

    private func savePreferences() {
        UserDefaults.standard.set(appearanceMode.rawValue, forKey: appearanceStorageKey)
        UserDefaults.standard.set(followCursorScreen, forKey: followScreenStorageKey)
        UserDefaults.standard.set(selectedTab.rawValue, forKey: selectedTabStorageKey)
        UserDefaults.standard.set(autoHideInFullscreen, forKey: autoHideFullscreenKey)
        UserDefaults.standard.set(showSystemBanners, forKey: showSystemBannersKey)
    }

    private func loadPreferences() {
        if let raw = UserDefaults.standard.string(forKey: appearanceStorageKey),
           let mode = AppAppearanceMode(rawValue: raw) {
            appearanceMode = mode
        } else {
            appearanceMode = .dark
        }
        followCursorScreen = UserDefaults.standard.bool(forKey: followScreenStorageKey)
        if UserDefaults.standard.object(forKey: autoHideFullscreenKey) != nil {
            autoHideInFullscreen = UserDefaults.standard.bool(forKey: autoHideFullscreenKey)
        } else {
            autoHideInFullscreen = true
        }
        if UserDefaults.standard.object(forKey: showSystemBannersKey) != nil {
            showSystemBanners = UserDefaults.standard.bool(forKey: showSystemBannersKey)
        } else {
            showSystemBanners = true
        }
        if let rawTab = UserDefaults.standard.string(forKey: selectedTabStorageKey),
           let tab = DashboardTab(rawValue: rawTab) {
            selectedTab = tab
        }
    }
}
