import SwiftUI

/// Reisegegenstände, die für Orte im Koffer liegen. Bilder: `Design/Koffer/gegenstaende*.js`.
enum Gegenstand: String, CaseIterable {
    case tasse, besteck, schale, glas, hoernchen, eis, flasche
    case kamera, buch, karten, plan, heft
    case fernglas, brille, hut, postkarte, kompass
    case tasche, paeckchen, boerse, halstuch
    case schluessel, kultur, wecker, decke
    case tuch, sandalen, muschel, blatt, lampe
    case bordkarte, pass, hoerer, maske
    case zettel, klammer, umschlag

    var bild: String { "Koffer/Gegenstand/\(rawValue)" }

    /// Feste Streuung (FNV-1a). Swifts `Hasher` ist je Start anders und deshalb hier unbrauchbar.
    static func streuung(_ text: String) -> UInt32 {
        var h: UInt32 = 2_166_136_261
        for byte in text.utf8 { h = (h ^ UInt32(byte)) &* 16_777_619 }
        return h ^ (h >> 13)
    }

    // MARK: Bedeutung

    private static let essen: [Gegenstand] = [.besteck, .tasse, .schale, .glas, .hoernchen, .eis]
    private static let sehen: [Gegenstand] = [.kamera, .buch, .karten, .plan, .heft]
    private static let aussicht: [Gegenstand] = [.fernglas, .brille, .hut, .postkarte, .kompass]
    private static let kaufen: [Gegenstand] = [.tasche, .paeckchen, .boerse, .halstuch]
    private static let schlafen: [Gegenstand] = [.schluessel, .kultur, .wecker, .decke]
    private static let ideen: [Gegenstand] = [.zettel, .klammer, .umschlag]

    /// Stichwörter im Namen, das erste passende gewinnt. Kurze Wörter zählen nur als ganzes Wort.
    private static let stichwoerter: [([String], [Gegenstand])] = [
        (["eis", "gelato", "gelateria", "eisdiele", "ice cream", "glace", "heladeria", "sorbet"], [.eis]),
        (["cafe", "kaffee", "coffee", "espresso", "roestere", "rostere", "teehaus", "tea", "kavarna", "kissaten"], [.tasse, .hoernchen]),
        (["backerei", "baeckerei", "bakery", "boulangerie", "patisserie", "konditorei", "fruhstuck", "fruehstueck", "brunch", "pastel"], [.hoernchen, .tasse]),
        (["bar", "cocktail", "rooftop", "weinbar", "wine", "vino", "aperitif", "pub", "brauerei", "brewery", "biergarten", "club", "sake"], [.glas]),
        (["ramen", "sushi", "nudel", "noodle", "udon", "soba", "pho", "izakaya", "thai", "curry", "suppe", "dim sum"], [.schale]),
        (["restaurant", "bistro", "trattoria", "osteria", "taverna", "brasserie", "ristorante", "taberna", "abendessen", "dinner", "lunch", "mittagessen", "gasthaus", "lokal", "wirtshaus"], [.besteck, .schale, .glas]),
        (["flughafen", "airport", "flug", "flight", "abflug"], [.bordkarte, .pass, .maske, .hoerer]),
        (["bahnhof", "zugfahrt", "station", "train", "ferry", "fahre", "faehre", "busbahnhof"], [.hoerer, .bordkarte, .pass]),
        (["hotel", "hostel", "ryokan", "airbnb", "pension", "apartment", "ferienwohnung", "unterkunft", "guesthouse", "camping", "oma", "opa", "eltern"], [.schluessel, .kultur, .wecker, .decke]),
        (["strand", "beach", "playa", "praia", "plage", "lagune", "surf", "strandbad", "freibad", "pool"], [.tuch, .sandalen, .muschel, .brille]),
        (["therme", "onsen", "lagoon", "hot spring", "spa", "sauna", "hammam"], [.tuch, .sandalen]),
        (["hohle", "hoehle", "cave", "nachtmarkt", "polarlicht", "nordlicht", "aurora", "sternwarte"], [.lampe, .kompass]),
        (["wanderung", "wandern", "hike", "trail", "wald", "bambus", "forest", "wasserfall", "nationalpark", "schlucht", "gletscher", "vulkan"], [.kompass, .flasche, .blatt, .lampe]),
        (["park", "garten", "garden", "jardin", "jardim", "botanisch"], [.blatt, .decke, .hut]),
        (["museum", "galerie", "gallery", "ausstellung", "theater", "theatre", "oper", "opera", "konzert", "kino", "zoo", "schloss", "palast", "palace", "castle"], [.karten, .kamera, .heft]),
        (["bibliothek", "library", "buchhandlung", "bookstore", "livraria", "kloster"], [.buch, .heft]),
        (["aussicht", "turm", "tower", "viewpoint", "miradouro", "gipfel", "panorama"], [.fernglas, .brille, .postkarte]),
        (["markt", "market", "mercado", "marche", "flohmarkt", "bazar", "souk"], [.tasche, .paeckchen]),
        (["boutique", "laden", "store", "shop", "kaufhaus", "vintage"], [.tasche, .halstuch, .paeckchen, .boerse])
    ]

