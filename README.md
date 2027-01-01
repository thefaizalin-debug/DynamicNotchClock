<p align="center">
  <img src="Resources/AppIcon.png" width="112" height="112" alt="Dynamic Notch Clock Icon" />
</p>

<h1 align="center">Dynamic Notch Clock</h1>

<p align="center">
  <strong>A native macOS Dynamic Island & Liquid Glass Clock utility — Stopwatch, Radial Dial Timer, Alarms, Live System Pills & Quick Drop Tray.</strong>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-13.0%2B-black?style=flat-square&logo=apple" alt="macOS 13.0+" />
  <img src="https://img.shields.io/badge/Swift-5.9%20%2F%206.0-F05138?style=flat-square&logo=swift&logoColor=white" alt="Swift" />
  <img src="https://img.shields.io/badge/Architecture-Intel%20x86__64%20%26%20Apple%20Silicon-0A84FF?style=flat-square" alt="Intel & Apple Silicon" />
  <img src="https://img.shields.io/badge/Dependencies-Zero-30D158?style=flat-square" alt="Zero Dependencies" />
  <img src="https://img.shields.io/badge/License-MIT-amber?style=flat-square" alt="MIT License" />
</p>

---

**Dynamic Notch Clock** brings an authentic, ultra-smooth **Dynamic Island + macOS Liquid Glass** experience to any Mac — including Intel Macs, Hackintoshes, and non-notched external displays. Built 100% natively in **Swift, SwiftUI, and AppKit** with zero third-party dependencies.

## Highlights

- **Authentic Pitch-Black Notch & Silky Liquid Glass Dashboard**: Sits flush at the top-center of your screen as a pure pitch-black notch pill in idle/compact/hover states, and smoothly cross-dissolves into a frosted **Liquid Glass** (`NSVisualEffectView`) dashboard when expanded.
- **Interactive Glowing Radial Dial Timer**: Apple Watch / Braun-inspired circular dial with 60 precision micro-ticks. Drag clockwise/anti-clockwise or scroll with your trackpad/mouse wheel to set time (1s–60s or 1m–12h), toggle `MIN` / `SEC` inside the ring, or tap 1-click presets (`1m`, `5m`, `15m`, `30m`). Transforms into a live draining countdown ring with native macOS numeric transitions.
- **macOS Live Activity Timer Hover Card**: Hovering an active timer reveals a spacious 2-row Live Activity card showing `Ends at` time, circular progress-ring **Pause/Play**, **`+1m`** quick boost, **Cancel**, and a collapse chevron.
- **Separate Floating Multi-Activity Cards**: Running a Stopwatch and Timer (or multiple Timers) simultaneously splits the hover preview into independent floating notch capsules with live controls for each activity.
- **iPhone Face ID Style Ringing Alert**: When an Alarm rings or a Timer finishes, the notch smoothly expands into a large Liquid Glass squircle (`246 × 252pt`) with concentric pulsing sonar rings, an animated glowing bell/timer hero icon, and instant-click **Snooze / `+1 min`** and **Stop** pills.
- **Pro Stopwatch with Lap Analytics**: Large `54pt` tabular readout with automatic **Fastest** (green) and **Slowest** (red) lap highlights.
- **Smart Alarms**: Custom time, label, repeat weekdays or specific date, macOS system alert sounds, and configurable snooze duration.
- **Live System Pills**:
  - **Flagship Capsule Battery Pill**: Translucent full-capsule battery indicator with smooth liquid gradient fill, dual-layer contrast percentage, and integrated charging bolt on plug/unplug/full/low events (also shown live in the idle hover preview).
  - **Bluetooth Device Pill**: Live connect/disconnect banner with circular battery ring via `IOBluetooth` & `IORegistry`.
  - **Keep Mac Awake (Caffeine)**: One-click `IOPMAssertion` toggle right in the dashboard header and menu bar.
- **Quick Drop Tray**: Drag files onto the notch to stage them temporarily and drag them back out into any app.
- **Zero-Interference Ergonomics**: Fullscreen auto-hide, auto-collapse when moving the cursor away, multi-display cursor-following, zero keyboard shortcut hijacking, and locked 60fps critically damped animations.

## Requirements

- **macOS 13.0 (Ventura)** or later
- **Xcode Command Line Tools** (`xcode-select --install`) to build from source
- Works natively on **Intel (`x86_64`)**, **Apple Silicon (`arm64`)**, and **Hackintosh** setups

## Build & Install from Source

```bash
git clone https://github.com/<your-username>/DynamicNotchClock.git
cd DynamicNotchClock
chmod +x build_app.sh
./build_app.sh
```

Install to `/Applications` and launch:

```bash
rm -rf /Applications/DynamicNotchClock.app
cp -R dist/DynamicNotchClock.app /Applications/
open /Applications/DynamicNotchClock.app
```

> **Note:** `build_app.sh` compiles the Release binary via Swift Package Manager, generates `AppIcon.icns` from `Resources/AppIcon.png`, writes `Info.plist` (including Bluetooth usage descriptions), and ad-hoc signs the `.app` bundle automatically.

## Architecture

```text
DynamicNotchClock/
├── Package.swift                                 # SwiftPM manifest (macOS 13+, zero dependencies)
├── build_app.sh                                  # Automated Release build, icon & .app bundler
├── Resources/
│   └── AppIcon.png                               # App icon source artwork
└── Sources/DynamicNotchClock/
    ├── DynamicNotchClockApp.swift                # MenuBarExtra entry point
    ├── AppDelegate.swift                         # Lifecycle & notch window controller bootstrap
    ├── Models/
    │   └── ClockModels.swift                     # Timer, Alarm, Lap, Banner & Formatter models
    ├── Managers/
    │   ├── ClockManager.swift                    # Central state, adaptive ticker & persistence
    │   ├── SystemMonitorManager.swift            # IOKit battery, IOBluetooth, Caffeine & Fullscreen
    │   └── SystemIntegrationManager.swift        # Launch at Login, sounds, Accessibility & Reduce Motion
    ├── Window/
    │   └── NotchWindowController.swift           # Borderless floating NSPanel, exact hit-rect & passthrough
    └── Views/
        ├── NotchRootView.swift                   # Morphing pitch-black notch <-> Liquid Glass shell
        ├── NotchShape.swift                      # Theme tokens, animations, PassthroughVisualEffectView
        ├── DashboardView.swift                   # Stopwatch, Radial Dial Timer, Alarm & Settings UI
        ├── RadialTimerDialView.swift             # Interactive 60-tick glowing circular dial
        ├── RulerTimerPickerView.swift            # Time scale & formatting helpers
        ├── CompactActivityViews.swift            # Compact live pills & Face ID style ringing alert
        ├── HoverPreviewViews.swift               # Idle, Stopwatch, Live Activity Timer & multi-cards
        ├── AnimatedDigitsView.swift              # Native macOS numericText & wheel digit animations
        └── SystemBannerViews.swift               # Flagship battery pill, Bluetooth ring, Caffeine & Drop Tray
```

## Privacy & Permissions

- **100% Local & Offline**: No telemetry, no analytics, no network calls.
- **Bluetooth**: Optional — used solely to detect local Bluetooth audio/accessory connect events and read battery percentages.
- **Accessibility**: Optional — not required for core clock, timer, alarm, or fullscreen auto-hide functionality.

## License

Released under the [MIT License](LICENSE).
