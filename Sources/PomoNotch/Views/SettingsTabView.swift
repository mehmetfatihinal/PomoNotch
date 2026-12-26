import PomoNotchCore
import SwiftUI

struct SettingsTabView: View {
    @Bindable var engine: PomodoroEngine
    @Bindable var agentNotchMonitor: AgentNotchStatusMonitor
    let onTestSound: (PomoSoundPreset, Double) -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                presetsSection
                durationsSection
                automationSection
                notchIntegrationSection
                notificationsSection
            }
            .padding(.horizontal, 20)
            .padding(.top, 4)
            .padding(.bottom, 20)
        }
        .scrollIndicators(.hidden)
    }

    // MARK: - Presets

    private var presetsSection: some View {
        settingsCard(title: "Hazır Çalışma Profilleri", icon: "sparkles") {
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                ForEach(PomodoroPreset.builtIn) { preset in
                    let isActive = engine.preferences.focusMinutes == preset.focusMinutes
                        && engine.preferences.shortBreakMinutes == preset.shortBreakMinutes
                        && engine.preferences.longBreakMinutes == preset.longBreakMinutes
                        && engine.preferences.lessonsPerLongBreak == preset.lessonsPerLongBreak
                    Button {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                            engine.applyPreset(preset)
                        }
                    } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            HStack {
                                Text(preset.name)
                                    .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                                    .foregroundStyle(.primary)
                                Spacer()
                                if isActive {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.system(size: 11.5))
                                        .foregroundStyle(PomodoroPhase.focus.accentColor)
                                }
                            }
                            Text("\(preset.subtitle) dk · \(preset.lessonsPerLongBreak) ders")
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                        }
                        .padding(.horizontal, 11)
                        .padding(.vertical, 9)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            isActive ? PomodoroPhase.focus.accentColor.opacity(0.18) : Color.white.opacity(0.05),
                            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                        )
                        .overlay {
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(
                                    isActive ? PomodoroPhase.focus.accentColor.opacity(0.6) : Color.white.opacity(0.08),
                                    lineWidth: 0.8
                                )
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: - Durations & Cycle

    private var durationsSection: some View {
        settingsCard(title: "Süre ve Döngü Ayarları", icon: "clock.arrow.circlepath") {
            VStack(spacing: 12) {
                durationSliderRow(
                    title: "Ders Süresi",
                    valueText: "\(engine.preferences.focusMinutes) dk",
                    tint: PomodoroPhase.focus.accentColor,
                    value: Binding(
                        get: { Double(engine.preferences.focusMinutes) },
                        set: { engine.preferences.focusMinutes = Int($0.rounded()) }
                    ),
                    range: 5...120,
                    step: 1,
                    intBinding: Binding(
                        get: { engine.preferences.focusMinutes },
                        set: { engine.preferences.focusMinutes = $0 }
                    ),
                    intRange: 1...180
                )

                Divider().opacity(0.18)

                durationSliderRow(
                    title: "Kısa Mola Süresi",
                    valueText: "\(engine.preferences.shortBreakMinutes) dk",
                    tint: PomodoroPhase.shortBreak.accentColor,
                    value: Binding(
                        get: { Double(engine.preferences.shortBreakMinutes) },
                        set: { engine.preferences.shortBreakMinutes = Int($0.rounded()) }
                    ),
                    range: 1...30,
                    step: 1,
                    intBinding: Binding(
                        get: { engine.preferences.shortBreakMinutes },
                        set: { engine.preferences.shortBreakMinutes = $0 }
                    ),
                    intRange: 1...60
                )

                Divider().opacity(0.18)

                durationSliderRow(
                    title: "Uzun Mola Süresi",
                    valueText: "\(engine.preferences.longBreakMinutes) dk",
                    tint: PomodoroPhase.longBreak.accentColor,
                    value: Binding(
                        get: { Double(engine.preferences.longBreakMinutes) },
                        set: { engine.preferences.longBreakMinutes = Int($0.rounded()) }
                    ),
                    range: 5...60,
                    step: 1,
                    intBinding: Binding(
                        get: { engine.preferences.longBreakMinutes },
                        set: { engine.preferences.longBreakMinutes = $0 }
                    ),
                    intRange: 5...90
                )

                Divider().opacity(0.18)

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Uzun Mola Döngüsü")
                            .font(.system(size: 12.5, weight: .medium))
                        Text("Her \(engine.preferences.lessonsPerLongBreak) dersten sonra uzun mola verilir")
                            .font(.system(size: 10.5))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Stepper(
                        "\(engine.preferences.lessonsPerLongBreak) ders",
                        value: Binding(
                            get: { engine.preferences.lessonsPerLongBreak },
                            set: { engine.preferences.lessonsPerLongBreak = $0 }
                        ),
                        in: 2...10
                    )
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                }

                Divider().opacity(0.18)

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Günlük Ders Hedefi")
                            .font(.system(size: 12.5, weight: .medium))
                        Text("Ana ekrandaki günlük ilerleme çubuğu için hedef")
                            .font(.system(size: 10.5))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Stepper(
                        "\(engine.preferences.dailyLessonGoal) ders",
                        value: Binding(
                            get: { engine.preferences.dailyLessonGoal },
                            set: { engine.preferences.dailyLessonGoal = $0 }
                        ),
                        in: 1...20
                    )
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                }
            }
        }
    }

    private func durationSliderRow(
        title: String,
        valueText: String,
        tint: Color,
        value: Binding<Double>,
        range: ClosedRange<Double>,
        step: Double,
        intBinding: Binding<Int>,
        intRange: ClosedRange<Int>
    ) -> some View {
        VStack(spacing: 6) {
            HStack {
                Text(title)
                    .font(.system(size: 12.5, weight: .medium))
                Spacer()
                Text(valueText)
                    .font(.system(size: 12.5, weight: .bold, design: .rounded))
                    .foregroundStyle(tint)
                    .monospacedDigit()
                Stepper("", value: intBinding, in: intRange)
                    .labelsHidden()
                    .controlSize(.small)
            }
            Slider(value: value, in: range, step: step)
                .tint(tint)
        }
    }

    // MARK: - Automation

    private var automationSection: some View {
        settingsCard(title: "Otomatik Geçiş", icon: "bolt.fill") {
            VStack(spacing: 10) {
                Toggle(isOn: Binding(
                    get: { engine.preferences.autoStartBreaks },
                    set: { engine.preferences.autoStartBreaks = $0 }
                )) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Molayı otomatik başlat")
                            .font(.system(size: 12.5, weight: .medium))
                        Text("Ders süresi dolunca kısa veya uzun mola kendiliğinden başlar.")
                            .font(.system(size: 10.5))
                            .foregroundStyle(.secondary)
                    }
                }
                .toggleStyle(.switch)

                Divider().opacity(0.18)

                Toggle(isOn: Binding(
                    get: { engine.preferences.autoStartFocus },
                    set: { engine.preferences.autoStartFocus = $0 }
                )) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Sonraki dersi otomatik başlat")
                            .font(.system(size: 12.5, weight: .medium))
                        Text("Mola bitince yeni ders sayacı beklemeden başlar.")
                            .font(.system(size: 10.5))
                            .foregroundStyle(.secondary)
                    }
                }
                .toggleStyle(.switch)
            }
        }
    }

    // MARK: - AgentNotch & Menu Bar

    private var notchIntegrationSection: some View {
        settingsCard(title: "AgentNotch & Menü Çubuğu", icon: "rectangle.topthird.inset.filled") {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    Circle()
                        .fill(agentNotchMonitor.isRunning ? Color.green : Color.orange)
                        .frame(width: 8.5, height: 8.5)
                        .shadow(color: (agentNotchMonitor.isRunning ? Color.green : Color.orange).opacity(0.6), radius: 4)

                    VStack(alignment: .leading, spacing: 1.5) {
                        Text(agentNotchMonitor.isRunning ? "AgentNotch Bağlı" : "AgentNotch Çalışmıyor")
                            .font(.system(size: 12.5, weight: .semibold))
                        Text(
                            agentNotchMonitor.isRunning
                                ? "Canlı süre ve notch kontrolleri aktif."
                                : "PomoNotch tek başına çalışır; istersen AgentNotch'u başlatabilirsin."
                        )
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                    }

                    Spacer()

                    if !agentNotchMonitor.isRunning && agentNotchMonitor.isInstalled {
                        Button("AgentNotch'u Aç") {
                            agentNotchMonitor.launchAgentNotch()
                        }
                        .buttonStyle(.glass)
                        .controlSize(.small)
                    }
                }

                Divider().opacity(0.18)

                VStack(alignment: .leading, spacing: 6) {
                    Text("Notch Gösterim Modu")
                        .font(.system(size: 12, weight: .semibold))

                    Picker(
                        "Notch Gösterim Modu",
                        selection: Binding(
                            get: { engine.preferences.notchDisplayMode },
                            set: { engine.preferences.notchDisplayMode = $0 }
                        )
                    ) {
                        ForEach(PomodoroNotchDisplayMode.allCases) { mode in
                            Text(mode.label).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()

                    Text(engine.preferences.notchDisplayMode.description)
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                }

                Divider().opacity(0.18)

                HStack {
                    VStack(alignment: .leading, spacing: 1.5) {
                        Text("Menü Çubuğu Simgesi")
                            .font(.system(size: 12.5, weight: .medium))
                        Text("AgentNotch kapalıyken kalan süre menü çubuğunda görünür.")
                            .font(.system(size: 10.5))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Picker(
                        "",
                        selection: Binding(
                            get: { engine.preferences.menuBarMode },
                            set: { engine.preferences.menuBarMode = $0 }
                        )
                    ) {
                        ForEach(MenuBarDisplayMode.allCases) { mode in
                            Text(mode.label).tag(mode)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 175)
                }
            }
        }
    }

    // MARK: - Notifications & Sound

    private var notificationsSection: some View {
        settingsCard(title: "Ses ve Bildirimler", icon: "bell.badge.fill") {
            VStack(spacing: 10) {
                Toggle(isOn: Binding(
                    get: { engine.preferences.notificationsEnabled },
                    set: { engine.preferences.notificationsEnabled = $0 }
                )) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("macOS Bildirimleri")
                            .font(.system(size: 12.5, weight: .medium))
                        Text("Ders veya mola tamamlandığında bildirim başlığı gösterir.")
                            .font(.system(size: 10.5))
                            .foregroundStyle(.secondary)
                    }
                }
                .toggleStyle(.switch)

                Divider().opacity(0.18)

                HStack {
                    Text("Uyarı Sesi")
                        .font(.system(size: 12.5, weight: .medium))
                    Spacer()
                    Picker(
                        "",
                        selection: Binding(
                            get: { engine.preferences.soundPreset },
                            set: { engine.preferences.soundPreset = $0 }
                        )
                    ) {
                        ForEach(PomoSoundPreset.allCases) { preset in
                            Text(preset.label).tag(preset)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 120)

                    Button("Test Et") {
                        onTestSound(engine.preferences.soundPreset, engine.preferences.soundVolume)
                    }
                    .buttonStyle(.glass)
                    .controlSize(.small)
                }

                if engine.preferences.soundPreset != .none {
                    HStack(spacing: 10) {
                        Image(systemName: "speaker.wave.1.fill")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                        Slider(
                            value: Binding(
                                get: { engine.preferences.soundVolume },
                                set: { engine.preferences.soundVolume = $0 }
                            ),
                            in: 0.1...1.0
                        )
                        Image(systemName: "speaker.wave.3.fill")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    private func settingsCard<Content: View>(
        title: String,
        icon: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(PomodoroPhase.focus.accentColor)
                Text(title)
                    .font(.system(size: 13, weight: .bold, design: .rounded))
            }
            content()
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}