    private static func gruppe(_ category: String) -> [Gegenstand] {
        let text = category.lowercased()
        if text.contains("essen") || text.contains("trinken") { return essen }
        if text.contains("sehen") { return sehen }
        if text.contains("aussicht") { return aussicht }
        if text.contains("shopping") { return kaufen }
        if text.contains("unterkunft") { return schlafen }
        return ideen
    }

    private static func gedreht(_ liste: [Gegenstand], um wert: UInt32) -> [Gegenstand] {
        guard !liste.isEmpty else { return [] }
        let start = Int(wert % UInt32(liste.count))
        return Array(liste[start...] + liste[..<start])
    }

    /// Alle Gegenstände, der treffendste zuerst: Name, dann Art, dann irgendeiner.
    static func auswahl(title: String, category: String) -> [Gegenstand] {
        let text = title.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "de_DE"))
        let worte = Set(text.split { !$0.isLetter && !$0.isNumber }.map(String.init))
        let treffer = stichwoerter.first { worter, _ in
            worter.contains { $0.count < 5 ? worte.contains($0) : text.contains($0) }
        }?.1 ?? []
        let wert = streuung(title)
        // Ein Name wie „Hotelbar“ darf die gewählte Art nicht überstimmen, wenn sie etwas anderes sagt.
        let art = gruppe(category)
        let passend = art == ideen ? treffer : treffer.filter { art.contains($0) || !(essen + kaufen + schlafen).contains($0) }
        var gesehen = Set<Gegenstand>()
        return (passend + gedreht(art, um: wert) + gedreht(allCases, um: wert)).filter { gesehen.insert($0).inserted }
    }

    /// Fester Gegenstand je Ort. An einem Tag kommt keiner doppelt vor, solange es genug gibt.
    static func verteilen(_ places: [Place]) -> [String: Gegenstand] {
        var belegt: [TripDay?: Set<Gegenstand>] = [:]
        var result: [String: Gegenstand] = [:]
        for place in places.sorted(by: { $0.id < $1.id }) where !place.deleted {
            let liste = auswahl(title: place.title, category: place.category)
            let wahl = liste.first { !belegt[place.plannedDate, default: []].contains($0) } ?? liste[0]
            belegt[place.plannedDate, default: []].insert(wahl)
            result[place.id] = wahl
        }
        return result
    }
}

extension AlbumStore {
    /// Für Listen einmal holen und nachschlagen.
    var gegenstaende: [String: Gegenstand] { Gegenstand.verteilen(data.places) }
    func gegenstand(for place: Place) -> Gegenstand {
        gegenstaende[place.id] ?? Gegenstand.auswahl(title: place.title, category: place.category)[0]
    }
}

/// Ein Gegenstand mit seinem gemalten Schatten. Kleine Größen nutzen das kleine Bild.
struct GegenstandBild: View {
    let gegenstand: Gegenstand
    var groesse: CGFloat = 64
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Image(groesse > 88 ? gegenstand.bild : gegenstand.bild + "Klein")
            .resizable().scaledToFit()
            .frame(width: groesse, height: groesse)
            // Abends etwas gedämpft, damit helle Dinge nicht leuchten.
            .brightness(scheme == .dark ? -0.06 : 0)
            .saturation(scheme == .dark ? 0.94 : 1)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// Foto des Orts als Abzug, sonst sein Gegenstand auf Stoff. Beides wirkt fertig.
struct Ortsbild: View {
    @Environment(AlbumStore.self) private var store
    let place: Place
    var breite = 400
    var groesse: CGFloat = 96

    var body: some View {
        ZStack {
            Stoff(form: Rectangle())
            GegenstandBild(gegenstand: store.gegenstand(for: place), groesse: groesse)
            if let asset = place.displayImage {
                AlbumPhoto(asset: asset, root: store.root, thumbnailWidth: breite, showsPlaceholder: false)
            }
        }
        .accessibilityHidden(true)
    }
}
