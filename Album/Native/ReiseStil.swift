import SwiftUI

/// Entspricht den Reisekarten aus Design/Album-Reisen.html.
enum ReiseStil {
    static let papier = Stitch.dynamic(light: (247, 246, 244), dark: (5, 8, 19))
    static let tinte = Stitch.dynamic(light: (23, 23, 29), dark: (242, 242, 247))
    static let sekundaer = Stitch.dynamic(light: (96, 96, 106), dark: (184, 187, 200))
    static let link = Stitch.dynamic(light: (41, 36, 72), dark: (204, 198, 255))
    /// Schwebende Zeilen über der abgedunkelten Seite. Im Dunkeln heller als eine Karte, sonst verschwinden sie.
    static let schwebend = Stitch.dynamic(light: (255, 255, 255), dark: (52, 54, 72))
    static let schwebendSymbol = Stitch.dynamic(light: (233, 232, 230), dark: (80, 83, 106))
    static let auswahl = Stitch.dynamic(light: (233, 232, 230), dark: (52, 54, 72))

    static func zeitraum(_ trip: TripInfo, includeYear: Bool = false) -> String? {
        let year = includeYear || trip.startDate?.rawValue.prefix(4) != trip.endDate?.rawValue.prefix(4)
        return TripCalendar(trip: trip).rangeLabel(wideMonth: true, includeYear: year)?
            .replacingOccurrences(of: " – ", with: " bis ")
            .replacingOccurrences(of: "–", with: " bis ")
    }
}

struct ReiseMotiv: View {
    @Environment(\.dynamicTypeSize) private var type
    let destination: String
    var thumbnail = false

    private var asset: String {
        switch StudioCity(destination) {
        case .prag: return thumbnail ? "ReisePragMini" : "ReisePrag"
        case .paris: return thumbnail ? "StudioParis" : "ReiseParis"
        case .landscape(let name): return name
        }
    }

    var body: some View {
        GeometryReader { geo in
            Image(asset).resizable().scaledToFill()
                .frame(width: geo.size.width, height: geo.size.height)
                .clipped()
                .overlay {
                    if !thumbnail {
                        if type.isAccessibilitySize {
                            Color(red: 0.04, green: 0.05, blue: 0.14).opacity(0.52)
                        }
                        LinearGradient(stops: [
                            .init(color: Color(red: 0.05, green: 0.075, blue: 0.15).opacity(0.61), location: 0),
                            .init(color: .clear, location: 0.58)
                        ], startPoint: .bottomLeading, endPoint: .topTrailing)
                        LinearGradient(stops: [
                            .init(color: .clear, location: 0.27),
                            .init(color: Color(red: 0.07, green: 0.07, blue: 0.14).opacity(0.15), location: 0.47),
                            .init(color: Color(red: 0.03, green: 0.04, blue: 0.13).opacity(0.75), location: 1)
                        ], startPoint: .top, endPoint: .bottom)
                    }
                }
        }
        .accessibilityHidden(true)
    }
}

/// Kompakter Reisekontext in den Blättern für die ganze Gruppe.
struct ReiseKontext: View {
    @Environment(AlbumStore.self) private var store
    @Environment(\.dynamicTypeSize) private var type
    var people = false

