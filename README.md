<p align="center">
  <img src="assets/icon.png" alt="PomoNotch Icon" width="128" height="128" />
</p>

<h1 align="center">PomoNotch</h1>

<p align="center">
  <strong>Native macOS 26 (Tahoe) Liquid Glass Pomodoro focus timer with live AgentNotch integration.</strong><br/>
  Customize study &amp; break cycles, tag subjects, track daily and all-time completed lessons, and mirror your live countdown straight into your MacBook notch when running in the background.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-26%20Tahoe-000000?logo=apple&logoColor=white" alt="macOS 26 Tahoe" />
  <img src="https://img.shields.io/badge/Swift-6.2+-F05138?logo=swift&logoColor=white" alt="Swift 6.2+" />
  <img src="https://img.shields.io/badge/UI-Liquid%20Glass-FF6B57" alt="Liquid Glass" />
  <img src="https://img.shields.io/badge/License-MIT-34C759" alt="MIT License" />
</p>

<p align="center">
  <a href="#features">Features</a> •
  <a href="#agentnotch-live-bridge">AgentNotch Bridge</a> •
  <a href="#battery--performance">Battery</a> •
  <a href="#installation">Installation</a> •
  <a href="#architecture">Architecture</a> •
  <a href="#türkçe-özet">🇹🇷 Türkçe Özet</a>
</p>

---

## Features

### Native Liquid Glass Focus Timer
- **Inline Duration Controls:** Adjust focus, short break, and long break durations right on the main timer screen or fine-tune every setting under **Süre & Ayarlar**.
- **Built-In Study Profiles:** Switch between **Klasik** (`25/5/15`), **Derin Odak** (`50/10/20`), **Ders Bloğu** (`45/10/20`), and **Hızlı Sprint** (`15/3/10`) in one click, or configure custom cycles (`2–10` lessons per long break).
- **Drift-Free Wall-Clock Engine:** Uses exact `targetEndDate` wall-clock timestamps instead of fragile tick counters, so sleep/wake or background throttling never causes drift.
- **Quick Controls & Keyboard Shortcuts:** `Space` (Start / Pause), `⌘R` (Reset), `⌘→` (Skip phase), `+1 dk` quick extend while active, `⌘1/2/3` tab switching, and `⌘W` to tuck the window into the background without stopping the timer.

### Study Subjects, Lesson Totals & 7-Day Analytics
- **Subject Tagging:** Label each session (e.g., *Matematik*, *Kodlama*, *Okuma*, *İngilizce*) with one-click recent subject chips.
- **Daily & All-Time Counters:** Always shows today's completed lessons against your daily goal, all-time total lessons, total focus hours, and consecutive study streak.
- **Statistics Tab (`İstatistik`):** 7-day bar chart, per-subject breakdown with progress bars, and full completed lessons history stored locally in `~/Library/Application Support/PomoNotch/history.json`.

