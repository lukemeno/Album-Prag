import Compression
import CoreLocation
import Foundation

/// Ein Ort, wie er beim Teilen das iPhone verlässt: nur Name, Koordinate und Kategorie.
struct SharedPlace: Hashable {
    static let maxNameLength = 80
    static let maxNameBytes = 320
    /// „Unterkunft“ fehlt mit Absicht: Wo jemand schläft, wird nie geteilt.
    static let categories: Set<String> = ["Idee", "Sehenswert", "Essen & Trinken", "Aussicht", "Shopping", DayPlanGenerator.nightlife]

    let name: String
    let latitude: Double?
    let longitude: Double?
    let category: String

    /// Kürzt und säubert. Nil, wenn vom Namen nichts Teilbares übrig bleibt oder ein Link darin steht.
    init?(name: String, latitude: Double?, longitude: Double?, category: String) {
        guard let name = Self.cleanName(name) else { return nil }
        self.name = name
        if let latitude, let longitude, Self.isValid(latitude: latitude, longitude: longitude) {
            self.latitude = Self.rounded(latitude)
            self.longitude = Self.rounded(longitude)
        } else {
            self.latitude = nil
            self.longitude = nil
        }
        self.category = Self.categories.contains(category) ? category : "Idee"
    }

    init?(_ place: Place) {
        self.init(name: place.title, latitude: place.coordinate?.latitude,
                  longitude: place.coordinate?.longitude, category: place.category)
    }

    static func isValid(latitude: Double, longitude: Double) -> Bool {
        latitude.isFinite && longitude.isFinite && (-90...90).contains(latitude) && (-180...180).contains(longitude)
    }

    /// Eine Zeile ohne Steuerzeichen und ohne Links, höchstens `maxNameLength` Zeichen.
    static func cleanName(_ value: String) -> String? {
        let line = value.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        guard !line.unicodeScalars.contains(where: isForbidden), !containsLink(line) else { return nil }
        var short = String(line.prefix(maxNameLength))
        while short.utf8.count > maxNameBytes { short.removeLast() }
        short = short.trimmingCharacters(in: .whitespaces)
        return short.isEmpty ? nil : short
    }

    /// Steuerzeichen und Umschalter der Schreibrichtung, mit denen sich Text verstellen lässt.
    private static func isForbidden(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.value {
        case 0x200E, 0x200F, 0x202A...0x202E, 0x2066...0x2069: return true
        default: break
        }
        switch scalar.properties.generalCategory {
        case .control, .lineSeparator, .paragraphSeparator: return true
        default: return false
        }
    }

    static func containsLink(_ text: String) -> Bool {
        let lower = text.lowercased()
        if lower.contains("://") || lower.contains("www.") { return true }
        // Adressen ohne „//“. Mit Leerzeichen dahinter ist es normaler Text wie „Hotel: Name“.
        if lower.range(of: "\\b(mailto|tel|sms|javascript|data|file|facetime):\\S", options: .regularExpression) != nil { return true }
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else { return true }
        return detector.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) != nil
    }

    /// Fünf Nachkommastellen sind etwa ein Meter.
    private static func rounded(_ value: Double) -> Double { (value * 100_000).rounded() / 100_000 }

    /// Link zu Apple Karten. Ohne Koordinate sucht Karten nach Name und Reiseziel, ohne beides gibt es keinen Link.
    func mapsURL(near destination: String?) -> URL? {
        var components = URLComponents()
        components.scheme = "https"
        components.host = "maps.apple.com"
        components.path = "/"
        if let latitude, let longitude {
            components.queryItems = [URLQueryItem(name: "ll", value: String(format: "%.5f,%.5f", latitude, longitude)),
                                     URLQueryItem(name: "q", value: name)]
        } else if let destination {
            components.queryItems = [URLQueryItem(name: "q", value: "\(name), \(destination)")]
        } else {
            return nil
        }
        // Ein „+“ im Namen würde sonst als Leerzeichen gelesen.
        components.percentEncodedQuery = components.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        return components.url
    }
}

