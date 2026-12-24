import SwiftUI
import UIKit

/// Gemeinsame Farben und Schriften für Reiseübersicht, Planung und Unterlagen.
enum Stitch {
    static let midnight = rgb(18, 34, 51)
    static let signal = rgb(234, 69, 37)
    static let sun = rgb(255, 215, 91)
    static let paper = dynamic(light: (251, 248, 239), dark: (15, 23, 37))
    static let card = dynamic(light: (255, 255, 255), dark: (28, 39, 55))
    static let line = dynamic(light: (224, 221, 209), dark: (61, 74, 88))
    static let ink = dynamic(light: (19, 34, 51), dark: (251, 248, 239))
    static let inkSoft = dynamic(light: (78, 90, 103), dark: (194, 203, 213))
    static let selection = dynamic(light: (236, 233, 221), dark: (49, 64, 80))
    static let destructiveFill = rgb(174, 42, 37)
    static let warning = dynamic(light: (174, 42, 37), dark: (255, 145, 128))
    static let action = ink
    static let actionFill = dynamic(light: (18, 34, 51), dark: (56, 83, 106))
    static let onAction = Color.white
    static let scrim = rgb(8, 21, 37)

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
        static func display(_ size: CGFloat = 34, relativeTo style: Font.TextStyle = .largeTitle) -> Font {
            .custom("AvenirNext-Bold", size: size, relativeTo: style)
        }
        static func title(_ size: CGFloat = 28, relativeTo style: Font.TextStyle = .title) -> Font {
            display(size, relativeTo: style)
        }
        static let section = display(22, relativeTo: .title3)
        static let headline = Font.custom("Inter-Regular", size: 17, relativeTo: .headline).weight(.semibold)
        static let body = Font.custom("Inter-Regular", size: 16, relativeTo: .body)
        static let subheadline = Font.custom("Inter-Regular", size: 15, relativeTo: .subheadline)
        static let footnote = Font.custom("Inter-Regular", size: 13, relativeTo: .footnote)
        static let caption = Font.custom("Inter-Regular", size: 12, relativeTo: .caption).weight(.medium)
        static func place(_ size: CGFloat = 22, relativeTo style: Font.TextStyle = .title2) -> Font {
            display(size, relativeTo: style)
        }
        static func wordmark(_ size: CGFloat = 28, relativeTo style: Font.TextStyle = .title) -> Font {
            .custom("Lora-Regular", size: size, relativeTo: style).weight(.bold)
        }
        /// Handschriftlicher Zettel, Caveat 24. Solange die Schrift fehlt (Datei nicht im Bundle), fällt sie auf SF kursiv zurück.
        static var note: Font {
            if UIFont(name: "Caveat-Regular", size: 24) != nil { return .custom("Caveat-Regular", size: 24, relativeTo: .title3) }
            return .system(.title3).italic()
        }
        /// Ziffern in fester Breite: Buchungsnummer, Gate, Uhrzeit.
        static let ticket = Font.system(.footnote).weight(.medium).monospacedDigit()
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
        static let page: CGFloat = 20
        static let chapter: CGFloat = 40
    }

    /// Eckenradien, immer mit kontinuierlicher Kurve. Marken haben fast keine Ecke.
    enum Radius {
        static let photo: CGFloat = 4
        static let small: CGFloat = 16
        static let card: CGFloat = 20
        static let floating: CGFloat = 32
        /// Alte Namen der Aufrufer; zeigen auf `photo` und `small`.
        static let stamp: CGFloat = photo
        static let thumb: CGFloat = small
    }

    /// Vier Höhen: flach, aufgeklebt (Karte auf Papier), Objekt (Marke, Ticket) und schwebend (über der Karte).
    /// Werte aus Figma (Unschärfe als CSS-Blur); der SwiftUI-Radius ist die halbe Unschärfe.
    enum Elevation {
        case flat, pinned, object, floating
        var opacity: Double { switch self { case .flat: 0; case .pinned: 0.08; case .object: 0.14; case .floating: 0.16 } }
        var radius: CGFloat { switch self { case .flat: 0; case .pinned: 4; case .object: 5; case .floating: 12 } }
        var y: CGFloat { switch self { case .flat: 0; case .pinned: 2; case .object: 4; case .floating: 10 } }
    }

    /// Feste Größen: Tippfläche nach Apple, Hauptknopf, Vorschaubild.
    enum Size {
        static let touch: CGFloat = 44
        static let button: CGFloat = 52
        static let thumb: CGFloat = 48
    }

    /// Gemeinsame Bewegungswerte. Besondere Choreografien behalten ihre eigenen Schwellen und Beats.
    enum Motion {
        static let press = Animation.spring(duration: 0.21, bounce: 0.10)
        static let page = panel
        static let panel = Animation.spring(duration: 0.39, bounce: 0.06)
        static let decisionReturn = Animation.spring(duration: 0.46, bounce: 0.24)
        static let reducedFade = Animation.easeInOut(duration: 0.2)
    }

    /// Schattenfarbe: Tinte, in beiden Modi gleich.
    static let shadow = rgb(29, 26, 21)
}

