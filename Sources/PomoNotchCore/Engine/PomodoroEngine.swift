import Foundation
import Observation

/// Core Pomodoro state machine with drift-free wall-clock countdown, study history, and AgentNotch live sync.
@MainActor
@Observable
public final class PomodoroEngine {
    public private(set) var phase: PomodoroPhase = .focus
    public private(set) var isRunning: Bool = false
    public private(set) var isPaused: Bool = false
    public private(set) var remainingSeconds: Int
    public private(set) var totalDurationSeconds: Int
    public private(set) var cyclePosition: Int = 1
    public private(set) var targetEndDate: Date? = nil

    public private(set) var records: [StudySessionRecord] = []
    public private(set) var isAppInBackground: Bool = false

    // Cached analytics — recomputed only when records change or the calendar day rolls over.
    public private(set) var completedLessonsToday: Int = 0
    public private(set) var todayFocusMinutes: Int = 0
    public private(set) var totalCompletedLessons: Int = 0
    public private(set) var totalFocusMinutes: Int = 0
    public private(set) var currentStreakDays: Int = 0
    public private(set) var lastSevenDays: [DailyStudyBucket] = []
    public private(set) var subjectBreakdowns: [SubjectBreakdown] = []

    public var onPhaseCompleted: ((PomodoroCompletionEvent) -> Void)?
    public var onOpenAppRequested: (() -> Void)?

    public var preferences: PomodoroPreferences {
        didSet {
            savePreferences()
            // When idle (not running and not paused), duration edits immediately update the displayed timer.
            if !isRunning && !isPaused {
                let fresh = preferences.durationSeconds(for: phase)
                remainingSeconds = fresh
                totalDurationSeconds = fresh
            }
            if cyclePosition > preferences.lessonsPerLongBreak {
                cyclePosition = max(1, preferences.lessonsPerLongBreak)
            }
            syncBridgeState()
        }
    }

    private let historyStore: HistoryStore
    private let bridge: AgentNotchBridge
    private let defaults: UserDefaults
    private let syncEnabled: Bool

    @ObservationIgnored private var tickTask: Task<Void, Never>?
    @ObservationIgnored private var commandObserver: NSObjectProtocol?
    @ObservationIgnored private var lastHandledCommandID: String?
    @ObservationIgnored private var appNapToken: NSObjectProtocol?
    @ObservationIgnored private var windowNeedsTicks: Bool = true
    @ObservationIgnored private var menuBarNeedsTicks: Bool = false

    private static let preferencesKey = "com.fatihsmac.PomoNotch.preferences"

    public init(
        historyStore: HistoryStore = HistoryStore(),
        bridge: AgentNotchBridge = AgentNotchBridge(),
        defaults: UserDefaults = .standard,
        syncEnabled: Bool = true
    ) {
        self.historyStore = historyStore
        self.bridge = bridge
        self.defaults = defaults
        self.syncEnabled = syncEnabled
        let loaded = Self.loadPreferences(from: defaults)
        self.preferences = loaded
        let initial = loaded.durationSeconds(for: .focus)
        self.remainingSeconds = initial
        self.totalDurationSeconds = initial
        self.records = historyStore.loadRecords()
        rebuildAnalyticsCache()
    }

    // MARK: - Computed Metrics

    public var isActive: Bool {
        isRunning || isPaused
    }

    /// True only when a visible UI surface (timer window or menu bar countdown) requires 1Hz updates.
    /// When false, the running timer sleeps in a single wake-free interval until `targetEndDate`.
    public var needsPerSecondUpdates: Bool {
        windowNeedsTicks || menuBarNeedsTicks
    }

    public var progress: Double {
        guard totalDurationSeconds > 0 else { return 0 }
        return min(1.0, max(0.0, 1.0 - (Double(remainingSeconds) / Double(totalDurationSeconds))))
    }

    public var formattedTime: String {
        Self.formatCountdown(seconds: remainingSeconds)
    }

    public static func formatCountdown(seconds: Int) -> String {
        let clamped = max(0, seconds)
        let mins = clamped / 60
        let secs = clamped % 60
        if mins >= 100 {
            let h = clamped / 3600
            let m = (clamped % 3600) / 60
            return String(format: "%d:%02d:%02d", h, m, secs)
        }
        return String(format: "%02d:%02d", mins, secs)
    }

    public func setWindowNeedsTicks(_ needed: Bool, now: Date = Date()) {
        guard windowNeedsTicks != needed else { return }
        windowNeedsTicks = needed
        if isRunning && !isPaused {
            if needed {
                tick(now: now)
            }
            if isRunning && !isPaused {
                startTicking()
            }
        }
    }

