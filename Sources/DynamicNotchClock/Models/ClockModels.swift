import Foundation

// MARK: - App Appearance

enum AppAppearanceMode: String, CaseIterable, Codable, Identifiable {
    case dark = "Dark"
    case light = "Light"
    case system = "System"

    var id: String { rawValue }
}

// MARK: - Dashboard Tabs

enum DashboardTab: String, CaseIterable, Identifiable {
    case stopwatch = "Stopwatch"
    case timer = "Timer"
    case alarm = "Alarm"

    var id: String { rawValue }

    var symbolName: String {
        switch self {
        case .stopwatch: return "stopwatch.fill"
        case .timer: return "timer"
        case .alarm: return "alarm.fill"
        }
    }
}

// MARK: - Notch Visual States

enum NotchDisplayState: Equatable {
    case idle
    case compactTimer
    case compactStopwatch
    case systemBanner
    case dropTray
    case hoverPreview
    case alarmRinging
    case dashboard
}

// MARK: - Native System Banner & Drop Tray Models

enum SystemBannerEvent: Equatable {
    case battery(percentage: Int, isCharging: Bool, isPluggedIn: Bool, isLow: Bool)
    case bluetooth(deviceName: String, symbolName: String, isConnected: Bool, batteryPercent: Int?)
    case caffeine(enabled: Bool)

    var displayDuration: TimeInterval {
        switch self {
        case .caffeine: return 1.8
        case .battery, .bluetooth: return 3.2
        }
    }
}

struct DropTrayItem: Identifiable, Equatable {
    let id: UUID
    let url: URL
    let name: String

    init(id: UUID = UUID(), url: URL) {
        self.id = id
        self.url = url
        self.name = url.lastPathComponent
    }
}

// MARK: - Stopwatch Models

struct StopwatchLap: Identifiable, Equatable, Codable {
    let id: UUID
    let index: Int
    let lapDuration: TimeInterval
    let totalElapsed: TimeInterval

    init(id: UUID = UUID(), index: Int, lapDuration: TimeInterval, totalElapsed: TimeInterval) {
        self.id = id
        self.index = index
        self.lapDuration = lapDuration
        self.totalElapsed = totalElapsed
    }
}

// MARK: - Timer Models

struct TimerItem: Identifiable, Equatable, Codable {
    let id: UUID
    var label: String
    var totalDuration: TimeInterval
    var remainingWhenPaused: TimeInterval
    var endDate: Date?
    var isRunning: Bool
    var isCompleted: Bool
    var soundName: String

    init(
        id: UUID = UUID(),
        label: String = "Timer",
        totalDuration: TimeInterval,
        soundName: String = "Glass"
    ) {
        self.id = id
        self.label = label
        self.totalDuration = max(1, totalDuration)
        self.remainingWhenPaused = max(1, totalDuration)
        self.endDate = nil
        self.isRunning = false
        self.isCompleted = false
        self.soundName = soundName
    }

    func remainingTime(at now: Date = Date()) -> TimeInterval {
        if isCompleted { return 0 }
        if isRunning, let endDate {
            return max(0, endDate.timeIntervalSince(now))
        }
        return max(0, remainingWhenPaused)
    }

    func progress(at now: Date = Date()) -> Double {
        guard totalDuration > 0 else { return 0 }
        let rem = remainingTime(at: now)
        return min(1, max(0, 1.0 - (rem / totalDuration)))
    }
}

struct TimerPreset: Identifiable, Hashable {
    let id = UUID()
    let title: String
    let duration: TimeInterval

    static let defaults: [TimerPreset] = [
        TimerPreset(title: "1 min", duration: 60),
        TimerPreset(title: "3 min", duration: 180),
        TimerPreset(title: "5 min", duration: 300),
        TimerPreset(title: "10 min", duration: 600),
        TimerPreset(title: "15 min", duration: 900),
        TimerPreset(title: "25 min", duration: 1500),
        TimerPreset(title: "30 min", duration: 1800),
        TimerPreset(title: "1 hr", duration: 3600)
    ]
}

