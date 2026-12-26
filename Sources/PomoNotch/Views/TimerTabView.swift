import PomoNotchCore
import SwiftUI

struct TimerTabView: View {
    @Bindable var engine: PomodoroEngine
    @Bindable var agentNotchMonitor: AgentNotchStatusMonitor
    @Namespace private var phaseNamespace

    private var accent: Color {
        engine.isPaused ? .orange : engine.phase.accentColor
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                phaseSegmentedControl
                heroTimerRing
                transportControls
                subjectTagCard
                quickDurationsStrip
                statsSummaryStrip
            }
            .padding(.horizontal, 20)
            .padding(.top, 4)
            .padding(.bottom, 20)
        }
        .scrollIndicators(.hidden)
    }

    // MARK: - Phase Switcher

    private var phaseSegmentedControl: some View {
        GlassEffectContainer(spacing: 6) {
            HStack(spacing: 6) {
                ForEach(PomodoroPhase.allCases) { item in
                    let isSelected = engine.phase == item
                    Button {
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                            engine.switchPhase(to: item)
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: item.symbolName)
                                .font(.system(size: 11, weight: .semibold))
                            Text(item.shortLabel)
                                .font(.system(size: 12, weight: isSelected ? .semibold : .medium, design: .rounded))
                        }
                        .foregroundStyle(isSelected ? .primary : .secondary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.plain)
                    .glassEffect(
                        isSelected
                            ? .regular.tint(item.accentColor.opacity(0.30)).interactive()
                            : .regular.interactive(),
                        in: .capsule
                    )
                    .glassEffectID(item.rawValue, in: phaseNamespace)
                }
            }
        }
    }

    // MARK: - Hero Ring

    private var heroTimerRing: some View {
        ZStack {
            // Static radial glow (zero offscreen GPU Gaussian blur pass)
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            accent.opacity(engine.isRunning ? 0.16 : 0.08),
                            accent.opacity(0.0)
                        ],
                        center: .center,
                        startRadius: 68,
                        endRadius: 122
                    )
                )
                .frame(width: 244, height: 244)
                .allowsHitTesting(false)

            // Frosted circular disc
            Circle()
                .fill(Color.white.opacity(0.035))
                .frame(width: 214, height: 214)
                .overlay {
                    Circle()
                        .stroke(Color.white.opacity(0.10), lineWidth: 1)
                }

            // Track ring
            Circle()
                .stroke(Color.white.opacity(0.09), style: StrokeStyle(lineWidth: 11, lineCap: .round))
                .frame(width: 192, height: 192)

            // Isolated 1Hz subview: only the arc and MM:SS digits redraw on ticks (zero Liquid Glass relayout)
            TimerLiveRingAndDigitsView(engine: engine)

            // Static phase badge, cycle dots, and status caption (re-evaluated only on state transitions)
            VStack(spacing: 0) {
                HStack(spacing: 4) {
                    Image(systemName: engine.isPaused ? "pause.fill" : engine.phase.symbolName)
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(accent)
                    Text(phaseBadgeText)
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 3)
                .background(Color.white.opacity(0.06), in: Capsule(style: .continuous))

                Spacer().frame(height: 64)

                cycleDotsRow

                Text(statusCaption)
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(statusCaptionColor)
                    .lineLimit(1)
                    .padding(.top, 5)
            }
        }
        .padding(.vertical, 2)
    }

    private var phaseBadgeText: String {
        switch engine.phase {
        case .focus:
            return "Ders \(engine.cyclePosition) / \(engine.preferences.lessonsPerLongBreak)"
        case .shortBreak:
            return "Kısa Mola"
        case .longBreak:
            return "Uzun Mola"
        }
    }

    private var cycleDotsRow: some View {
        let count = min(max(engine.preferences.lessonsPerLongBreak, 1), 8)
        let completedInCycle = engine.phase == .focus ? engine.cyclePosition - 1 : engine.cyclePosition
        return HStack(spacing: 5) {
            ForEach(0..<count, id: \.self) { idx in
                Circle()
                    .fill(
                        idx < completedInCycle
                            ? accent
                            : (idx == completedInCycle && engine.phase == .focus
                                ? accent.opacity(engine.isRunning ? 0.72 : 0.35)
                                : Color.white.opacity(0.16))
                    )
                    .frame(width: 6.5, height: 6.5)
            }
        }
        .padding(.top, 2)
    }

    private var statusCaption: String {
        if engine.isPaused {
            return "Duraklatıldı"
        }
        if engine.isRunning {
            if agentNotchMonitor.isRunning && engine.isSentToNotch {
                return "AgentNotch'ta canlı gösteriliyor"
            }
            if agentNotchMonitor.isRunning && engine.preferences.notchDisplayMode == .backgroundOnly {
                return "Arka plana alınca Notch'a geçer"
            }
            return engine.phase == .focus ? "Odaklanılıyor..." : "Dinlenme zamanı..."
        }
        return "Başlamak için Boşluk veya Başlat"
    }

    private var statusCaptionColor: Color {
        if engine.isPaused { return .orange }
        if engine.isRunning && agentNotchMonitor.isRunning && engine.isSentToNotch {
            return Color(red: 0.28, green: 0.88, blue: 0.58)
        }
        return .secondary
    }

    // MARK: - Transport Controls

    private var transportControls: some View {
        GlassEffectContainer(spacing: 10) {
            HStack(spacing: 10) {
                Button {
                    engine.reset()
                } label: {
                    Image(systemName: "arrow.counterclockwise")
                        .font(.system(size: 13.5, weight: .semibold))
                        .frame(width: 38, height: 38)
                }
                .buttonStyle(.glass)
                .help("Sıfırla (⌘R)")

                Button {
                    engine.togglePlayPause()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: (engine.isRunning && !engine.isPaused) ? "pause.fill" : "play.fill")
                            .font(.system(size: 14, weight: .bold))
                        Text(primaryButtonTitle)
                            .font(.system(size: 14.5, weight: .bold, design: .rounded))
                    }
                    .foregroundStyle(.white)
                    .frame(width: 158, height: 42)
                }
                .buttonStyle(.plain)
                .glassEffect(
                    .regular.tint(accent.opacity(0.75)).interactive(),
                    in: .capsule
                )
                .shadow(color: accent.opacity(0.32), radius: 10, y: 4)
                .help("Başlat / Duraklat (Boşluk)")

                Button {
                    engine.skipPhase()
                } label: {
                    Image(systemName: "forward.end.fill")
                        .font(.system(size: 13.5, weight: .semibold))
                        .frame(width: 38, height: 38)
                }
                .buttonStyle(.glass)
                .help("Sonraki Aşamaya Atla (⌘→)")

                if engine.isActive {
                    Button {
                        engine.extend(minutes: 1)
                    } label: {
                        Text("+1 dk")
                            .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .padding(.horizontal, 10)
                            .frame(height: 38)
                    }
                    .buttonStyle(.glass)
                    .help("Süreye 1 dakika ekle")
                    .transition(.scale.combined(with: .opacity))
                }
            }
            .animation(.spring(response: 0.28, dampingFraction: 0.85), value: engine.isActive)
        }
    }

    private var primaryButtonTitle: String {
        if engine.isRunning && !engine.isPaused {
            return "Duraklat"
        }
        return engine.isPaused ? "Devam Et" : "Başlat"
    }

    // MARK: - Lesson / Subject Tag

    private var subjectTagCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "book.closed.fill")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(accent)
                TextField(
                    "Ders veya konu etiketi (örn. Matematik, Algoritma)",
                    text: Binding(
                        get: { engine.preferences.currentLessonTitle },
                        set: { engine.preferences.currentLessonTitle = $0 }
                    )
                )
                .textFieldStyle(.plain)
                .font(.system(size: 12.5, weight: .medium))

                if !engine.preferences.currentLessonTitle.isEmpty {
                    Button {
                        engine.preferences.currentLessonTitle = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }

            ScrollView(.horizontal) {
                HStack(spacing: 6) {
                    ForEach(engine.preferences.recentSubjects, id: \.self) { subject in
                        let selected = engine.preferences.currentLessonTitle.caseInsensitiveCompare(subject) == .orderedSame
                        Button {
                            engine.selectSubject(subject)
                        } label: {
                            Text(subject)
                                .font(.system(size: 10.5, weight: selected ? .semibold : .medium))
                                .foregroundStyle(selected ? .white : .secondary)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 4)
                                .background(
                                    selected ? accent.opacity(0.45) : Color.white.opacity(0.06),
                                    in: Capsule(style: .continuous)
                                )
                                .overlay {
                                    Capsule(style: .continuous)
                                        .stroke(selected ? accent.opacity(0.7) : Color.white.opacity(0.08), lineWidth: 0.6)
                                }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 10)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    // MARK: - Inline Quick Duration Controls

    private var quickDurationsStrip: some View {
        HStack(spacing: 8) {
            durationQuickTile(
                title: "Ders Süresi",
                minutes: engine.preferences.focusMinutes,
                tint: PomodoroPhase.focus.accentColor,
                step: 5,
                minVal: 1,
                maxVal: 180
            ) { newVal in
                engine.preferences.focusMinutes = newVal
            }

            durationQuickTile(
                title: "Kısa Mola",
                minutes: engine.preferences.shortBreakMinutes,
                tint: PomodoroPhase.shortBreak.accentColor,
                step: 1,
                minVal: 1,
                maxVal: 60
            ) { newVal in
                engine.preferences.shortBreakMinutes = newVal
            }

            durationQuickTile(
                title: "Uzun Mola",
                minutes: engine.preferences.longBreakMinutes,
                tint: PomodoroPhase.longBreak.accentColor,
                step: 5,
                minVal: 5,
                maxVal: 90
            ) { newVal in
                engine.preferences.longBreakMinutes = newVal
            }
        }
    }

    private func durationQuickTile(
        title: String,
        minutes: Int,
        tint: Color,
        step: Int,
        minVal: Int,
        maxVal: Int,
        onChange: @escaping (Int) -> Void
    ) -> some View {
        VStack(spacing: 6) {
            Text(title)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)

            HStack(spacing: 8) {
                Button {
                    onChange(max(minVal, minutes - step))
                } label: {
                    Image(systemName: "minus")
                        .font(.system(size: 9.5, weight: .bold))
                        .frame(width: 22, height: 22)
                        .background(Color.white.opacity(0.08), in: Circle())
                }
                .buttonStyle(.plain)
                .disabled(minutes <= minVal)

                Text("\(minutes) dk")
                    .font(.system(size: 13.5, weight: .bold, design: .rounded))
                    .foregroundStyle(tint)
                    .monospacedDigit()
                    .frame(minWidth: 44)

                Button {
                    onChange(min(maxVal, minutes + step))
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 9.5, weight: .bold))
                        .frame(width: 22, height: 22)
                        .background(Color.white.opacity(0.08), in: Circle())
                }
                .buttonStyle(.plain)
                .disabled(minutes >= maxVal)
            }
        }
        .padding(.vertical, 9)
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity)
        .glassEffect(.regular.tint(tint.opacity(0.07)), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    // MARK: - Lesson Counter & Totals Strip

    private var statsSummaryStrip: some View {
        let goal = max(1, engine.preferences.dailyLessonGoal)
        let goalProgress = min(1.0, Double(engine.completedLessonsToday) / Double(goal))

        return HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Bugün")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("\(engine.completedLessonsToday)/\(goal)")
                        .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(PomodoroPhase.focus.accentColor)
                        .monospacedDigit()
                }
                Text("\(engine.completedLessonsToday) ders")
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .monospacedDigit()
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Color.white.opacity(0.10))
                        Capsule()
                            .fill(PomodoroPhase.focus.accentColor)
                            .frame(width: max(4, geo.size.width * goalProgress))
                    }
                }
                .frame(height: 4)
            }
            .padding(11)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 14, style: .continuous))

            VStack(alignment: .leading, spacing: 4) {
                Text("Toplam Ders")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(.secondary)
                Text("\(engine.totalCompletedLessons) ders")
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .monospacedDigit()
                Text("Seri: \(engine.currentStreakDays) gün")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            .padding(11)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 14, style: .continuous))

            VStack(alignment: .leading, spacing: 4) {
                Text("Toplam Odak")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(.secondary)
                Text(HistoryStore.formatDurationTurkish(minutes: engine.totalFocusMinutes))
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .monospacedDigit()
                Text("Bugün: \(HistoryStore.formatDurationTurkish(minutes: engine.todayFocusMinutes))")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            .padding(11)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
    }
}

/// Isolated leaf views so 1Hz ticks only blit digits, while the 192pt gradient ring redraws in 1-degree steps.
private struct TimerLiveRingAndDigitsView: View {
    let engine: PomodoroEngine

    var body: some View {
        ZStack {
            TimerQuantizedArcView(
                degreeStep: Int((engine.progress * 360.0).rounded()),
                phase: engine.phase,
                isPaused: engine.isPaused
            )

            Text(engine.formattedTime)
                .font(.system(size: 46, weight: .bold, design: .rounded))
                .foregroundStyle(.primary)
                .monospacedDigit()
                .offset(y: -4)
        }
    }
}

private struct TimerQuantizedArcView: View, Equatable {
    let degreeStep: Int
    let phase: PomodoroPhase
    let isPaused: Bool

    var body: some View {
        let trimEnd = max(0.008, Double(degreeStep) / 360.0)
        Circle()
            .trim(from: 0, to: trimEnd)
            .stroke(
                isPaused
                    ? AngularGradient(colors: [.orange, .yellow, .orange], center: .center)
                    : phase.ringGradient,
                style: StrokeStyle(lineWidth: 11, lineCap: .round)
            )
            .rotationEffect(.degrees(-90))
            .frame(width: 192, height: 192)
    }
}
