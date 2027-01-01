import AppKit
import SwiftUI

// MARK: - 1. Native macOS System Banner Views (Battery, Bluetooth, Caffeine)

struct SystemBannerCapsuleView: View {
    let event: SystemBannerEvent
    let reduceMotion: Bool

    var body: some View {
        switch event {
        case let .battery(percentage, isCharging, isPluggedIn, isLow):
            NativeBatteryBannerView(
                percentage: percentage,
                isCharging: isCharging,
                isPluggedIn: isPluggedIn,
                isLow: isLow,
                reduceMotion: reduceMotion
            )
        case let .bluetooth(deviceName, symbolName, isConnected, batteryPercent):
            NativeBluetoothBannerView(
                deviceName: deviceName,
                symbolName: symbolName,
                isConnected: isConnected,
                batteryPercent: batteryPercent,
                reduceMotion: reduceMotion
            )
        case let .caffeine(enabled):
            NativeCaffeineBannerView(enabled: enabled, reduceMotion: reduceMotion)
        }
    }
}

/// Flagship 2026 Android (One UI 7 / OxygenOS 15 / HyperOS 2) sleek full-capsule battery pill:
/// Translucent frosted pill track, smooth liquid gradient fill, crisp dual-layer contrast percentage,
/// and integrated charging lightning glyph inside the pill.
struct NativeMacBatteryGlyph: View {
    let percentage: Int
    let isCharging: Bool
    let isPluggedIn: Bool
    let isLow: Bool
    var reduceMotion: Bool = false
    var compact: Bool = false

    @State private var animatedRatio: CGFloat = 0

    private var targetRatio: CGFloat {
        CGFloat(max(6, min(100, percentage))) / 100.0
    }

    private var showChargingStyle: Bool {
        isCharging || isPluggedIn
    }

