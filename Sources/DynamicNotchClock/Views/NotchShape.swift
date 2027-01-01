import AppKit
import SwiftUI

// MARK: - Design Tokens & Smooth Apple Glide Motion (Critically Damped, Zero Bounce)

enum NotchTheme {
    /// Apple Dynamic Island / macOS 27.3 Live Activities vibrant amber-orange accent
    static let accentOrange = Color(red: 1.0, green: 0.623, blue: 0.039)
    static let accentAmberBright = Color(red: 1.0, green: 0.72, blue: 0.16)
    static let accentOrangeDarkFill = Color(red: 0.30, green: 0.18, blue: 0.02)
    static let accentOrangeSoft = Color(red: 1.0, green: 0.623, blue: 0.039).opacity(0.22)
    static let accentGreen = Color(red: 0.188, green: 0.820, blue: 0.345)
    static let accentRed = Color(red: 1.0, green: 0.271, blue: 0.227)
    static let darkGrayControl = Color(white: 0.22)
    static let pillControlBg = Color.white.opacity(0.14)
    static let subtleText = Color.white.opacity(0.62)

    /// macOS 27.3 Liquid Glass specular rim for Live Activity Timer pills & cards
    static func liveActivityGlassRim(isRunning: Bool) -> LinearGradient {
        if isRunning {
            return LinearGradient(
                colors: [
                    Color(red: 1.0, green: 0.82, blue: 0.44).opacity(0.62),
                    Color.white.opacity(0.18),
                    accentOrange.opacity(0.18)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        } else {
            return LinearGradient(
                colors: [
                    Color.white.opacity(0.34),
                    Color.white.opacity(0.12),
                    Color.white.opacity(0.06)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }
    }

    /// macOS 27.3 Liquid Glass internal top highlight sheen
    static func liveActivityGlassSheen(isRunning: Bool) -> LinearGradient {
        LinearGradient(
            colors: [
                isRunning
                    ? Color(red: 1.0, green: 0.78, blue: 0.36).opacity(0.14)
                    : Color.white.opacity(0.10),
                Color.white.opacity(0.03),
                Color.clear
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    /// Velvety, relaxed Apple Glide for hover, banners, and compact morphs (zero bounce)
    static func capsuleSpring(reduceMotion: Bool) -> Animation {
        if reduceMotion {
            return .easeInOut(duration: 0.16)
        }
        return .timingCurve(0.16, 1.0, 0.30, 1.0, duration: 0.36)
    }

    /// Silky macOS Control Center glide for opening & closing the Dashboard
    static func dashboardSpring(reduceMotion: Bool) -> Animation {
        if reduceMotion {
            return .easeInOut(duration: 0.18)
        }
        return .timingCurve(0.16, 1.0, 0.30, 1.0, duration: 0.42)
    }

    /// Smooth zero-overshoot glide for segmented tab pill & tab content transitions
    static func tabBounceSpring(reduceMotion: Bool) -> Animation {
        if reduceMotion {
            return .easeInOut(duration: 0.14)
        }
        return .timingCurve(0.18, 1.0, 0.30, 1.0, duration: 0.32)
    }

    static func quickSpring(reduceMotion: Bool) -> Animation {
        if reduceMotion {
            return .easeInOut(duration: 0.12)
        }
        return .timingCurve(0.18, 1.0, 0.30, 1.0, duration: 0.28)
    }

    static func wheelSpring(reduceMotion: Bool) -> Animation {
        if reduceMotion {
            return .easeInOut(duration: 0.12)
        }
        return .timingCurve(0.18, 1.0, 0.30, 1.0, duration: 0.28)
    }
}

// MARK: - macOS 13+ Native Liquid Glass Backdrop (Authentic macOS 27.3 Live Activity Material)

final class PassthroughVisualEffectView: NSVisualEffectView {
    override func hitTest(_ point: NSPoint) -> NSView? {
        nil
    }
}

struct LiquidGlassBackdrop: NSViewRepresentable {
    var material: NSVisualEffectView.Material = .hudWindow
    var isLight: Bool = false

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = PassthroughVisualEffectView()
        view.material = material
        view.blendingMode = .behindWindow
        view.state = .active
        view.isEmphasized = true
        view.appearance = NSAppearance(named: isLight ? .aqua : .darkAqua)
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        if nsView.material != material {
            nsView.material = material
        }
        let targetAppearance = NSAppearance(named: isLight ? .aqua : .darkAqua)
        if nsView.appearance?.name != targetAppearance?.name {
            nsView.appearance = targetAppearance
        }
    }
}

// MARK: - Subtle Native Tactile Button Style (Zero Rubber Bounce)

struct BouncyPressButtonStyle: ButtonStyle {
    var scale: CGFloat = 0.95

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1.0)
            .opacity(configuration.isPressed ? 0.85 : 1.0)
            .animation(.timingCurve(0.20, 1.0, 0.32, 1.0, duration: 0.16), value: configuration.isPressed)
    }
}

// MARK: - 0ms Instant Click Overlay (Non-Zero Alpha Native Button + 0ms MouseDown DragGesture)

struct InstantClickOverlay: View {
    let action: () -> Void
    @State private var lastFireTime: TimeInterval = 0

    private func fireOnce() {
        let now = CACurrentMediaTime()
        guard now - lastFireTime > 0.18 else { return }
        lastFireTime = now
        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
        action()
    }

    var body: some View {
        Button {
            fireOnce()
        } label: {
            Color.white.opacity(0.001)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    fireOnce()
                }
        )
    }
}