// MARK: - Alarm Models

enum Weekday: Int, CaseIterable, Codable, Identifiable, Hashable {
    case sunday = 1
    case monday = 2
    case tuesday = 3
    case wednesday = 4
    case thursday = 5
    case friday = 6
    case saturday = 7

    var id: Int { rawValue }

    var shortSymbol: String {
        switch self {
        case .sunday: return "S"
        case .monday: return "M"
        case .tuesday: return "T"
        case .wednesday: return "W"
        case .thursday: return "T"
        case .friday: return "F"
        case .saturday: return "S"
        }
    }

    var shortName: String {
        switch self {
        case .sunday: return "Sun"
        case .monday: return "Mon"
        case .tuesday: return "Tue"
        case .wednesday: return "Wed"
        case .thursday: return "Thu"
        case .friday: return "Fri"
        case .saturday: return "Sat"
        }
    }
}

struct AlarmItem: Identifiable, Equatable, Codable {
    let id: UUID
    var hour: Int
    var minute: Int
    var label: String
    var isEnabled: Bool
    var repeatDays: Set<Weekday>
    var specificDate: Date?
    var soundName: String
    var snoozeMinutes: Int
    var snoozeUntil: Date?
    var lastFiredMinuteKey: String?

    init(
        id: UUID = UUID(),
        hour: Int,
        minute: Int,
        label: String = "Alarm",
        isEnabled: Bool = true,
        repeatDays: Set<Weekday> = [],
        specificDate: Date? = nil,
        soundName: String = "Ping",
        snoozeMinutes: Int = 9
    ) {
        self.id = id
        self.hour = max(0, min(23, hour))
        self.minute = max(0, min(59, minute))
        self.label = label
        self.isEnabled = isEnabled
        self.repeatDays = repeatDays
        self.specificDate = specificDate
        self.soundName = soundName
        self.snoozeMinutes = max(1, min(30, snoozeMinutes))
        self.snoozeUntil = nil
        self.lastFiredMinuteKey = nil
    }

    var formattedTime: String {
        var components = DateComponents()
        components.hour = hour
        components.minute = minute
        let date = Calendar.current.date(from: components) ?? Date()
        return ClockFormatters.shortTime.string(from: date)
    }

    var scheduleDescription: String {
        if let snoozeUntil, snoozeUntil > Date() {
            return "Snoozed until \(ClockFormatters.shortTime.string(from: snoozeUntil))"
        }
        if !repeatDays.isEmpty {
            if repeatDays.count == 7 { return "Every day" }
            let weekdays: Set<Weekday> = [.monday, .tuesday, .wednesday, .thursday, .friday]
            let weekend: Set<Weekday> = [.saturday, .sunday]
            if repeatDays == weekdays { return "Weekdays" }
            if repeatDays == weekend { return "Weekends" }
            let ordered = Weekday.allCases.filter { repeatDays.contains($0) }
            return ordered.map(\.shortName).joined(separator: ", ")
        }
        if let specificDate {
            return ClockFormatters.mediumDate.string(from: specificDate)
        }
        return "Once"
    }

    func nextFireDate(after reference: Date = Date()) -> Date? {
        guard isEnabled else { return nil }
        if let snoozeUntil, snoozeUntil > reference {
            return snoozeUntil
        }

        let calendar = Calendar.current

        if repeatDays.isEmpty, let specificDate {
            var comps = calendar.dateComponents([.year, .month, .day], from: specificDate)
            comps.hour = hour
            comps.minute = minute
            comps.second = 0
            if let candidate = calendar.date(from: comps), candidate > reference {
                return candidate
            }
            return nil
        }

        if repeatDays.isEmpty {
            var comps = calendar.dateComponents([.year, .month, .day], from: reference)
            comps.hour = hour
            comps.minute = minute
            comps.second = 0
            if let todayCandidate = calendar.date(from: comps) {
                if todayCandidate > reference {
                    return todayCandidate
                }
                return calendar.date(byAdding: .day, value: 1, to: todayCandidate)
            }
            return nil
        }

        // Repeating weekly schedule: check next 8 days
        for offset in 0...7 {
            guard let dayDate = calendar.date(byAdding: .day, value: offset, to: reference) else { continue }
            let weekdayInt = calendar.component(.weekday, from: dayDate)
            guard let weekday = Weekday(rawValue: weekdayInt), repeatDays.contains(weekday) else { continue }
            var comps = calendar.dateComponents([.year, .month, .day], from: dayDate)
            comps.hour = hour
            comps.minute = minute
            comps.second = 0
            if let candidate = calendar.date(from: comps), candidate > reference {
                return candidate
            }
        }
        return nil
    }
}

