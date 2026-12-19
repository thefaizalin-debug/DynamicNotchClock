import SwiftUI

// MARK: - Design Tokens & Juicy Velocity-Preserving Bouncy Springs

enum NotchTheme {
    /// Apple Dynamic Island / WatchOS vibrant amber-orange accent
    static let accentOrange = Color(red: 1.0, green: 0.623, blue: 0.039)
    static let accentOrangeDarkFill = Color(red: 0.30, green: 0.18, blue: 0.02)
    static let accentOrangeSoft = Color(red: 1.0, green: 0.623, blue: 0.039).opacity(0.22)
    static let accentGreen = Color(red: 0.188, green: 0.820, blue: 0.345)
    static let accentRed = Color(red: 1.0, green: 0.271, blue: 0.227)
    static let darkGrayControl = Color(white: 0.22)
    static let pillControlBg = Color.white.opacity(0.14)
    static let subtleText = Color.white.opacity(0.62)

    /// Liquid bouncy spring for hover expand & collapse (damping ratio ~0.64)
    static func capsuleSpring(reduceMotion: Bool) -> Animation {
        if reduceMotion {
            return .easeInOut(duration: 0.16)
        }
        return .interpolatingSpring(mass: 0.80, stiffness: 220, damping: 17.0)
    }

    /// Juicy elastic bouncy spring for click-to-open & collapse (damping ratio ~0.58 -> visible Apple-style bounce!)
    static func dashboardSpring(reduceMotion: Bool) -> Animation {
        if reduceMotion {
            return .easeInOut(duration: 0.18)
        }
        return .interpolatingSpring(mass: 0.85, stiffness: 210, damping: 15.5)
    }

    /// Bouncy elastic spring for segmented tab pill glide & tab content transitions
    static func tabBounceSpring(reduceMotion: Bool) -> Animation {
        if reduceMotion {
            return .easeInOut(duration: 0.14)
        }
        return .interpolatingSpring(mass: 0.72, stiffness: 240, damping: 17.5)
    }

    static func quickSpring(reduceMotion: Bool) -> Animation {
        if reduceMotion {
            return .easeInOut(duration: 0.12)
        }
        return .interpolatingSpring(mass: 0.62, stiffness: 280, damping: 20.0)
    }

    static func wheelSpring(reduceMotion: Bool) -> Animation {
        if reduceMotion {
            return .easeInOut(duration: 0.10)
        }
        return .interpolatingSpring(mass: 0.72, stiffness: 230, damping: 18.5)
    }
}

// MARK: - Bouncy Tactile Button Style

struct BouncyPressButtonStyle: ButtonStyle {
    var scale: CGFloat = 0.93

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1.0)
            .opacity(configuration.isPressed ? 0.88 : 1.0)
            .animation(.interpolatingSpring(mass: 0.50, stiffness: 320, damping: 18), value: configuration.isPressed)
    }
}
