import Foundation

/// Themen der angesagten Orte in der Reihenfolge der Filter. `category` ist die Kategorie, unter der ein Ort
/// in der Reise landet.
enum TrendTheme: String, Codable, CaseIterable, Identifiable {
    case highlights, food, nightlife, cafes, view, culture, shopping

    var id: String { rawValue }

    var title: String {
        switch self {
        case .highlights: "Highlights"
        case .view: "Aussicht"
        case .food: "Essen"
        case .cafes: "Cafés"
        case .nightlife: "Bars & Clubs"
        case .culture: "Kultur"
        case .shopping: "Shopping"
        }
    }

    var category: String {
        switch self {
        case .highlights, .culture: "Sehenswert"
        case .view: "Aussicht"
        case .food, .cafes: "Essen & Trinken"
        case .nightlife: DayPlanGenerator.nightlife
        case .shopping: "Shopping"
        }
    }

    var symbol: String {
        switch self {
        case .highlights: "star"
        case .view: "binoculars"
        case .food: "fork.knife"
        case .cafes: "cup.and.saucer"
        case .nightlife: "moon.stars"
        case .culture: "building.columns"
        case .shopping: "bag"
        }
    }
}

struct TrendSource: Codable, Identifiable, Hashable {
    let id: String
    let title: String
    let url: URL
}

struct TrendPlace: Codable, Identifiable, Hashable {
    let id: String
    let name: String
    let theme: TrendTheme
    let latitude: Double
    let longitude: Double
    let note: String
    /// In so vielen der ausgewerteten Reisevideos kommt der Ort vor.
    let videoCount: Int?
    /// Beleg ohne Zählung, zum Beispiel ein Platz in einer Clubliste.
    let signal: String?
    let sourceID: String?

    /// Kennung des Orts in einer Reise.
    var placeID: String { "trend-\(id)" }
}

struct TrendTripDay: Codable, Hashable {
    let title: String
    let placeIDs: [String]
}

struct TrendTrip: Codable, Identifiable, Hashable {
    let id: String
    let title: String
    let subtitle: String
    let days: [TrendTripDay]
}

struct TrendCity: Codable, Identifiable, Hashable {
    let id: String
    let name: String
    let country: String
    let aliases: [String]
    let timeZoneIdentifier: String
    let latitude: Double
    let longitude: Double
    /// Zahl der ausgewerteten Reisevideos. Nil: Für diese Stadt gibt es keine Zählung.
    let videoTotal: Int?
    let sources: [TrendSource]
    let places: [TrendPlace]
    let trips: [TrendTrip]

    /// Häufig gezeigte Orte zuerst, danach die Reihenfolge des Katalogs.
    func ranked(_ theme: TrendTheme? = nil) -> [TrendPlace] {
        places.enumerated()
            .filter { theme == nil || $0.element.theme == theme }
            .sorted { ($1.element.videoCount ?? 0, $0.offset) < ($0.element.videoCount ?? 0, $1.offset) }
            .map(\.element)
    }

    var themes: [TrendTheme] {
        let used = Set(places.map(\.theme))
        return TrendTheme.allCases.filter(used.contains)
    }

    func stops(on day: TrendTripDay) -> [TrendPlace] {
        day.placeIDs.compactMap { id in places.first { $0.id == id } }
    }

    func stops(in trip: TrendTrip) -> [TrendPlace] { trip.days.flatMap { stops(on: $0) } }

    /// Warum der Ort hier steht. Nil bei Klassikern ohne eigenen Beleg.
    func reason(for place: TrendPlace) -> String? {
        if let count = place.videoCount, let videoTotal {
            return "In \(count) von \(Self.number(videoTotal)) Reisevideos"
        }
        return place.signal
    }

    static func number(_ value: Int) -> String {
        value.formatted(.number.locale(Locale(identifier: "de_DE")))
    }

    /// Suche bei Booking.com mit Stadt und, wenn vorhanden, Reisedaten. Enthält keine Namen und keine Kennung.
    func staySearchURL(from start: TripDay?, to end: TripDay?, adults: Int?) -> URL? {
        var components = URLComponents(string: "https://www.booking.com/searchresults.de.html")
        var items = [URLQueryItem(name: "ss", value: "\(name), \(country)")]
        if let start, let end, start < end {
            items.append(URLQueryItem(name: "checkin", value: start.rawValue))
            items.append(URLQueryItem(name: "checkout", value: end.rawValue))
        }
        if let adults, (1...30).contains(adults) {
            items.append(URLQueryItem(name: "group_adults", value: String(adults)))
        }
        components?.queryItems = items
        return components?.url
    }
}

/// Liste angesagter Orte und fertiger Reisen. Die mitgelieferte funktioniert ohne Internet,
/// angezeigt wird `current` (siehe `TrendCatalogUpdate.swift`).
struct TrendCatalog: Codable {
    let version: Int
    let asOf: TripDay
    let cities: [TrendCity]

    static let bundled: TrendCatalog? = {
        guard let url = Bundle.main.url(forResource: "TrendCatalog", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(TrendCatalog.self, from: data)
    }()

    /// Findet die Stadt zu einem Reiseziel wie „Paris“ oder „Paris, Frankreich“.
    func city(for destination: String) -> TrendCity? {
        guard let first = destination.split(separator: ",").first else { return nil }
        let wanted = Self.folded(String(first))
        guard !wanted.isEmpty else { return nil }
        return cities.first { city in ([city.name] + city.aliases).contains { Self.folded($0) == wanted } }
    }

    private static func folded(_ value: String) -> String {
        value.trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.diacriticInsensitive, .caseInsensitive, .widthInsensitive], locale: Locale(identifier: "en_US_POSIX"))
    }
}
