import SwiftUI

/// Entspricht den Reisekarten aus Design/Album-Reisen.html.
enum ReiseStil {
    static let papier = Stitch.dynamic(light: (247, 246, 244), dark: (5, 8, 19))
    static let tinte = Stitch.dynamic(light: (23, 23, 29), dark: (242, 242, 247))
    static let sekundaer = Stitch.dynamic(light: (96, 96, 106), dark: (184, 187, 200))
    static let link = Stitch.dynamic(light: (41, 36, 72), dark: (204, 198, 255))
    static let auswahl = Stitch.dynamic(light: (233, 232, 230), dark: (52, 54, 72))
    static let titel = Font.custom("Inter", size: 36, relativeTo: .largeTitle).weight(.bold)
    static let ort = Font.custom("TimesNewRomanPSMT", size: 41, relativeTo: .largeTitle)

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
        case .porto: return "ReisePorto"
        case .luzern: return "ReiseLuzern"
        case .other: return "ReiseSee"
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
                .clipShape(RoundedRectangle(cornerRadius: 17))
            VStack(alignment: .leading, spacing: 4) {
                Text(store.tripName).font(Stitch.Face.place(30, relativeTo: .title))
                    .tracking(-0.65).foregroundStyle(ReiseStil.tinte)
                if people {
                    let names = ReiseInitialen.companions(store.data.trip.travelers ?? [], me: store.me)
                    Text((names + ["Du"]).joined(separator: ", "))
                        .font(Stitch.Face.footnote).foregroundStyle(ReiseStil.sekundaer)
                } else if let dates = ReiseStil.zeitraum(store.data.trip) {
                    Text(dates).font(Stitch.Face.footnote).foregroundStyle(ReiseStil.sekundaer)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            if people { StudioPeople() }
        }
        .accessibilityElement(children: .combine)
    }
}

private enum StudioCity {
    case prag, paris, porto, luzern, other

    init(_ destination: String) {
        switch destination.split(separator: ",").first?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "prag", "praha", "prague": self = .prag
        case "paris": self = .paris
        case "porto", "oporto": self = .porto
        case "luzern", "lucerne": self = .luzern
        default: self = .other
        }
    }
}

struct StudioArtwork: View {
    let destination: String
    let variant: Int

    private var asset: String {
        let light = variant == 0 ? "Soir" : variant == 2 ? "Nuit" : ""
        switch StudioCity(destination) {
        case .prag: return "StudioPrag" + light
        case .paris: return "StudioParis" + light
        case .porto: return "ReisePorto"
        case .luzern: return "ReiseLuzern"
        case .other: return "ReiseSee"
        }
    }

    var body: some View {
        GeometryReader { geo in
            Image(asset).resizable().scaledToFill()
                .frame(width: geo.size.width, height: geo.size.height, alignment: .center)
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

    static func companions(_ travelers: [String], me: String) -> [String] {
        var seen = Set(["wir", "ich", "du", me.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()])
        return travelers.compactMap {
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
            mark("Du", color: Color(red: 0.09, green: 0.09, blue: 0.12))
        }
        .accessibilityHidden(true)
    }

    private func mark(_ text: String, color: Color) -> some View {
        Text(text).font(.system(size: 12, weight: .semibold))
            .foregroundStyle(text == "Du" ? .white : Color(white: 0.09))
            .frame(width: 32, height: 32)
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
