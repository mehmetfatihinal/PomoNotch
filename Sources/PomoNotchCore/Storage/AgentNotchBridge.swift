import Foundation

/// Handles bidirectional IPC between PomoNotch and AgentNotch via `~/.cache/agentnotch/` + DistributedNotifications.
public final class AgentNotchBridge: @unchecked Sendable {
    public let cacheDirectory: URL
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    public init(homeDirectory: URL = FileManager.default.homeDirectoryForCurrentUser) {
        self.cacheDirectory = homeDirectory.appendingPathComponent(".cache/agentnotch", isDirectory: true)
    }

    public var stateFileURL: URL {
        cacheDirectory.appendingPathComponent(PomodoroBridgeConstants.stateFileName)
    }

    public var commandFileURL: URL {
        cacheDirectory.appendingPathComponent(PomodoroBridgeConstants.commandFileName)
    }

    /// Atomically publishes the latest Pomodoro state and notifies AgentNotch immediately.
    public func publish(state: PomodoroBridgeState) {
        let fm = FileManager.default
        try? fm.createDirectory(at: cacheDirectory, withIntermediateDirectories: true)
        if let data = try? encoder.encode(state) {
            try? data.write(to: stateFileURL, options: .atomic)
        }
        DistributedNotificationCenter.default().postNotificationName(
            PomodoroBridgeConstants.stateChangedNotification,
            object: nil,
            userInfo: nil,
            deliverImmediately: true
        )
    }

    /// Removes the published state file and notifies AgentNotch (called on stop/reset/quit).
    public func clear() {
        try? FileManager.default.removeItem(at: stateFileURL)
        DistributedNotificationCenter.default().postNotificationName(
            PomodoroBridgeConstants.stateChangedNotification,
            object: nil,
            userInfo: nil,
            deliverImmediately: true
        )
    }

    /// Reads the latest command file written by AgentNotch, if any.
    public func readLatestCommand() -> PomodoroCommandPayload? {
        guard let data = try? Data(contentsOf: commandFileURL),
              let payload = try? decoder.decode(PomodoroCommandPayload.self, from: data) else {
            return nil
        }
        return payload
    }
}
