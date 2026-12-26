import Foundation

/// Active Pomodoro session phase.
public enum PomodoroPhase: String, Codable, Sendable, Equatable, CaseIterable, Identifiable {
    case focus
    case shortBreak
    case longBreak

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .focus: return "Ders"
        case .shortBreak: return "Kısa Mola"
        case .longBreak: return "Uzun Mola"
        }
    }

    public var shortLabel: String {
        switch self {
        case .focus: return "Ders"
        case .shortBreak: return "Kısa Mola"
        case .longBreak: return "Uzun Mola"
        }
    }

    public var symbolName: String {
        switch self {
        case .focus: return "flame.fill"
        case .shortBreak: return "cup.and.saucer.fill"
        case .longBreak: return "moon.stars.fill"
        }
    }
}

/// Controls when PomoNotch sends its live countdown into AgentNotch.
public enum PomodoroNotchDisplayMode: String, Codable, Sendable, Equatable, CaseIterable, Identifiable {
    case backgroundOnly
    case always
    case off

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .backgroundOnly: return "Sadece Arka Planda"
        case .always: return "Her Zaman"
        case .off: return "Kapalı"
        }
    }

    public var description: String {
        switch self {
        case .backgroundOnly: return "Pencere arka planda veya kapalıyken AgentNotch'ta gösterir."
        case .always: return "Pencere önde olsa bile süreyi sürekli AgentNotch'ta gösterir."
        case .off: return "AgentNotch'a süre göndermez."
        }
    }
}

/// Controls PomoNotch's own menu bar item visibility.
public enum MenuBarDisplayMode: String, Codable, Sendable, Equatable, CaseIterable, Identifiable {
    case always
    case whenAgentNotchClosed
    case hidden

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .always: return "Her Zaman"
        case .whenAgentNotchClosed: return "AgentNotch Kapalıyken"
        case .hidden: return "Gizle"
        }
    }
}

/// System sound presets available on macOS without external assets.
public enum PomoSoundPreset: String, Codable, Sendable, Equatable, CaseIterable, Identifiable {
    case glass
    case hero
    case ping
    case pop
    case purr
    case submarine
    case tink
    case none

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .glass: return "Glass"
        case .hero: return "Hero"
        case .ping: return "Ping"
        case .pop: return "Pop"
        case .purr: return "Purr"
        case .submarine: return "Submarine"
        case .tink: return "Tink"
        case .none: return "Sessiz"
        }
    }

    public var systemSoundName: String? {
        switch self {
        case .glass: return "Glass"
        case .hero: return "Hero"
        case .ping: return "Ping"
        case .pop: return "Pop"
        case .purr: return "Purr"
        case .submarine: return "Submarine"
        case .tink: return "Tink"
        case .none: return nil
        }
    }
}

/// Quick duration preset profiles for one-click setup.
public struct PomodoroPreset: Sendable, Equatable, Identifiable {
    public let id: String
    public let name: String
    public let subtitle: String
    public let focusMinutes: Int
    public let shortBreakMinutes: Int
    public let longBreakMinutes: Int
    public let lessonsPerLongBreak: Int

    public init(
        id: String,
        name: String,
        subtitle: String,
        focusMinutes: Int,
        shortBreakMinutes: Int,
        longBreakMinutes: Int,
        lessonsPerLongBreak: Int
    ) {
        self.id = id
        self.name = name
        self.subtitle = subtitle
        self.focusMinutes = focusMinutes
        self.shortBreakMinutes = shortBreakMinutes
        self.longBreakMinutes = longBreakMinutes
        self.lessonsPerLongBreak = lessonsPerLongBreak
    }

    public static let builtIn: [PomodoroPreset] = [
        PomodoroPreset(id: "classic", name: "Klasik", subtitle: "25 / 5 / 15", focusMinutes: 25, shortBreakMinutes: 5, longBreakMinutes: 15, lessonsPerLongBreak: 4),
        PomodoroPreset(id: "deep", name: "Derin Odak", subtitle: "50 / 10 / 20", focusMinutes: 50, shortBreakMinutes: 10, longBreakMinutes: 20, lessonsPerLongBreak: 4),
        PomodoroPreset(id: "lesson", name: "Ders Bloğu", subtitle: "45 / 10 / 20", focusMinutes: 45, shortBreakMinutes: 10, longBreakMinutes: 20, lessonsPerLongBreak: 3),
        PomodoroPreset(id: "sprint", name: "Hızlı Sprint", subtitle: "15 / 3 / 10", focusMinutes: 15, shortBreakMinutes: 3, longBreakMinutes: 10, lessonsPerLongBreak: 4)
    ]
}

/// Persisted user configuration for PomoNotch (backward-compatible decoding).
public struct PomodoroPreferences: Codable, Sendable, Equatable {
    public var focusMinutes: Int
    public var shortBreakMinutes: Int
    public var longBreakMinutes: Int
    public var lessonsPerLongBreak: Int
    public var dailyLessonGoal: Int
    public var autoStartBreaks: Bool
    public var autoStartFocus: Bool
    public var notchDisplayMode: PomodoroNotchDisplayMode
    public var menuBarMode: MenuBarDisplayMode
    public var notificationsEnabled: Bool
    public var soundPreset: PomoSoundPreset
    public var soundVolume: Double
    public var currentLessonTitle: String
    public var recentSubjects: [String]