    public func setMenuBarNeedsTicks(_ needed: Bool, now: Date = Date()) {
        guard menuBarNeedsTicks != needed else { return }
        menuBarNeedsTicks = needed
        if isRunning && !isPaused {
            if needed {
                tick(now: now)
            }
            if isRunning && !isPaused {
                startTicking()
            }
        }
    }

    public func refreshNow(now: Date = Date()) {
        if isRunning && !isPaused {
            tick(now: now)
            if isRunning && !isPaused {
                startTicking()
            }
        }
        rebuildAnalyticsCache(now: now)
    }

    public func refreshAnalyticsForDayChange(now: Date = Date()) {
        rebuildAnalyticsCache(now: now)
        syncBridgeState()
    }

    private func rebuildAnalyticsCache(now: Date = Date()) {
        let today = HistoryStore.todayRecords(from: records, now: now)
        completedLessonsToday = today.count
        todayFocusMinutes = HistoryStore.totalFocusMinutes(from: today)
        totalCompletedLessons = records.count
        totalFocusMinutes = HistoryStore.totalFocusMinutes(from: records)
        currentStreakDays = HistoryStore.currentStreakDays(from: records, now: now)
        lastSevenDays = HistoryStore.lastSevenDaysBuckets(from: records, now: now)
        subjectBreakdowns = HistoryStore.subjectBreakdowns(from: records)
    }

    public var isSentToNotch: Bool {
        guard isActive else { return false }
        switch preferences.notchDisplayMode {
        case .always: return true
        case .backgroundOnly: return isAppInBackground
        case .off: return false
        }
    }

    // MARK: - Lifecycle & Commands

    public func startListeningForCommands() {
        guard syncEnabled, commandObserver == nil else { return }
        commandObserver = DistributedNotificationCenter.default().addObserver(
            forName: PomodoroBridgeConstants.commandNotification,
            object: nil,
            queue: nil
        ) { [weak self] notification in
            let rawAction = notification.object as? String
            Task { @MainActor [weak self] in
                self?.handleIncomingCommand(rawActionFromNotification: rawAction)
            }
        }
    }

    public func shutdown() {
        stopTicking()
        if let observer = commandObserver {
            DistributedNotificationCenter.default().removeObserver(observer)
            commandObserver = nil
        }
        if syncEnabled {
            bridge.clear()
        }
    }

    public func setAppInBackground(_ inBackground: Bool) {
        guard isAppInBackground != inBackground else { return }
        isAppInBackground = inBackground
        syncBridgeState()
    }

    // MARK: - Timer Controls

    public func start(now: Date = Date()) {
        guard !isRunning || isPaused else { return }
        if !isPaused {
            let configured = preferences.durationSeconds(for: phase)
            if remainingSeconds <= 0 || remainingSeconds > configured {
                remainingSeconds = configured
            }
            totalDurationSeconds = max(remainingSeconds, configured)
        }
        isRunning = true
        isPaused = false
        targetEndDate = now.addingTimeInterval(TimeInterval(remainingSeconds))
        rememberCurrentSubjectIfNeeded()
        beginAppNapAssertion()
        startTicking()
        syncBridgeState()
    }

    public func pause(now: Date = Date()) {
        guard isRunning, !isPaused else { return }
        if let target = targetEndDate {
            remainingSeconds = max(1, Int(ceil(target.timeIntervalSince(now))))
        }
        isPaused = true
        isRunning = false
        targetEndDate = nil
        stopTicking()
        syncBridgeState()
    }

    public func togglePlayPause(now: Date = Date()) {
        if isRunning && !isPaused {
            pause(now: now)
        } else {
            start(now: now)
        }
    }

    public func reset() {
        stopTicking()
        isRunning = false
        isPaused = false
        targetEndDate = nil
        let fresh = preferences.durationSeconds(for: phase)
        remainingSeconds = fresh
        totalDurationSeconds = fresh
        syncBridgeState()
    }

    public func switchPhase(to newPhase: PomodoroPhase) {
        stopTicking()
        isRunning = false
        isPaused = false
        targetEndDate = nil
        phase = newPhase
        let fresh = preferences.durationSeconds(for: newPhase)
        remainingSeconds = fresh
        totalDurationSeconds = fresh
        syncBridgeState()
    }

    /// Skips to the next phase in the Pomodoro cycle without counting an unfinished lesson.
    public func skipPhase(now: Date = Date()) {
        let wasRunning = isRunning && !isPaused
        stopTicking()
        isRunning = false
        isPaused = false
        targetEndDate = nil

        switch phase {
        case .focus:
            if cyclePosition >= preferences.lessonsPerLongBreak {
                phase = .longBreak
            } else {
                phase = .shortBreak
            }
        case .shortBreak:
            cyclePosition = min(preferences.lessonsPerLongBreak, cyclePosition + 1)
            phase = .focus
        case .longBreak:
            cyclePosition = 1
            phase = .focus
        }

        let fresh = preferences.durationSeconds(for: phase)
        remainingSeconds = fresh
        totalDurationSeconds = fresh

        if wasRunning {
            start(now: now)
        } else {
            syncBridgeState()
        }
    }