### Alerts & Automation
- **Auto-Transitions:** Independently toggle auto-start for breaks and next focus sessions.
- **macOS Notifications & Sounds:** Native `UNUserNotificationCenter` banners with selectable macOS system sound presets (`Glass`, `Hero`, `Ping`, `Pop`, `Purr`, `Submarine`, `Tink`, or Silent), volume control, and instant sound test.
- **Standalone Resilience:** Includes its own optional menu bar item (`Her Zaman`, `AgentNotch Kapalıyken`, or `Gizle`) that automatically shows the live countdown whenever [AgentNotch](https://github.com/mehmetfatihinal/AgentNotch) is closed.

---

## AgentNotch Live Bridge

PomoNotch pairs seamlessly with [AgentNotch](https://github.com/mehmetfatihinal/AgentNotch) using zero-polling atomic state files (`~/.cache/agentnotch/pomodoro-state.json`) and `DistributedNotificationCenter`:

- **Collapsed MacBook Notch:** Mirrors the live `MM:SS` countdown in the right notch ear and a compact circular progress ring in the left ear (when AI agents are idle). AI agent approvals and question banners always take priority.
- **Expanded HUD Control Strip:** Hovering or opening AgentNotch reveals a compact Liquid Glass Pomodoro strip with live countdown, lesson/cycle progress, and one-click **Pause/Resume**, **Skip**, and **Focus PomoNotch** buttons.
- **Flexible Notch Modes:** Choose **Sadece Arka Planda** (default — appears in the notch the instant you switch apps, hide with `⌘H`, or close with `⌘W`), **Her Zaman**, or **Kapalı**.
- **PID Liveness Guard:** AgentNotch verifies PomoNotch's PID and cleans up automatically if the app exits.

---

## Battery & Performance

Engineered specifically for all-day MacBook battery life:

| State | CPU | Wakeups/sec | Power Impact |
| :--- | :--- | :--- | :--- |
| **Background (mirrored in AgentNotch)** | `0.0%` | `0–1` | `0.0` (Deep Sleep until `targetEndDate`) |
| **Foreground (window open & ticking)** | `0.7–1.4%` | `0–1` | `0.8–1.4` |
| **Idle / Paused / Screen Asleep** | `0.0%` | `0` | `0.0` (Full App Nap) |

- **Adaptive Dual-Mode Scheduler:** When the window is closed, minimized, hidden (`⌘H`), occluded by another window, on another tab, or when the display sleeps, PomoNotch cancels 1Hz ticking and schedules a **single wake-free sleep** until exact phase completion.
- **Isolated Leaf Views & Quantized Ring:** Only the digits redraw at `1Hz` and the progress arc redraws in `1°` steps — surrounding Liquid Glass cards, blurs, and shadows are never re-evaluated on ticks.
- **Cached Analytics:** Daily, weekly, streak, and subject stats are cached and recomputed only on session completion, deletion, or calendar day rollover (`NSCalendarDayChanged`).

---

## Requirements

- **macOS 26.0 (Tahoe)** or later
- **Swift 6.2+** Command Line Tools (only required if building from source)
- Optional: [AgentNotch](https://github.com/mehmetfatihinal/AgentNotch) for MacBook notch mirroring

---

## Installation

### Option 1: One-Line Installer (Recommended)
Downloads the latest signed `.dmg` from [GitHub Releases](https://github.com/mehmetfatihinal/PomoNotch/releases/latest), installs `/Applications/PomoNotch.app`, and launches it:

```bash
curl -fsSL https://raw.githubusercontent.com/mehmetfatihinal/PomoNotch/main/scripts/install.sh | bash
```

### Option 2: Direct `.dmg` Download or Homebrew Cask
- Download **`PomoNotch-v1.0.0.dmg`** from [GitHub Releases](https://github.com/mehmetfatihinal/PomoNotch/releases) and drag `PomoNotch.app` into `Applications`.
- Or install using the included Homebrew Cask formula ([`Casks/pomonotch.rb`](Casks/pomonotch.rb)):
  ```bash
  brew install --cask ./Casks/pomonotch.rb
  ```

### Option 3: Build & Run from Source

```bash
git clone https://github.com/mehmetfatihinal/PomoNotch.git
cd PomoNotch

# 1. Run the standalone verification test suite (no Xcode required)
swift run PomoNotchSelfTests

# 2. Build and ad-hoc sign PomoNotch.app (also renders AppIcon.icns)
./scripts/build-app.sh

# 3. Copy to /Applications and launch
rm -rf /Applications/PomoNotch.app
ditto build/PomoNotch.app /Applications/PomoNotch.app
open /Applications/PomoNotch.app
```

---

## Architecture

```mermaid
flowchart LR
    Engine["PomodoroEngine (MainActor)"] -->|"Atomic JSON (on transitions only)"| State["~/.cache/agentnotch/pomodoro-state.json"]
    Engine -->|"DistributedNotification"| AgentNotch["AgentNotch Notch HUD"]
    State -->|"HookCacheWatcher"| AgentNotch
    AgentNotch -->|"Pause / Skip / Open App"| Cmd["pomodoro-command.json + DistributedNotification"]
    Cmd --> Engine
    Engine --> History["~/Library/Application Support/PomoNotch/history.json"]
    Engine --> UI["PomoNotch Liquid Glass Window & Menu Bar"]
```

### Project Layout

```text
PomoNotch/
├── Package.swift
├── LICENSE
├── assets/
│   └── icon.png                     # Rendered 1024x1024 Liquid Glass app icon
├── Casks/
│   └── pomonotch.rb                 # Homebrew Cask formula
├── scripts/
│   ├── build-app.sh                 # Release build, Info.plist, iconutil & codesign
│   ├── release.sh                   # Creates compressed PomoNotch-vX.Y.Z.dmg + SHA-256
│   ├── install.sh                   # One-line macOS installer from GitHub Releases
│   └── generate-icon.swift          # Programmatic 1024x1024 Liquid Glass AppIcon renderer
└── Sources/
    ├── PomoNotchCore/
    │   ├── Models/                  # PomodoroPhase, PomodoroPreferences, StudySessionRecord, IPC wire models
    │   ├── Storage/                 # HistoryStore (JSON + 7d/streak/subject analytics), AgentNotchBridge
    │   └── Engine/                  # PomodoroEngine (wall-clock adaptive low-power state machine)
    ├── PomoNotch/
    │   ├── PomoNotchMain.swift      # Entry point, window lifecycle, occlusion/sleep & keyboard shortcuts
    │   ├── Views/                   # MainContentView, TimerTabView, SettingsTabView, StatsTabView
    │   ├── System/                  # PomoMenuBarController, PomoNotificationManager
    │   └── Theme/                   # PomoTheme & AgentNotchStatusMonitor
    └── PomoNotchSelfTests/          # Standalone verification suite (CLT-compatible)
```

---

## Security & Privacy

- **100% Local-First:** Zero analytics, zero telemetry, zero network requests.
- **Zero Special System Permissions:** Requires no Accessibility or Screen Recording permissions.
- **Local Storage Only:** All preferences and study logs remain strictly on your Mac.

---

## Türkçe Özet

**PomoNotch**, macOS 26 (Tahoe) **Liquid Glass** tasarım diliyle SwiftUI ve AppKit kullanılarak geliştirilmiş, düşük pil tüketimli ve [AgentNotch](https://github.com/mehmetfatihinal/AgentNotch) ile canlı çift yönlü çalışabilen açık kaynaklı Pomodoro uygulamasıdır.

### Öne Çıkan Özellikler
- **Esnek Süre ve Döngü Ayarları:** Ana sayaç ekranından veya **Süre & Ayarlar** sekmesinden ders süresi, kısa mola, uzun mola, uzun mola döngüsü ve günlük ders hedefi kolayca ayarlanır; 4 hazır profil (`25/5/15`, `50/10/20`, `45/10/20`, `15/3/10`) içerir.
- **Ders Takibi & 7 Günlük İstatistikler:** Konu etiketi ekleme, bugün/toplam tamamlanan ders sayısı, toplam odak süresi, günlük seri (streak), son 7 gün sütun grafiği ve konulara göre dağılım.
- **Canlı AgentNotch Çentik Köprüsü:** Uygulama arka plana alındığında (`⌘W`, `⌘H` veya başka pencereye geçince) kalan süre otomatik olarak MacBook çentiğinde görünür; HUD açıldığında **Duraklat/Devam**, **Atla** ve **Uygulamayı Aç** kontrolleri sunar. AgentNotch kapalıysa menü çubuğunda kendi sayacını gösterir.
- **Pil Dostu Derin Uyku Mimarisi:** Arka planda notch'a aktarıldığında `0.0% CPU` ve `0–1 wakeup/sn` ile bitiş anına kadar derin uykuda bekler; pencere açıkken yalnızca rakamlar `1Hz`, halka ise `1°` adımlarla güncellenir.
- **Bildirimler & Otomasyon:** Otomatik mola/ders geçişi, yerel macOS bildirimleri ve seçilebilir sistem uyarı sesleri.

### Hızlı Kurulum
```bash
# Tek satırda indir, kur ve başlat
curl -fsSL https://raw.githubusercontent.com/mehmetfatihinal/PomoNotch/main/scripts/install.sh | bash
```

---

## License

Released under the [MIT License](LICENSE).
