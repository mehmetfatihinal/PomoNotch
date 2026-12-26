import AppKit
import Observation
import PomoNotchCore

/// Optional companion menu bar controller with zero-wakeup tracking when hidden or mirrored by AgentNotch.
@MainActor
final class PomoMenuBarController: NSObject {
    private let engine: PomodoroEngine
    private let agentNotchMonitor: AgentNotchStatusMonitor
    private let onShowWindow: () -> Void
    private var statusItem: NSStatusItem?
    private var lastSymbol: String?

    init(
        engine: PomodoroEngine,
        agentNotchMonitor: AgentNotchStatusMonitor,
        onShowWindow: @escaping () -> Void
    ) {
        self.engine = engine
        self.agentNotchMonitor = agentNotchMonitor
        self.onShowWindow = onShowWindow
        super.init()
    }

    func observeChanges() {
        withObservationTracking {
            let show = shouldShowStatusItem()
            let needsCountdown = show && isShowingLiveCountdown()
            _ = engine.isRunning
            _ = engine.isPaused
            _ = engine.phase
            _ = engine.isAppInBackground
            _ = engine.preferences.menuBarMode
            _ = engine.preferences.notchDisplayMode
            _ = agentNotchMonitor.isRunning
            // Only subscribe to 1Hz `remainingSeconds` changes when the menu bar is actually rendering the countdown.
            if needsCountdown {
                _ = engine.remainingSeconds
            }
        } onChange: { [weak self] in
            Task { @MainActor in
                self?.observeChanges()
            }
        }
        sync()
    }

    private func shouldShowStatusItem() -> Bool {
        switch engine.preferences.menuBarMode {
        case .always:
            return true
        case .whenAgentNotchClosed:
            return !agentNotchMonitor.isRunning
        case .hidden:
            return false
        }
    }

    private func isShowingLiveCountdown() -> Bool {
        let mirroredInNotch = agentNotchMonitor.isRunning && engine.isSentToNotch
        return engine.isActive && !mirroredInNotch
    }

    func sync() {
        let shouldShow = shouldShowStatusItem()
        let showsLiveCountdown = shouldShow && isShowingLiveCountdown()
        engine.setMenuBarNeedsTicks(showsLiveCountdown)

        if shouldShow {
            if statusItem == nil {
                let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
                if let button = item.button {
                    button.target = self
                    button.action = #selector(handleClick(_:))
                    button.sendAction(on: [.leftMouseDown, .rightMouseUp])
                    button.imagePosition = .imageLeading
                }
                statusItem = item
            }
            updateButton(showsLiveCountdown: showsLiveCountdown)
        } else if let existing = statusItem {
            NSStatusBar.system.removeStatusItem(existing)
            statusItem = nil
            lastSymbol = nil
        }
    }

    private func updateButton(showsLiveCountdown: Bool) {
        guard let button = statusItem?.button else { return }
        let symbolName: String
        if engine.isPaused {
            symbolName = "pause.circle.fill"
        } else if engine.isRunning {
            symbolName = engine.phase == .focus ? "timer" : "cup.and.saucer.fill"
        } else {
            symbolName = "timer"
        }

        if lastSymbol != symbolName {
            let img = NSImage(systemSymbolName: symbolName, accessibilityDescription: "PomoNotch")
            img?.isTemplate = true
            button.image = img
            lastSymbol = symbolName
        }

        let title = showsLiveCountdown ? " \(engine.formattedTime)" : ""
        if button.title != title {
            button.title = title
        }

        let phaseLabel = engine.phase.displayName
        let stateLabel = engine.isRunning ? "Çalışıyor" : (engine.isPaused ? "Duraklatıldı" : "Hazır")
        let tooltip = showsLiveCountdown
            ? "PomoNotch — \(phaseLabel) (\(stateLabel)) · \(engine.formattedTime)"
            : "PomoNotch — \(phaseLabel) (\(stateLabel))"
        if button.toolTip != tooltip {
            button.toolTip = tooltip
        }
    }

    @objc private func handleClick(_ sender: NSStatusBarButton) {
        if NSApp.currentEvent?.type == .rightMouseUp {
            showContextMenu()
        } else {
            onShowWindow()
        }
    }

    private func showContextMenu() {
        guard let statusItem else { return }
        // Refresh wall-clock countdown right before displaying the menu so time is exact even from deep sleep.
        engine.refreshNow()
        let menu = NSMenu()

        let showItem = NSMenuItem(title: "PomoNotch Penceresini Göster", action: #selector(menuShowWindow), keyEquivalent: "")
        showItem.target = self
        menu.addItem(showItem)

        menu.addItem(.separator())

        let toggleTitle = (engine.isRunning && !engine.isPaused) ? "Duraklat" : (engine.isPaused ? "Devam Et" : "Başlat")
        let toggleItem = NSMenuItem(title: "\(toggleTitle) (\(engine.formattedTime))", action: #selector(menuToggle), keyEquivalent: "")
        toggleItem.target = self
        menu.addItem(toggleItem)

        if engine.isActive {
            let extendItem = NSMenuItem(title: "+1 Dakika Ekle", action: #selector(menuExtend), keyEquivalent: "")
            extendItem.target = self
            menu.addItem(extendItem)
        }

        let skipItem = NSMenuItem(title: "Sonraki Aşamaya Atla", action: #selector(menuSkip), keyEquivalent: "")
        skipItem.target = self
        menu.addItem(skipItem)

        let resetItem = NSMenuItem(title: "Sıfırla", action: #selector(menuReset), keyEquivalent: "")
        resetItem.target = self
        menu.addItem(resetItem)

        menu.addItem(.separator())

        let summaryItem = NSMenuItem(
            title: "Bugün: \(engine.completedLessonsToday) ders · Toplam: \(engine.totalCompletedLessons) ders",
            action: nil,
            keyEquivalent: ""
        )
        summaryItem.isEnabled = false
        menu.addItem(summaryItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "Çıkış", action: #selector(menuQuit), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    @objc private func menuShowWindow() { onShowWindow() }
    @objc private func menuToggle() { engine.togglePlayPause() }
    @objc private func menuExtend() { engine.extend(minutes: 1) }
    @objc private func menuSkip() { engine.skipPhase() }
    @objc private func menuReset() { engine.reset() }
    @objc private func menuQuit() { NSApp.terminate(nil) }
}
