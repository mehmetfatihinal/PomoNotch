import Foundation
import PomoNotchCore

struct TestFailure: Error, CustomStringConvertible {
    let description: String
}

func assertTrue(_ condition: Bool, _ message: String, file: String = #fileID, line: Int = #line) throws {
    if !condition {
        throw TestFailure(description: "[\(file):\(line)] \(message)")
    }
}

func assertEqual<T: Equatable>(_ actual: T, _ expected: T, _ message: String = "", file: String = #fileID, line: Int = #line) throws {
    if actual != expected {
        throw TestFailure(description: "[\(file):\(line)] \(message) expected=\(expected) actual=\(actual)")
    }
}

@MainActor
func runAllTests() throws {
    let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("PomoNotchTests-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: tempDir) }

    // 1. Preferences backward-compatible decoding
    do {
        let partialJSON = #"{"focusMinutes":45,"shortBreakMinutes":10}"#.data(using: .utf8)!
        let decoded = try JSONDecoder().decode(PomodoroPreferences.self, from: partialJSON)
        try assertEqual(decoded.focusMinutes, 45)
        try assertEqual(decoded.shortBreakMinutes, 10)
        try assertEqual(decoded.longBreakMinutes, 15)
        try assertEqual(decoded.lessonsPerLongBreak, 4)
        try assertEqual(decoded.notchDisplayMode, .backgroundOnly)
        print("PASS: Preferences backward-compatible JSON decoding")
    }

    // 2. Wall-clock countdown, pause/resume, extend, and idle duration edit
    do {
        let suite = "PomoNotchTests.Timer." + UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        let store = HistoryStore(storageURL: tempDir.appendingPathComponent("h1.json"))
        let bridge = AgentNotchBridge(homeDirectory: tempDir)
        let engine = PomodoroEngine(historyStore: store, bridge: bridge, defaults: defaults, syncEnabled: false)

        try assertEqual(engine.remainingSeconds, 25 * 60)
        engine.preferences.focusMinutes = 30
        try assertEqual(engine.remainingSeconds, 30 * 60, "Idle duration change updates timer immediately")

        let t0 = Date(timeIntervalSince1970: 1_800_000_000)
        engine.start(now: t0)
        engine.tick(now: t0.addingTimeInterval(125))
        try assertEqual(engine.remainingSeconds, 30 * 60 - 125)
        try assertEqual(engine.formattedTime, "27:55")

        engine.pause(now: t0.addingTimeInterval(125))
        try assertTrue(engine.isPaused && !engine.isRunning, "Paused state")
        engine.extend(minutes: 2, now: t0.addingTimeInterval(200))
        try assertEqual(engine.remainingSeconds, 30 * 60 - 125 + 120)

        engine.start(now: t0.addingTimeInterval(300))
        engine.tick(now: t0.addingTimeInterval(360))
        try assertEqual(engine.remainingSeconds, 30 * 60 - 125 + 120 - 60)
        engine.shutdown()
        print("PASS: Drift-free wall-clock timer, pause/resume, extend, and idle edits")
    }

    // 3. Full Pomodoro cycle: focus -> short break -> focus -> long break -> focus (lesson counts & auto-start)
    do {
        let suite = "PomoNotchTests.Cycle." + UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        let store = HistoryStore(storageURL: tempDir.appendingPathComponent("h2.json"))
        let bridge = AgentNotchBridge(homeDirectory: tempDir)
        let engine = PomodoroEngine(historyStore: store, bridge: bridge, defaults: defaults, syncEnabled: false)

        engine.preferences.focusMinutes = 25
        engine.preferences.shortBreakMinutes = 5
        engine.preferences.longBreakMinutes = 15
        engine.preferences.lessonsPerLongBreak = 2
        engine.preferences.autoStartBreaks = true
        engine.preferences.autoStartFocus = false
        engine.selectSubject("Algoritma")

        var events: [PomodoroCompletionEvent] = []
        engine.onPhaseCompleted = { events.append($0) }

        let t0 = Date(timeIntervalSince1970: 1_800_010_000)
        engine.start(now: t0)
        // Complete lesson 1
        engine.tick(now: t0.addingTimeInterval(25 * 60))
        try assertEqual(engine.totalCompletedLessons, 1)
        try assertEqual(engine.phase, .shortBreak)
        try assertTrue(engine.isRunning, "autoStartBreaks should start short break")
        try assertEqual(events.last?.completedPhase, .focus)
        try assertEqual(events.last?.lessonTitle, "Algoritma")

        // Complete short break
        engine.tick(now: t0.addingTimeInterval(30 * 60))
        try assertEqual(engine.phase, .focus)
        try assertEqual(engine.cyclePosition, 2)
        try assertTrue(!engine.isRunning, "autoStartFocus is false")

        // Complete lesson 2 -> should enter longBreak
        let t2 = t0.addingTimeInterval(31 * 60)
        engine.start(now: t2)
        engine.tick(now: t2.addingTimeInterval(25 * 60))
        try assertEqual(engine.totalCompletedLessons, 2)
        try assertEqual(engine.phase, .longBreak)
        try assertEqual(engine.remainingSeconds, 15 * 60)

        // Complete long break -> cycle resets to 1
        engine.tick(now: t2.addingTimeInterval(40 * 60))
        try assertEqual(engine.phase, .focus)
        try assertEqual(engine.cyclePosition, 1)

        // Skipping an unfinished focus lesson must NOT count as completed
        engine.start(now: t2.addingTimeInterval(41 * 60))
        engine.skipPhase(now: t2.addingTimeInterval(42 * 60))
        try assertEqual(engine.totalCompletedLessons, 2, "Skip should not inflate completed lesson count")
        try assertEqual(engine.phase, .shortBreak)

        engine.shutdown()
        print("PASS: Multi-lesson cycle, long break transition, auto-start, and honest skip")
    }

    // 4. HistoryStore analytics: 7-day buckets, streak, subject breakdown, formatting
    do {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 3 * 3600)!
        let now = cal.date(from: DateComponents(year: 2026, month: 12, day: 26, hour: 18, minute: 0))!
        let yesterday = cal.date(byAdding: .day, value: -1, to: now)!
        let twoDaysAgo = cal.date(byAdding: .day, value: -2, to: now)!
        let fourDaysAgo = cal.date(byAdding: .day, value: -4, to: now)!

        let records = [
            StudySessionRecord(subject: "Matematik", durationMinutes: 25, completedAt: now),
            StudySessionRecord(subject: "Matematik", durationMinutes: 50, completedAt: yesterday),
            StudySessionRecord(subject: "Kodlama", durationMinutes: 45, completedAt: twoDaysAgo),
            StudySessionRecord(subject: "Okuma", durationMinutes: 30, completedAt: fourDaysAgo)
        ]

        let store = HistoryStore(storageURL: tempDir.appendingPathComponent("analytics.json"))
        store.saveRecords(records)
        let reloaded = store.loadRecords()
        try assertEqual(reloaded.count, 4)
        try assertEqual(HistoryStore.todayRecords(from: reloaded, now: now, calendar: cal).count, 1)
        try assertEqual(HistoryStore.totalFocusMinutes(from: reloaded), 150)
        try assertEqual(HistoryStore.currentStreakDays(from: reloaded, now: now, calendar: cal), 3)

        let buckets = HistoryStore.lastSevenDaysBuckets(from: reloaded, now: now, calendar: cal)
        try assertEqual(buckets.count, 7)
        try assertEqual(buckets.last?.lessonCount, 1)

        let breakdown = HistoryStore.subjectBreakdowns(from: reloaded)
        try assertEqual(breakdown.first?.subject, "Matematik")
        try assertEqual(breakdown.first?.focusMinutes, 75)
        try assertEqual(HistoryStore.formatDurationTurkish(minutes: 45), "45 dk")
        try assertEqual(HistoryStore.formatDurationTurkish(minutes: 120), "2 sa")
        try assertEqual(HistoryStore.formatDurationTurkish(minutes: 150), "2 sa 30 dk")
        print("PASS: HistoryStore persistence, 7-day buckets, streak, subject breakdown, and Turkish formatting")
    }

    // 5. AgentNotchBridge atomic state publishing & cleanup
    do {
        let suite = "PomoNotchTests.Bridge." + UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        let bridgeHome = tempDir.appendingPathComponent("bridge-home")
        let bridge = AgentNotchBridge(homeDirectory: bridgeHome)
        let store = HistoryStore(storageURL: tempDir.appendingPathComponent("h3.json"))
        let engine = PomodoroEngine(historyStore: store, bridge: bridge, defaults: defaults, syncEnabled: true)

        engine.selectSubject("Fizik")
        engine.setAppInBackground(true)
        engine.start(now: Date())
        try assertTrue(FileManager.default.fileExists(atPath: bridge.stateFileURL.path), "Bridge state file written on start")

        let data = try Data(contentsOf: bridge.stateFileURL)
        let decoded = try JSONDecoder().decode(PomodoroBridgeState.self, from: data)
        try assertEqual(decoded.lessonTitle, "Fizik")
        try assertTrue(decoded.isRunning && decoded.isAppInBackground, "Bridge state reflects running in background")
        try assertEqual(decoded.displayMode, .backgroundOnly)

        engine.reset()
        try assertTrue(!FileManager.default.fileExists(atPath: bridge.stateFileURL.path), "Bridge state cleared on reset")
        engine.shutdown()
        print("PASS: AgentNotchBridge atomic state file publish and clean teardown")
    }

    // 6. Adaptive low-power demand gating & deep-sleep wake sync
    do {
        let suite = "PomoNotchTests.Power." + UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        let store = HistoryStore(storageURL: tempDir.appendingPathComponent("h4.json"))
        let bridge = AgentNotchBridge(homeDirectory: tempDir)
        let engine = PomodoroEngine(historyStore: store, bridge: bridge, defaults: defaults, syncEnabled: false)

        try assertTrue(engine.needsPerSecondUpdates, "Default visible window requests 1Hz updates")
        engine.setWindowNeedsTicks(false)
        engine.setMenuBarNeedsTicks(false)
        try assertTrue(!engine.needsPerSecondUpdates, "Occluded/hidden window + notch-mirrored menu bar enters deep sleep")

        let t0 = Date(timeIntervalSince1970: 1_800_050_000)
        engine.start(now: t0)
        // Simulate reopening window 10 minutes later after zero wakeups
        engine.setWindowNeedsTicks(true, now: t0.addingTimeInterval(600))
        try assertTrue(engine.needsPerSecondUpdates, "Visible window resumes 1Hz updates")
        try assertEqual(engine.remainingSeconds, 15 * 60, "Wall-clock refresh immediately reflects elapsed deep-sleep time")

        engine.shutdown()
        print("PASS: Adaptive low-power deep-sleep gating and instant wake refresh")
    }
}

do {
    try runAllTests()
    print("ALL 6 POMONOTCH TESTS PASSED")
} catch {
    fputs("TEST FAILED: \(error)\n", stderr)
    exit(1)
}
