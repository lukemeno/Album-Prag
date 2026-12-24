import SwiftUI
import UIKit

/// Gestaltungswerte von Weitwinkel: Kalk, Tinte, ein Rostton. Alles andere kommt aus Fotos und Karte.
enum Weit {
    enum Farbe {
        /// Grundfläche von Blättern und Listen.
        static let papier = dynamisch(0xF7F4EF, 0x131417)
        /// Karten und Felder auf `papier`.
        static let flaeche = dynamisch(0xFFFDFA, 0x1E2024)
        static let tinte = dynamisch(0x24211F, 0xF4F1EB)
        /// Nebentext, auf `papier` und `flaeche` über 4,5 zu 1.
        static let leise = dynamisch(0x68625C, 0xADA8A0)
        static let linie = Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(white: 1, alpha: 0.14) : UIColor(rgb: 0x24211F).withAlphaComponent(0.13) })
        /// Punkt für „jetzt“ und kleine Zeichen, nicht für Text.
        static let akzent = dynamisch(0xD6623E, 0xE98663)
        static let akzentText = dynamisch(0xA8421F, 0xF2A184)
        static let knopf = dynamisch(0x2B2725, 0xF4F1EB)
        static let knopfText = dynamisch(0xFFFDFA, 0x1B1917)
        static let gut = dynamisch(0x46633F, 0xA9C79E)
        /// Himmel hinter dem Globus.
        static let weltOben = dynamisch(0xF3F1EC, 0x16181D)
        static let weltUnten = dynamisch(0xE4E1DA, 0x0D0E11)

        static func dynamisch(_ hell: Int, _ dunkel: Int) -> Color {
            Color(uiColor: uiDynamisch(hell, dunkel))
        }
        static func uiDynamisch(_ hell: Int, _ dunkel: Int) -> UIColor {
            UIColor { $0.userInterfaceStyle == .dark ? UIColor(rgb: dunkel) : UIColor(rgb: hell) }
        }
    }

    enum Mass {
        /// Seitenrand der Vollbilder.
        static let rand: CGFloat = 24
        /// Seitenrand in Blättern.
        static let blatt: CGFloat = 22
        static let treffer: CGFloat = 44
        static let leiste: CGFloat = 58
        static let knopf: CGFloat = 54
        static let karte: CGFloat = 22
        static let wischkarte: CGFloat = 36
    }

    enum Feder {
        /// Folgt dem Finger.
        static let fuehren = Animation.interactiveSpring(response: 0.26, dampingFraction: 0.86)
        /// Kommt nach dem Loslassen zur Ruhe.
        static let setzen = Animation.spring(response: 0.48, dampingFraction: 0.84)
        /// Der Weg zwischen Bild und Karte.
        static let zoom = Animation.spring(response: 0.62, dampingFraction: 0.88)
        static let blende = Animation.easeInOut(duration: 0.28)

        static func passend(_ feder: Animation, ruhig: Bool) -> Animation { ruhig ? blende : feder }
    }
}

extension UIColor {
    convenience init(rgb: Int, alpha: CGFloat = 1) {
        self.init(red: CGFloat((rgb >> 16) & 255) / 255, green: CGFloat((rgb >> 8) & 255) / 255,
                  blue: CGFloat(rgb & 255) / 255, alpha: alpha)
    }
}

// MARK: Schrift

/// New York über die Systemschrift, damit keine Schriftdatei im Projekt liegt.
private struct Serifen: ViewModifier {
    @ScaledMetric private var groesse: CGFloat
    private let gewicht: Font.Weight
    private let enge: CGFloat

    init(_ groesse: CGFloat, relativeTo stil: Font.TextStyle, gewicht: Font.Weight, enge: CGFloat) {
        _groesse = ScaledMetric(wrappedValue: groesse, relativeTo: stil)
        self.gewicht = gewicht
        self.enge = enge
    }

    func body(content: Content) -> some View {
        content.font(.system(size: groesse, weight: gewicht, design: .serif)).tracking(groesse * enge)
    }
}

extension View {
    /// Ortsnamen und Überschriften. Große Grade laufen enger und wachsen langsamer mit der Schriftgröße.
    func serifen(_ groesse: CGFloat, gewicht: Font.Weight = .regular) -> some View {
        let stil: Font.TextStyle = groesse >= 34 ? .largeTitle : groesse >= 26 ? .title : groesse >= 20 ? .title3 : .body
        let enge: CGFloat = groesse >= 40 ? -0.022 : groesse >= 26 ? -0.014 : -0.004
        return modifier(Serifen(groesse, relativeTo: stil, gewicht: gewicht, enge: enge))
    }
}

