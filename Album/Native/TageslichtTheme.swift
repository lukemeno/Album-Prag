import SwiftUI

enum TageslichtMetrics {
    static let page = Stitch.Space.page
    static let inset = Stitch.Space.m
    static let radius: CGFloat = 30
    static let hit = Stitch.Size.touch
    /// Der runde Plus-Knopf neben der Leiste.
    static let plus: CGFloat = 56
    /// Luft über und unter der Leiste.
    static let dockAbstand: CGFloat = 6
    static let change = Animation.easeInOut(duration: 0.35)

    static func title(_ size: CGFloat, relativeTo style: Font.TextStyle = .largeTitle) -> Font {
        .custom("TimesNewRomanPSMT", size: size, relativeTo: style)
    }
}

enum TageslichtAppearance: String, CaseIterable {
    static let key = "tageslicht.appearance"
    case automatic, light, dark

    var title: String {
        switch self {
        case .automatic: "Automatisch"
        case .light: "Hell"
        case .dark: "Dunkel"
        }
    }

    var symbol: String {
        switch self {
        case .automatic: "circle.lefthalf.filled"
        case .light: "sun.max.fill"
        case .dark: "moon.fill"
        }
    }

    func scheme(automatic: ColorScheme?) -> ColorScheme? {
        switch self {
        case .automatic: automatic
        case .light: .light
        case .dark: .dark
        }
    }
}

private struct DaylightRGB {
    let r, g, b: Double

    init(_ rgb: Int) {
        r = Double((rgb >> 16) & 255) / 255
        g = Double((rgb >> 8) & 255) / 255
        b = Double(rgb & 255) / 255
    }

    private init(_ r: Double, _ g: Double, _ b: Double) {
        self.r = r
        self.g = g
        self.b = b
    }

    var color: Color { Color(.sRGB, red: r, green: g, blue: b) }

    func mix(_ other: Self, _ amount: Double) -> Self {
        Self(r + (other.r - r) * amount, g + (other.g - g) * amount, b + (other.b - b) * amount)
    }

    var luminance: Double {
        func linear(_ value: Double) -> Double {
            value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        return linear(r) * 0.2126 + linear(g) * 0.7152 + linear(b) * 0.0722
    }

    /// Nearest tint in the requested direction that remains readable on the limiting surface.
    func legible(on background: Double, lightText: Bool, ratio: Double = 4.55) -> Self {
        let target = lightText ? (background + 0.05) * ratio - 0.05 : (background + 0.05) / ratio - 0.05
        func fits(_ value: Self) -> Bool {
            lightText ? value.luminance >= target : value.luminance <= target
        }
        if fits(self) { return self }
        let end = Self(lightText ? 0xFFFFFF : 0)
        var low = 0.0, high = 1.0
        for _ in 0..<9 {
            let k = (low + high) / 2
            if fits(mix(end, k)) { high = k } else { low = k }
        }
        return mix(end, high)
    }
}

struct TageslichtPalette: Equatable {
    let referenceMinute: Double
    let darkness: Double
    let skyTop, skyBottom, sun, sunEdge, accent, actionText: Color
    let page, card, ink, secondaryInk, outline, selection, link, success, warning: Color
    static let glassOpacity = 0.9

    private struct Sky {
        let minute: Double
        let top, bottom, sun, edge, accent: DaylightRGB
        let darkness: Double

        init(_ minute: Double, _ top: Int, _ bottom: Int, _ sun: Int, _ edge: Int, _ accent: Int, _ d: Double) {
            self.minute = minute
            self.top = DaylightRGB(top)
            self.bottom = DaylightRGB(bottom)
            self.sun = DaylightRGB(sun)
            self.edge = DaylightRGB(edge)
            self.accent = DaylightRGB(accent)
            darkness = d
        }
    }

    // The following morning closes the same continuous interval across midnight.
    private static let sky = [
        Sky(300, 0x0B1030, 0x2B2260, 0xFFB38A, 0xFF7A59, 0x8FA2FF, 1),
        Sky(396, 0x3E3F7F, 0xF2A38C, 0xFFC69A, 0xFF7A59, 0xFF6F4A, 0.55),
        Sky(456, 0x86AEE8, 0xFFD5BC, 0xFFD9A8, 0xFF9B5C, 0xFF6A45, 0.12),
        Sky(540, 0x5EA8FF, 0xE3F1FF, 0xFFF1B8, 0xFFC94A, 0x2F5BFF, 0),
        Sky(780, 0x3F8FFF, 0xD4EBFF, 0xFFF6CC, 0xFFD34D, 0x2456FF, 0),
        Sky(990, 0x6AA2EA, 0xFFE3BD, 0xFFE2A0, 0xFFB347, 0x2F5BFF, 0),
        Sky(1092, 0xEE8A5F, 0xFFD08A, 0xFFC477, 0xFF7A3D, 0xFF5A36, 0.08),
        Sky(1152, 0x5A4A98, 0xF08668, 0xFF9F7A, 0xFF5F6D, 0xFF5E57, 0.45),
        Sky(1224, 0x1C2965, 0x5B4F9E, 0xDFE5FF, 0xAAB6E8, 0x8EA2FF, 0.88),
        Sky(1380, 0x050A1C, 0x17133A, 0xDFE5FF, 0xAAB6E8, 0x9AA8FF, 1),
        Sky(1740, 0x0B1030, 0x2B2260, 0xFFB38A, 0xFF7A59, 0x8FA2FF, 1)
    ]