// MARK: - Active Ringing Alert

struct RingingAlert: Equatable, Identifiable {
    enum Kind: Equatable {
        case alarm(UUID)
        case timer(UUID)
    }

    let id: UUID
    let kind: Kind
    let title: String
    let subtitle: String
    let soundName: String
    let canSnooze: Bool
}

// MARK: - Formatting Helpers

enum ClockFormatters {
    static let shortTime: DateFormatter = {
        let df = DateFormatter()
        df.timeStyle = .short
        df.dateStyle = .none
        return df
    }()

    static let twelveHourNoSeconds: DateFormatter = {
        let df = DateFormatter()
        df.dateFormat = "h:mm"
        return df
    }()

    static let meridiem: DateFormatter = {
        let df = DateFormatter()
        df.dateFormat = "a"
        return df
    }()

    static let shortDayDate: DateFormatter = {
        let df = DateFormatter()
        df.dateFormat = "EEE, MMM d"
        return df
    }()

    static let liveClockWithSeconds: DateFormatter = {
        let df = DateFormatter()
        df.dateFormat = "HH:mm:ss"
        return df
    }()

    static let dayDate: DateFormatter = {
        let df = DateFormatter()
        df.dateFormat = "EEEE, MMM d"
        return df
    }()

    static let mediumDate: DateFormatter = {
        let df = DateFormatter()
        df.dateStyle = .medium
        df.timeStyle = .none
        return df
    }()

    static let minuteKey: DateFormatter = {
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd-HH-mm"
        return df
    }()

    static func formatStopwatch(_ interval: TimeInterval, includeCentiseconds: Bool = true) -> String {
        let clamped = max(0, interval)
        let totalCentiseconds = Int((clamped * 100.0).rounded(.down))
        let centiseconds = totalCentiseconds % 100
        let totalSeconds = totalCentiseconds / 100
        let seconds = totalSeconds % 60
        let minutes = (totalSeconds / 60) % 60
        let hours = totalSeconds / 3600

        if hours > 0 {
            if includeCentiseconds {
                return String(format: "%d:%02d:%02d.%02d", hours, minutes, seconds, centiseconds)
            }
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        } else {
            if includeCentiseconds {
                return String(format: "%02d:%02d.%02d", minutes, seconds, centiseconds)
            }
            return String(format: "%02d:%02d", minutes, seconds)
        }
    }

    static func formatCompactDuration(_ interval: TimeInterval, roundUp: Bool) -> String {
        let clamped = max(0, interval)
        let totalSeconds = roundUp ? Int(ceil(clamped - 0.001)) : Int(floor(clamped))
        let safeSeconds = max(0, totalSeconds)
        let hours = safeSeconds / 3600
        let minutes = (safeSeconds % 3600) / 60
        let seconds = safeSeconds % 60

        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        }
        return String(format: "%d:%02d", minutes, seconds)
    }

    static func formatTimer(_ interval: TimeInterval) -> String {
        let clamped = max(0, interval)
        // Use ceiling so 00:01 displays until truly 00:00
        let totalSeconds = Int(ceil(clamped - 0.001))
        let safeSeconds = max(0, totalSeconds)
        let hours = safeSeconds / 3600
        let minutes = (safeSeconds % 3600) / 60
        let seconds = safeSeconds % 60

        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        }
        return String(format: "%02d:%02d", minutes, seconds)
    }
}
