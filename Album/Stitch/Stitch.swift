import SwiftUI
import UIKit

/// Neutrale Grundfarben für Systemblätter und Ansichten ohne Zeitvorschau.
enum Stitch {
    static let paper = ReiseStil.papier
    static let card = dynamic(light: (255, 255, 255), dark: (17, 22, 40))
    static let line = dynamic(light: (221, 220, 218), dark: (60, 64, 82))
    static let ink = ReiseStil.tinte
    static let inkSoft = ReiseStil.sekundaer
    static let selection = ReiseStil.auswahl
    static let action = ReiseStil.link
    static let actionFill = dynamic(light: (23, 23, 29), dark: (61, 58, 95))
    static let onAction = Color.white
    static let scrim = rgb(5, 8, 19)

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
        /// Nachtleben
        static let apricot = rgb(250, 215, 190)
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

    /// Schriften für Stellen, die nur ein `Font` annehmen. Neue Ansichten nutzen `.schrift(_:)`, damit die Laufweite mitkommt.
    enum Face {
        /// Zeit auf der Bordkarte: behält ihre eigene Größe.
        static func display(_ size: CGFloat = 34, relativeTo style: Font.TextStyle = .largeTitle) -> Font {
            .custom("Inter", size: size, relativeTo: style).weight(.bold)
        }
        /// `title` und `place` nutzen nur noch die ausgemusterten Ansichten.
        static func title(_ size: CGFloat = 28, relativeTo style: Font.TextStyle = .title) -> Font { display(size, relativeTo: style) }
        static func place(_ size: CGFloat = 22, relativeTo style: Font.TextStyle = .title2) -> Font { TageslichtMetrics.title(size, relativeTo: style) }
        static let section = AlbumSchrift.abschnitt.font
        static let headline = AlbumSchrift.text.semibold.font
        static let body = AlbumSchrift.text.font
        static let subheadline = AlbumSchrift.neben.font
        static let footnote = AlbumSchrift.klein.font
        static let caption = AlbumSchrift.klein.font
        /// Schriftzug „Album“, das Zeichen der App.
        static func wordmark(_ size: CGFloat = 28, relativeTo style: Font.TextStyle = .title) -> Font { TageslichtMetrics.title(size, relativeTo: style) }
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
        static let page: CGFloat = TageslichtMetrics.page
    }

    /// Eckenradien, immer mit kontinuierlicher Kurve. Marken haben fast keine Ecke.
    enum Radius {
        static let photo: CGFloat = 4
        static let small: CGFloat = 16
        static let card: CGFloat = 24
        /// Große Bildflächen.
        static let stage: CGFloat = 28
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
        static let button: CGFloat = 55
        static let thumb: CGFloat = 48
    }

    /// Gemeinsame Bewegungswerte. Besondere Choreografien behalten ihre eigenen Schwellen und Beats.
    enum Motion {
        static let press = Animation.spring(response: 0.25, dampingFraction: 0.7)
        static let panel = Animation.spring(response: 0.42, dampingFraction: 0.88)
        static let decisionReturn = Animation.spring(response: 0.4, dampingFraction: 0.72)
        static let reducedFade = Animation.easeInOut(duration: 0.2)
    }

    /// Schattenfarbe: Tinte, in beiden Modi gleich.
    static let shadow = rgb(28, 26, 23)
}

// MARK: Textstile

/// Acht Textstile. Jeder trägt Schrift, Größe und Laufweite; alle wachsen mit der Systemschrift.
/// Times New Roman (`ort`, `ortGross`) nur für Orte, Reiseziele und die Titel leerer Zustände.
struct AlbumSchrift {
    private let family: String
    private let size: CGFloat
    private var weight: Font.Weight
    let tracking: CGFloat
    private let relativeTo: Font.TextStyle

    private init(_ family: String, _ size: CGFloat, _ weight: Font.Weight, _ tracking: CGFloat, _ relativeTo: Font.TextStyle) {
        self.family = family; self.size = size; self.weight = weight; self.tracking = tracking; self.relativeTo = relativeTo
    }

    static let seitentitel = AlbumSchrift("Inter", 34, .bold, -0.7, .largeTitle)
    static let titel = AlbumSchrift("Inter", 26, .bold, -0.5, .title)
    static let abschnitt = AlbumSchrift("Inter", 20, .semibold, 0, .title3)
    static let text = AlbumSchrift("Inter", 17, .regular, 0, .body)
    static let neben = AlbumSchrift("Inter", 15, .regular, 0, .subheadline)
    static let klein = AlbumSchrift("Inter", 13, .regular, 0, .footnote)
    static let ortGross = AlbumSchrift("TimesNewRomanPSMT", 40, .regular, -0.8, .largeTitle)
    static let ort = AlbumSchrift("TimesNewRomanPSMT", 24, .regular, 0, .title2)

