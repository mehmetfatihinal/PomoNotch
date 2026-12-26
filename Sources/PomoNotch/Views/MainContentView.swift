import PomoNotchCore
import SwiftUI

enum PomoMainTab: String, CaseIterable, Identifiable {
    case timer
    case settings
    case stats

    var id: String { rawValue }

    var label: String {
        switch self {
        case .timer: return "Sayaç"
        case .settings: return "Süre & Ayarlar"
        case .stats: return "İstatistik"
        }
    }

    var symbol: String {
        switch self {
        case .timer: return "timer"
        case .settings: return "slider.horizontal.3"
        case .stats: return "chart.bar.xaxis"
        }
    }
}

struct MainContentView: View {
    @Bindable var engine: PomodoroEngine
    @Bindable var agentNotchMonitor: AgentNotchStatusMonitor
    @Binding var selectedTab: PomoMainTab
    let onTestSound: (PomoSoundPreset, Double) -> Void

    @Namespace private var tabNamespace

    private var ambientTint: Color {
        engine.isPaused ? .orange : engine.phase.accentColor
    }

    var body: some View {
        ZStack {
            // Deep macOS Tahoe obsidian glass backdrop + dynamic soft phase glow
            LinearGradient(
                stops: [
                    .init(color: Color(red: 0.06, green: 0.07, blue: 0.10), location: 0.0),
                    .init(color: Color(red: 0.08, green: 0.09, blue: 0.13), location: 0.55),
                    .init(color: Color(red: 0.05, green: 0.06, blue: 0.09), location: 1.0)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            RadialGradient(
                colors: [
                    ambientTint.opacity(engine.isRunning ? 0.22 : 0.12),
                    ambientTint.opacity(0.0)
                ],
                center: UnitPoint(x: 0.5, y: 0.22),
                startRadius: 20,
                endRadius: 340
            )
            .ignoresSafeArea()
            .animation(.easeInOut(duration: 0.5), value: engine.phase)
            .animation(.easeInOut(duration: 0.4), value: engine.isRunning)

            VStack(spacing: 12) {
                headerBar
                tabSelector

                Group {
                    switch selectedTab {
                    case .timer:
                        TimerTabView(engine: engine, agentNotchMonitor: agentNotchMonitor)
                    case .settings:
                        SettingsTabView(
                            engine: engine,
                            agentNotchMonitor: agentNotchMonitor,
                            onTestSound: onTestSound
                        )
                    case .stats:
                        StatsTabView(engine: engine)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .padding(.top, 34)
        }
        .preferredColorScheme(.dark)
    }

    private var headerBar: some View {
        HStack(spacing: 10) {
            HStack(spacing: 7) {
                Image(systemName: "timer")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(ambientTint)
                Text("PomoNotch")
                    .font(.system(size: 15.5, weight: .bold, design: .rounded))
            }

            Spacer()

            // Live AgentNotch bridge badge (click to open AgentNotch if closed, or cycle Notch display mode)
            Button {
                if !agentNotchMonitor.isRunning && agentNotchMonitor.isInstalled {
                    agentNotchMonitor.launchAgentNotch()
                } else {
                    cycleNotchMode()
                }
            } label: {
                HStack(spacing: 6) {
                    Circle()
                        .fill(notchStatusDotColor)
                        .frame(width: 7, height: 7)
                        .shadow(color: notchStatusDotColor.opacity(0.7), radius: 3)

                    Text(notchStatusLabel)
                        .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(.primary.opacity(0.92))
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
            }
            .buttonStyle(.plain)
            .glassEffect(
                .regular.tint(notchStatusDotColor.opacity(0.18)).interactive(),
                in: .capsule
            )
            .help(notchStatusTooltip)
        }
        .padding(.horizontal, 20)
    }

    private var tabSelector: some View {
        GlassEffectContainer(spacing: 6) {
            HStack(spacing: 6) {
                ForEach(PomoMainTab.allCases) { tab in
                    let isSelected = selectedTab == tab
                    Button {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.86)) {
                            selectedTab = tab
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: tab.symbol)
                                .font(.system(size: 11, weight: .semibold))
                            Text(tab.label)
                                .font(.system(size: 12, weight: isSelected ? .semibold : .medium, design: .rounded))
                        }
                        .foregroundStyle(isSelected ? .primary : .secondary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.plain)
                    .glassEffect(
                        isSelected
                            ? .regular.tint(ambientTint.opacity(0.24)).interactive()
                            : .regular.interactive(),
                        in: .capsule
                    )
                    .glassEffectID(tab.rawValue, in: tabNamespace)
                }
            }
        }
        .padding(.horizontal, 20)
    }

    private var notchStatusDotColor: Color {
        if engine.preferences.notchDisplayMode == .off {
            return .secondary
        }
        if agentNotchMonitor.isRunning {
            return engine.isSentToNotch ? Color(red: 0.24, green: 0.88, blue: 0.56) : Color(red: 0.34, green: 0.72, blue: 1.0)
        }
        return .orange
    }

    private var notchStatusLabel: String {
        if engine.preferences.notchDisplayMode == .off {
            return "Notch: Kapalı"
        }
        if !agentNotchMonitor.isRunning {
            return agentNotchMonitor.isInstalled ? "AgentNotch'u Aç" : "Notch: Bağlı Değil"
        }
        switch engine.preferences.notchDisplayMode {
        case .backgroundOnly:
            return "Notch: Arka Plan"
        case .always:
            return "Notch: Her Zaman"
        case .off:
            return "Notch: Kapalı"
        }
    }

    private var notchStatusTooltip: String {
        if !agentNotchMonitor.isRunning && agentNotchMonitor.isInstalled {
            return "AgentNotch çalışmıyor — başlatmak için tıkla"
        }
        return "Notch gösterim modunu değiştir: Sadece Arka Planda / Her Zaman / Kapalı"
    }

    private func cycleNotchMode() {
        switch engine.preferences.notchDisplayMode {
        case .backgroundOnly:
            engine.preferences.notchDisplayMode = .always
        case .always:
            engine.preferences.notchDisplayMode = .off
        case .off:
            engine.preferences.notchDisplayMode = .backgroundOnly
        }
    }
}
