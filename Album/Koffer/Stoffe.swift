import SwiftUI

/// Bilder der Stoffe und Beschläge. Quelle: `Design/Koffer/export.py`.
enum StoffBild {
    static func gewebe(_ scheme: ColorScheme) -> Image { Image("Koffer/Stoff/gewebe" + (scheme == .dark ? "Abend" : "Hell")) }
    static let korn = Image("Koffer/Stoff/korn")
    static let leder = Image("Koffer/Stoff/leder")
    static let laub = Image("Koffer/Stoff/laub")
    static let schloss = Image("Koffer/Stoff/schloss")
    static let griff = Image("Koffer/Stoff/griff")
    static let oese = Image("Koffer/Stoff/oese")
}

/// Gewaschenes Leintuch. Falten und Licht liegen einmal über die ganze Fläche, die Webart ist gekachelt.
struct Leinen: View {
    /// Schatten eines Zweigs am Fenster, nur auf Hauptansichten.
    var laub = false
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var weht = false

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Image("Koffer/Stoff/leinen" + (scheme == .dark ? "Abend" : "Hell"))
                    .resizable().scaledToFill()
                    .frame(width: geo.size.width, height: geo.size.height)
                StoffBild.gewebe(scheme).resizable(resizingMode: .tile)
                if laub && scheme == .light {
                    StoffBild.laub.resizable().scaledToFill()
                        .frame(width: geo.size.width, height: geo.size.height)
                        .rotationEffect(.degrees(weht ? 1.2 : -0.8), anchor: .topTrailing)
                        .offset(x: weht ? 5 : -4)
                        .onAppear {
                            guard !reduceMotion else { return }
                            withAnimation(.easeInOut(duration: 9).repeatForever(autoreverses: true)) { weht = true }
                        }
                }
            }
            .clipped()
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Gefüllte Form mit Webart, für Futter und Packwürfel.
struct Stoff<S: InsettableShape>: View {
    let form: S
    var farbe = Stitch.futter
    var staerke = 1.0
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        form.fill(farbe)
            .overlay { StoffBild.gewebe(scheme).resizable(resizingMode: .tile).opacity(staerke).clipShape(form) }
            .allowsHitTesting(false)
    }
}

/// Leder mit Narben und umlaufender Naht.
struct Leder<S: InsettableShape>: View {
    let form: S
    var naht = true
    @Environment(\.colorScheme) private var scheme

    private var toene: [Color] {
        scheme == .dark
            ? [Color(red: 0.55, green: 0.42, blue: 0.31), Color(red: 0.44, green: 0.33, blue: 0.24)]
            : [Color(red: 0.80, green: 0.68, blue: 0.54), Color(red: 0.70, green: 0.57, blue: 0.43)]
    }

    var body: some View {
        form.fill(LinearGradient(colors: toene, startPoint: .topLeading, endPoint: .bottomTrailing))
            .overlay { StoffBild.leder.resizable(resizingMode: .tile).clipShape(form) }
            .overlay { Lichtkante(form: form) }
            .overlay { if naht { Naht(form: form) } }
            .allowsHitTesting(false)
    }
}

struct Naht<S: InsettableShape>: View {
    let form: S
    var abstand: CGFloat = 5
    var farbe = Color(red: 1, green: 0.957, blue: 0.894).opacity(0.72)

    var body: some View {
        form.inset(by: abstand)
            .stroke(farbe, style: StrokeStyle(lineWidth: 1, lineCap: .round, dash: [4, 3.4]))
    }
}

/// Helle Kante oben links, dunkle unten rechts: macht aus einer Fläche einen Körper.
struct Lichtkante<S: InsettableShape>: View {
    let form: S
    var breite: CGFloat = 1.5
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        form.strokeBorder(
            LinearGradient(stops: [
                .init(color: .white.opacity(scheme == .dark ? 0.16 : 0.55), location: 0),
                .init(color: .white.opacity(0), location: 0.42),
                .init(color: .black.opacity(0), location: 0.58),
                .init(color: .black.opacity(scheme == .dark ? 0.42 : 0.2), location: 1)
            ], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: breite)
    }
}

