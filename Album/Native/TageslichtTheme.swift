import SwiftUI

enum TageslichtAppearance: String, CaseIterable, Identifiable {
    case automatic = "Automatisch"
    case light = "Hell"
    case dark = "Dunkel"
    var id: String { rawValue }
    var preferredColorScheme: ColorScheme? {
        switch self { case .automatic: nil; case .light: .light; case .dark: .dark }
    }
    var symbol: String {
        switch self { case .automatic: "circle.lefthalf.filled"; case .light: "sun.max.fill"; case .dark: "moon.fill" }
    }
}

struct TageslichtColor: Equatable, Sendable {
    var red: Double; var green: Double; var blue: Double
    init(hex: UInt32) {
        red = Double((hex >> 16) & 255) / 255; green = Double((hex >> 8) & 255) / 255; blue = Double(hex & 255) / 255
    }
    init(_ red: Double, _ green: Double, _ blue: Double) { self.red = red; self.green = green; self.blue = blue }
    var color: Color { Color(.sRGB, red: red, green: green, blue: blue, opacity: 1) }
    func mixed(with other: Self, amount: Double) -> Self {
        let t = min(1, max(0, amount))
        return Self(red + (other.red - red) * t, green + (other.green - green) * t, blue + (other.blue - blue) * t)
    }
    var luminance: Double {
        func linear(_ v: Double) -> Double { v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
        return 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
    }
    func contrastRatio(with other: Self) -> Double {
        let pair = [luminance, other.luminance].sorted(); return (pair[1] + 0.05) / (pair[0] + 0.05)
    }
}

struct TageslichtPalette: Equatable, Sendable {
    struct Stop: Equatable, Sendable {
        let minute: Double; let skyTop: TageslichtColor; let skyBottom: TageslichtColor
        let sun: TageslichtColor; let sunEdge: TageslichtColor; let accent: TageslichtColor; let darkness: Double
    }
    static let stops: [Stop] = [
        Stop(minute: 300, skyTop: .init(hex: 0x0b1030), skyBottom: .init(hex: 0x2b2260), sun: .init(hex: 0xffb38a), sunEdge: .init(hex: 0xff7a59), accent: .init(hex: 0x8fa2ff), darkness: 1),
        Stop(minute: 396, skyTop: .init(hex: 0x3e3f7f), skyBottom: .init(hex: 0xf2a38c), sun: .init(hex: 0xffc69a), sunEdge: .init(hex: 0xff7a59), accent: .init(hex: 0xff6f4a), darkness: 0.55),
        Stop(minute: 456, skyTop: .init(hex: 0x86aee8), skyBottom: .init(hex: 0xffd5bc), sun: .init(hex: 0xffd9a8), sunEdge: .init(hex: 0xff9b5c), accent: .init(hex: 0xff6a45), darkness: 0.12),
        Stop(minute: 540, skyTop: .init(hex: 0x5ea8ff), skyBottom: .init(hex: 0xe3f1ff), sun: .init(hex: 0xfff1b8), sunEdge: .init(hex: 0xffc94a), accent: .init(hex: 0x2f5bff), darkness: 0),
        Stop(minute: 780, skyTop: .init(hex: 0x3f8fff), skyBottom: .init(hex: 0xd4ebff), sun: .init(hex: 0xfff6cc), sunEdge: .init(hex: 0xffd34d), accent: .init(hex: 0x2456ff), darkness: 0),
        Stop(minute: 990, skyTop: .init(hex: 0x6aa2ea), skyBottom: .init(hex: 0xffe3bd), sun: .init(hex: 0xffe2a0), sunEdge: .init(hex: 0xffb347), accent: .init(hex: 0x2f5bff), darkness: 0),
        Stop(minute: 1092, skyTop: .init(hex: 0xee8a5f), skyBottom: .init(hex: 0xffd08a), sun: .init(hex: 0xffc477), sunEdge: .init(hex: 0xff7a3d), accent: .init(hex: 0xff5a36), darkness: 0.08),
        Stop(minute: 1152, skyTop: .init(hex: 0x5a4a98), skyBottom: .init(hex: 0xf08668), sun: .init(hex: 0xff9f7a), sunEdge: .init(hex: 0xff5f6d), accent: .init(hex: 0xff5e57), darkness: 0.45),
        Stop(minute: 1224, skyTop: .init(hex: 0x1c2965), skyBottom: .init(hex: 0x5b4f9e), sun: .init(hex: 0xdfe5ff), sunEdge: .init(hex: 0xaab6e8), accent: .init(hex: 0x8ea2ff), darkness: 0.88),
        Stop(minute: 1380, skyTop: .init(hex: 0x050a1c), skyBottom: .init(hex: 0x17133a), sun: .init(hex: 0xdfe5ff), sunEdge: .init(hex: 0xaab6e8), accent: .init(hex: 0x9aa8ff), darkness: 1)
    ]
    let minute: Int; let appearance: TageslichtAppearance; let skyTop: TageslichtColor; let skyBottom: TageslichtColor
    let sun: TageslichtColor; let sunEdge: TageslichtColor; let accent: TageslichtColor; let darkness: Double
    let page: TageslichtColor; let card: TageslichtColor; let outline: TageslichtColor
    let ink: TageslichtColor; let secondaryInk: TageslichtColor; let accentSurface: TageslichtColor
    let actionInk: TageslichtColor; let selection: TageslichtColor; let state: TageslichtColor