    public static let defaultSubjects: [String] = [
        "Genel Çalışma",
        "Kodlama",
        "Matematik",
        "Okuma",
        "İngilizce"
    ]

    public init(
        focusMinutes: Int = 25,
        shortBreakMinutes: Int = 5,
        longBreakMinutes: Int = 15,
        lessonsPerLongBreak: Int = 4,
        dailyLessonGoal: Int = 6,
        autoStartBreaks: Bool = true,
        autoStartFocus: Bool = false,
        notchDisplayMode: PomodoroNotchDisplayMode = .backgroundOnly,
        menuBarMode: MenuBarDisplayMode = .always,
        notificationsEnabled: Bool = true,
        soundPreset: PomoSoundPreset = .glass,
        soundVolume: Double = 0.85,
        currentLessonTitle: String = "",
        recentSubjects: [String] = PomodoroPreferences.defaultSubjects
    ) {
        self.focusMinutes = max(1, min(180, focusMinutes))
        self.shortBreakMinutes = max(1, min(60, shortBreakMinutes))
        self.longBreakMinutes = max(1, min(90, longBreakMinutes))
        self.lessonsPerLongBreak = max(1, min(12, lessonsPerLongBreak))
        self.dailyLessonGoal = max(1, min(24, dailyLessonGoal))
        self.autoStartBreaks = autoStartBreaks
        self.autoStartFocus = autoStartFocus
        self.notchDisplayMode = notchDisplayMode
        self.menuBarMode = menuBarMode
        self.notificationsEnabled = notificationsEnabled
        self.soundPreset = soundPreset
        self.soundVolume = max(0.05, min(1.0, soundVolume))
        self.currentLessonTitle = currentLessonTitle
        self.recentSubjects = recentSubjects.isEmpty ? Self.defaultSubjects : recentSubjects
    }

    public func durationSeconds(for phase: PomodoroPhase) -> Int {
        switch phase {
        case .focus: return focusMinutes * 60
        case .shortBreak: return shortBreakMinutes * 60
        case .longBreak: return longBreakMinutes * 60
        }
    }

    private enum CodingKeys: String, CodingKey {
        case focusMinutes, shortBreakMinutes, longBreakMinutes, lessonsPerLongBreak
        case dailyLessonGoal, autoStartBreaks, autoStartFocus
        case notchDisplayMode, menuBarMode
        case notificationsEnabled, soundPreset, soundVolume
        case currentLessonTitle, recentSubjects
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            focusMinutes: try c.decodeIfPresent(Int.self, forKey: .focusMinutes) ?? 25,
            shortBreakMinutes: try c.decodeIfPresent(Int.self, forKey: .shortBreakMinutes) ?? 5,
            longBreakMinutes: try c.decodeIfPresent(Int.self, forKey: .longBreakMinutes) ?? 15,
            lessonsPerLongBreak: try c.decodeIfPresent(Int.self, forKey: .lessonsPerLongBreak) ?? 4,
            dailyLessonGoal: try c.decodeIfPresent(Int.self, forKey: .dailyLessonGoal) ?? 6,
            autoStartBreaks: try c.decodeIfPresent(Bool.self, forKey: .autoStartBreaks) ?? true,
            autoStartFocus: try c.decodeIfPresent(Bool.self, forKey: .autoStartFocus) ?? false,
            notchDisplayMode: try c.decodeIfPresent(PomodoroNotchDisplayMode.self, forKey: .notchDisplayMode) ?? .backgroundOnly,
            menuBarMode: try c.decodeIfPresent(MenuBarDisplayMode.self, forKey: .menuBarMode) ?? .always,
            notificationsEnabled: try c.decodeIfPresent(Bool.self, forKey: .notificationsEnabled) ?? true,
            soundPreset: try c.decodeIfPresent(PomoSoundPreset.self, forKey: .soundPreset) ?? .glass,
            soundVolume: try c.decodeIfPresent(Double.self, forKey: .soundVolume) ?? 0.85,
            currentLessonTitle: try c.decodeIfPresent(String.self, forKey: .currentLessonTitle) ?? "",
            recentSubjects: try c.decodeIfPresent([String].self, forKey: .recentSubjects) ?? Self.defaultSubjects
        )
    }
}

/// A single completed focus lesson persisted in history.
public struct StudySessionRecord: Codable, Sendable, Equatable, Identifiable {
    public let id: UUID
    public let subject: String
    public let durationMinutes: Int
    public let completedAt: Date