// MARK: Ortsarten

/// Farbwelt und Zeichen eines Ortes ohne Foto. Freie Kategorien (Beispielreisen, Import) werden sinngemäß erkannt.
enum Ortsart: String, CaseIterable {
    case essen, sehen, aussicht, shopping, unterkunft, idee

    init(kategorie: String) {
        let wort = kategorie.lowercased()
        func hat(_ teile: String...) -> Bool { teile.contains { wort.contains($0) } }
        if hat("essen", "trinken", "café", "cafe", "restaurant", "bar", "markt", "bäck", "frühstück", "wein", "bier") { self = .essen }
        else if hat("unterkunft", "hotel", "übernacht", "ferien", "ryokan") { self = .unterkunft }
        else if hat("shopping", "laden", "geschäft", "einkauf") { self = .shopping }
        else if hat("aussicht", "blick", "park", "ufer", "berg", "see", "strand", "natur", "garten") && !hat("sehenswert") { self = .aussicht }
        else if hat("sehenswert", "museum", "kirche", "altstadt", "brücke", "schloss", "burg", "tempel", "kultur") { self = .sehen }
        else { self = .idee }
    }

    var zeichen: String {
        switch self {
        case .essen: "fork.knife"
        case .sehen: "building.columns"
        case .aussicht: "binoculars"
        case .shopping: "bag"
        case .unterkunft: "bed.double"
        case .idee: "mappin"
        }
    }

    private var toene: [Int] {
        switch self {
        case .essen: [0xA57C7C, 0xA87A66, 0x97806F]
        case .sehen: [0xA2856A, 0x77898F, 0x8B8769]
        case .aussicht: [0x7B90A3, 0x76939A, 0x82937B]
        case .shopping: [0x8F8169, 0x92706A, 0x858298]
        case .unterkunft: [0x94787C, 0x8B8290, 0xA08074]
        case .idee: [0x7A938D, 0x828596, 0x8A9470]
        }
    }

    /// Gleicher Name, gleicher Ton, auch nach einem Neustart.
    func ton(_ name: String) -> UIColor {
        let summe = name.utf8.reduce(UInt32(2_166_136_261)) { ($0 ^ UInt32($1)) &* 16_777_619 }
        return UIColor(rgb: toene[Int(summe % UInt32(toene.count))])
    }
}

// MARK: Material

private struct Glas<Form: InsettableShape>: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var deckend
    @Environment(\.colorSchemeContrast) private var kontrast
    let form: Form
    let interaktiv: Bool

    func body(content: Content) -> some View {
        if deckend || kontrast == .increased {
            content.background(Weit.Farbe.flaeche, in: form).overlay(form.strokeBorder(Weit.Farbe.linie))
        } else if #available(iOS 26, *) {
            content.glassEffect(interaktiv ? .regular.interactive() : .regular, in: form)
        } else {
            content.background(.regularMaterial, in: form)
                .overlay(form.strokeBorder(.white.opacity(0.28), lineWidth: 0.5))
                .shadow(color: .black.opacity(0.12), radius: 16, y: 6)
        }
    }
}

extension View {
    /// Glas gibt es nur an der unteren Leiste und an frei schwebenden Knöpfen, nie an Inhalten.
    func glas(_ form: some InsettableShape = Capsule(), interaktiv: Bool = false) -> some View {
        modifier(Glas(form: form, interaktiv: interaktiv))
    }
}

/// Fensterform der Reisen: oben ein halber Kreis, unten sanft gerundet.
struct Bogenfenster: InsettableShape {
    var unten: CGFloat = 20
    var einzug: CGFloat = 0

    func path(in rect: CGRect) -> Path {
        let r = rect.insetBy(dx: einzug, dy: einzug)
        let oben = min(r.width / 2, r.height)
        let ecke = min(unten, r.width / 2, max(0, r.height - oben))
        return Path(roundedRect: r, cornerRadii: RectangleCornerRadii(topLeading: oben, bottomLeading: ecke, bottomTrailing: ecke, topTrailing: oben),
                    style: .circular)
    }
    func inset(by amount: CGFloat) -> Bogenfenster { var kopie = self; kopie.einzug += amount; return kopie }
}
