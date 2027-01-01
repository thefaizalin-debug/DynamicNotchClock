<p align="center">
  <img src="Resources/AppIcon.png" width="112" height="112" alt="Dynamic Notch Clock Icon" />
</p>

<h1 align="center">Dynamic Notch Clock</h1>

<p align="center">
  <strong>A native macOS Dynamic Island and Liquid Glass clock utility — stopwatch, radial dial timer, alarms, live system pills, and Quick Drop Tray.</strong>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-13.0%2B-black?style=flat-square&logo=apple" alt="macOS 13.0+" />
  <img src="https://img.shields.io/badge/Swift-5.9%20%2F%206.0-F05138?style=flat-square&logo=swift&logoColor=white" alt="Swift" />
  <img src="https://img.shields.io/badge/Architecture-Intel%20x86__64%20%26%20Apple%20Silicon-0A84FF?style=flat-square" alt="Intel and Apple Silicon" />
  <img src="https://img.shields.io/badge/Dependencies-Zero-30D158?style=flat-square" alt="Zero dependencies" />
  <img src="https://img.shields.io/badge/License-MIT-amber?style=flat-square" alt="MIT License" />
</p>

---

Dynamic Notch Clock brings a native Dynamic Island-inspired experience to macOS, including Intel Macs, Hackintosh systems, and external displays. It is built with Swift, SwiftUI, and AppKit, with no third-party package dependencies.

## Highlights

- **Dynamic Notch and Liquid Glass dashboard:** a compact, pitch-black notch-style pill that expands into a translucent dashboard.
- **Interactive radial timer:** a glowing circular dial with precision ticks, drag and scroll input, minute/second modes, quick presets, and a live countdown ring.
- **Live timer controls:** pause, resume, add one minute, cancel, and view the expected end time from the hover card.
- **Multiple activities:** separate compact cards for concurrent stopwatch and timer activity.
- **Ringing alerts:** animated alarm and timer-finished presentation with snooze and stop actions.
- **Stopwatch with lap analytics:** tabular time display with fastest and slowest lap highlighting.
- **Flexible alarms:** custom time and label, weekday or date-based repeats, system alert sounds, and configurable snooze duration.
- **Live system indicators:** battery status, Bluetooth device connection and battery information, and a Keep Mac Awake control.
- **Quick Drop Tray:** stage files at the notch and drag them back into another app.
- **Desktop-aware behavior:** fullscreen auto-hide, cursor-aware collapse, multi-display support, and smooth animations.

## Requirements

- macOS 13.0 (Ventura) or later.
- Xcode Command Line Tools (xcode-select --install).
- Intel (x86_64) or Apple Silicon (arm64) Mac. Hackintosh compatibility depends on the system configuration.

## Build and install

Clone the repository:

    git clone https://github.com/thefaizalin-debug/DynamicNotchClock.git
    cd DynamicNotchClock
    chmod +x build_app.sh
    ./build_app.sh

The default build targets Intel. To select another architecture:

    ./build_app.sh --arm64
    ./build_app.sh --universal

Install and launch the generated app:

    cp -R dist/DynamicNotchClock.app /Applications/
    open /Applications/DynamicNotchClock.app

The build script assembles the app bundle, generates an AppIcon.icns when the macOS icon utilities are available, writes the app Info.plist, and applies an ad-hoc signature when codesign is available.

## Project structure

    DynamicNotchClock/
    ├── .github/workflows/build.yml
    ├── .gitignore
    ├── Package.swift
    ├── README.md
    ├── build_app.sh
    ├── Resources/
    │   └── AppIcon.png
    └── Sources/DynamicNotchClock/
        ├── AppDelegate.swift
        ├── DynamicNotchClockApp.swift
        ├── Models/ClockModels.swift
        ├── Managers/
        │   ├── ClockManager.swift
        │   ├── SystemIntegrationManager.swift
        │   └── SystemMonitorManager.swift
        ├── Window/NotchWindowController.swift
        └── Views/
            ├── AnimatedDigitsView.swift
            ├── CompactActivityViews.swift
            ├── DashboardView.swift
            ├── HoverPreviewViews.swift
            ├── NotchRootView.swift
            ├── NotchShape.swift
            ├── RadialTimerDialView.swift
            ├── RulerTimerPickerView.swift
            └── SystemBannerViews.swift

## Privacy and permissions

- **Local-first:** the app does not require an account or a remote service for its core features.
- **Bluetooth:** used for local accessory connection notifications and supported battery information.
- **Accessibility:** optional and not required for core clock, timer, alarm, or fullscreen auto-hide functionality.

## License

Released under the [MIT License](LICENSE).
