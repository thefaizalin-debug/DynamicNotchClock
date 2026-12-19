import AppKit
import SwiftUI

enum RulerTimeUnit: String, CaseIterable, Identifiable {
    case minutes = "Min"
    case seconds = "Sec"

    var id: String { rawValue }
}

/// Progressive non-linear scale:
/// - 0 to 1 hr: 1-minute precision (wide, spacious scrubbing)
/// - 1 hr to 3 hr: 5-minute steps
/// - 3 hr to 12 hr: 15-minute steps
/// - 12 hr to 24 hr: 30-minute steps
enum RulerScale {
    static let minuteStops: [Int] = {
        var stops: [Int] = []
        stops.append(contentsOf: 1...60)
        stops.append(contentsOf: stride(from: 65, through: 180, by: 5))
        stops.append(contentsOf: stride(from: 195, through: 720, by: 15))
        stops.append(contentsOf: stride(from: 750, through: 1440, by: 30))
        return stops
    }()

    static let secondStops: [Int] = Array(1...60)

    static func stops(for unit: RulerTimeUnit) -> [Int] {
        switch unit {
        case .minutes: return minuteStops
        case .seconds: return secondStops
        }
    }

    static func nearestIndex(for value: Int, unit: RulerTimeUnit) -> Int {
        let list = stops(for: unit)
        var bestIdx = 0
        var bestDiff = Int.max
        for (idx, item) in list.enumerated() {
            let diff = abs(item - value)
            if diff < bestDiff {
                bestDiff = diff
                bestIdx = idx
            }
        }
        return bestIdx
    }

    static func isMajorTick(value: Int, unit: RulerTimeUnit) -> Bool {
        switch unit {
        case .seconds:
            return value == 1 || value % 5 == 0
        case .minutes:
            if value <= 60 {
                return value == 1 || value % 5 == 0
            } else if value <= 180 {
                return value % 30 == 0
            } else if value <= 720 {
                return value % 60 == 0
            } else {
                return value % 120 == 0
            }
        }
    }

    /// Clean pure numeric labels under ruler ticks (e.g. 5, 10, 60, 90, 120)
    static func tickLabel(value: Int, unit: RulerTimeUnit) -> String {
        "\(value)"
    }

    static func friendlyTitle(value: Int, unit: RulerTimeUnit) -> String {
        switch unit {
        case .seconds:
            return "\(value) sec"
        case .minutes:
            if value < 60 {
                return "\(value) min"
            }
            let hrs = value / 60
            let mins = value % 60
            let hrUnit = hrs == 1 ? "hr" : "hrs"
            if mins == 0 {
                return "\(hrs) \(hrUnit)"
            }
            return "\(hrs) \(hrUnit) \(mins) min"
        }
    }
}

/// Tall, bold, vertically-centered dark-gold Ruler Timer Picker.
/// When actively dragged, a tight directional glow radiates from the center selection strip
/// across only the next 4-5 sticks in the direction of movement, making those sticks gleam cleanly.
struct RulerTimerPickerView: View {
    @Binding var value: Int
    let unit: RulerTimeUnit
    let isLight: Bool
    let reduceMotion: Bool

    @State private var dragStartIndex: Int?
    @State private var liveDragOffset: CGFloat = 0
    @State private var lastTranslationX: CGFloat?

    /// Directional center-strip glow state (0 when stopped)
    @State private var glowIntensity: Double = 0
    @State private var glowDirection: CGFloat = 0 // -1 (left) ... +1 (right)
    @State private var glowDecayTask: Task<Void, Never>?

    private let tickSpacing: CGFloat = 6.2
    private let glowStickReach: CGFloat = 5.0

    /// Rich dark golden-yellow ruler palette
    static let rulerYellow = Color(red: 0.88, green: 0.60, blue: 0.03)
    private static let gleamingGold = Color(red: 1.0, green: 0.88, blue: 0.42)

    private var stops: [Int] {
        RulerScale.stops(for: unit)
    }

    private var currentIndex: Int {
        RulerScale.nearestIndex(for: value, unit: unit)
    }

