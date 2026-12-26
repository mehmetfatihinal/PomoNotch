import AppKit
import Observation
import PomoNotchCore
import SwiftUI

extension PomodoroPhase {
    var accentColor: Color {
        switch self {
        case .focus:
            return Color(red: 1.00, green: 0.42, blue: 0.34)
        case .shortBreak:
            return Color(red: 0.24, green: 0.85, blue: 0.58)
        case .longBreak:
            return Color(red: 0.32, green: 0.68, blue: 1.00)
        }
    }

    var secondaryAccentColor: Color {
        switch self {
        case .focus:
            return Color(red: 1.00, green: 0.65, blue: 0.28)
        case .shortBreak:
            return Color(red: 0.16, green: 0.78, blue: 0.86)
        case .longBreak:
            return Color(red: 0.54, green: 0.48, blue: 1.00)
        }
    }

    var ringGradient: AngularGradient {
        AngularGradient(
            stops: [
                .init(color: accentColor, location: 0.0),
                .init(color: secondaryAccentColor, location: 0.55),
                .init(color: accentColor, location: 1.0)
            ],
            center: .center,
            startAngle: .degrees(-90),
            endAngle: .degrees(270)
        )
    }
}

/// Observes whether AgentNotch.app is currently running or installed on this Mac (zero polling).
@MainActor
@Observable
final class AgentNotchStatusMonitor {
    private(set) var isRunning: Bool = false
    private(set) var isInstalled: Bool = false

    @ObservationIgnored private var launchObserver: NSObjectProtocol?
    @ObservationIgnored private var terminateObserver: NSObjectProtocol?

    private static let appLocations: [URL] = [
        URL(fileURLWithPath: "/Applications/AgentNotch.app"),
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Applications/AgentNotch.app"),
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("projects/AgentNotch/build/AgentNotch.app")
    ]

    init() {
        refresh()
        let center = NSWorkspace.shared.notificationCenter
        launchObserver = center.addObserver(
            forName: NSWorkspace.didLaunchApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refresh()
            }
        }
        terminateObserver = center.addObserver(
            forName: NSWorkspace.didTerminateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refresh()
            }
        }
    }

    func shutdown() {
        let center = NSWorkspace.shared.notificationCenter
        if let launchObserver {
            center.removeObserver(launchObserver)
            self.launchObserver = nil
        }
        if let terminateObserver {
            center.removeObserver(terminateObserver)
            self.terminateObserver = nil
        }
    }

    func refresh() {
        isRunning = !NSRunningApplication.runningApplications(
            withBundleIdentifier: PomodoroBridgeConstants.agentNotchBundleId
        ).isEmpty
        isInstalled = installedAppURL() != nil
    }

    func installedAppURL() -> URL? {
        for url in Self.appLocations {
            if FileManager.default.fileExists(atPath: url.path) {
                return url
            }
        }
        return nil
    }

    func launchAgentNotch() {
        guard let url = installedAppURL() else { return }
        let config = NSWorkspace.OpenConfiguration()
        config.activates = false
        NSWorkspace.shared.openApplication(at: url, configuration: config) { [weak self] _, _ in
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(350))
                self?.refresh()
            }
        }
    }
}
