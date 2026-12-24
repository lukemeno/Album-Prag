import SwiftUI
import UIKit

/// Farben, Schrift, Maße und Bewegung der App. Hell: Leinen im Tageslicht. Dunkel: derselbe Stoff im Abendlicht.
/// Genau ein frischer Ton (`akzent`) zeigt, was jetzt zählt: heute, nächster Halt, ausgewählter Tag.
enum Stitch {
    /// Leinen, der Grund jeder Ansicht.
    static let paper = dynamic(light: (232, 228, 220), dark: (43, 41, 37))
    /// Papier: Zettel, Blätter, Eingabefelder.
    static let card = dynamic(light: (249, 247, 242), dark: (58, 55, 49))
    /// Kofferfutter, etwas satter als das Leinen.
    static let futter = dynamic(light: (220, 213, 199), dark: (52, 48, 42))
    static let line = dynamic(light: (208, 201, 187), dark: (88, 82, 72))
    static let ink = dynamic(light: (47, 50, 43), dark: (243, 237, 225))
    static let inkSoft = dynamic(light: (82, 85, 75), dark: (205, 197, 182))
    static let selection = dynamic(light: (217, 210, 195), dark: (80, 74, 64))
    static let action = dynamic(light: (152, 60, 36), dark: (242, 172, 146))
    static let actionFill = dynamic(light: (168, 70, 46), dark: (176, 76, 50))
    static let onAction = Color.white
    static let scrim = rgb(36, 28, 14)
    /// Leder an Anhänger, Griff und Laschen; Schrift darauf ist immer `aufLeder`.
    static let leder = dynamic(light: (184, 152, 118), dark: (128, 98, 72))
    static let aufLeder = dynamic(light: (43, 32, 20), dark: (255, 244, 228))

    /// Pastellränder der Marken, fest je Kategorie, in beiden Modi gleich. Nie für Schrift.
    enum Stamp {
        /// Essen & Trinken
        static let rose = rgb(246, 201, 207)
        /// Sehenswert
        static let sky = rgb(207, 224, 245)
        /// Aussicht
        static let butter = rgb(247, 227, 166)
        /// Shopping
        static let mint = rgb(205, 235, 217)
        /// Unterkunft
        static let lilac = rgb(227, 213, 242)
        /// Zettel
        static let note = rgb(251, 231, 161)
        /// Schrift und Symbole auf Markenfarben: feste Tinte, in beiden Modi dunkel.
        static let ink = rgb(28, 26, 23)
        static let inkSoft = rgb(107, 100, 90)
    }

    fileprivate static func rgb(_ r: Int, _ g: Int, _ b: Int) -> Color {
        Color(red: Double(r) / 255, green: Double(g) / 255, blue: Double(b) / 255)
    }