    init(minute: Int, appearance: TageslichtAppearance = .automatic, solarTimes: TripSolarTimes? = nil, polarDay: Bool = false, polarNight: Bool = false) {
        self.minute = minute; self.appearance = appearance
        let value: Stop
        if polarDay { value = Self.stops[4] }
        else if polarNight { value = Self.stops[0] }
        else {
            let m = Double(Self.referenceMinute(minute: minute, solarTimes: solarTimes))
            if m < Self.stops[0].minute { value = Self.stops[0] }
            else if m >= Self.stops[Self.stops.count - 1].minute { value = Self.stops[Self.stops.count - 1] }
            else {
                let lower = Self.stops.last(where: { $0.minute <= m }) ?? Self.stops[0]
                let upper = Self.stops.first(where: { $0.minute > m }) ?? Self.stops[Self.stops.count - 1]
                let raw = min(1, max(0, (m - lower.minute) / (upper.minute - lower.minute)))
                let t = raw * raw * (3 - 2 * raw)
                value = Stop(minute: m, skyTop: lower.skyTop.mixed(with: upper.skyTop, amount: t), skyBottom: lower.skyBottom.mixed(with: upper.skyBottom, amount: t), sun: lower.sun.mixed(with: upper.sun, amount: t), sunEdge: lower.sunEdge.mixed(with: upper.sunEdge, amount: t), accent: lower.accent.mixed(with: upper.accent, amount: t), darkness: lower.darkness + (upper.darkness - lower.darkness) * t)
            }
        }
        skyTop = value.skyTop; skyBottom = value.skyBottom; sun = value.sun; sunEdge = value.sunEdge
        let blackInk = TageslichtColor(hex: 0x11172b), whiteInk = TageslichtColor(hex: 0xffffff)
        var safeAccent = value.accent
        if max(blackInk.contrastRatio(with: safeAccent), whiteInk.contrastRatio(with: safeAccent)) < 4.5 {
            let target = blackInk.contrastRatio(with: safeAccent) > whiteInk.contrastRatio(with: safeAccent) ? whiteInk : blackInk
            for step in 1...20 where max(blackInk.contrastRatio(with: safeAccent), whiteInk.contrastRatio(with: safeAccent)) < 4.5 {
                safeAccent = safeAccent.mixed(with: target, amount: Double(step) / 20)
            }
        }
        accent = safeAccent
        let d: Double = switch appearance { case .automatic: value.darkness; case .light: 0; case .dark: 1 }
        darkness = d
        page = TageslichtColor(hex: 0xf2f4f9).mixed(with: TageslichtColor(hex: 0x080d22), amount: d)
        var cardValue = TageslichtColor(hex: 0xffffff).mixed(with: TageslichtColor(hex: 0x151b34), amount: d)
        if max(blackInk.contrastRatio(with: cardValue), whiteInk.contrastRatio(with: cardValue)) < 4.5 {
            cardValue = d >= 0.5 ? TageslichtColor(hex: 0x151b34) : TageslichtColor(hex: 0xffffff)
        }
        card = cardValue
        outline = TageslichtColor(hex: 0x71809c).mixed(with: TageslichtColor(hex: 0x737d9a), amount: d)
        ink = blackInk.contrastRatio(with: card) >= whiteInk.contrastRatio(with: card) ? blackInk : whiteInk
        secondaryInk = ink
        accentSurface = d > 0.5 ? TageslichtColor(hex: 0x283860) : TageslichtColor(hex: 0xe7edff)
        actionInk = whiteInk.contrastRatio(with: safeAccent) >= blackInk.contrastRatio(with: safeAccent) ? whiteInk : blackInk
        selection = safeAccent
        state = d > 0.5 ? TageslichtColor(hex: 0x63d98b) : TageslichtColor(hex: 0x177245)
    }
    var pageColor: Color { page.color }; var cardColor: Color { card.color }; var inkColor: Color { ink.color }
    var secondaryInkColor: Color { secondaryInk.color }; var accentColor: Color { accent.color }
    var accentSurfaceColor: Color { accentSurface.color }
    var sunColor: Color { sun.color }; var sunEdgeColor: Color { sunEdge.color }
    static func minutes(for date: Date, timeZone: TimeZone) -> Int {
        var calendar = Calendar(identifier: .gregorian); calendar.timeZone = timeZone
        return calendar.component(.hour, from: date) * 60 + calendar.component(.minute, from: date)
    }
    static func referenceMinute(minute: Int, solarTimes: TripSolarTimes?) -> Int {
        guard let sunrise = solarTimes?.sunriseMinute, let sunset = solarTimes?.sunsetMinute, sunrise < sunset else { return (minute % 1440 + 1440) % 1440 }
        let current = Double((minute % 1440 + 1440) % 1440)
        let points: [(Double, Double)] = [(0, 0), (Double(sunrise), 456), (Double(sunset), 1152), (1440, 1440)]
        for pair in zip(points, points.dropFirst()) where current <= pair.1.0 {
            let span = max(1, pair.1.0 - pair.0.0)
            let progress = (current - pair.0.0) / span
            return Int((pair.0.1 + (pair.1.1 - pair.0.1) * progress).rounded())
        }
        return minute
    }
}

enum TageslichtMetrics {
    static let pageInset: CGFloat = 20; static let cardInset: CGFloat = 16; static let cardRadius: CGFloat = 28
    static let touchSize: CGFloat = 44; static let previewUpdateInterval: TimeInterval = 0.1
    static let snapRadius = 10; static let snapReleaseRadius = 14
}

private struct TageslichtPaletteKey: EnvironmentKey { static let defaultValue = TageslichtPalette(minute: 720) }
extension EnvironmentValues {
    var tageslichtPalette: TageslichtPalette {
        get { self[TageslichtPaletteKey.self] }
        set { self[TageslichtPaletteKey.self] = newValue }
    }
}

struct TageslichtAppearanceButton: View {
    @AppStorage("tageslicht.appearance") private var rawAppearance = TageslichtAppearance.automatic.rawValue
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var appearance: TageslichtAppearance { TageslichtAppearance(rawValue: rawAppearance) ?? .automatic }
    var body: some View {
        Menu {
            ForEach(TageslichtAppearance.allCases) { choice in
                Button {
                    if reduceMotion { rawAppearance = choice.rawValue }
                    else { withAnimation(.easeInOut(duration: 0.35)) { rawAppearance = choice.rawValue } }
                } label: {
                    if appearance == choice { Label(choice.rawValue, systemImage: "checkmark") } else { Text(choice.rawValue) }
                }
            }
        } label: {
            Image(systemName: appearance.symbol).font(.system(size: 17, weight: .semibold))
                .frame(width: TageslichtMetrics.touchSize, height: TageslichtMetrics.touchSize)
                .background(.ultraThinMaterial, in: Circle()).overlay(Circle().strokeBorder(.white.opacity(0.35), lineWidth: 1))
                .contentShape(Circle())
        }
        .accessibilityLabel("Darstellung").accessibilityValue(appearance.rawValue).accessibilityIdentifier("tageslicht-appearance")
    }
}