/// `album://orte/<Daten>`: eine Liste von Orten direkt im Link, ohne Server.
/// Die Daten sind JSON `{"v":1,"p":[[Name, Breite, Länge, Kategorie]]}`, mit Deflate gepackt und als base64url.
/// Der Link kommt von außen, deshalb nimmt das Lesen nur genau diese Form an.
enum TripShareLink {
    static let maxPlaces = 60
    static let maxPayloadLength = 8_000
    static let maxDecodedBytes = 32_000
    private static let scheme = "album"
    private static let host = "orte"
    private static let alphabet = Set("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_")

    /// Doppelte Orte zählen einmal. Passt die Liste nicht in die Grenzen, fallen die letzten Orte weg.
    static func make(places: [SharedPlace]) -> URL? {
        var seen = Set<SharedPlace>()
        var list = Array(places.filter { seen.insert($0).inserted }.prefix(maxPlaces))
        while !list.isEmpty {
            if let data = json(for: list), data.count <= maxDecodedBytes,
               let payload = pack(data), payload.count <= maxPayloadLength {
                return url(payload: payload)
            }
            list.removeLast()
        }
        return nil
    }

    /// Sieht nach einem Orte-Link aus, auch wenn sein Inhalt unbrauchbar ist.
    static func isShareLink(_ url: URL) -> Bool {
        url.scheme?.lowercased() == scheme && url.host?.lowercased() == host
            || AlbumWeb.fragment(of: url, page: host) != nil
    }

    /// Findet den Link auch in einem ganzen kopierten Reiseplan.
    static func find(in text: String) -> URL? {
        text.split(whereSeparator: \.isWhitespace).lazy.compactMap { URL(string: String($0)) }.first(where: isShareLink)
    }

    /// Mit Web-Adresse ein Link, der überall antippbar ist, sonst unverändert.
    static func forSharing(_ link: URL, base: URL? = AlbumWeb.base) -> URL {
        AlbumWeb.page(host, fragment: String(link.path.dropFirst()), base: base) ?? link
    }

    private static func appLink(_ url: URL) -> URL? {
        guard let payload = AlbumWeb.fragment(of: url, page: host) else { return url }
        return self.url(payload: payload)
    }

    /// Nil, sobald irgendetwas nicht stimmt. Es wird nie nur ein Teil übernommen.
    static func places(from source: URL) -> [SharedPlace]? {
        guard isShareLink(source), let url = appLink(source), url.absoluteString.utf8.count <= maxPayloadLength + 32,
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              components.user == nil, components.password == nil, components.port == nil,
              components.query == nil, components.fragment == nil,
              components.percentEncodedPath.hasPrefix("/") else { return nil }
        let payload = String(components.percentEncodedPath.dropFirst())
        guard let json = unpack(payload),
              let object = try? JSONSerialization.jsonObject(with: json) as? [String: Any],
              Set(object.keys) == ["v", "p"],
              number(object["v"]) == 1,
              let entries = object["p"] as? [Any],
              (1...maxPlaces).contains(entries.count) else { return nil }
        let places = entries.compactMap(place(from:))
        return places.count == entries.count ? places : nil
    }

    static func url(payload: String) -> URL? {
        var components = URLComponents()
        components.scheme = scheme
        components.host = host
        components.path = "/" + payload
        return components.url
    }