    static func dynamic(light: (Int, Int, Int), dark: (Int, Int, Int)) -> Color {
        Color(UIColor { traits in
            let c = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat(c.0) / 255, green: CGFloat(c.1) / 255, blue: CGFloat(c.2) / 255, alpha: 1)
        })
    }

    // MARK: Schrift

    enum Face {
        private static func scaled(_ size: CGFloat, _ weight: Font.Weight, _ style: Font.TextStyle) -> Font {
            .custom("Figtree", size: size, relativeTo: style).weight(weight)
        }

        /// Große, leichte Überschrift.
        static func display(_ size: CGFloat = 40, relativeTo style: Font.TextStyle = .largeTitle) -> Font { scaled(size, .light, style) }
        /// Seitentitel.
        static func title(_ size: CGFloat = 32, relativeTo style: Font.TextStyle = .title) -> Font { scaled(size, .light, style) }
        /// Abschnittstitel.
        static let section = scaled(21, .regular, .title3)
        static let headline = scaled(17, .medium, .headline)
        static let body = scaled(17, .regular, .body)
        static let subheadline = scaled(15, .regular, .subheadline)
        static let footnote = scaled(13, .regular, .footnote)
        static let caption = scaled(12, .medium, .caption)
        /// Ortsname und Reisename.
        static func place(_ size: CGFloat = 22, relativeTo style: Font.TextStyle = .title2) -> Font { scaled(size, .light, style) }
        static func wordmark(_ size: CGFloat = 28, relativeTo style: Font.TextStyle = .title) -> Font { scaled(size, .light, style) }
        /// Notiz an einem Ort.
        static let note = scaled(17, .regular, .body)
        /// Ziffern in fester Breite: Buchungsnummer, Gate, Uhrzeit.
        static let ticket = scaled(13, .medium, .footnote).monospacedDigit()
        static func code(_ style: Font.TextStyle) -> Font { Font.system(style).weight(.medium).monospacedDigit() }
    }

    // MARK: Maße

    /// Abstände in Punkten; `page` ist der Seitenrand überall.
    enum Space {
        static let xxs: CGFloat = 4
        static let xs: CGFloat = 8
        static let s: CGFloat = 12
        static let m: CGFloat = 16
        static let l: CGFloat = 24
        static let xl: CGFloat = 32
        static let xxl: CGFloat = 48
        static let page: CGFloat = TageslichtMetrics.page
    }

    /// Eckenradien, immer mit kontinuierlicher Kurve. Marken haben fast keine Ecke.
    enum Radius {
        static let photo: CGFloat = 5
        static let small: CGFloat = 14
        static let card: CGFloat = 20
        static let floating: CGFloat = 34
        /// Alte Namen der Aufrufer; zeigen auf `photo` und `small`.
        static let stamp: CGFloat = photo
        static let thumb: CGFloat = small
    }

    /// Vier Höhen: flach, aufgeklebt (Karte auf Papier), Objekt (Marke, Ticket) und schwebend (über der Karte).
    /// Werte aus Figma (Unschärfe als CSS-Blur); der SwiftUI-Radius ist die halbe Unschärfe.
    enum Elevation {
        case flat, pinned, object, floating
        var opacity: Double { switch self { case .flat: 0; case .pinned: 0.16; case .object: 0.24; case .floating: 0.28 } }
        var radius: CGFloat { switch self { case .flat: 0; case .pinned: 3; case .object: 7; case .floating: 18 } }
        var y: CGFloat { switch self { case .flat: 0; case .pinned: 2; case .object: 6; case .floating: 14 } }
        /// Das Licht kommt von links oben, der Schatten fällt nach rechts.
        var x: CGFloat { switch self { case .flat: 0; case .pinned: 1; case .object: 4; case .floating: 6 } }
    }

    /// Feste Größen: Tippfläche nach Apple, Hauptknopf, Vorschaubild.
    enum Size {
        static let touch: CGFloat = 44
        static let button: CGFloat = 52
        static let thumb: CGFloat = 48
    }

    /// Gemeinsame Bewegungswerte. Besondere Choreografien behalten ihre eigenen Schwellen und Beats.
    enum Motion {
        static let press = Animation.spring(response: 0.25, dampingFraction: 0.7)
        static let panel = Animation.spring(response: 0.42, dampingFraction: 0.88)
        static let decisionReturn = Animation.spring(response: 0.4, dampingFraction: 0.72)
        static let reducedFade = Animation.easeInOut(duration: 0.2)
    }

    /// Warmer Schatten auf Stoff, in beiden Modi gleich.
    static let shadow = rgb(58, 46, 28)
}

// MARK: Flächen

/// Leinen als Grund ganzer Ansichten.
struct PaperBackground: View {
    var body: some View { Leinen().ignoresSafeArea() }
}

extension View {
    /// Ein Zettel aus Papier auf dem Leinen.
    func stitchCard(_ elevation: Stitch.Elevation = .pinned, padding: CGFloat = Stitch.Space.m) -> some View {
        self.padding(padding)
            .background(Stitch.card, in: RoundedRectangle(cornerRadius: Stitch.Radius.card, style: .continuous))
            .stitchElevation(elevation)
    }

    func stitchElevation(_ elevation: Stitch.Elevation) -> some View {
        // Ohne Gruppe wirft jedes Kind einen eigenen Schatten, auch die Schrift auf der Karte.
        compositingGroup()
            .shadow(color: Stitch.shadow.opacity(elevation.opacity), radius: elevation.radius, x: elevation.x, y: elevation.y)
    }
}

