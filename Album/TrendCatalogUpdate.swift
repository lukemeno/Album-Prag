import Foundation

extension TrendCatalog {
    /// Die Liste, die die App zeigt: eine geladene neuere, sonst die mitgelieferte.
    /// Wird einmal gelesen. Eine frisch geladene Liste gilt ab dem nächsten Start, damit sich nichts unter dem Finger ändert.
    static let current: TrendCatalog? = TrendCatalogUpdater.live()?.stored() ?? bundled

    /// Strenge Prüfung für Listen aus dem Netz. `scripts/check_trend_catalog.py` prüft dieselben Regeln.
    var isConsistent: Bool {
        var cityIDs = Set<String>()
        var placeIDs = Set<String>()
        var tripIDs = Set<String>()
        guard !cities.isEmpty else { return false }
        for city in cities {
            guard Self.isFilled(city.id), Self.isFilled(city.name), Self.isFilled(city.country),
                  cityIDs.insert(city.id).inserted,
                  TimeZone(identifier: city.timeZoneIdentifier) != nil,
                  Self.isOnEarth(city.latitude, city.longitude),
                  !city.places.isEmpty, !city.trips.isEmpty else { return false }
            var sourceIDs = Set<String>()
            for source in city.sources {
                guard Self.isFilled(source.id), sourceIDs.insert(source.id).inserted,
                      source.url.scheme == "https", !(source.url.host ?? "").isEmpty else { return false }
            }
            var ownPlaceIDs = Set<String>()
            for place in city.places {
                let videos = place.videoCount ?? 0
                // Der Abstand zur Stadt fängt vertauschte oder vertippte Koordinaten.
                guard Self.isFilled(place.id), Self.isFilled(place.name), placeIDs.insert(place.id).inserted,
                      Self.isOnEarth(place.latitude, place.longitude),
                      abs(place.latitude - city.latitude) < 0.5,
                      abs(place.longitude - city.longitude) < 0.7,
                      place.sourceID.map({ sourceIDs.contains($0) }) ?? true,
                      videos >= 0, videos <= (city.videoTotal ?? Int.max) else { return false }
                ownPlaceIDs.insert(place.id)
            }
            for trip in city.trips {
                guard Self.isFilled(trip.id), tripIDs.insert(trip.id).inserted,
                      (1...14).contains(trip.days.count) else { return false }
                var stops = Set<String>()
                for day in trip.days {
                    guard !day.placeIDs.isEmpty else { return false }
                    for id in day.placeIDs {
                        guard ownPlaceIDs.contains(id), stops.insert(id).inserted else { return false }
                    }
                }
            }
        }
        return true
    }

    private static func isFilled(_ value: String) -> Bool {
        !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private static func isOnEarth(_ latitude: Double, _ longitude: Double) -> Bool {
        (-90.0...90.0).contains(latitude) && (-180.0...180.0).contains(longitude) && (latitude != 0 || longitude != 0)
    }
}

/// Holt höchstens einmal pro Woche eine neuere Liste angesagter Orte, damit sie ohne App-Update aktuell bleibt.
/// Geht etwas schief, bleibt es bei der mitgelieferten oder zuletzt gespeicherten Liste.
struct TrendCatalogUpdater {
    /// VOR DEM RELEASE auf den Zweig `main` umstellen: `.../Album-Prag/main/Album/Resources/TrendCatalog.json`.
    /// Ausgelieferte Apps lesen dauerhaft diese Adresse, der Arbeitszweig verschwindet irgendwann.
    static let source = URL(string: "https://raw.githubusercontent.com/lukemeno/Album-Prag/claude/trend-orte/Album/Resources/TrendCatalog.json")!
    static let sizeLimit = 2 * 1_024 * 1_024
    static let interval: TimeInterval = 7 * 24 * 60 * 60

    enum Outcome: Equatable {
        case notDue, unreachable, rejected, stored
    }

    typealias Transport = (URLRequest) async throws -> (Data, URLResponse)