    /// Für Zeilentitel und Knöpfe.
    var semibold: AlbumSchrift {
        var copy = self; copy.weight = .semibold; return copy
    }

    /// Eine Stufe kräftiger, für die iOS-Einstellung „Fetter Text“: eigene Schriften folgen ihr nicht von selbst.
    fileprivate var fuerFettenText: AlbumSchrift {
        var copy = self
        copy.weight = weight == .regular ? .semibold : weight == .semibold ? .bold : .heavy
        return copy
    }

    var font: Font {
        let base = Font.custom(family, size: size, relativeTo: relativeTo)
        return weight == .regular ? base : base.weight(weight)
    }

    /// Dieselbe Schrift für UIKit (Titel der Navigationsleiste).
    fileprivate func uiFont(maximum: CGFloat) -> UIFont {
        let uiWeight: UIFont.Weight = weight == .bold ? .bold : .semibold
        let descriptor = UIFontDescriptor(fontAttributes: [.family: family, .traits: [UIFontDescriptor.TraitKey.weight: uiWeight]])
        let style: UIFont.TextStyle = relativeTo == .largeTitle ? .largeTitle : .headline
        return UIFontMetrics(forTextStyle: style).scaledFont(for: UIFont(descriptor: descriptor, size: size), maximumPointSize: maximum)
    }

    /// Systemtitel der Navigationsleiste in `titel` (wie `PlaceSheetHeader`) und `text`; der Hintergrund bleibt vom System.
    static func applyNavigationTitles() {
        let bar = UINavigationBar.appearance()
        // Das System lässt 16 pt Rand, unsere Blätter beginnen bei 20.
        let indent = NSMutableParagraphStyle()
        indent.firstLineHeadIndent = Stitch.Space.page - 16
        indent.lineBreakMode = .byTruncatingTail
        bar.largeTitleTextAttributes = [.font: titel.uiFont(maximum: 40), .kern: titel.tracking,
                                        .foregroundColor: UIColor(ReiseStil.tinte), .paragraphStyle: indent]
        bar.titleTextAttributes = [.font: text.semibold.uiFont(maximum: 22), .foregroundColor: UIColor(ReiseStil.tinte)]
    }
}

extension View {
    func schrift(_ stil: AlbumSchrift) -> some View {
        modifier(SchriftModifier(stil: stil))
    }
}

private struct SchriftModifier: ViewModifier {
    let stil: AlbumSchrift
    @Environment(\.legibilityWeight) private var legibilityWeight

    func body(content: Content) -> some View {
        let wirksam = legibilityWeight == .bold ? stil.fuerFettenText : stil
        content.font(wirksam.font).tracking(wirksam.tracking)
    }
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
        case DayPlanGenerator.nightlife: Stitch.Stamp.apricot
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
        case DayPlanGenerator.nightlife: "moon.stars"
        default: "sparkle"
        }
    }
}

// MARK: Knöpfe

/// Hauptaktion in Tinte, Nebenaktion auf weißer Fläche.
struct StitchButton: ButtonStyle {
    var primary = false
    @Environment(\.isEnabled) private var enabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: Stitch.Size.button / 2, style: .continuous)
        let foreground = enabled ? (primary ? Stitch.paper : Stitch.ink) : ReiseStil.sekundaer
        let background = enabled ? (primary ? Stitch.ink : Stitch.card) : ReiseStil.auswahl
        return configuration.label
            .schrift(.text.semibold)
            .labelStyle(.titleAndIcon)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, Stitch.Space.m)
            .padding(.vertical, Stitch.Space.s)
            .frame(maxWidth: .infinity, minHeight: Stitch.Size.button, alignment: .center)
            .foregroundStyle(foreground)
            .background(background, in: shape)
            .overlay(shape.strokeBorder(Stitch.line, lineWidth: enabled && !primary ? 1 : 0))
            .contentShape(shape)
            .opacity(enabled && configuration.isPressed ? 0.82 : 1)
            .scaleEffect(!reduceMotion && enabled && configuration.isPressed ? 0.98 : 1)
            .animation(reduceMotion ? nil : Stitch.Motion.press, value: configuration.isPressed)
    }
}

/// Weißer runder Knopf nur mit Symbol, 44 × 44, mit Kartenschatten.
struct HeaderIconButton: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold)).foregroundStyle(Stitch.ink)
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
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
            .schrift(.neben.semibold).foregroundStyle(tint)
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
            Text(title).schrift(.abschnitt).foregroundStyle(Stitch.ink)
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
