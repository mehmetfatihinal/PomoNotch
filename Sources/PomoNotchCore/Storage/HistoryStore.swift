import Foundation

/// Persists completed study sessions to JSON and computes daily/weekly/all-time analytics.
public final class HistoryStore: @unchecked Sendable {
    public let storageURL: URL
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    public static var defaultStorageURL: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support", isDirectory: true)
        return appSupport
            .appendingPathComponent("PomoNotch", isDirectory: true)
            .appendingPathComponent("history.json")
    }

    public init(storageURL: URL = HistoryStore.defaultStorageURL) {
        self.storageURL = storageURL
        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        self.encoder = enc
        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        self.decoder = dec
    }

    public func loadRecords() -> [StudySessionRecord] {
        guard let data = try? Data(contentsOf: storageURL),
              let records = try? decoder.decode([StudySessionRecord].self, from: data) else {
            return []
        }
        return records.sorted { $0.completedAt > $1.completedAt }
    }

    public func saveRecords(_ records: [StudySessionRecord]) {
        let dir = storageURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        if let data = try? encoder.encode(records) {
            try? data.write(to: storageURL, options: .atomic)
        }
    }

    // MARK: - Pure Analytics Helpers

    public static func todayRecords(
        from records: [StudySessionRecord],
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> [StudySessionRecord] {
        records.filter { calendar.isDate($0.completedAt, inSameDayAs: now) }
    }

    public static func totalFocusMinutes(from records: [StudySessionRecord]) -> Int {
        records.reduce(0) { $0 + $1.durationMinutes }
    }

    private static let turkishShortWeekdays = ["Paz", "Pzt", "Sal", "Çar", "Per", "Cum", "Cmt"]

    public static func lastSevenDaysBuckets(
        from records: [StudySessionRecord],
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> [DailyStudyBucket] {
        let startOfToday = calendar.startOfDay(for: now)
        var buckets: [DailyStudyBucket] = []
        buckets.reserveCapacity(7)

        for offset in stride(from: -6, through: 0, by: 1) {
            guard let dayDate = calendar.date(byAdding: .day, value: offset, to: startOfToday) else { continue }
            let dayMatches = records.filter { calendar.isDate($0.completedAt, inSameDayAs: dayDate) }
            let comps = calendar.dateComponents([.year, .month, .day, .weekday], from: dayDate)
            let weekdayIdx = max(0, min(6, (comps.weekday ?? 1) - 1))
            let label = turkishShortWeekdays[weekdayIdx]
            let id = String(format: "%04d-%02d-%02d", comps.year ?? 0, comps.month ?? 0, comps.day ?? 0)
            buckets.append(
                DailyStudyBucket(
                    id: id,
                    date: dayDate,
                    dayLabel: label,
                    lessonCount: dayMatches.count,
                    focusMinutes: dayMatches.reduce(0) { $0 + $1.durationMinutes }
                )
            )
        }
        return buckets
    }

    /// Consecutive days ending today (or yesterday if today not started yet) with >= 1 completed lesson.
    public static func currentStreakDays(
        from records: [StudySessionRecord],
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> Int {
        guard !records.isEmpty else { return 0 }
        let uniqueDays = Set(records.map { calendar.startOfDay(for: $0.completedAt) })
        let today = calendar.startOfDay(for: now)
        guard let yesterday = calendar.date(byAdding: .day, value: -1, to: today) else { return 0 }

        var cursor: Date
        if uniqueDays.contains(today) {
            cursor = today
        } else if uniqueDays.contains(yesterday) {
            cursor = yesterday
        } else {
            return 0
        }

        var streak = 0
        while uniqueDays.contains(cursor) {
            streak += 1
            guard let prev = calendar.date(byAdding: .day, value: -1, to: cursor) else { break }
            cursor = prev
        }
        return streak
    }

    public static func subjectBreakdowns(from records: [StudySessionRecord]) -> [SubjectBreakdown] {
        guard !records.isEmpty else { return [] }
        let totalMinutes = max(1, totalFocusMinutes(from: records))
        var grouped: [String: (count: Int, minutes: Int)] = [:]
        for record in records {
            let entry = grouped[record.subject] ?? (0, 0)
            grouped[record.subject] = (entry.count + 1, entry.minutes + record.durationMinutes)
        }
        return grouped.map { subject, agg in
            SubjectBreakdown(
                subject: subject,
                lessonCount: agg.count,
                focusMinutes: agg.minutes,
                share: Double(agg.minutes) / Double(totalMinutes)
            )
        }
        .sorted {
            if $0.focusMinutes != $1.focusMinutes {
                return $0.focusMinutes > $1.focusMinutes
            }
            return $0.lessonCount > $1.lessonCount
        }
    }

    public static func formatDurationTurkish(minutes: Int) -> String {
        let clamped = max(0, minutes)
        if clamped < 60 {
            return "\(clamped) dk"
        }
        let hours = clamped / 60
        let rem = clamped % 60
        if rem == 0 {
            return "\(hours) sa"
        }
        return "\(hours) sa \(rem) dk"
    }
}
