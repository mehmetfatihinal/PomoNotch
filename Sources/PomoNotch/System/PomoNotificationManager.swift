import AppKit
import Foundation
import PomoNotchCore
import UserNotifications

/// Delivers macOS notifications and plays alert sounds when Pomodoro phases finish.
@MainActor
final class PomoNotificationManager: NSObject, UNUserNotificationCenterDelegate {
    private let hasAppBundle: Bool
    var onNotificationClicked: (() -> Void)?

    override init() {
        self.hasAppBundle = Bundle.main.bundleURL.pathExtension == "app"
        super.init()
        if hasAppBundle {
            let center = UNUserNotificationCenter.current()
            center.delegate = self
            center.requestAuthorization(options: [.alert, .sound]) { _, _ in }
        }
    }

    func handleCompletion(event: PomodoroCompletionEvent, preferences: PomodoroPreferences) {
        playSound(preferences.soundPreset, volume: preferences.soundVolume)
        guard preferences.notificationsEnabled else { return }

        let title: String
        let body: String
        switch event.completedPhase {
        case .focus:
            title = "Ders Tamamlandı! (\(event.completedMinutes) dk)"
            let nextText = event.autoStartedNext
                ? "\(event.nextPhase.displayName) otomatik başladı."
                : "\(event.nextPhase.displayName) için hazırsın."
            body = "\(event.lessonTitle) · Bugün \(event.completedLessonsToday) ders (Toplam \(event.totalCompletedLessons)). \(nextText)"
        case .shortBreak, .longBreak:
            title = "\(event.completedPhase.displayName) Bitti!"
            body = event.autoStartedNext
                ? "Yeni ders otomatik başlatıldı."
                : "Yeni derse başlamak için tıkla."
        }

        postBanner(
            identifier: "pomonotch.phase.\(UUID().uuidString)",
            title: title,
            body: body
        )
    }

    func sendTestAlert(sound: PomoSoundPreset, volume: Double) {
        playSound(sound, volume: volume)
        postBanner(
            identifier: "pomonotch.test.\(UUID().uuidString)",
            title: "PomoNotch Bildirim Testi",
            body: "Süre bitiminde \(sound.label) sesi ve bildirim bu şekilde çalışacak."
        )
    }

    func playSound(_ preset: PomoSoundPreset, volume: Double) {
        guard let name = preset.systemSoundName else { return }
        if let sound = NSSound(named: NSSound.Name(name)) {
            sound.stop()
            sound.volume = Float(max(0.05, min(1.0, volume)))
            sound.play()
        }
    }

    private func postBanner(identifier: String, title: String, body: String) {
        guard hasAppBundle else { return }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request) { _ in }
    }

    // MARK: - UNUserNotificationCenterDelegate

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .list])
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        Task { @MainActor [weak self] in
            self?.onNotificationClicked?()
        }
        completionHandler()
    }
}
