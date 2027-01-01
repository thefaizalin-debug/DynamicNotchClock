<p align="center">
  <img src="Resources/AppIcon.png" alt="Dynamic Notch Clock Icon" width="128" height="128" />
</p>

<h1 align="center">Dynamic Notch Clock</h1>

<p align="center">
  A lightweight, native Swift &amp; SwiftUI macOS Dynamic Capsule Clock with Stopwatch, Ruler Timer, and Alarms — built for Intel Macs, Hackintosh, and Apple Silicon.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-13.0%2B-000000?logo=apple&logoColor=white" alt="macOS 13.0+" />
  <img src="https://img.shields.io/badge/Swift-5.9%2B-F05138?logo=swift&logoColor=white" alt="Swift 5.9+" />
  <img src="https://img.shields.io/badge/Arch-x86__64%20%7C%20arm64-blue" alt="Architecture" />
  <img src="https://img.shields.io/badge/Dependencies-Zero-brightgreen" alt="Zero Dependencies" />
  <img src="https://img.shields.io/badge/License-MIT-yellow" alt="MIT License" />
</p>

---

## Features

- **Floating Dynamic Capsule**: Minimal pure-black pill anchored at the top-center of your screen (works seamlessly on both notched and non-notched displays).
- **Smooth Spring Physics & Rolling Digits**: 60fps velocity-preserving spring transitions, GPU-composited layers, and vertical drum-wheel rolling digits.
- **Hover Preview**:
  - **Idle**: Shows live time (`h:mm AM/PM`), centered date beneath the time digits, and quick-launch buttons for Stopwatch, Timer, and Alarm.
  - **Active**: Shows live running Timer or Stopwatch with one-click Pause/Resume and Stop controls.
- **Interactive Ruler Timer Picker**:
  - Progressive non-linear scale (`1m` steps up to 1 hr, `5m` up to 3 hr, `15m` up to 12 hr, `30m` up to 24 hr) plus a dedicated `Sec` (1–60s) mode.
  - Directional golden gleam along the center selection strip while dragging.
  - Multiple concurrent timers with independent Pause, Resume, and Cancel controls.
- **Stopwatch with Laps**: Start, Pause, Resume, Reset, and lap tracking with fastest/slowest highlights.
- **Alarms**: Multiple alarms with weekday repeat or specific date schedules, custom labels, macOS system sound previews, and an interactive ringing capsule banner with Snooze & Dismiss.
- **Native macOS Battery & Bluetooth Pills**: Instant Apple-style liquid battery pill (with percentage inside) on charge/low-battery events, and Bluetooth connect/disconnect pills with live device battery rings.
- **Quick Drop Tray (Notch File Shelf)**: Drag files or screenshots into the top-center notch to hold them temporarily, drag out to any app, or open the native macOS Share / AirDrop sheet.
- **Caffeine (Keep Awake) & Fullscreen Auto-Hide**: One-click native IOKit Keep Awake toggle in the dashboard header, plus automatic notch hiding when watching fullscreen video while idle.
- **Dashboard Keyboard Shortcuts**: `Esc` to collapse, `1`/`2`/`3` to switch tabs, `Space` to start/pause Stopwatch, `L` for Lap, and `R` to reset.
- **Reboot & Quit Persistence**: Wall-clock timestamp persistence ensures running stopwatches, timers, and alarms survive app quits, restarts, and shutdowns.
- **Zero Dependencies**: Built 100% with native Swift, SwiftUI, and AppKit.

## Requirements

- **macOS 13.0 (Ventura)** or later (Ventura, Sonoma, Sequoia)
- **Xcode 15+** or **Apple Command Line Tools** (`xcode-select --install`)

## Build & Install

```bash
git clone https://github.com/<your-username>/DynamicNotchClock.git
cd DynamicNotchClock
chmod +x build_app.sh
./build_app.sh
```

Build options:
- `./build_app.sh` — Native **Intel `x86_64`** release bundle (default)
- `./build_app.sh --arm64` — Native **Apple Silicon `arm64`** bundle
- `./build_app.sh --universal` — **Universal** (`x86_64` + `arm64`) bundle

### Install to Applications

```bash
rm -rf /Applications/DynamicNotchClock.app
cp -R dist/DynamicNotchClock.app /Applications/
touch /Applications/DynamicNotchClock.app
open /Applications/DynamicNotchClock.app
```

> **Tip**: Install to `/Applications` before enabling **Launch at Login** in the app's settings menu.

## Project Structure

```text
DynamicNotchClock/
├── Package.swift
├── build_app.sh
├── Resources/
│   └── AppIcon.png
└── Sources/DynamicNotchClock/
    ├── AppDelegate.swift
    ├── DynamicNotchClockApp.swift
    ├── Managers/
    │   ├── ClockManager.swift
    │   └── SystemIntegrationManager.swift
    ├── Models/
    │   └── ClockModels.swift
    ├── Views/
    │   ├── AnimatedDigitsView.swift
    │   ├── CompactActivityViews.swift
    │   ├── DashboardView.swift
    │   ├── HoverPreviewViews.swift
    │   ├── NotchRootView.swift
    │   ├── NotchShape.swift
    │   └── RulerTimerPickerView.swift
    └── Window/
        └── NotchWindowController.swift
```

## Permissions

- **Accessibility (Optional)**: Enables global click-outside detection to collapse the expanded dashboard from any window.
- **Reduce Motion**: Automatically respects *System Settings → Accessibility → Display → Reduce motion*.

## License

MIT — see [LICENSE](LICENSE) for details.
