import PomoNotchCore
import SwiftUI

struct StatsTabView: View {
    @Bindable var engine: PomodoroEngine
    @State private var confirmClearHistory = false

    private static let timeFormatter: DateFormatter = {
        let df = DateFormatter()
        df.locale = Locale(identifier: "tr_TR")
        df.dateFormat = "d MMM, HH:mm"
        return df
    }()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                kpiGrid
                sevenDayChartCard
                subjectBreakdownCard
                recentSessionsCard
            }
            .padding(.horizontal, 20)
            .padding(.top, 4)
            .padding(.bottom, 20)
        }
        .scrollIndicators(.hidden)
    }

    // MARK: - KPI Cards

    private var kpiGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
            kpiCard(
                title: "Bugün Tamamlanan",
                value: "\(engine.completedLessonsToday) ders",
                subtitle: HistoryStore.formatDurationTurkish(minutes: engine.todayFocusMinutes),
                icon: "sun.max.fill",
                tint: PomodoroPhase.focus.accentColor
            )
            kpiCard(
                title: "Toplam Ders",
                value: "\(engine.totalCompletedLessons) ders",
                subtitle: "Tüm zamanlar",
                icon: "checkmark.seal.fill",
                tint: PomodoroPhase.shortBreak.accentColor
            )
            kpiCard(
                title: "Toplam Odak Süresi",
                value: HistoryStore.formatDurationTurkish(minutes: engine.totalFocusMinutes),
                subtitle: "Kayıtlı dersler",
                icon: "hourglass",
                tint: PomodoroPhase.longBreak.accentColor
            )
            kpiCard(
                title: "Günlük Seri",
                value: "\(engine.currentStreakDays) gün",
                subtitle: engine.currentStreakDays > 0 ? "Aynen devam!" : "İlk dersini tamamla",
                icon: "flame.fill",
                tint: .orange
            )
        }
    }

    private func kpiCard(title: String, value: String, subtitle: String, icon: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(tint)
                Text(title)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Text(value)
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .monospacedDigit()
            Text(subtitle)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(.secondary)
                .monospacedDigit()
        }
        .padding(13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassEffect(.regular.tint(tint.opacity(0.08)), in: RoundedRectangle(cornerRadius: 15, style: .continuous))
    }

    // MARK: - Last 7 Days Bar Chart

    private var sevenDayChartCard: some View {
        let buckets = engine.lastSevenDays
        let maxMins = max(25, buckets.map(\.focusMinutes).max() ?? 25)
        let weekLessons = buckets.reduce(0) { $0 + $1.lessonCount }
        let weekMinutes = buckets.reduce(0) { $0 + $1.focusMinutes }

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                HStack(spacing: 6) {
                    Image(systemName: "chart.bar.fill")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(PomodoroPhase.focus.accentColor)
                    Text("Son 7 Gün")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                }
                Spacer()
                Text("\(weekLessons) ders · \(HistoryStore.formatDurationTurkish(minutes: weekMinutes))")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }

            HStack(alignment: .bottom, spacing: 10) {
                ForEach(buckets) { bucket in
                    let ratio = max(0.06, Double(bucket.focusMinutes) / Double(maxMins))
                    let isToday = bucket.id == buckets.last?.id
                    VStack(spacing: 5) {
                        Text(bucket.lessonCount > 0 ? "\(bucket.lessonCount)" : "")
                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                            .foregroundStyle(isToday ? PomodoroPhase.focus.accentColor : .secondary)
                            .monospacedDigit()
                            .frame(height: 13)

                        GeometryReader { geo in
                            VStack {
                                Spacer(minLength: 0)
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .fill(
                                        bucket.lessonCount > 0
                                            ? LinearGradient(
                                                colors: isToday
                                                    ? [PomodoroPhase.focus.accentColor, PomodoroPhase.focus.secondaryAccentColor]
                                                    : [PomodoroPhase.focus.accentColor.opacity(0.70), PomodoroPhase.focus.accentColor.opacity(0.38)],
                                                startPoint: .top,
                                                endPoint: .bottom
                                            )
                                            : LinearGradient(
                                                colors: [Color.white.opacity(0.09), Color.white.opacity(0.05)],
                                                startPoint: .top,
                                                endPoint: .bottom
                                            )
                                    )
                                    .frame(height: max(6, geo.size.height * ratio))
                            }
                        }
                        .frame(height: 82)

                        Text(bucket.dayLabel)
                            .font(.system(size: 10.5, weight: isToday ? .bold : .medium))
                            .foregroundStyle(isToday ? .primary : .secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .help("\(bucket.dayLabel): \(bucket.lessonCount) ders (\(HistoryStore.formatDurationTurkish(minutes: bucket.focusMinutes)))")
                }
            }
        }
        .padding(14)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    // MARK: - Subject Breakdown

    private var subjectBreakdownCard: some View {
        let items = engine.subjectBreakdowns
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "tag.fill")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(PomodoroPhase.longBreak.accentColor)
                Text("Derslere Göre Dağılım")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
            }

            if items.isEmpty {
                Text("Henüz tamamlanmış ders kaydı yok. İlk dersini bitirdiğinde konular burada listelenir.")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 6)
            } else {
                VStack(spacing: 9) {
                    ForEach(items.prefix(6)) { item in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(item.subject)
                                    .font(.system(size: 12, weight: .semibold))
                                    .lineLimit(1)
                                Spacer()
                                Text("\(item.lessonCount) ders · \(HistoryStore.formatDurationTurkish(minutes: item.focusMinutes))")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundStyle(.secondary)
                                    .monospacedDigit()
                            }
                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    Capsule().fill(Color.white.opacity(0.08))
                                    Capsule()
                                        .fill(
                                            LinearGradient(
                                                colors: [PomodoroPhase.longBreak.accentColor, PomodoroPhase.shortBreak.accentColor],
                                                startPoint: .leading,
                                                endPoint: .trailing
                                            )
                                        )
                                        .frame(width: max(8, geo.size.width * item.share))
                                }
                            }
                            .frame(height: 5.5)
                        }
                    }
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    // MARK: - Recent Completed Lessons

    private var recentSessionsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                HStack(spacing: 6) {
                    Image(systemName: "list.bullet.rectangle.portrait.fill")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(PomodoroPhase.shortBreak.accentColor)
                    Text("Tamamlanan Dersler")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                }
                Spacer()
                if !engine.records.isEmpty {
                    if confirmClearHistory {
                        HStack(spacing: 6) {
                            Button("Vazgeç") {
                                confirmClearHistory = false
                            }
                            .buttonStyle(.glass)
                            .controlSize(.mini)

                            Button("Tümünü Sil") {
                                engine.clearAllHistory()
                                confirmClearHistory = false
                            }
                            .buttonStyle(.glass)
                            .tint(.red)
                            .controlSize(.mini)
                        }
                    } else {
                        Button("Temizle") {
                            confirmClearHistory = true
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                    }
                }
            }

            if engine.records.isEmpty {
                Text("Tamamladığın her ders otomatik olarak buraya kaydedilir.")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 6)
            } else {
                VStack(spacing: 6) {
                    ForEach(engine.records.prefix(20)) { record in
                        HStack(spacing: 10) {
                            Circle()
                                .fill(PomodoroPhase.focus.accentColor.opacity(0.85))
                                .frame(width: 7, height: 7)

                            VStack(alignment: .leading, spacing: 1.5) {
                                Text(record.subject)
                                    .font(.system(size: 12, weight: .semibold))
                                    .lineLimit(1)
                                Text(Self.timeFormatter.string(from: record.completedAt))
                                    .font(.system(size: 10, weight: .medium))
                                    .foregroundStyle(.secondary)
                            }

                            Spacer()

                            Text("\(record.durationMinutes) dk")
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                                .foregroundStyle(PomodoroPhase.focus.accentColor)
                                .monospacedDigit()
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(PomodoroPhase.focus.accentColor.opacity(0.14), in: Capsule(style: .continuous))

                            Button {
                                engine.deleteRecord(record)
                            } label: {
                                Image(systemName: "trash")
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                            .help("Kaydı Sil")
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                    }
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}