    init(referenceMinute: Double, appearance: TageslichtAppearance = .automatic) {
        self.referenceMinute = referenceMinute
        let minute = min(1440, max(0, referenceMinute)) + (referenceMinute < 300 ? 1440 : 0)
        let i = Self.sky.firstIndex { $0.minute > minute } ?? (Self.sky.count - 1)
        let a = Self.sky[i - 1], b = Self.sky[i]
        let k = (minute - a.minute) / (b.minute - a.minute)
        let t = k * k * (3 - 2 * k)
        skyTop = a.top.mix(b.top, t).color
        skyBottom = a.bottom.mix(b.bottom, t).color
        sun = a.sun.mix(b.sun, t).color
        sunEdge = a.edge.mix(b.edge, t).color
        let tint = a.accent.mix(b.accent, t)
        accent = tint.color
        let tintLuminance = tint.luminance
        actionText = tintLuminance < 0.18 ? .white : DaylightRGB(0x0B1020)
            .legible(on: tintLuminance, lightText: false).color

        switch appearance {
        case .automatic: darkness = a.darkness + (b.darkness - a.darkness) * t
        case .light: darkness = 0
        case .dark: darkness = 1
        }
        // Keep enough headroom at dusk for both solid cards and glass over arbitrary photos.
        let lightInk = darkness > 0.53
        let mix = lightInk ? max(0.69, darkness) : min(0.45, darkness)
        let paper = DaylightRGB(0xF7F6F4).mix(DaylightRGB(0x050813), mix)
        let surface = DaylightRGB(0xFFFFFF).mix(DaylightRGB(0x111628), mix)
        let limitingGlass = surface.mix(DaylightRGB(lightInk ? 0xFFFFFF : 0), 1 - Self.glassOpacity)
        let limit = lightInk ? limitingGlass.luminance : min(paper.luminance, limitingGlass.luminance)
        let text = DaylightRGB(lightInk ? 0xF2F2F7 : 0x17171D)
        page = paper.color
        card = surface.color
        ink = text.legible(on: limit, lightText: lightInk).color
        secondaryInk = DaylightRGB(lightInk ? 0xB8BBC8 : 0x60606A).legible(on: limit, lightText: lightInk).color
        outline = surface.legible(on: limit, lightText: lightInk, ratio: 3.05).color
        let accentInk = DaylightRGB(lightInk ? 0xCCC6FF : 0x292448)
        selection = accentInk.legible(on: limit, lightText: lightInk, ratio: 3.05).color
        link = accentInk.legible(on: limit, lightText: lightInk).color
        success = DaylightRGB(lightInk ? 0x84E7B5 : 0x007548).legible(on: limit, lightText: lightInk).color
        warning = DaylightRGB(lightInk ? 0xFFB085 : 0xB2381F).legible(on: limit, lightText: lightInk).color
    }

    func scheme(previous: ColorScheme?) -> ColorScheme {
        if darkness >= 0.64 { return .dark }
        if darkness <= 0.54 { return .light }
        return previous ?? (darkness >= 0.59 ? .dark : .light)
    }
}

extension EnvironmentValues {
    @Entry var tageslichtPalette = TageslichtPalette(referenceMinute: 780)
}

extension View {
    func tageslichtTheme(automatic: TageslichtPalette?) -> some View {
        modifier(TageslichtTheme(automatic: automatic))
    }
}

private struct TageslichtTheme: ViewModifier {
    @Environment(\.isExampleTrip) private var isExampleTrip
    let automatic: TageslichtPalette?
    @AppStorage(TageslichtAppearance.key) private var appearance: TageslichtAppearance = .automatic
    @Environment(\.colorScheme) private var system
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var lastScheme: ColorScheme?

    func body(content: Content) -> some View {
        let appearance: TageslichtAppearance = isExampleTrip ? .light : self.appearance
        let scheme = appearance.scheme(automatic: automatic?.scheme(previous: lastScheme))
        let minute = automatic?.referenceMinute ?? ((scheme ?? system) == .dark ? 1380.0 : 780.0)
        let palette = TageslichtPalette(referenceMinute: minute, appearance: appearance)
        content
            .environment(\.tageslichtPalette, palette)
            .preferredColorScheme(scheme)
            .tint(palette.link)
            .animation(reduceMotion ? nil : TageslichtMetrics.change, value: appearance)
            .onChange(of: automatic?.darkness, initial: true) {
                lastScheme = automatic?.scheme(previous: lastScheme)
            }
    }
}

struct TageslichtAppearanceMenu: View {
    @AppStorage(TageslichtAppearance.key) private var appearance: TageslichtAppearance = .automatic
    @Environment(\.tageslichtPalette) private var palette
    @Environment(\.accessibilityReduceTransparency) private var opaque
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        Menu {
            Picker("Darstellung", selection: $appearance) {
                ForEach(TageslichtAppearance.allCases, id: \.self) { mode in
                    Label(mode.title, systemImage: mode.symbol).tag(mode)
                }
            }
            .pickerStyle(.inline)
        } label: {
            Image(systemName: appearance.symbol)
                .font(.body.weight(.semibold))
                .foregroundStyle(palette.ink)
                .frame(minWidth: TageslichtMetrics.hit, minHeight: TageslichtMetrics.hit)
                .background {
                    Circle().fill(.regularMaterial)
                        .overlay(Circle().fill(palette.card.opacity(opaque || contrast == .increased ? 1 : TageslichtPalette.glassOpacity)))
                }
        }
        .accessibilityLabel("Darstellung")
        .accessibilityValue(appearance.title)
        .accessibilityIdentifier("tageslicht-appearance")
    }
}
