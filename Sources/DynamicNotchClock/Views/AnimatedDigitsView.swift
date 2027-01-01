import SwiftUI

enum DigitRollDirection {
    case up
    case down
}

/// True vertical drum-wheel numeric transition inspired by iOS Dynamic Island & Apple Watch.
/// Each numeric digit rolls smoothly across a 0-9 wheel with soft top/bottom edge fade,
/// elastic spring physics, zero overlapping text, and full macOS Reduce Motion support.
struct AnimatedRollingDigitsView: View {
    let text: String
    let font: Font
    let fontSize: CGFloat
    let color: Color
    var direction: DigitRollDirection = .up
    var animateFractionalDigits: Bool = false
    var reduceMotionOverride: Bool = false

    @Environment(\.accessibilityReduceMotion) private var envReduceMotion

    init(
        text: String,
        font: Font,
        fontSize: CGFloat = 16,
        color: Color,
        direction: DigitRollDirection = .up,
        animateFractionalDigits: Bool = false,
        reduceMotionOverride: Bool = false
    ) {
        self.text = text
        self.font = font
        self.fontSize = fontSize
        self.color = color
        self.direction = direction
        self.animateFractionalDigits = animateFractionalDigits
        self.reduceMotionOverride = reduceMotionOverride
    }

    private var shouldReduceMotion: Bool {
        envReduceMotion || reduceMotionOverride
    }

    private var dotIndex: Int? {
        Array(text).firstIndex(of: ".")
    }

    var body: some View {
        if direction == .down {
            // Native default macOS Clock / macOS 27.3 Live Activity Timer numeric animation
            if #available(macOS 14.0, *) {
                Text(text)
                    .font(font.monospacedDigit())
                    .foregroundColor(color)
                    .contentTransition(.numericText(countsDown: true))
                    .animation(
                        shouldReduceMotion ? nil : .snappy(duration: 0.30, extraBounce: 0.0),
                        value: text
                    )
                    .fixedSize(horizontal: true, vertical: false)
                    .accessibilityLabel(text)
            } else {
                Text(text)
                    .font(font.monospacedDigit())
                    .foregroundColor(color)
                    .animation(
                        shouldReduceMotion ? nil : .easeInOut(duration: 0.22),
                        value: text
                    )
                    .fixedSize(horizontal: true, vertical: false)
                    .accessibilityLabel(text)
            }
        } else {
            wheelBody
        }
    }

    private var wheelBody: some View {
        let chars = Array(text)
        let count = chars.count

        return HStack(spacing: 0) {
            ForEach(Array(chars.enumerated()), id: \.offset) { index, char in
                let placeID = count - 1 - index
                let isFractional: Bool = {
                    if let dot = dotIndex {
                        return index > dot
                    }
                    return false
                }()

                if let digitValue = char.wholeNumberValue, (!isFractional || animateFractionalDigits) {
                    NumericWheelDigit(
                        value: digitValue,
                        font: font,
                        fontSize: fontSize,
                        color: color,
                        reduceMotion: shouldReduceMotion
                    )
                    .id("digit-\(placeID)")
                } else {
                    Text(String(char))
                        .font(font.monospacedDigit())
                        .foregroundColor(color)
                        .frame(height: ceil(fontSize * 1.18))
                        .id("sep-\(placeID)-\(char)")
                }
            }
        }
        .fixedSize(horizontal: true, vertical: false)
        .accessibilityLabel(text)
    }
}

private struct NumericWheelDigit: View {
    let value: Int
    let font: Font
    let fontSize: CGFloat
    let color: Color
    let reduceMotion: Bool

    private var slotHeight: CGFloat {
        ceil(fontSize * 1.18)
    }

    var body: some View {
        Text("8")
            .font(font.monospacedDigit())
            .opacity(0)
            .frame(height: slotHeight)
            .overlay(alignment: .top) {
                VStack(spacing: 0) {
                    ForEach(0..<10, id: \.self) { num in
                        Text("\(num)")
                            .font(font.monospacedDigit())
                            .foregroundColor(color)
                            .frame(height: slotHeight, alignment: .center)
                    }
                }
                .offset(y: -CGFloat(max(0, min(9, value))) * slotHeight)
                .animation(NotchTheme.wheelSpring(reduceMotion: reduceMotion), value: value)
            }
            .frame(height: slotHeight)
            .clipped()
            .mask(
                LinearGradient(
                    stops: [
                        .init(color: .clear, location: 0.0),
                        .init(color: .black, location: 0.14),
                        .init(color: .black, location: 0.86),
                        .init(color: .clear, location: 1.0)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
    }
}