    static func pack(_ json: Data) -> String? {
        guard let packed = try? (json as NSData).compressed(using: .zlib) else { return nil }
        return (packed as Data).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    private static func unpack(_ payload: String) -> Data? {
        guard !payload.isEmpty, payload.count <= maxPayloadLength,
              payload.allSatisfy({ alphabet.contains($0) }) else { return nil }
        var base64 = payload.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        base64 += String(repeating: "=", count: (4 - base64.count % 4) % 4)
        guard let packed = Data(base64Encoded: base64) else { return nil }
        return inflate(packed, limit: maxDecodedBytes)
    }

    /// Entpackt in einen festen Puffer, damit ein kleiner Link nicht beliebig viel Speicher belegen kann.
    private static func inflate(_ data: Data, limit: Int) -> Data? {
        guard !data.isEmpty else { return nil }
        // Ein Byte mehr als erlaubt: Wird es beschrieben, ist der Inhalt zu groß.
        var output = [UInt8](repeating: 0, count: limit + 1)
        let written = output.withUnsafeMutableBufferPointer { target -> Int in
            data.withUnsafeBytes { source -> Int in
                guard let destination = target.baseAddress,
                      let input = source.bindMemory(to: UInt8.self).baseAddress else { return 0 }
                return compression_decode_buffer(destination, limit + 1, input, data.count, nil, COMPRESSION_ZLIB)
            }
        }
        guard written > 0, written <= limit else { return nil }
        return Data(output[0..<written])
    }

    private static func json(for places: [SharedPlace]) -> Data? {
        let entries: [[Any]] = places.map { [$0.name, coordinate($0.latitude), coordinate($0.longitude), $0.category] }
        let object: [String: Any] = ["v": 1, "p": entries]
        return try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys, .withoutEscapingSlashes])
    }

    private static func coordinate(_ value: Double?) -> Any {
        guard let value else { return NSNull() }
        return NSDecimalNumber(string: String(format: "%.5f", value))
    }

    /// Nur echte JSON-Zahlen, keine Wahrheitswerte.
    private static func number(_ value: Any?) -> Double? {
        guard let raw = value as? NSNumber, CFGetTypeID(raw) != CFBooleanGetTypeID() else { return nil }
        return raw.doubleValue
    }

    private static func place(from entry: Any) -> SharedPlace? {
        guard let fields = entry as? [Any], fields.count == 4,
              let name = fields[0] as? String,
              let category = fields[3] as? String, SharedPlace.categories.contains(category) else { return nil }
        var latitude: Double?
        var longitude: Double?
        if !(fields[1] is NSNull && fields[2] is NSNull) {
            guard let north = number(fields[1]), let east = number(fields[2]),
                  SharedPlace.isValid(latitude: north, longitude: east) else { return nil }
            latitude = north
            longitude = east
        }
        // Ein Name, den das Säubern verändern würde, ist zu lang oder nicht sauber.
        guard let place = SharedPlace(name: name, latitude: latitude, longitude: longitude, category: category),
              place.name == name else { return nil }
        return place
    }
}

/// Ein Reiseplan oder eine fertige Reise zum Verschicken.
struct TripShare: Equatable {
    struct Day: Equatable {
        let title: String
        let places: [SharedPlace]
    }

    let title: String
    let destination: String?
    let days: [Day]

    var places: [SharedPlace] { days.flatMap(\.places) }
    var link: URL? { TripShareLink.make(places: places) }

    /// Text zum Lesen mit Links zu Apple Karten, am Ende der Link für Album.
    var text: String {
        var lines = [title]
        for day in days {
            lines.append("")
            lines.append(day.title)
            for (index, place) in day.places.enumerated() {
                lines.append("\(index + 1). \(place.name)")
                if let url = place.mapsURL(near: destination) { lines.append(url.absoluteString) }
            }
        }
        if let link {
            lines.append("")
            lines.append(AlbumWeb.base == nil
                ? "Für deine eigene Reise: Kopiere diese Nachricht, öffne Album und tippe auf „Einladungslink einsetzen“."
                : "Orte in deine eigene Reise übernehmen:")
            lines.append(TripShareLink.forSharing(link).absoluteString)
            let included = TripShareLink.places(from: link)?.count ?? 0
            if included < Set(places).count { lines.append("Im Link stehen die ersten \(included) Orte.") }
            if let store = AlbumWeb.appStore { lines.append("Album laden: \(store.absoluteString)") }
        }
        return lines.joined(separator: "\n")
    }
}

extension TripShare {
    /// Eine fertige Reise aus dem mitgelieferten Katalog.
    init?(city: TrendCity, trip: TrendTrip) {
        let days = trip.days.enumerated().compactMap { index, day -> Day? in
            let places = city.stops(on: day).compactMap {
                SharedPlace(name: $0.name, latitude: $0.latitude, longitude: $0.longitude, category: $0.theme.category)
            }
            return places.isEmpty ? nil : Day(title: "Tag \(index + 1): \(day.title)", places: places)
        }
        guard !days.isEmpty else { return nil }
        self.init(title: "\(trip.title), \(city.name)", destination: city.name, days: days)
    }
}

/// Ergebnis eines übernommenen Orte-Links.
struct SharedImportResult: Equatable {
    let added: Int
    /// Stand schon in der Reise oder doppelt im Link.
    let unchanged: Int