    private var majorTickColor: Color {
        isLight ? Color(red: 0.78, green: 0.54, blue: 0.0) : Self.rulerYellow.opacity(0.92)
    }

    private var minorTickColor: Color {
        isLight ? Color(red: 0.78, green: 0.54, blue: 0.0).opacity(0.42) : Self.rulerYellow.opacity(0.45)
    }

    private var labelColor: Color {
        isLight ? Color(red: 0.62, green: 0.44, blue: 0.0) : Self.rulerYellow.opacity(0.72)
    }

    private var activeVisualIndex: CGFloat {
        let maxIdx = CGFloat(max(0, stops.count - 1))
        let raw = CGFloat(currentIndex) - (liveDragOffset / tickSpacing)
        return min(maxIdx, max(0, raw))
    }

    var body: some View {
        let trackShape = RoundedRectangle(cornerRadius: 14, style: .continuous)

        GeometryReader { geo in
            let midX = geo.size.width / 2.0
            let centerY: CGFloat = 38

            ZStack {
                // Tight, subtle side glow radiating ONLY 4-5 sticks from the center strip while moving
                if !reduceMotion && glowIntensity > 0.01 {
                    let reachWidth = glowStickReach * tickSpacing * 2.1
                    RadialGradient(
                        stops: [
                            .init(color: Self.gleamingGold.opacity(0.28 * glowIntensity), location: 0.0),
                            .init(color: Self.rulerYellow.opacity(0.11 * glowIntensity), location: 0.48),
                            .init(color: .clear, location: 1.0)
                        ],
                        center: .center,
                        startRadius: 1,
                        endRadius: reachWidth * 0.65
                    )
                    .frame(width: reachWidth, height: 68)
                    .position(x: midX + glowDirection * (tickSpacing * 2.3), y: centerY)
                    .allowsHitTesting(false)
                }

                // Vertically-Centered Bold Precision Ticks (4-5 sticks on moving side gleam smoothly)
                Canvas { context, size in
                    let center = size.width / 2.0
                    let current = activeVisualIndex
                    let labelY: CGFloat = 83
                    let list = stops

                    for idx in list.indices {
                        let delta = CGFloat(idx) - current
                        let x = center + delta * tickSpacing

                        if x < -28 || x > size.width + 28 { continue }

                        let tickValue = list[idx]
                        let isMajor = RulerScale.isMajorTick(value: tickValue, unit: unit)
                        let dist = abs(delta)
                        let isHighlighted = dist < 0.45

                        let tickHeight: CGFloat = isHighlighted ? 62 : (isMajor ? 54 : 38)
                        let tickWidth: CGFloat = isHighlighted ? 3.6 : (isMajor ? 3.0 : 2.1)
                        let rect = CGRect(
                            x: x - tickWidth / 2.0,
                            y: centerY - tickHeight / 2.0,
                            width: tickWidth,
                            height: tickHeight
                        )
                        let path = Path(roundedRect: rect, cornerRadius: tickWidth / 2.0)

                        // Compute stick-specific directional gleam for ONLY 4-5 sticks beside the center strip
                        var stickGlow: Double = 0
                        if !reduceMotion && glowIntensity > 0.01 && dist <= glowStickReach {
                            let sameDirection = (glowDirection > 0 && delta >= -0.5) || (glowDirection < 0 && delta <= 0.5)
                            if sameDirection {
                                let normalized = max(0.0, 1.0 - Double(dist / glowStickReach))
                                stickGlow = normalized * normalized * glowIntensity
                            }
                        }

                        // Soft micro-halo strictly behind each gleaming stick
                        if stickGlow > 0.04 {
                            let haloRect = rect.insetBy(dx: -2.2, dy: -2.5)
                            let haloPath = Path(roundedRect: haloRect, cornerRadius: (tickWidth + 4.4) / 2.0)
                            context.fill(haloPath, with: .color(Self.gleamingGold.opacity(0.28 * stickGlow)))
                        }

                        // Base stick
                        let baseColor: Color = isHighlighted ? Self.rulerYellow : (isMajor ? majorTickColor : minorTickColor)
                        context.fill(path, with: .color(baseColor))

                        // Luminous golden-white highlight overlay so the 4-5 sticks genuinely shine
                        if stickGlow > 0.02 {
                            context.fill(path, with: .color(Self.gleamingGold.opacity(0.85 * stickGlow)))
                        }

                        if isMajor {
                            let label = RulerScale.tickLabel(value: tickValue, unit: unit)
                            let labelText = Text(label)
                                .font(.system(size: 10.5, weight: (isHighlighted || stickGlow > 0.3) ? .bold : .medium, design: .rounded))
                                .foregroundColor(
                                    stickGlow > 0.25
                                        ? Self.gleamingGold
                                        : (isHighlighted ? Self.rulerYellow : labelColor)
                                )
                            context.draw(
                                labelText,
                                at: CGPoint(x: x, y: labelY),
                                anchor: .center
                            )
                        }
                    }
                }
                .mask(
                    LinearGradient(
                        stops: [
                            .init(color: .clear, location: 0.0),
                            .init(color: .black, location: 0.12),
                            .init(color: .black, location: 0.88),
                            .init(color: .clear, location: 1.0)
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )

                // Bold Fixed Center Selection Strip (source of the glow)
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: glowIntensity > 0.05
                                ? [Self.gleamingGold, Self.rulerYellow]
                                : [Self.rulerYellow, Self.rulerYellow],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: 3.8, height: 64)
                    .shadow(color: Self.gleamingGold.opacity(0.18 + glowIntensity * 0.55), radius: 5, x: 0, y: 0)
                    .position(x: midX, y: centerY)
                    .allowsHitTesting(false)
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 1)
                    .onChanged { gesture in
                        let list = stops
                        guard !list.isEmpty else { return }

                        if dragStartIndex == nil {
                            dragStartIndex = currentIndex
                        }

                        let tx = gesture.translation.width
                        let dx = tx - (lastTranslationX ?? tx)
                        lastTranslationX = tx

                        if abs(dx) > 0.35 {
                            let dir: CGFloat = dx > 0 ? 1.0 : -1.0
                            let speedFactor = min(1.0, max(0.55, Double(abs(dx)) / 9.0))
                            withAnimation(.easeOut(duration: 0.12)) {
                                glowDirection = dir
                                glowIntensity = speedFactor
                            }
                            scheduleGlowFadeOut()
                        }

                        let startIdx = dragStartIndex ?? currentIndex
                        let deltaTicks = Int((-tx / tickSpacing).rounded())
                        let clampedIdx = min(list.count - 1, max(0, startIdx + deltaTicks))
                        let newValue = list[clampedIdx]

                        if newValue != value {
                            value = newValue
                            NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
                        }

                        let consumedPixels = CGFloat(clampedIdx - startIdx) * tickSpacing
                        liveDragOffset = tx + consumedPixels
                    }
                    .onEnded { _ in
                        dragStartIndex = nil
                        lastTranslationX = nil
                        fadeOutGlowNow()
                        withAnimation(NotchTheme.quickSpring(reduceMotion: reduceMotion)) {
                            liveDragOffset = 0
                        }
                    }
            )
        }
        .frame(height: 98)
        .background(
            trackShape
                .fill(isLight ? Color.black.opacity(0.04) : Color.white.opacity(0.035))
        )
        .clipShape(trackShape)
        .overlay(
            trackShape
                .stroke(
                    isLight ? Color.black.opacity(0.08) : Self.rulerYellow.opacity(0.14),
                    lineWidth: 0.8
                )
        )
    }

    private func scheduleGlowFadeOut() {
        glowDecayTask?.cancel()
        glowDecayTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 110_000_000)
            guard !Task.isCancelled else { return }
            fadeOutGlowNow()
        }
    }

    private func fadeOutGlowNow() {
        glowDecayTask?.cancel()
        glowDecayTask = nil
        withAnimation(.easeOut(duration: 0.24)) {
            glowIntensity = 0
        }
    }
}