/// Gepunktete Trennlinie (Perforation), überall gleich.
struct PerforationLine: View {
    var color = Stitch.line
    var body: some View {
        Canvas { context, size in
            var x: CGFloat = 2
            while x < size.width {
                context.fill(Path(ellipseIn: CGRect(x: x - 1.5, y: size.height / 2 - 1.5, width: 3, height: 3)), with: .color(color))
                x += 7
            }
        }
        .frame(height: 3)
        .accessibilityHidden(true)
    }
}

// MARK: Marke

/// Rechteck mit Zähnung: an allen Kanten halbrunde Bisse in gleichem Abstand, an den Ecken ausgerichtet.
struct StampShape: Shape {
    var hole: CGFloat = 2.6
    var pitch: CGFloat = 9

    func path(in rect: CGRect) -> Path {
        var holes = Path()
        func bite(along length: CGFloat, at point: (CGFloat) -> CGPoint) {
            let count = max(2, Int((length / pitch).rounded()))
            let step = length / CGFloat(count)
            for index in 0..<count {
                let center = point(step * (CGFloat(index) + 0.5))
                holes.addEllipse(in: CGRect(x: center.x - hole, y: center.y - hole, width: hole * 2, height: hole * 2))
            }
        }
        bite(along: rect.width) { CGPoint(x: rect.minX + $0, y: rect.minY) }
        bite(along: rect.width) { CGPoint(x: rect.minX + $0, y: rect.maxY) }
        bite(along: rect.height) { CGPoint(x: rect.minX, y: rect.minY + $0) }
        bite(along: rect.height) { CGPoint(x: rect.maxX, y: rect.minY + $0) }
        return Path(rect).subtracting(holes)
    }
}

/// Ein Foto als Briefmarke: gezähntes Markenweiß, darin der Pastellrand der Kategorie, darin das Bild.
struct StampFrame<Content: View>: View {
    var mat: Color = Stitch.paper
    var inset: CGFloat = 7
    var matWidth: CGFloat = 4
    var elevation: Stitch.Elevation = .pinned
    @ViewBuilder var content: Content

    var body: some View {
        content
            .clipShape(RoundedRectangle(cornerRadius: 2, style: .continuous))
            .padding(matWidth)
            .background(mat, in: RoundedRectangle(cornerRadius: 3, style: .continuous))
            .padding(inset)
            .background(Stitch.card)
            .clipShape(StampShape())
            .compositingGroup()
            .stitchElevation(elevation)
    }
}

/// Ticket: Karte mit zwei halbrunden Kerben an der Abrisskante. `stub` ist die Breite des Abschnitts rechts.
struct TicketShape: Shape {
    var stub: CGFloat
    var notch: CGFloat = 9
    var radius: CGFloat = Stitch.Radius.thumb

    func path(in rect: CGRect) -> Path {
        let x = rect.maxX - stub
        let notches = Path { path in
            path.addEllipse(in: CGRect(x: x - notch, y: rect.minY - notch, width: notch * 2, height: notch * 2))
            path.addEllipse(in: CGRect(x: x - notch, y: rect.maxY - notch, width: notch * 2, height: notch * 2))
        }
        return Path(roundedRect: rect, cornerRadius: radius, style: .continuous).subtracting(notches)
    }
}

/// Runder Poststempel: Ring mit Ortsname und Datum, leicht schräg aufgedrückt.
struct Postmark: View {
    var top = "ALBUM"
    var bottom: String
    var color = Stitch.action
    var size: CGFloat = 76
    var body: some View {
        ZStack {
            Circle().strokeBorder(color, lineWidth: 2)
            Circle().strokeBorder(color.opacity(0.7), lineWidth: 1).padding(5)
            VStack(spacing: 1) {
                Text(top).font(.system(size: size * 0.15, weight: .bold, design: .monospaced)).tracking(1.5)
                Rectangle().fill(color).frame(width: size * 0.5, height: 1)
                Text(bottom).font(.system(size: size * 0.13, weight: .semibold, design: .monospaced))
            }
            .foregroundStyle(color)
        }
        .frame(width: size, height: size)
        .rotationEffect(.degrees(-12))
        .accessibilityHidden(true)
    }
}

// MARK: Kategorien