/// Matte Hartschale in der Farbe der Reise.
struct Schale<S: InsettableShape>: View {
    let form: S
    let farbe: Kofferfarbe
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        form.fill(LinearGradient(colors: farbe.toene(scheme), startPoint: .topLeading, endPoint: .bottomTrailing))
            .overlay { StoffBild.korn.resizable(resizingMode: .tile).opacity(scheme == .dark ? 0.7 : 1).clipShape(form) }
            .overlay { Lichtkante(form: form, breite: 2) }
            .allowsHitTesting(false)
    }
}

/// Gedämpfte Kofferfarben. Jede Reise hat ihre eigene, man kann sie ändern.
enum Kofferfarbe: String, CaseIterable, Identifiable {
    case salbei, taubenblau, sand, ton, malve, greige
    var id: String { rawValue }

    var name: String {
        switch self {
        case .salbei: "Salbei"
        case .taubenblau: "Taubenblau"
        case .sand: "Sand"
        case .ton: "Ton"
        case .malve: "Malve"
        case .greige: "Greige"
        }
    }

    func toene(_ scheme: ColorScheme) -> [Color] {
        let hex: (Int, Int, Int)
        switch self {
        case .salbei: hex = (0xB3BCAB, 0xA3AC9B, 0x929B8A)
        case .taubenblau: hex = (0xB4C0C6, 0xA0ADB4, 0x8D9AA1)
        case .sand: hex = (0xD6C7AC, 0xC8B79C, 0xB5A48A)
        case .ton: hex = (0xCDB1A0, 0xBEA190, 0xAA8E7E)
        case .malve: hex = (0xBFAFB4, 0xAE9CA2, 0x9A888E)
        case .greige: hex = (0xC4BDB1, 0xB4AD9F, 0xA19A8C)
        }
        // Abendlicht: dunkler und eine Spur wärmer, nicht grau.
        let k = scheme == .dark ? (0.62, 0.59, 0.55) : (1, 1, 1)
        return [hex.0, hex.1, hex.2].map {
            Color(.sRGB, red: Double(($0 >> 16) & 255) / 255 * k.0,
                  green: Double(($0 >> 8) & 255) / 255 * k.1,
                  blue: Double($0 & 255) / 255 * k.2)
        }
    }

    func grund(_ scheme: ColorScheme) -> Color { toene(scheme)[1] }

    // MARK: Zuordnung

    private static func schluessel(_ trip: UUID) -> String { "koffer.farbe.\(trip.uuidString)" }

    /// Gewählte Farbe, sonst eine aus der Reise abgeleitete. Sie bleibt gleich, auch wenn andere Reisen dazukommen.
    static func fuer(_ trip: UUID?, defaults: UserDefaults = .standard) -> Kofferfarbe {
        guard let trip else { return .greige }
        if let raw = defaults.string(forKey: schluessel(trip)), let farbe = Kofferfarbe(rawValue: raw) { return farbe }
        return allCases[Int(Gegenstand.streuung(trip.uuidString) % UInt32(allCases.count))]
    }

    static func merken(_ farbe: Kofferfarbe, fuer trip: UUID, defaults: UserDefaults = .standard) {
        defaults.set(farbe.rawValue, forKey: schluessel(trip))
    }
}

extension EnvironmentValues {
    /// Farbe des Koffers der offenen Reise.
    @Entry var kofferfarbe = Kofferfarbe.salbei
}

extension View {
    /// Schatten eines Gegenstands auf dem Tuch: Licht von links oben.
    func wurf(_ hoehe: CGFloat = 8) -> some View {
        shadow(color: Stitch.shadow.opacity(0.26), radius: hoehe * 0.9, x: hoehe * 0.55, y: hoehe * 0.8)
    }
}