    /// Adds extra minutes to the active or idle timer (handy during deep study).
    public func extend(minutes: Int, now: Date = Date()) {
        let delta = minutes * 60
        guard delta > 0 else { return }
        if isRunning && !isPaused, let target = targetEndDate {
            let updatedTarget = target.addingTimeInterval(TimeInterval(delta))
            targetEndDate = updatedTarget
            remainingSeconds = max(0, Int(ceil(updatedTarget.timeIntervalSince(now))))
            totalDurationSeconds += delta
        } else {
            remainingSeconds += delta
            totalDurationSeconds = max(totalDurationSeconds + delta, remainingSeconds)
        }
        syncBridgeState()
    }

    public func applyPreset(_ preset: PomodoroPreset) {
        var next = preferences
        next.focusMinutes = preset.focusMinutes
        next.shortBreakMinutes = preset.shortBreakMinutes
        next.longBreakMinutes = preset.longBreakMinutes
        next.lessonsPerLongBreak = preset.lessonsPerLongBreak
        preferences = next
    }

    public func selectSubject(_ subject: String) {
        let trimmed = subject.trimmingCharacters(in: .whitespacesAndNewlines)
        var next = preferences
        next.currentLessonTitle = trimmed
        if !trimmed.isEmpty {
            var list = next.recentSubjects.filter { $0.caseInsensitiveCompare(trimmed) != .orderedSame }
            list.insert(trimmed, at: 0)
            next.recentSubjects = Array(list.prefix(8))
        }
        preferences = next
    }

    public func deleteRecord(_ record: StudySessionRecord) {
        records.removeAll { $0.id == record.id }
        historyStore.saveRecords(records)
        rebuildAnalyticsCache()
        syncBridgeState()
    }

    public func clearAllHistory() {
        records = []
        historyStore.saveRecords([])
        rebuildAnalyticsCache()
        syncBridgeState()
    }

    /// Advances the timer to `now` and handles natural phase completion (public for deterministic unit tests).
    public func tick(now: Date = Date()) {
        guard isRunning, !isPaused, let target = targetEndDate else { return }
        let rem = max(0, Int(ceil(target.timeIntervalSince(now))))
        if rem != remainingSeconds {
            remainingSeconds = rem
        }
        if rem <= 0 {
            completeCurrentPhase(now: now)
        }
    }

    // MARK: - Internal Phase Completion

    private func completeCurrentPhase(now: Date) {
        let finishedPhase = phase
        let completedMins = max(1, Int((Double(totalDurationSeconds) / 60.0).rounded()))
        let currentTitle = preferences.currentLessonTitle.trimmingCharacters(in: .whitespacesAndNewlines)

        stopTicking()
        isRunning = false
        isPaused = false
        targetEndDate = nil

        if finishedPhase == .focus {
            let record = StudySessionRecord(
                subject: currentTitle,
                durationMinutes: completedMins,
                completedAt: now
            )
            records.insert(record, at: 0)
            historyStore.saveRecords(records)
            rebuildAnalyticsCache(now: now)
            rememberCurrentSubjectIfNeeded()
        }

        let nextPhase: PomodoroPhase
        switch finishedPhase {
        case .focus:
            if cyclePosition >= preferences.lessonsPerLongBreak {
                nextPhase = .longBreak
            } else {
                nextPhase = .shortBreak
            }
        case .shortBreak:
            cyclePosition = min(preferences.lessonsPerLongBreak, cyclePosition + 1)
            nextPhase = .focus
        case .longBreak:
            cyclePosition = 1
            nextPhase = .focus
        }

        phase = nextPhase
        let nextDuration = preferences.durationSeconds(for: nextPhase)
        remainingSeconds = nextDuration
        totalDurationSeconds = nextDuration

        let shouldAutoStart: Bool = {
            switch nextPhase {
            case .shortBreak, .longBreak: return preferences.autoStartBreaks
            case .focus: return preferences.autoStartFocus
            }
        }()

        let event = PomodoroCompletionEvent(
            completedPhase: finishedPhase,
            nextPhase: nextPhase,
            lessonTitle: currentTitle.isEmpty ? "Genel Çalışma" : currentTitle,
            completedMinutes: completedMins,
            completedLessonsToday: completedLessonsToday,
            totalCompletedLessons: totalCompletedLessons,
            autoStartedNext: shouldAutoStart
        )

        if shouldAutoStart {
            start(now: now)
        } else {
            syncBridgeState()
        }

        onPhaseCompleted?(event)
    }