    let directory: URL
    let bundled: TrendCatalog
    var now: () -> Date = { Date() }
    var transport: Transport = TrendCatalogUpdater.download

    private var fileURL: URL { directory.appendingPathComponent("TrendCatalog.json") }
    private var checkedURL: URL { directory.appendingPathComponent("lastCheck") }

    /// Nil in Tests: Dort wird nie geladen und immer die mitgelieferte Liste gezeigt.
    static func live(environment: [String: String] = ProcessInfo.processInfo.environment) -> TrendCatalogUpdater? {
        guard environment["XCTestConfigurationFilePath"] == nil, environment["ALBUM_TEST_STORE"] == nil,
              let bundled = TrendCatalog.bundled,
              let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
        else { return nil }
        return TrendCatalogUpdater(directory: support.appendingPathComponent("TrendCatalog", isDirectory: true), bundled: bundled)
    }

    /// Die gespeicherte Liste, wenn sie noch gültig und neuer als die mitgelieferte ist.
    /// Nach einem App-Update mit neuerer Liste gewinnt deshalb wieder die mitgelieferte.
    func stored() -> TrendCatalog? {
        guard let data = try? Data(contentsOf: fileURL) else { return nil }
        return validated(data)
    }

    @discardableResult func refreshIfDue() async -> Outcome {
        let date = now()
        if let last = lastCheck, last <= date, date.timeIntervalSince(last) < Self.interval { return .notDue }
        let request = URLRequest(url: Self.source, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        // Ohne Verbindung zählt der Versuch nicht, beim nächsten Start geht es weiter.
        guard let reply = try? await transport(request) else { return .unreachable }
        let (data, response) = reply
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try Data(String(date.timeIntervalSince1970).utf8).write(to: checkedURL, options: .atomic)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200, http.url?.scheme == "https",
                  let catalog = validated(data),
                  catalog.asOf >= (stored()?.asOf ?? catalog.asOf) else { return .rejected }
            try data.write(to: fileURL, options: .atomic)
            return .stored
        } catch {
            return .rejected
        }
    }

    /// Nil, wenn die Liste zu groß, unlesbar, in sich falsch, nicht neuer als die mitgelieferte oder aus der Zukunft ist.
    /// Sie darf auch keine mitgelieferte Stadt verlieren.
    func validated(_ data: Data) -> TrendCatalog? {
        guard data.count <= Self.sizeLimit,
              let catalog = try? JSONDecoder().decode(TrendCatalog.self, from: data),
              catalog.version == bundled.version,
              catalog.asOf > bundled.asOf,
              catalog.asOf <= latestAllowedDay,
              catalog.isConsistent,
              Set(catalog.cities.map(\.id)).isSuperset(of: bundled.cities.map(\.id)) else { return nil }
        return catalog
    }

    /// Ein Tippfehler im Jahr würde sonst jede spätere Liste aussperren. Zwei Tage Luft für Zeitzonen.
    private var latestAllowedDay: TripDay {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        let parts = calendar.dateComponents([.year, .month, .day], from: now().addingTimeInterval(2 * 24 * 60 * 60))
        return TripDay(year: parts.year ?? 0, month: parts.month ?? 0, day: parts.day ?? 0) ?? bundled.asOf
    }

    private var lastCheck: Date? {
        guard let text = try? String(contentsOf: checkedURL, encoding: .utf8), let seconds = TimeInterval(text) else { return nil }
        return Date(timeIntervalSince1970: seconds)
    }

    /// Ohne Cookies und ohne Kennung. Bricht ab, sobald die Antwort größer als das Limit ist.
    static func download(_ request: URLRequest) async throws -> (Data, URLResponse) {
        let session = URLSession(configuration: .ephemeral)
        defer { session.invalidateAndCancel() }
        let (bytes, response) = try await session.bytes(for: request)
        var data = Data()
        for try await byte in bytes {
            data.append(byte)
            if data.count > sizeLimit { break }
        }
        return (data, response)
    }
}
