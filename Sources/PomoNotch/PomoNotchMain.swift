import AppKit
import Foundation
import PomoNotchCore
import SwiftUI

@main
@MainActor
enum PomoNotchEntry {
    static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.regular)
        let delegate = PomoAppDelegate()
        app.delegate = delegate
        withExtendedLifetime(delegate) {
            app.run()
        }
    }
}

@MainActor
@Observable
final class TabSelectionModel {
    var selectedTab: PomoMainTab = .timer
}

struct RootContainerView: View {
    @Bindable var engine: PomodoroEngine
    @Bindable var agentNotchMonitor: AgentNotchStatusMonitor
    @Bindable var tabModel: TabSelectionModel
    let onTestSound: (PomoSoundPreset, Double) -> Void
    let onTabChanged: (PomoMainTab) -> Void

    var body: some View {
        MainContentView(
            engine: engine,
            agentNotchMonitor: agentNotchMonitor,
            selectedTab: $tabModel.selectedTab,
            onTestSound: onTestSound
        )
        .onChange(of: tabModel.selectedTab, initial: true) { _, newTab in
            onTabChanged(newTab)
        }
    }
}

@MainActor
final class PomoAppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private let engine = PomodoroEngine()
    private let agentNotchMonitor = AgentNotchStatusMonitor()
    private let notificationManager = PomoNotificationManager()
    private let tabModel = TabSelectionModel()
    private var menuBarController: PomoMenuBarController?
    private var mainWindow: NSWindow?
    private var localKeyMonitor: Any?
    private var isScreenAwake: Bool = true
    private var workspaceObservers: [NSObjectProtocol] = []
    private var defaultObservers: [NSObjectProtocol] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupMainMenu()
        setupWindow()

        let menuBar = PomoMenuBarController(
            engine: engine,
            agentNotchMonitor: agentNotchMonitor,
            onShowWindow: { [weak self] in
                self?.showAndFocusMainWindow()
            }
        )
        self.menuBarController = menuBar
        menuBar.observeChanges()

        engine.onPhaseCompleted = { [weak self] event in
            guard let self else { return }
            self.notificationManager.handleCompletion(event: event, preferences: self.engine.preferences)
        }
        engine.onOpenAppRequested = { [weak self] in
            self?.showAndFocusMainWindow()
        }
        notificationManager.onNotificationClicked = { [weak self] in
            self?.showAndFocusMainWindow()
        }

        engine.startListeningForCommands()
        installPowerAndLifecycleObservers()
        installKeyboardShortcuts()

        showAndFocusMainWindow()
        syncBackgroundState()
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        syncBackgroundState()
    }

    func applicationDidResignActive(_ notification: Notification) {
        syncBackgroundState()
    }

    func applicationDidHide(_ notification: Notification) {
        syncBackgroundState()
    }

    func applicationDidUnhide(_ notification: Notification) {
        syncBackgroundState()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showAndFocusMainWindow()
        return true
    }

    func applicationWillTerminate(_ notification: Notification) {
        if let monitor = localKeyMonitor {
            NSEvent.removeMonitor(monitor)
            localKeyMonitor = nil
        }
        let wsCenter = NSWorkspace.shared.notificationCenter
        for obs in workspaceObservers { wsCenter.removeObserver(obs) }
        workspaceObservers.removeAll()
        let defCenter = NotificationCenter.default
        for obs in defaultObservers { defCenter.removeObserver(obs) }
        defaultObservers.removeAll()

        agentNotchMonitor.shutdown()
        engine.shutdown()
    }

    // MARK: - NSWindowDelegate

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        // Hide to background instead of quitting so the Pomodoro timer continues seamlessly in AgentNotch.
        sender.orderOut(nil)
        syncBackgroundState()
        return false
    }

    func windowDidMiniaturize(_ notification: Notification) {
        syncBackgroundState()
    }

    func windowDidDeminiaturize(_ notification: Notification) {
        syncBackgroundState()
    }

    func windowDidChangeOcclusionState(_ notification: Notification) {
        syncBackgroundState()
    }

    // MARK: - Window & Shortcuts

    private func setupWindow() {
        let rootView = RootContainerView(
            engine: engine,
            agentNotchMonitor: agentNotchMonitor,
            tabModel: tabModel,
            onTestSound: { [weak self] preset, vol in
                self?.notificationManager.sendTestAlert(sound: preset, volume: vol)
            },
            onTabChanged: { [weak self] _ in
                self?.syncBackgroundState()
            }
        )

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 510, height: 690),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = "PomoNotch"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        window.minSize = NSSize(width: 468, height: 620)
        window.appearance = NSAppearance(named: .darkAqua)
        window.backgroundColor = NSColor(red: 0.06, green: 0.07, blue: 0.10, alpha: 1.0)
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.contentView = NSHostingView(rootView: rootView)
        window.center()
        self.mainWindow = window
    }

    func showAndFocusMainWindow() {
        guard let window = mainWindow else { return }
        if window.isMiniaturized {
            window.deminiaturize(nil)
        }
        window.makeKeyAndOrderFront(nil)
        NSApp.unhide(nil)
        NSApp.activate(ignoringOtherApps: true)
        syncBackgroundState()
    }

    private func syncBackgroundState() {
        guard let window = mainWindow else {
            engine.setAppInBackground(true)
            engine.setWindowNeedsTicks(false)
            return
        }
        let windowVisible = !NSApp.isHidden && window.isVisible && !window.isMiniaturized
        let inBackground = !NSApp.isActive || !windowVisible
        let windowOnScreen = isScreenAwake && windowVisible && window.occlusionState.contains(.visible)
        engine.setAppInBackground(inBackground)
        engine.setWindowNeedsTicks(windowOnScreen && tabModel.selectedTab == .timer)
    }

    private func installPowerAndLifecycleObservers() {
        let wsCenter = NSWorkspace.shared.notificationCenter
        let sleepNames: [Notification.Name] = [
            NSWorkspace.screensDidSleepNotification,
            NSWorkspace.sessionDidResignActiveNotification
        ]
        for name in sleepNames {
            workspaceObservers.append(
                wsCenter.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                    Task { @MainActor [weak self] in
                        self?.isScreenAwake = false
                        self?.syncBackgroundState()
                    }
                }
            )
        }
        let wakeNames: [Notification.Name] = [
            NSWorkspace.screensDidWakeNotification,
            NSWorkspace.sessionDidBecomeActiveNotification,
            NSWorkspace.didWakeNotification
        ]
        for name in wakeNames {
            workspaceObservers.append(
                wsCenter.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                    Task { @MainActor [weak self] in
                        self?.isScreenAwake = true
                        self?.engine.refreshNow()
                        self?.syncBackgroundState()
                    }
                }
            )
        }
        defaultObservers.append(
            NotificationCenter.default.addObserver(
                forName: .NSCalendarDayChanged,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.engine.refreshAnalyticsForDayChange()
                }
            }
        )
    }

    private func installKeyboardShortcuts() {
        localKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            let keyCode = event.keyCode
            let mods = event.modifierFlags.intersection([.command, .control, .option, .shift])
            let consumed = MainActor.assumeIsolated { () -> Bool in
                guard let self else { return false }
                let isEditingText = (self.mainWindow?.firstResponder is NSTextView)

                // Space toggles Play / Pause when not typing inside a text field
                if keyCode == 49 && mods.isEmpty && !isEditingText {
                    self.engine.togglePlayPause()
                    return true
                }
                if mods == [.command] {
                    switch keyCode {
                    case 15: // Cmd+R -> Reset
                        self.engine.reset()
                        return true
                    case 124: // Cmd+Right -> Skip phase
                        self.engine.skipPhase()
                        return true
                    case 18: // Cmd+1
                        self.tabModel.selectedTab = .timer
                        return true
                    case 19: // Cmd+2
                        self.tabModel.selectedTab = .settings
                        return true
                    case 20: // Cmd+3
                        self.tabModel.selectedTab = .stats
                        return true
                    default:
                        break
                    }
                }
                return false
            }
            return consumed ? nil : event
        }
    }

    private func setupMainMenu() {
        let mainMenu = NSMenu()

        // App menu
        let appMenuItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "PomoNotch Hakkında", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "PomoNotch'u Gizle", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "PomoNotch'tan Çık", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appMenuItem.submenu = appMenu
        mainMenu.addItem(appMenuItem)

        // Edit menu (enables Cmd+C/V/X/A in the subject text field)
        let editMenuItem = NSMenuItem()
        let editMenu = NSMenu(title: "Düzen")
        editMenu.addItem(withTitle: "Geri Al", action: Selector(("undo:")), keyEquivalent: "z")
        editMenu.addItem(withTitle: "Kes", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "Kopyala", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "Yapıştır", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "Tümünü Seç", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editMenuItem.submenu = editMenu
        mainMenu.addItem(editMenuItem)

        // Window menu
        let windowMenuItem = NSMenuItem()
        let windowMenu = NSMenu(title: "Pencere")
        windowMenu.addItem(withTitle: "Arka Plana Al (Notch'ta Devam Et)", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        windowMenu.addItem(withTitle: "Simge Durumuna Küçült", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        windowMenuItem.submenu = windowMenu
        mainMenu.addItem(windowMenuItem)

        NSApp.mainMenu = mainMenu
    }
}