extension Place {
    /// Pastellrand der Marke.
    var mat: Color {
        switch category {
        case "Essen & Trinken": Stitch.Stamp.rose
        case "Sehenswert": Stitch.Stamp.sky
        case "Aussicht": Stitch.Stamp.butter
        case "Unterkunft": Stitch.Stamp.lilac
        case "Shopping": Stitch.Stamp.mint
        default: Stitch.paper
        }
    }

    var symbol: String {
        switch category {
        case "Essen & Trinken": "fork.knife"
        case "Sehenswert": "building.columns"
        case "Aussicht": "binoculars"
        case "Unterkunft": "bed.double"
        case "Shopping": "bag"
        default: "sparkle"
        }
    }
}

// MARK: Knöpfe

/// Hauptaktion in Tinte, Nebenaktion nur mit feiner Kontur.
struct StitchButton: ButtonStyle {
    var primary = false
    @Environment(\.isEnabled) private var enabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: Stitch.Size.button / 2, style: .continuous)
        return configuration.label
            .font(Stitch.Face.headline)
            .labelStyle(.titleAndIcon)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, Stitch.Space.m)
            .padding(.vertical, Stitch.Space.s)
            .frame(maxWidth: .infinity, minHeight: Stitch.Size.button, alignment: .center)
            .foregroundStyle(primary ? Stitch.card : Stitch.ink)
            .background(primary ? Stitch.ink : .clear, in: shape)
            .overlay(shape.strokeBorder(Stitch.ink.opacity(0.4), lineWidth: primary ? 0 : 1))
            .contentShape(shape)
            .opacity(enabled ? (configuration.isPressed ? 0.82 : 1) : 0.45)
            .scaleEffect(!reduceMotion && configuration.isPressed ? 0.98 : 1)
            .animation(reduceMotion ? nil : Stitch.Motion.press, value: configuration.isPressed)
    }
}

/// Runder Knopf nur mit Symbol, 44 × 44, aus Papier.
struct HeaderIconButton: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 17, weight: .regular)).foregroundStyle(Stitch.ink)
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .frame(width: Stitch.Size.touch, height: Stitch.Size.touch)
            .background(Stitch.card.opacity(0.92), in: Circle())
            .scaleEffect(!reduceMotion && configuration.isPressed ? 0.94 : 1)
            .animation(reduceMotion ? nil : Stitch.Motion.press, value: configuration.isPressed)
    }
}

/// Textaktion mit mindestens 44 Punkten Höhe.
struct TextActionButton: ButtonStyle {
    var tint = Stitch.action
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Stitch.Face.subheadline.weight(.medium)).foregroundStyle(tint)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .frame(minWidth: Stitch.Size.touch, minHeight: Stitch.Size.touch, alignment: .center)
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.55 : 1)
    }
}

/// Abschnittsüberschrift: Tinte links, optional eine Zahl oder Aktion rechts.
struct SectionTitle<Trailing: View>: View {
    let title: String
    @ViewBuilder var trailing: Trailing
    @Environment(\.dynamicTypeSize) private var type

    var body: some View {
        let stacked = type >= .xxLarge
        let layout = stacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Stitch.Space.xxs))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 0))
        return layout {
            Text(title).font(Stitch.Face.section).foregroundStyle(Stitch.ink)
                .accessibilityAddTraits(.isHeader)
            if !stacked { Spacer(minLength: Stitch.Space.s) }
            trailing
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

extension SectionTitle where Trailing == EmptyView {
    init(_ title: String) { self.title = title; self.trailing = EmptyView() }
}

// MARK: Hilfen

struct SeededRandom {
    private var state: UInt64
    init(seed: UInt64) { state = seed &* 0x9E3779B97F4A7C15 | 1 }
    mutating func next(in range: ClosedRange<Double>) -> Double {
        state ^= state << 13; state ^= state >> 7; state ^= state << 17
        return range.lowerBound + Double(state % 10_000) / 10_000 * (range.upperBound - range.lowerBound)
    }
}

extension String {
    /// Stabiler Wert −1…1 aus einer ID.
    var stableTilt: Double {
        let sum = unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) % 1000 }
        return Double(sum) / 500 - 1
    }
}

extension Comparable {
    func clamped(to limits: ClosedRange<Self>) -> Self { min(max(self, limits.lowerBound), limits.upperBound) }
}