    var body: some View {
        let city = store.data.trip.destination?.nilIfEmpty ?? store.tripName
        let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout(spacing: 14))
        layout {
            ReiseMotiv(destination: city, thumbnail: true)
                .frame(width: 64, height: 68)
                .clipShape(RoundedRectangle(cornerRadius: Stitch.Radius.small))
            VStack(alignment: .leading, spacing: 4) {
                Text(store.tripName).schrift(.ort)
                    .foregroundStyle(ReiseStil.tinte)
                if people {
                    let names = ReiseInitialen.companions(store.data.trip.travelers ?? [], me: store.me)
                    Text((names + ["Du"]).joined(separator: ", "))
                        .schrift(.klein).foregroundStyle(ReiseStil.sekundaer)
                } else if let dates = ReiseStil.zeitraum(store.data.trip) {
                    Text(dates).schrift(.klein).foregroundStyle(ReiseStil.sekundaer)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            if people { StudioPeople() }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Städte mit eigenem Bild. Neue Motive entstehen in `Design/Stadtmotive`; alle anderen Ziele zeigen den See.
private enum StudioCity: Equatable {
    case prag, paris
    case landscape(String)

    private static let motifs: [String: String] = [
        "porto": "ReisePorto", "oporto": "ReisePorto",
        "luzern": "ReiseLuzern", "lucerne": "ReiseLuzern",
        "rom": "ReiseRom", "rome": "ReiseRom", "roma": "ReiseRom",
        "barcelona": "ReiseBarcelona",
        "lissabon": "ReiseLissabon", "lisbon": "ReiseLissabon", "lisboa": "ReiseLissabon",
        "london": "ReiseLondon",
        "amsterdam": "ReiseAmsterdam",
        "kopenhagen": "ReiseKopenhagen", "copenhagen": "ReiseKopenhagen", "københavn": "ReiseKopenhagen", "kobenhavn": "ReiseKopenhagen",
        "budapest": "ReiseBudapest",
        "tokio": "ReiseTokio", "tokyo": "ReiseTokio",
        "berlin": "ReiseBerlin",
        "wien": "ReiseWien", "vienna": "ReiseWien",
        "istanbul": "ReiseIstanbul", "istambul": "ReiseIstanbul",
        "madrid": "ReiseMadrid",
        "dubrovnik": "ReiseDubrovnik",
        "mexiko-stadt": "ReiseMexiko", "mexiko stadt": "ReiseMexiko", "mexico city": "ReiseMexiko",
        "ciudad de méxico": "ReiseMexiko", "ciudad de mexico": "ReiseMexiko", "cdmx": "ReiseMexiko"
    ]

    init(_ destination: String) {
        let name = destination.split(separator: ",").first?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() ?? ""
        switch name {
        case "prag", "praha", "prague": self = .prag
        case "paris": self = .paris
        default: self = .landscape(Self.motifs[name] ?? "ReiseSee")
        }
    }
}

struct StudioArtwork: View {
    let destination: String
    let variant: Int
    var portrait = false
    static let night = Color(red: 0.05, green: 0.055, blue: 0.14)

    private var asset: String {
        let light = variant == 0 ? "Soir" : variant == 2 ? "Nuit" : ""
        switch StudioCity(destination) {
        case .prag: return "StudioPrag" + light
        case .paris: return "StudioParis" + light
        case .landscape(let name): return name
        }
    }

    var body: some View {
        GeometryReader { geo in
            let city = StudioCity(destination)
            let landscape = city != .prag && city != .paris
            let height = portrait && landscape ? min(geo.size.height, geo.size.width * 1.08) : geo.size.height
            let offset = portrait && landscape ? max(0, 2 * height - geo.size.width) * 0.30 : 0
            Image(asset).resizable().scaledToFill()
                .frame(width: geo.size.width, height: height, alignment: .center)
                .offset(x: -offset)
                .overlay {
                    if portrait && landscape {
                        LinearGradient(stops: [
                            .init(color: .clear, location: 0.58),
                            .init(color: Self.night, location: 1)
                        ], startPoint: .top, endPoint: .bottom)
                    }
                }
                .frame(height: geo.size.height, alignment: .top)
                .background(Self.night)
                .clipped()
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

struct StudioPeople: View {
    @Environment(AlbumStore.self) private var store

    var body: some View {
        ReiseInitialen(names: ReiseInitialen.companions(store.data.trip.travelers ?? [], me: store.me))
    }
}

struct ReiseInitialen: View {
    let names: [String]
    @Environment(\.colorScheme) private var colorScheme

    static func companions(_ travelers: [String], me: String) -> [String] {
        let own = me.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        var seen = Set(["wir", "ich", "du", own])
        var others = travelers
        // Aus einer Buchung kommt „Mia Muster“, in der App heißt dieselbe Person „Mia“. Sie ist „Du“ und steht nicht doppelt da.
        if !others.contains(where: { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == own }),
           let booked = others.firstIndex(where: { TravelLedger.isSamePerson($0, me) }) {
            others.remove(at: booked)
        }
        return others.compactMap {
            let name = $0.trimmingCharacters(in: .whitespacesAndNewlines)
            return !name.isEmpty && seen.insert(name.lowercased()).inserted ? name : nil
        }
    }

    var body: some View {
        HStack(spacing: -8) {
            ForEach(Array(names.prefix(2).enumerated()), id: \.offset) { index, name in
                mark(String(name.prefix(1)).uppercased(), color: index == 0
                     ? Color(red: 0.91, green: 0.855, blue: 0.784)
                     : Color(red: 0.827, green: 0.875, blue: 0.886))
            }
            mark("Du", color: isMeColor, isMe: true)
        }
        .accessibilityHidden(true)
    }

    private var isMeColor: Color { ReiseStil.tinte }

    private func mark(_ text: String, color: Color, isMe: Bool = false) -> some View {
        Text(text).schrift(.klein.semibold).dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .foregroundStyle(isMe ? ReiseStil.papier : Color(white: 0.09))
            .frame(minWidth: 32, minHeight: 32)
            .background(color, in: Circle())
            .overlay(Circle().stroke(ReiseStil.papier, lineWidth: 2))
    }
}

/// Bei einem Wechsel von der Wischkarte in die Liste oder das Detail bleibt das Motiv gleich.
struct ReiseOrtsbild: View {
    @Environment(AlbumStore.self) private var store
    let place: Place
    let root: URL
    var width = 200

    var body: some View {
        StudioArtwork(destination: store.data.trip.destination?.nilIfEmpty ?? store.tripName,
                      variant: store.motivIndex(for: place))
            .overlay {
                if let asset = place.displayImage {
                    AlbumPhoto(asset: asset, root: root, thumbnailWidth: width, showsPlaceholder: false)
                }
            }
            .accessibilityHidden(true)
    }
}

extension AlbumStore {
    func motivIndex(for place: Place) -> Int {
        (places.firstIndex { $0.id == place.id } ?? 0) % 3
    }
}

struct TripIntroLink {
    let title: String
    let symbol: String
    let identifier: String
    let action: () -> Void
}

/// Der Inhalt darf bei großer Schrift scrollen. Die Hauptaktion behält ihren Platz über dem Dock.
struct TripIntro<Header: View, Details: View, Actions: View>: View {
    @Environment(AlbumStore.self) private var store
    @Environment(\.verticalSizeClass) private var heightClass
    @Environment(\.dynamicTypeSize) private var type
    let title: String
    let message: String
    var variant = 1
    var link: TripIntroLink?
    @ViewBuilder let header: Header
    @ViewBuilder let details: Details
    @ViewBuilder let actions: Actions

    var body: some View {
        VStack(spacing: 0) {
            GeometryReader { geo in
                let compact = heightClass == .compact && !type.isAccessibilitySize
                let split = compact && Header.self != EmptyView.self && geo.size.width >= 560
                ScrollView {
                    let layout = split ? AnyLayout(HStackLayout(spacing: Stitch.Space.m)) : AnyLayout(VStackLayout(spacing: Stitch.Space.s))
                    layout {
                        if split {
                            VStack(spacing: 8) { header; details }
                                .frame(width: geo.size.width * 0.41)
                        } else {
                            header
                        }
                        card(compact: compact)
                            .padding(.horizontal, split ? 0 : Stitch.Space.page)
                        if !split { details }
                    }
                    .padding(.trailing, split ? Stitch.Space.page : 0)
                    .padding(.vertical, Stitch.Space.xs)
                    .frame(minHeight: geo.size.height)
                }
                .scrollIndicators(.hidden)
                .scrollBounceBehavior(.basedOnSize)
            }
            actions
                .padding(.horizontal, Stitch.Space.page)
                .padding(.top, Stitch.Space.xs)
                .overlay(alignment: .top) { WeicherRand().offset(y: -24) }
                .meldetFesteHoehe()
        }
        .foregroundStyle(ReiseStil.tinte)
        .background(ReiseStil.papier.ignoresSafeArea())
    }

    private func card(compact: Bool) -> some View {
        let destination = store.data.trip.destination?.nilIfEmpty ?? store.tripName
        let ink = StudioArtwork.night
        return VStack(alignment: .leading, spacing: 0) {
            Spacer(minLength: compact ? 10 : type.isAccessibilitySize ? 54 : 84)
            VStack(alignment: .leading, spacing: Stitch.Space.xs) {
                Text(title)
                    .schrift(compact ? .ort : .ortGross)
                    .accessibilityAddTraits(.isHeader)
                Text(message)
                    .schrift(.neben)
                    .lineSpacing(compact ? 1 : 3)
                    .foregroundStyle(.white.opacity(0.94))
                if let link {
                    Rectangle().fill(.white.opacity(0.32)).frame(height: 1).padding(.top, Stitch.Space.xs)
                    Button(action: link.action) {
                        HStack(spacing: Stitch.Space.xs) {
                            Image(systemName: link.symbol)
                            Text(link.title).multilineTextAlignment(.leading)
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right").font(.footnote.weight(.semibold))
                        }
                        .schrift(.text.semibold)
                        .frame(minHeight: Stitch.Size.touch)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier(link.identifier)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Stitch.Space.page)
            .padding(.bottom, link == nil ? Stitch.Space.l : Stitch.Space.s)
            .foregroundStyle(.white)
            .background {
                LinearGradient(colors: [ink.opacity(0), ink.opacity(0.73), ink],
                               startPoint: .top, endPoint: .bottom)
                    .padding(.top, -130)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            StudioArtwork(destination: destination, variant: variant, portrait: true)
                .overlay(ink.opacity(compact || type.isAccessibilitySize ? 0.44 : 0.06))
        }
        .clipShape(RoundedRectangle(cornerRadius: Stitch.Radius.stage, style: .continuous))
    }
}