    var summary: String {
        var parts: [String] = []
        if added > 0 { parts.append(added == 1 ? "1 Ort liegt bei den Ideen." : "\(added) Orte liegen bei den Ideen.") }
        if unchanged > 0 { parts.append(unchanged == 1 ? "1 Ort war schon da." : "\(unchanged) Orte waren schon da.") }
        return parts.joined(separator: " ")
    }
}

extension AlbumStore {
    /// Der eigene Reiseplan: Tage mit ihren Orten. Ohne Datum, Reisetitel, Namen, Notizen, Adressen,
    /// Unterkunft und Flüge. Nil, wenn noch nichts Teilbares geplant ist.
    var sharedPlan: TripShare? {
        let days = tripCalendar.days.enumerated().compactMap { index, date -> TripShare.Day? in
            let places = plan(for: date).filter { !isPrivateForSharing($0) }.compactMap { SharedPlace($0) }
            return places.isEmpty ? nil : TripShare.Day(title: "Tag \(index + 1)", places: places)
        }
        guard !days.isEmpty else { return nil }
        let destination = data.trip.destination.flatMap { SharedPlace.cleanName($0) }
        return TripShare(title: destination.map { "Reiseplan \($0)" } ?? "Mein Reiseplan",
                         destination: destination, days: days)
    }

    /// Unterkunft und Orte, deren Name Hotel, Flugnummer oder Buchungsnummer verrät.
    private func isPrivateForSharing(_ place: Place) -> Bool {
        if place.category.localizedCaseInsensitiveCompare("Unterkunft") == .orderedSame { return true }
        let title = " \(Self.normalizedDiscoveryTitle(place.title)) "
        let hotels = [data.trip.hotel, data.trip.hotelDetails?.name ?? ""]
            .map { Self.normalizedDiscoveryTitle($0) }.filter { !$0.isEmpty }
        if hotels.contains(where: { title.contains(" \($0) ") }) { return true }
        let numbers = ((data.trip.flights ?? []).map(\.number) + [data.trip.flightNumber, data.trip.bookingNumber ?? ""])
            .map { Self.normalizedDiscoveryTitle($0).replacingOccurrences(of: " ", with: "") }
            .filter { $0.count >= 4 }
        let compact = title.replacingOccurrences(of: " ", with: "")
        return numbers.contains { compact.contains($0) }
    }

    /// Übernimmt geteilte Orte als offene Ideen, alle oder keinen. Vorhandene Orte bleiben unverändert.
    func adoptSharedPlaces(_ items: [SharedPlace]) -> SharedImportResult? {
        var known = places
        var new: [Place] = []
        for item in items {
            if known.contains(where: { Self.isSamePlace($0, item) }) { continue }
            let place = Place(title: item.name, category: item.category, author: me,
                              lat: item.latitude, lng: item.longitude)
            known.append(place)
            new.append(place)
        }
        guard new.isEmpty || saveTogether(new) else { return nil }
        return SharedImportResult(added: new.count, unchanged: items.count - new.count)
    }

    /// Gleicher Name und, wenn beide eine Lage haben, höchstens 250 m Abstand.
    private static func isSamePlace(_ place: Place, _ item: SharedPlace) -> Bool {
        func key(_ value: String) -> String {
            let normalized = normalizedDiscoveryTitle(value)
            return normalized.isEmpty ? value : normalized
        }
        guard key(place.title) == key(item.name) else { return false }
        guard let coordinate = place.coordinate, let latitude = item.latitude, let longitude = item.longitude else { return true }
        return CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)
            .distance(from: CLLocation(latitude: latitude, longitude: longitude)) <= 250
    }
}

extension TripLibrary {
    /// Übernimmt in die offene Reise, sonst in die zuletzt geöffnete. Gibt es keine, entsteht eine neue.
    func adoptSharedPlaces(_ items: [SharedPlace]) -> SharedImportResult? {
        guard !isManagingAccount, !items.isEmpty else { return nil }
        if activeStore == nil && !restoreLastOpenedTrip() {
            guard let id = createBlankTrip(), open(id) else { return nil }
        }
        return activeStore?.adoptSharedPlaces(items)
    }
}