    private func handleIncomingCommand(rawActionFromNotification: String?) {
        let action: PomodoroCommandAction
        if let payload = bridge.readLatestCommand() {
            if payload.id == lastHandledCommandID {
                return
            }
            // Ignore stale command files older than 15 seconds unless notification explicitly matched
            if Date().timeIntervalSince1970 - payload.timestamp <= 15 {
                lastHandledCommandID = payload.id
                action = payload.action
            } else if let rawActionFromNotification, let parsed = PomodoroCommandAction(rawValue: rawActionFromNotification) {
                action = parsed
            } else {
                return
            }
        } else if let rawActionFromNotification, let parsed = PomodoroCommandAction(rawValue: rawActionFromNotification) {
            action = parsed
        } else {
            return
        }

        switch action {
        case .togglePause:
            togglePlayPause()
        case .skip:
            skipPhase()
        case .reset:
            reset()
        case .extendOneMinute:
            extend(minutes: 1)
        case .openApp:
            onOpenAppRequested?()
        }
    }

    // MARK: - Adaptive Low-Power Scheduler & App Nap Protection

    private func startTicking() {
        tickTask?.cancel()
        tickTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self, self.isRunning, !self.isPaused, let target = self.targetEndDate else { break }
                let remainingExact = target.timeIntervalSinceNow
                if remainingExact <= 0 {
                    self.tick(now: Date())
                    break
                }

                if self.needsPerSecondUpdates {
                    // Sleep until the exact next whole-second flip (1 wakeup/sec max, coalescing friendly).
                    let fraction = remainingExact - floor(remainingExact)
                    let delay = fraction > 0.015 ? fraction : 1.0
                    try? await Task.sleep(for: .seconds(delay), tolerance: .milliseconds(40))
                } else {
                    // Deep sleep mode: zero wakeups until the phase actually completes.
                    try? await Task.sleep(for: .seconds(remainingExact + 0.05), tolerance: .milliseconds(250))
                }

                guard !Task.isCancelled else { break }
                self.tick(now: Date())
            }
        }
    }

    private func stopTicking() {
        tickTask?.cancel()
        tickTask = nil
        endAppNapAssertion()
    }

    private func beginAppNapAssertion() {
        guard appNapToken == nil else { return }
        // Avoid `.latencyCritical` so macOS preserves timer coalescing and Efficiency-core scheduling.
        appNapToken = ProcessInfo.processInfo.beginActivity(
            options: [.userInitiatedAllowingIdleSystemSleep],
            reason: "PomoNotch aktif odak sayacı"
        )
    }

    private func endAppNapAssertion() {
        if let token = appNapToken {
            ProcessInfo.processInfo.endActivity(token)
            appNapToken = nil
        }
    }

    // MARK: - Bridge & Persistence

    public func currentBridgeState() -> PomodoroBridgeState {
        PomodoroBridgeState(
            isRunning: isRunning,
            isPaused: isPaused,
            phase: phase,
            targetEndTimestamp: targetEndDate?.timeIntervalSince1970,
            remainingSeconds: remainingSeconds,
            totalDurationSeconds: totalDurationSeconds,
            lessonTitle: preferences.currentLessonTitle,
            completedLessonsToday: completedLessonsToday,
            totalCompletedLessons: totalCompletedLessons,
            cyclePosition: cyclePosition,
            lessonsPerLongBreak: preferences.lessonsPerLongBreak,
            isAppInBackground: isAppInBackground,
            displayMode: preferences.notchDisplayMode
        )
    }

    public func syncBridgeState() {
        guard syncEnabled else { return }
        if !isActive || preferences.notchDisplayMode == .off {
            bridge.clear()
        } else {
            bridge.publish(state: currentBridgeState())
        }
    }

    private func rememberCurrentSubjectIfNeeded() {
        let trimmed = preferences.currentLessonTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if !preferences.recentSubjects.contains(where: { $0.caseInsensitiveCompare(trimmed) == .orderedSame }) {
            var updated = preferences
            updated.recentSubjects.insert(trimmed, at: 0)
            updated.recentSubjects = Array(updated.recentSubjects.prefix(8))
            preferences = updated
        }
    }

    private static func loadPreferences(from defaults: UserDefaults) -> PomodoroPreferences {
        guard let data = defaults.data(forKey: preferencesKey),
              let decoded = try? JSONDecoder().decode(PomodoroPreferences.self, from: data) else {
            return PomodoroPreferences()
        }
        return decoded
    }

    private func savePreferences() {
        if let data = try? JSONEncoder().encode(preferences) {
            defaults.set(data, forKey: Self.preferencesKey)
        }
    }
}