    private var fillGradient: LinearGradient {
        if showChargingStyle {
            return LinearGradient(
                colors: [
                    Color(red: 0.24, green: 0.94, blue: 0.48),
                    Color(red: 0.08, green: 0.76, blue: 0.36)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
        if isLow || percentage <= 10 {
            return LinearGradient(
                colors: [
                    Color(red: 1.0, green: 0.36, blue: 0.34),
                    Color(red: 0.90, green: 0.14, blue: 0.22)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
        if percentage <= 20 {
            return LinearGradient(
                colors: [
                    Color(red: 1.0, green: 0.84, blue: 0.20),
                    Color(red: 0.96, green: 0.62, blue: 0.04)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
        return LinearGradient(
            colors: [
                Color.white,
                Color(red: 0.89, green: 0.91, blue: 0.95)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    private var accentRimColor: Color {
        if showChargingStyle { return Color(red: 0.32, green: 0.96, blue: 0.56).opacity(0.55) }
        if isLow || percentage <= 10 { return Color(red: 1.0, green: 0.38, blue: 0.36).opacity(0.52) }
        if percentage <= 20 { return Color(red: 1.0, green: 0.80, blue: 0.18).opacity(0.50) }
        return Color.white.opacity(0.38)
    }

    private var pillWidth: CGFloat { compact ? 40 : 48 }
    private var pillHeight: CGFloat { compact ? 18 : 22 }

    private var fontSize: CGFloat {
        if compact {
            return percentage == 100 ? 9.5 : 10.5
        }
        return percentage == 100 ? 11.2 : 12.2
    }

    private var boltSize: CGFloat { compact ? 7.5 : 8.8 }

    @ViewBuilder
    private func pillLabel(foreground: Color) -> some View {
        HStack(spacing: 1.5) {
            Text(showChargingStyle ? "\(percentage)" : "\(percentage)%")
                .font(.system(size: fontSize, weight: .heavy, design: .rounded).monospacedDigit())
                .tracking(-0.3)
                .foregroundColor(foreground)

            if showChargingStyle {
                Image(systemName: "bolt.fill")
                    .font(.system(size: boltSize, weight: .black))
                    .foregroundColor(foreground)
            }
        }
    }

    var body: some View {
        let fillW = max(pillHeight * 0.45, pillWidth * animatedRatio)

        ZStack {
            // Layer 1: Translucent dark Android glass pill track + bright white text (for unfilled side)
            ZStack {
                Capsule(style: .continuous)
                    .fill(Color.white.opacity(0.18))
                pillLabel(foreground: .white.opacity(0.95))
            }
            .frame(width: pillWidth, height: pillHeight)

            // Layer 2: Vibrant liquid gradient fill + pure pitch-black text, masked to charge width
            ZStack {
                Capsule(style: .continuous)
                    .fill(fillGradient)
                // Soft top glass sheen inside the liquid fill
                Capsule(style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color.white.opacity(0.32), Color.clear],
                            startPoint: .top,
                            endPoint: .center
                        )
                    )
                pillLabel(foreground: .black.opacity(0.92))
            }
            .frame(width: pillWidth, height: pillHeight)
            .mask(
                HStack(spacing: 0) {
                    Rectangle()
                        .frame(width: fillW, height: pillHeight)
                    Spacer(minLength: 0)
                }
                .frame(width: pillWidth, height: pillHeight, alignment: .leading)
            )

            // Crisp flagship Android capsule rim
            Capsule(style: .continuous)
                .strokeBorder(accentRimColor, lineWidth: 1.0)
                .frame(width: pillWidth, height: pillHeight)
        }
        .frame(width: pillWidth, height: pillHeight)
        .clipShape(Capsule(style: .continuous))
        .onAppear {
            if reduceMotion {
                animatedRatio = targetRatio
            } else {
                animatedRatio = max(0.10, targetRatio * 0.68)
                withAnimation(.timingCurve(0.22, 1.0, 0.36, 1.0, duration: 0.32)) {
                    animatedRatio = targetRatio
                }
            }
        }
        .onChange(of: percentage) { _ in
            withAnimation(reduceMotion ? .default : .timingCurve(0.22, 1.0, 0.36, 1.0, duration: 0.24)) {
                animatedRatio = targetRatio
            }
        }
    }
}

private struct NativeBatteryBannerView: View {
    let percentage: Int
    let isCharging: Bool
    let isPluggedIn: Bool
    let isLow: Bool
    let reduceMotion: Bool
    @State private var appeared: Bool = false

    private var statusTitle: String {
        if isPluggedIn && percentage >= 100 { return "Charged" }
        if isCharging || isPluggedIn { return "Charging" }
        if isLow { return "Low Battery" }
        return "On Battery"
    }

    private var leadingSymbol: String {
        if isPluggedIn && percentage >= 100 { return "checkmark" }
        if isCharging || isPluggedIn { return "bolt.fill" }
        if isLow { return "exclamationmark.triangle.fill" }
        return "powerplug.fill"
    }

    private var leadingTint: Color {
        if isCharging || isPluggedIn {
            return Color(red: 0.20, green: 0.84, blue: 0.36)
        }
        if isLow {
            return percentage <= 10 ? Color(red: 1.0, green: 0.27, blue: 0.23) : NotchTheme.accentOrange
        }
        return Color.white.opacity(0.75)
    }

    var body: some View {
        HStack(spacing: 9) {
            // Native macOS charging / status badge icon on the left
            ZStack {
                Circle()
                    .fill(leadingTint.opacity(0.20))
                    .frame(width: 24, height: 24)

                Image(systemName: leadingSymbol)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(leadingTint)
                    .scaleEffect(appeared ? 1.0 : 0.72)
            }

            Text(statusTitle)
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundColor(.white.opacity(0.94))
                .lineLimit(1)

            Spacer(minLength: 8)

            NativeMacBatteryGlyph(
                percentage: percentage,
                isCharging: isCharging,
                isPluggedIn: isPluggedIn,
                isLow: isLow,
                reduceMotion: reduceMotion
            )
        }
        .padding(.horizontal, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear {
            withAnimation(reduceMotion ? .default : .timingCurve(0.22, 1.0, 0.36, 1.0, duration: 0.24)) {
                appeared = true
            }
        }
    }
}

private struct NativeBluetoothBannerView: View {
    let deviceName: String
    let symbolName: String
    let isConnected: Bool
    let batteryPercent: Int?
    let reduceMotion: Bool
    @State private var appeared: Bool = false
    @State private var ringProgress: CGFloat = 0

    private var badgeColor: Color {
        isConnected ? Color(red: 0.04, green: 0.52, blue: 1.0) : Color.white.opacity(0.28)
    }

    private func batteryColor(for pct: Int) -> Color {
        if pct <= 15 { return Color(red: 1.0, green: 0.27, blue: 0.23) }
        if pct <= 25 { return NotchTheme.accentOrange }
        return Color(red: 0.19, green: 0.84, blue: 0.36)
    }

    var body: some View {
        HStack(spacing: 10) {
            ZStack {
                if isConnected && !reduceMotion {
                    Circle()
                        .stroke(badgeColor.opacity(appeared ? 0.0 : 0.55), lineWidth: 1.5)
                        .frame(width: 28, height: 28)
                        .scaleEffect(appeared ? 1.42 : 0.92)
                }

                Circle()
                    .fill(badgeColor.opacity(isConnected ? 0.22 : 0.14))
                    .frame(width: 28, height: 28)

                Image(systemName: symbolName)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(isConnected ? Color(red: 0.34, green: 0.70, blue: 1.0) : .white.opacity(0.68))
                    .scaleEffect(appeared ? 1.0 : 0.75)
            }

            VStack(alignment: .leading, spacing: 0.5) {
                Text(deviceName)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .truncationMode(.tail)

                Text(isConnected ? "Connected" : "Disconnected")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundColor(isConnected ? Color(red: 0.19, green: 0.84, blue: 0.36) : .white.opacity(0.55))
            }

            Spacer(minLength: 6)

            if isConnected, let pct = batteryPercent {
                // Sleek Apple-style animated circular battery ring with percentage inside
                ZStack {
                    Circle()
                        .stroke(Color.white.opacity(0.18), lineWidth: 2.4)
                    Circle()
                        .trim(from: 0, to: ringProgress)
                        .stroke(
                            batteryColor(for: pct),
                            style: StrokeStyle(lineWidth: 2.4, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                    Text("\(pct)")
                        .font(.system(size: 9.5, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundColor(.white.opacity(0.95))
                }
                .frame(width: 26, height: 26)
                .onAppear {
                    let target = CGFloat(max(2, min(100, pct))) / 100.0
                    if reduceMotion {
                        ringProgress = target
                    } else {
                        withAnimation(.timingCurve(0.22, 1.0, 0.36, 1.0, duration: 0.34)) {
                            ringProgress = target
                        }
                    }
                }
                .onChange(of: pct) { newPct in
                    let target = CGFloat(max(2, min(100, newPct))) / 100.0
                    withAnimation(reduceMotion ? .default : .timingCurve(0.22, 1.0, 0.36, 1.0, duration: 0.28)) {
                        ringProgress = target
                    }
                }
            } else {
                Circle()
                    .fill(isConnected ? Color(red: 0.19, green: 0.84, blue: 0.36) : Color.white.opacity(0.32))
                    .frame(width: 7, height: 7)
            }
        }
        .padding(.horizontal, 11)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear {
            withAnimation(reduceMotion ? .default : .timingCurve(0.22, 1.0, 0.36, 1.0, duration: 0.28)) {
                appeared = true
            }
        }
    }
}

private struct NativeCaffeineBannerView: View {
    let enabled: Bool
    let reduceMotion: Bool
    @State private var popped: Bool = false

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: enabled ? "cup.and.saucer.fill" : "cup.and.saucer")
                .font(.system(size: 13.5, weight: .semibold))
                .foregroundColor(enabled ? NotchTheme.accentOrange : .white.opacity(0.65))
                .scaleEffect(popped ? 1.0 : 0.76)

            Text(enabled ? "Keep Awake On" : "Keep Awake Off")
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundColor(.white.opacity(0.92))
                .lineLimit(1)
        }
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear {
            withAnimation(reduceMotion ? .default : .timingCurve(0.22, 1.0, 0.36, 1.0, duration: 0.22)) {
                popped = true
            }
        }
    }
}

// MARK: - 2. Quick Drop Tray (Notch File Shelf with Drag-Out & Native macOS Share/AirDrop)

struct DropTrayView: View {
    @ObservedObject var manager: ClockManager

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                HStack(spacing: 5) {
                    Image(systemName: manager.isFileDragOverNotch ? "tray.and.arrow.down.fill" : "tray.full.fill")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(NotchTheme.accentOrange)
                    Text(manager.isFileDragOverNotch ? "Drop to Hold in Notch" : "Quick Drop Tray")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.white.opacity(0.92))

                    if !manager.dropTrayItems.isEmpty && !manager.isFileDragOverNotch {
                        Text("\(manager.dropTrayItems.count)")
                            .font(.system(size: 9.5, weight: .bold, design: .rounded))
                            .foregroundColor(.black)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(Capsule().fill(NotchTheme.accentOrange))
                    }
                }

                Spacer()

                if !manager.dropTrayItems.isEmpty {
                    Button {
                        withAnimation(NotchTheme.quickSpring(reduceMotion: manager.system.reduceMotionEnabled)) {
                            manager.clearDropTray()
                        }
                    } label: {
                        Text("Clear")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundColor(.white.opacity(0.75))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(Color.white.opacity(0.12)))
                    }
                    .buttonStyle(BouncyPressButtonStyle(scale: 0.92))
                }

                if manager.isDropTrayPinned {
                    Button {
                        withAnimation(NotchTheme.capsuleSpring(reduceMotion: manager.system.reduceMotionEnabled)) {
                            manager.isDropTrayPinned = false
                        }
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 9.5, weight: .bold))
                            .foregroundColor(.white.opacity(0.75))
                            .frame(width: 20, height: 20)
                            .background(Circle().fill(Color.white.opacity(0.12)))
                    }
                    .buttonStyle(BouncyPressButtonStyle(scale: 0.90))
                }
            }

            if manager.dropTrayItems.isEmpty {
                HStack(spacing: 8) {
                    Image(systemName: "arrow.down.doc.fill")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundColor(NotchTheme.accentOrange.opacity(0.92))
                    Text("Release file here to hold & drag anywhere")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(.white.opacity(0.68))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(
                            NotchTheme.accentOrange.opacity(0.55),
                            style: StrokeStyle(lineWidth: 1.2, dash: [5, 4])
                        )
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(NotchTheme.accentOrange.opacity(0.08))
                        )
                )
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(manager.dropTrayItems) { item in
                            DropTrayItemCard(item: item) {
                                withAnimation(NotchTheme.quickSpring(reduceMotion: manager.system.reduceMotionEnabled)) {
                                    manager.removeDropTrayItem(id: item.id)
                                }
                            }
                        }
                    }
                    .padding(.vertical, 1)
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct DropTrayItemCard: View {
    let item: DropTrayItem
    let onRemove: () -> Void
    @State private var isHoveringCard: Bool = false

    private var thumbnailImage: NSImage {
        if let thumb = Self.loadImageThumbnail(for: item.url) {
            return thumb
        }
        let icon = NSWorkspace.shared.icon(forFile: item.url.path)
        icon.size = NSSize(width: 32, height: 32)
        return icon
    }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            VStack(spacing: 3) {
                Image(nsImage: thumbnailImage)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 30, height: 30)
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))

                Text(item.name)
                    .font(.system(size: 9.5, weight: .medium))
                    .foregroundColor(.white.opacity(0.88))
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .frame(width: 64)
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(Color.white.opacity(isHoveringCard ? 0.16 : 0.09))
                    .overlay(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .stroke(Color.white.opacity(isHoveringCard ? 0.22 : 0.11), lineWidth: 0.7)
                    )
            )
            .contentShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
            .onTapGesture {
                NSWorkspace.shared.activateFileViewerSelecting([item.url])
            }
            .onDrag {
                NSItemProvider(object: item.url as NSURL)
            }
            .help("Drag out to any app • Click to reveal in Finder")

            if isHoveringCard {
                HStack(spacing: 2) {
                    Button {
                        Self.showSharePicker(for: item.url)
                    } label: {
                        Image(systemName: "square.and.arrow.up.circle.fill")
                            .font(.system(size: 13))
                            .foregroundStyle(.white, Color(red: 0.04, green: 0.52, blue: 1.0))
                    }
                    .buttonStyle(.plain)
                    .help("Share / AirDrop")

                    Button(action: onRemove) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 13))
                            .foregroundStyle(.white, Color(white: 0.25))
                    }
                    .buttonStyle(.plain)
                    .help("Remove from Tray")
                }
                .offset(x: 3, y: -3)
            }
        }
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.12)) {
                isHoveringCard = hovering
            }
        }
    }

    private static func showSharePicker(for url: URL) {
        guard let window = NSApp.windows.first(where: { $0.isVisible }),
              let contentView = window.contentView else {
            return
        }
        let mouseScreen = NSEvent.mouseLocation
        let mouseWindow = window.convertPoint(fromScreen: mouseScreen)
        let mouseView = contentView.convert(mouseWindow, from: nil)
        let rect = NSRect(x: mouseView.x, y: mouseView.y, width: 1, height: 1)
        let picker = NSSharingServicePicker(items: [url])
        picker.show(relativeTo: rect, of: contentView, preferredEdge: .minY)
    }

    private static func loadImageThumbnail(for url: URL) -> NSImage? {
        let ext = url.pathExtension.lowercased()
        guard ["png", "jpg", "jpeg", "webp", "heic", "gif", "tiff"].contains(ext),
              let img = NSImage(contentsOf: url) else {
            return nil
        }
        return img
    }
}