// MARK: Flächen

struct PaperBackground: View {
    var body: some View { Stitch.paper.ignoresSafeArea() }
}

extension View {
    /// Einheitliche Karte: Markenweiß, Radius 24, Kartenschatten, keine Kontur.
    func stitchCard(_ elevation: Stitch.Elevation = .pinned, padding: CGFloat = Stitch.Space.m) -> some View {
        self.padding(padding)
            .background(Stitch.card, in: RoundedRectangle(cornerRadius: Stitch.Radius.card, style: .continuous))
            .stitchElevation(elevation)
    }

    func stitchElevation(_ elevation: Stitch.Elevation) -> some View {
        // Ohne Gruppe wirft jedes Kind einen eigenen Schatten, auch die Schrift auf der Karte.
        compositingGroup()
            .shadow(color: Stitch.shadow.opacity(elevation.opacity), radius: elevation.radius, y: elevation.y)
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

/// Die destruktive Rolle hat Vorrang vor der primären Akzentfarbe.
struct StitchButton: ButtonStyle {
    var primary = false
    @Environment(\.isEnabled) private var enabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func makeBody(configuration: Configuration) -> some View {
        let destructive = configuration.role == .destructive
        let fill = destructive ? Stitch.destructiveFill : (primary ? Stitch.actionFill : Stitch.card)
        configuration.label
            .font(Stitch.Face.subheadline.weight(.semibold))
            .labelStyle(.titleAndIcon)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, Stitch.Space.m)
            .padding(.vertical, Stitch.Space.s)
            .frame(maxWidth: .infinity, minHeight: Stitch.Size.button, alignment: .center)
            .foregroundStyle(primary || destructive ? Stitch.onAction : Stitch.ink)
            .background(fill, in: Capsule())
            .overlay(Capsule().strokeBorder(Stitch.line, lineWidth: primary || destructive ? 0 : 1))
            .opacity(enabled ? 1 : 0.45)
            .scaleEffect(!reduceMotion && configuration.isPressed ? 0.97 : 1)
            .animation(reduceMotion ? nil : Stitch.Motion.press, value: configuration.isPressed)
    }
}

/// Weißer runder Knopf nur mit Symbol, 44 × 44, mit Kartenschatten.
struct HeaderIconButton: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold)).foregroundStyle(Stitch.ink)
            .frame(width: Stitch.Size.touch, height: Stitch.Size.touch)
            .background(Stitch.card, in: Circle())
            .stitchElevation(.pinned)
            .scaleEffect(!reduceMotion && configuration.isPressed ? 0.94 : 1)
            .animation(reduceMotion ? nil : Stitch.Motion.press, value: configuration.isPressed)
    }
}

/// Textaktion mit mindestens 44 Punkten Höhe.
struct TextActionButton: ButtonStyle {
    var tint = Stitch.action
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Stitch.Face.subheadline.weight(.semibold)).foregroundStyle(configuration.role == .destructive ? Stitch.warning : tint)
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
    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).font(Stitch.Face.section).foregroundStyle(Stitch.ink)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: Stitch.Space.s)
            trailing
        }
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