    public init(
        id: UUID = UUID(),
        subject: String,
        durationMinutes: Int,
        completedAt: Date = Date()
    ) {
        self.id = id
        let trimmed = subject.trimmingCharacters(in: .whitespacesAndNewlines)
        self.subject = trimmed.isEmpty ? "Genel Çalışma" : trimmed
        self.durationMinutes = max(1, durationMinutes)
        self.completedAt = completedAt
    }
}

/// Aggregated statistics over a day for 7-day charts.
public struct DailyStudyBucket: Sendable, Equatable, Identifiable {
    public let id: String
    public let date: Date
    public let dayLabel: String
    public let lessonCount: Int
    public let focusMinutes: Int

    public init(id: String, date: Date, dayLabel: String, lessonCount: Int, focusMinutes: Int) {
        self.id = id
        self.date = date
        self.dayLabel = dayLabel
        self.lessonCount = lessonCount
        self.focusMinutes = focusMinutes
    }
}

/// Aggregated focus totals per subject label.
public struct SubjectBreakdown: Sendable, Equatable, Identifiable {
    public var id: String { subject }
    public let subject: String
    public let lessonCount: Int
    public let focusMinutes: Int
    public let share: Double

    public init(subject: String, lessonCount: Int, focusMinutes: Int, share: Double) {
        self.subject = subject
        self.lessonCount = lessonCount
        self.focusMinutes = focusMinutes
        self.share = share
    }
}

/// IPC command sent from AgentNotch back to PomoNotch.
public enum PomodoroCommandAction: String, Codable, Sendable, Equatable {
    case togglePause
    case skip
    case reset
    case openApp
    case extendOneMinute
}

/// Command payload written by AgentNotch into `~/.cache/agentnotch/pomodoro-command.json`.
public struct PomodoroCommandPayload: Codable, Sendable, Equatable {
    public let id: String
    public let action: PomodoroCommandAction
    public let timestamp: TimeInterval
}

/// Shared constants matching AgentNotchCore's `PomodoroBridgeConstants`.
public enum PomodoroBridgeConstants {
    public static let stateFileName = "pomodoro-state.json"
    public static let commandFileName = "pomodoro-command.json"
    public static let stateChangedNotification = Notification.Name("com.fatihsmac.AgentNotch.pomodoroStateChanged")
    public static let commandNotification = Notification.Name("com.fatihsmac.PomoNotch.command")
    public static let bundleId = "com.fatihsmac.PomoNotch"
    public static let agentNotchBundleId = "com.fatihsmac.AgentNotch"
}

/// Wire format matching AgentNotchCore's `PomodoroBridgeState`.
public struct PomodoroBridgeState: Codable, Sendable, Equatable {
    public let isRunning: Bool
    public let isPaused: Bool
    public let phase: PomodoroPhase
    public let targetEndTimestamp: TimeInterval?
    public let remainingSeconds: Int
    public let totalDurationSeconds: Int
    public let lessonTitle: String
    public let completedLessonsToday: Int
    public let totalCompletedLessons: Int
    public let cyclePosition: Int
    public let lessonsPerLongBreak: Int
    public let isAppInBackground: Bool
    public let displayMode: PomodoroNotchDisplayMode
    public let appBundleId: String
    public let appPID: Int32
    public let updatedAt: TimeInterval

    public init(
        isRunning: Bool,
        isPaused: Bool,
        phase: PomodoroPhase,
        targetEndTimestamp: TimeInterval?,
        remainingSeconds: Int,
        totalDurationSeconds: Int,
        lessonTitle: String,
        completedLessonsToday: Int,
        totalCompletedLessons: Int,
        cyclePosition: Int,
        lessonsPerLongBreak: Int,
        isAppInBackground: Bool,
        displayMode: PomodoroNotchDisplayMode,
        appBundleId: String = PomodoroBridgeConstants.bundleId,
        appPID: Int32 = ProcessInfo.processInfo.processIdentifier,
        updatedAt: TimeInterval = Date().timeIntervalSince1970
    ) {
        self.isRunning = isRunning
        self.isPaused = isPaused
        self.phase = phase
        self.targetEndTimestamp = targetEndTimestamp
        self.remainingSeconds = max(0, remainingSeconds)
        self.totalDurationSeconds = max(1, totalDurationSeconds)
        self.lessonTitle = lessonTitle
        self.completedLessonsToday = max(0, completedLessonsToday)
        self.totalCompletedLessons = max(0, totalCompletedLessons)
        self.cyclePosition = max(1, cyclePosition)
        self.lessonsPerLongBreak = max(1, lessonsPerLongBreak)
        self.isAppInBackground = isAppInBackground
        self.displayMode = displayMode
        self.appBundleId = appBundleId
        self.appPID = appPID
        self.updatedAt = updatedAt
    }
}

/// Phase completion event emitted by `PomodoroEngine` for sound + native notifications.
public struct PomodoroCompletionEvent: Sendable, Equatable {
    public let completedPhase: PomodoroPhase
    public let nextPhase: PomodoroPhase
    public let lessonTitle: String
    public let completedMinutes: Int
    public let completedLessonsToday: Int
    public let totalCompletedLessons: Int
    public let autoStartedNext: Bool
}
