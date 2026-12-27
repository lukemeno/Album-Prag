import SwiftUI
import PDFKit
import CoreLocation
import MapKit
import Observation
import OSLog

private struct OpeningHoursRequest: Sendable {
    let id: String
    let title: String
    let address: String
    let category: String
    let latitude: Double
    let longitude: Double
}

private struct OpeningHoursFetchResult: Sendable {
    let id: String
    let hours: String?
}

private struct PlaceResolutionSnapshot: Equatable {
    let title: String
    let address: String
    let category: String
    let context: TripRegionContext
    let albumID: String
    let trip: TripInfo
}

@MainActor @Observable final class AlbumStore {
    private static let logger = Logger(subsystem: "de.privatealbum.prague", category: "AlbumStore")
    var data: AlbumData
    var error: String?
    var syncStatus = "Auf diesem iPhone gespeichert"
    private var invitationRevision = 0
    var syncing = false
    /// Was der letzte Abgleich von anderen gebracht hat; die Abgleich-Insel zeigt es kurz.
    var syncChange: SyncChange?
    var shareQueueRevision = 0
    var shareQueueError: String?
    let root: URL
    let shareInbox: ShareInbox
    var syncService: AlbumSyncService?
    private(set) var authenticatedUserID: String?
    /// Nur fokussierte Tests setzen diese Identität; produktiv bleibt sie die Installations-UUID.
    var collectionParticipantIDOverride: String? = nil
    /// In-flight/backfill guards keep repeated view updates from starting duplicate previews.
    @ObservationIgnored var collectionMetadataRefreshIDs = Set<String>()
    @ObservationIgnored var collectionMetadataBackfilledIDs = Set<String>()
    private(set) var loadFailed = false
    private(set) var callbacksActive = true
    private var lifecycleGeneration = 0
    private var shareContextActive: Bool
    private var pendingSync: Task<Void, Never>?
    private var syncRequestedWhileRunning = false
    @ObservationIgnored private var pendingRetry: Task<Void, Never>?
    @ObservationIgnored private var retryDelay: Duration?
    /// Wartezeit nach dem ersten Fehlschlag; sie verdoppelt sich bis fünf Minuten. Tests setzen sie kürzer.
    @ObservationIgnored var firstRetryDelay: Duration = .seconds(30)
    /// Test hooks keep the production services as the default while allowing paused, deterministic regressions.
    var openingHoursResolver: (@MainActor (Place) async -> String?)?
    var geocodeAddressResolver: (@MainActor (String) async -> CLLocationCoordinate2D?)?
    var placeResolutionResolver: (@MainActor (Place, TripRegionContext) async -> PlaceResolutionOutcome)?
    var placeImageSearchResolver: (@MainActor (Place, TripRegionContext) async throws -> PlaceImageSearchResult)?
    var placeSourcePreviewResolver: (@MainActor (Place, TripRegionContext) async -> PlaceImage?)?
    @ObservationIgnored var discoveryServiceOverride: (any DiscoveryServiceProtocol)?
    @ObservationIgnored private var storedDiscoverySession: DiscoverySession?
    var discoverySession: DiscoverySession {
        if let storedDiscoverySession { return storedDiscoverySession }
        let session = DiscoverySession(store: self)
        storedDiscoverySession = session
        return session
    }
    private(set) var placeImageStatuses: [String: PlaceImageStatus] = [:]
    @ObservationIgnored private var placeResolutionSnapshots: [String: PlaceResolutionSnapshot] = [:]
    @ObservationIgnored private var placeResolutionAttempts = Set<String>()
    @ObservationIgnored private var placeImageAttempts = Set<String>()
    @ObservationIgnored private var placeImageInFlight = Set<String>()
    @ObservationIgnored private var visitsInProgress = Set<String>()
    @ObservationIgnored private var photoResolutionCoordinator: PhotoResolutionCoordinator?
    var places: [Place] { data.places.filter { !$0.deleted } }
    /// Was auf diesem iPhone noch zu entscheiden ist, auch Vorschläge, für die nur die andere Person schon ist.
    var inbox: [Place] { places.filter(isOpenForMe) }
    var deferred: [Place] { places.filter { ($0.deferred && !$0.franked) || $0.passedBy.contains(me) } }
    var franked: [Place] { places.filter(\.franked) }
    var tripCalendar: TripCalendar { TripCalendar(trip: data.trip) }
    var tripRegionContext: TripRegionContext { tripRegionContext(for: nil) }
    /// Alte Tageszahlen, die sich keinem Datum sicher zuordnen ließen; bleiben sichtbar, bis jemand neu plant.
    var unresolvedLegacyPlaces: [Place] { places.filter { $0.day != nil && $0.plannedDate == nil } }
    var outOfRangePlannedPlaces: [Place] { placesOutsideRange(of: data.trip) }
    /// Offene Ideen, die jemand anderes gesammelt hat – für das Zeichen am Tab.
    var newFromOthers: Int { inbox.filter { $0.author != me && $0.author.localizedCaseInsensitiveCompare("Wir") != .orderedSame }.count }

    func tripRegionContext(for place: Place?) -> TripRegionContext {
        let destination = [data.trip.destination, data.trip.title]
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .first { !$0.isEmpty }
        let language = Locale.current.language.languageCode?.identifier
        let accommodations = places.filter { $0.franked && $0.category.localizedCaseInsensitiveCompare("Unterkunft") == .orderedSame && $0.coordinate != nil }
        if let place, let date = place.plannedDate,
           let sameDay = accommodations.first(where: { $0.plannedDate == date }), let coordinate = sameDay.coordinate {
            return TripRegionContext(name: destination ?? sameDay.title, region: Self.region(center: coordinate, span: 0.2), preferredLanguageCode: language, source: .sameDayAccommodation)
        }
        if let accommodation = accommodations.first, let coordinate = accommodation.coordinate {
            return TripRegionContext(name: destination ?? accommodation.title, region: Self.region(center: coordinate, span: 0.2), preferredLanguageCode: language, source: .accommodation)
        }
        let confirmed = places.filter { $0.franked && $0.coordinate != nil }
        if let region = Self.region(covering: confirmed.compactMap(\.coordinate)) {
            return TripRegionContext(name: destination, region: region, preferredLanguageCode: language, source: .confirmedPlaces)
        }
        if let destination {
            return TripRegionContext(name: destination, region: nil, preferredLanguageCode: language, source: .destinationOnly)
        }
        return TripRegionContext(name: nil, region: nil, preferredLanguageCode: language, source: .none)
    }

    var tripAnchorCoordinate: CLLocationCoordinate2D? { tripRegionContext.region?.center }

    private static func region(center: CLLocationCoordinate2D, span: CLLocationDegrees) -> MKCoordinateRegion {
        MKCoordinateRegion(center: center, span: MKCoordinateSpan(latitudeDelta: span, longitudeDelta: span))
    }

    private static func region(covering coordinates: [CLLocationCoordinate2D]) -> MKCoordinateRegion? {
        let latitudes = coordinates.map(\.latitude)
        guard let minLatitude = latitudes.min(), let maxLatitude = latitudes.max() else { return nil }
        let centerLatitude = (minLatitude + maxLatitude) / 2
        let radians = coordinates.map { $0.longitude * .pi / 180 }
        let x = radians.reduce(0) { $0 + cos($1) }
        let y = radians.reduce(0) { $0 + sin($1) }
        let centerLongitude = atan2(y, x) * 180 / .pi
        let center = CLLocationCoordinate2D(latitude: centerLatitude, longitude: centerLongitude)
        let maxDistance = coordinates.map { CLLocation(latitude: centerLatitude, longitude: centerLongitude).distance(from: CLLocation(latitude: $0.latitude, longitude: $0.longitude)) }.max() ?? 0
        let delta = min(max(maxDistance / 55_000, 0.08), 80)
        return region(center: center, span: delta)
    }

    private var isAutomatedTestStore: Bool {
        #if DEBUG
        let environment = ProcessInfo.processInfo.environment
        // Zum Ausprobieren von Hand: getrennter Speicher, aber echte Orts- und Bildsuche.
        if environment["ALBUM_LIVE_SEARCH_QA"] == "1" { return false }
        return environment["XCTestConfigurationFilePath"] != nil || environment["ALBUM_TEST_STORE"] != nil
        #else
        return false
        #endif
    }

    var myName: String { didSet { UserDefaults.standard.set(myName, forKey: "album.myName") } }
    var me: String {
        let name = myName.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? "Ich" : name
    }

    func isOpenForMe(_ place: Place) -> Bool { Self.isOpen(place, for: me) }

    static func isOpen(_ place: Place, for me: String) -> Bool {
        if place.approvals.contains(me) || place.passedBy.contains(me) { return false }
        if place.franked {
            return !place.approvals.isEmpty
        }
        return !place.deferred
    }

    /// Beide (oder alle) sind dafür.
    func isShared(_ place: Place) -> Bool { Set(place.approvals).count >= 2 }

    /// Die Stimme dieser Person. Gibt den geänderten Ort zurück, gespeichert wird mit `upsert`.
    func decided(_ place: Place, approve: Bool) -> Place {
        var changed = place
        if approve {
            if !changed.approvals.contains(me) { changed.approvals.append(me) }
            changed.passedBy.removeAll { $0 == me }
            changed.deferred = false
        } else {
            changed.approvals.removeAll { $0 == me }
            if !changed.passedBy.contains(me) { changed.passedBy.append(me) }
        }
        return changed
    }

    init(root: URL? = nil, shareInbox: ShareInbox? = nil, publishesShareContext: Bool = true, localName: String? = nil) {
        self.shareInbox = shareInbox ?? ShareInbox()
        self.shareContextActive = publishesShareContext
        self.root = root ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("Album", isDirectory: true)
        var legacyAlbumID = false
        var needsInitialPersist = false
        var shouldPublishShareContext = true
        var storedBytes: Data?
        do {
            try FileManager.default.createDirectory(at: self.root, withIntermediateDirectories: true)
            let file = self.root.appendingPathComponent("album.json")
            var loadedData: AlbumData
            if FileManager.default.fileExists(atPath: file.path) {
                let bytes = try Data(contentsOf: file)
                storedBytes = bytes
                if let object = try? JSONSerialization.jsonObject(with: bytes), let dictionary = object as? [String: Any] { legacyAlbumID = dictionary["albumID"] == nil }
                loadedData = try JSONDecoder().decode(AlbumData.self, from: bytes)
            } else {
                loadedData = AlbumData()
                needsInitialPersist = true
                #if DEBUG
                if ProcessInfo.processInfo.environment["ALBUM_EMPTY_TEST_STORE"] == "1" { loadedData.places = [] }
                #endif
            }
            data = loadedData
            myName = localName ?? UserDefaults.standard.string(forKey: "album.myName") ?? ""
            if loadedData.collaboration?.requiresInvitation == true {
                syncStatus = "Lokal gespeichert · Gültige Einladung erneut öffnen"
            }
        } catch {
            myName = localName ?? UserDefaults.standard.string(forKey: "album.myName") ?? ""
            data = AlbumData()
            loadFailed = true
            self.error = "Gespeicherte Daten konnten nicht geladen werden: \(error.localizedDescription). Bitte die App nicht löschen."
        }
        #if DEBUG
        if localName == nil, let name = ProcessInfo.processInfo.environment["ALBUM_MY_NAME"] { myName = name }
        #endif
        // Beispielorte bekommen ihre echte Lage, damit sie echte Fotos erhalten.
        for (id, lat, lng) in [("example-letna", 50.0966, 14.4165), ("example-oldtown", 50.0875, 14.4213)] {
            if let index = data.places.firstIndex(where: { $0.id == id && $0.coordinate == nil }) {
                data.places[index].lat = lat; data.places[index].lng = lng
            }
        }
        #if DEBUG
        if ProcessInfo.processInfo.environment["ALBUM_DEMO_MEMORIES"] == "1" {
            // Letná ist nicht abgehakt: Das eigene Foto in der Nähe am selben Tag macht sie zum besuchten Ort.
            var letna = Place(id: "memory-letna", title: "Letná", category: "Aussicht", author: "Luke",
                              image: .bundled(name: "imgPhotoLetna"), lat: 50.0966, lng: 14.4165, franked: true, visited: false,
                              plannedDate: TripInfo.legacyPragueStart, dayOrder: 0)
            letna.gallery = [ExternalPlaceImage(
                imageURL: "https://example.invalid/memory.jpg", sourceURL: "https://example.invalid/memory",
                credit: "Demo", provider: .sourcePreview
            )]
            let oldTown = Place(id: "memory-oldtown", title: "Altstädter Ring", category: "Sehenswert", author: "Luke",
                                image: .bundled(name: "imgPhotoOldTown"), lat: 50.0875, lng: 14.4213, franked: true, visited: true, plannedDate: TripInfo.legacyPragueStart, dayOrder: 1)
            let noPhoto = Place(id: "memory-cafe", title: "Café Savoy", category: "Essen & Trinken", author: "Luke",
                                franked: true, visited: true, plannedDate: TripDay(rawValue: "2026-10-05"), dayOrder: 0)
            data.places = [letna, oldTown, noPhoto]
            data.trip.startDate = TripInfo.legacyPragueStart
            data.trip.endDate = TripInfo.legacyPragueEnd
            // Eigene Fotos: nahe Letná am 4.10., am 5.10. ohne Ort, und eines nach der Reise.
            let fixturePhotos: [(id: String, takenAt: String, lat: Double?, lng: Double?, asset: String)] = [
                ("memory-photo-letna", "2026-10-04T10:00:00Z", 50.0968, 14.4166, "imgPhotoLetna"),
                ("memory-photo-day2", "2026-10-05T15:00:00Z", nil, nil, "imgThumbCafe"),
                ("memory-photo-home", "2026-10-20T09:00:00Z", nil, nil, "imgPhotoOldTown")
            ]
            data.tripMemories = fixturePhotos.compactMap { fixture in
                guard let jpeg = UIImage(named: fixture.asset)?.jpegData(compressionQuality: 0.8),
                      var photo = try? TripMemoryStorage.save(jpeg, root: self.root, id: fixture.id, authorName: "Luke") else { return nil }
                photo.takenAt = ISO8601DateFormatter().date(from: fixture.takenAt)
                photo.latitude = fixture.lat
                photo.longitude = fixture.lng
                return photo
            }
        }
        if ProcessInfo.processInfo.environment["ALBUM_DEMO_MOTION"] == "1" {
            var savoy = Place(id: "motion-savoy", title: "Café Savoy", category: "Essen & Trinken", author: "Luke",
                              image: .bundled(name: "imgThumbCafe"), franked: true, plannedDate: TripInfo.legacyPragueStart, dayOrder: 0, approvals: ["Luke"])
            savoy.gallery = [
                ExternalPlaceImage(imageURL: "https://example.invalid/motion-photo-2.jpg", sourceURL: "https://example.invalid/motion-photo-2",
                                   credit: "Demo", provider: .sourcePreview),
                ExternalPlaceImage(imageURL: "https://example.invalid/motion-photo-3.jpg", sourceURL: "https://example.invalid/motion-photo-3",
                                   credit: "Demo", provider: .sourcePreview)
            ]
            data.places = [savoy]
            data.trip.flights = [
                FlightLeg(direction: .outbound, number: "EW4241", airline: "Eurowings", from: "Berlin", to: "Prag",
                          date: "04.10.2026", departure: "08:10", arrival: "09:20", arriveBy: "06:30", bookingCode: "MOTION"),
                FlightLeg(direction: .inbound, number: "EW4242", airline: "Eurowings", from: "Prag", to: "Berlin",
                          date: "09.10.2026", departure: "18:05", arrival: "19:15", arriveBy: "16:20", bookingCode: "MOTION")
            ]
        }
        // Unterwegs-Fixture: Prag 4.–9.10. mit Hin- und Rückflug, Hotel und einem geplanten Ort am Anreisetag.
        if ProcessInfo.processInfo.environment["ALBUM_DEMO_TRAVEL"] == "1" {
            data.trip.startDate = TripInfo.legacyPragueStart
            data.trip.endDate = TripInfo.legacyPragueEnd
            data.trip.hotel = "Hotel Urban Crème"
            data.trip.flights = [
                FlightLeg(direction: .outbound, number: "EW4241", airline: "Eurowings", from: "Berlin", to: "Prag",
                          date: "04.10.2026", departure: "08:10", arrival: "09:20", arriveBy: "06:30", bookingCode: "TRAVEL"),
                FlightLeg(direction: .inbound, number: "EW4242", airline: "Eurowings", from: "Prag", to: "Berlin",
                          date: "09.10.2026", departure: "18:05", arrival: "19:15", arriveBy: "16:20", bookingCode: "TRAVEL")
            ]
            data.places = [
                Place(id: "travel-savoy", title: "Café Savoy", category: "Essen & Trinken", author: "Luke",
                      image: .bundled(name: "imgThumbCafe"), lat: 50.0808, lng: 14.4094, franked: true,
                      plannedDate: TripInfo.legacyPragueStart, dayOrder: 0, approvals: ["Luke"])
            ]
        }
        if ProcessInfo.processInfo.environment["ALBUM_DEMO_INBOX"] == "1" {
            data.trip.startDate = data.trip.startDate ?? TripInfo.legacyPragueStart
            data.trip.endDate = data.trip.endDate ?? TripInfo.legacyPragueEnd
            data.trip.destination = data.trip.destination ?? "Prag"
            data.places = [
                Place(id: "motion-inbox-bridge", title: "Karlsbrücke", category: "Sehenswert", author: "Mia",
                      image: .bundled(name: "imgPhotoCharlesBridge"), lat: 50.0865, lng: 14.4114),
                Place(id: "motion-inbox-cafe", title: "Café Slavia", category: "Essen & Trinken", author: "Mia",
                      image: .bundled(name: "imgThumbCafe"), lat: 50.0817, lng: 14.4125),
                Place(id: "motion-inbox-petrin", title: "Petřín", category: "Aussicht", author: "Mia",
                      image: .bundled(name: "imgPhotoLetna"), lat: 50.0831, lng: 14.3951)
            ]
            if ProcessInfo.processInfo.environment["ALBUM_DEMO_AGREE"] == "1" {
                // Mia hat schon zugestimmt. Die Reise gilt als geteilt, wird aber nicht abgeglichen (siehe `sync`).
                data.trip.travelers = ["Luke", "Mia"]
                for index in data.places.indices { data.places[index].approvals = ["Mia"] }
                data.collaboration = CollaborationState(tripID: UUID(), inviteToken: nil)
            }
        }
        if ProcessInfo.processInfo.environment["ALBUM_DEMO_IMAGE_CHOICE"] == "1",
           !data.places.contains(where: { $0.id == "image-choice-cafe" }) {
            data.places = [
                Place(id: "image-choice-cafe", title: "Café Louvre", category: "Essen & Trinken", author: "Luke",
                      address: "Národní 22, Praha 1", lat: 50.0819, lng: 14.4185, franked: true, plannedDate: TripInfo.legacyPragueStart, dayOrder: 0, approvals: ["Luke"])
            ]
        }
        #endif
        if !loadFailed, data.schemaVersion != 2, migrateLegacyPlanning(originalBytes: storedBytes) {
            needsInitialPersist = false
        }
        if legacyAlbumID, !persist() { shouldPublishShareContext = false }
        // The share extension may enqueue before the first in-app mutation. Persist
        // the generated installation identity before publishing its share context.
        if needsInitialPersist, !persist() { shouldPublishShareContext = false }
        photoResolutionCoordinator = PhotoResolutionCoordinator(store: self, root: self.root)
        guard shouldPublishShareContext else { return }
        if publishesShareContext {
            #if DEBUG
            if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil && ProcessInfo.processInfo.environment["ALBUM_TEST_STORE"] == nil { publishShareContext() }
            #else
            publishShareContext()
            #endif
        }
    }

    static let legacyPlanningBackupName = "album.legacy-planning-backup.json"

    /// Einmalige Umstellung alter Tageszahlen auf Kalendertage. Vor dem Schreiben wird die
    /// Original-JSON gesichert; schlägt die Sicherung fehl, bleibt alles unverändert.
    private func migrateLegacyPlanning(originalBytes: Data?) -> Bool {
        let previous = data
        guard normalizeLegacyPlanning() else { return false }
        if let originalBytes {
            let backup = root.appendingPathComponent(Self.legacyPlanningBackupName)
            do {
                if !FileManager.default.fileExists(atPath: backup.path) {
                    try originalBytes.write(to: backup, options: .atomic)
                }
            } catch {
                data = previous
                self.error = "Die Reisedaten konnten nicht sicher umgestellt werden: \(error.localizedDescription)"
                return false
            }
        }
        guard persist() else { data = previous; return false }
        return true
    }

    /// Bringt Reise und Orte auf Planungsschema 2. Nur eine nachweislich alte Prag-Reise erhält
    /// 4.–9. Oktober 2026; andere alte Tageszahlen bleiben ungelöst und sichtbar.
    /// IDs, Stimmen, Fotos und Zeitstempel bleiben unverändert.
    @discardableResult func normalizeLegacyPlanning() -> Bool {
        var trip = data.trip
        let isPrague = Self.hasPragueIdentity(trip: trip, places: data.places)
        if isPrague, trip.planningSchemaVersion != 2, trip.startDate == nil, trip.endDate == nil {
            let known = TripInfo.legacyPrague()
            trip.title = trip.title ?? known.title
            trip.destination = trip.destination ?? known.destination
            trip.startDate = known.startDate
            trip.endDate = known.endDate
            trip.timeZoneIdentifier = trip.timeZoneIdentifier ?? known.timeZoneIdentifier
        }
        trip.planningSchemaVersion = 2
        let legacyRange = isPrague && trip.startDate == TripInfo.legacyPragueStart && trip.endDate == TripInfo.legacyPragueEnd
        var places = data.places
        for index in places.indices {
            if legacyRange, places[index].plannedDate == nil, let legacyDay = places[index].day, (4...9).contains(legacyDay) {
                places[index].plannedDate = TripDay(year: 2026, month: 10, day: legacyDay)
                places[index].day = nil
            }
            places[index].planningSchemaVersion = 2
        }
        let changed = trip != data.trip || places != data.places || data.schemaVersion != 2
        data.trip = trip
        data.places = places
        data.schemaVersion = 2
        return changed
    }

    private static func hasPragueIdentity(trip: TripInfo, places: [Place]) -> Bool {
        let destination = (trip.destination ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if !destination.isEmpty { return containsPragueCityToken(destination) }
        let legacyHotel = trip.hotel.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US_POSIX"))
            .trimmingCharacters(in: .whitespacesAndNewlines) == "hotel urban creme"
        return containsPragueCityToken(trip.title ?? "") || containsPragueCityToken(trip.route) || legacyHotel
            || places.contains { $0.id.hasPrefix("prague-") || $0.id == "example-letna" || $0.id == "example-oldtown" }
    }

    private static func containsPragueCityToken(_ value: String) -> Bool {
        let normalized = value.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US_POSIX"))
        let tokens = normalized.components(separatedBy: CharacterSet.letters.inverted).filter { !$0.isEmpty }
        return tokens.contains { ["prag", "prague", "praha"].contains($0) }
    }

    func tripDateValidationError(_ trip: TripInfo) -> String? {
        if (trip.startDate == nil) != (trip.endDate == nil) { return "Bitte wähle beide Reisedaten oder lasse den Zeitraum offen." }
        if let start = trip.startDate, let end = trip.endDate, end < start { return "Das Ende der Reise muss am oder nach dem Beginn liegen." }
        if trip.startDate != nil, !TripCalendar(trip: trip).isValidRange { return "Der Reisezeitraum darf höchstens 3.660 Kalendertage umfassen." }
        if let identifier = trip.timeZoneIdentifier, TimeZone(identifier: identifier) == nil { return "Bitte wähle eine gültige Zeitzone." }
        return nil
    }

    func placesOutsideRange(of trip: TripInfo) -> [Place] {
        let calendar = TripCalendar(trip: trip)
        return places.filter { place in
            guard let date = place.plannedDate else { return false }
            return !calendar.contains(date)
        }
    }

    func publishShareContext() {
        guard callbacksActive, shareContextActive, !loadFailed, persist() else { return }
        let key = data.collaboration.map { "trip:\($0.tripID.uuidString)" } ?? "local:\(data.albumID)"
        try? shareInbox.saveContext(ShareContext(tripKey: key, albumID: data.albumID, tripTitle: tripName))
    }

    func drainShareQueue() {
        let inbox = shareInbox
        let queued = inbox.items()
        shareQueueError = nil
        guard let context = inbox.loadContext() else {
            if !queued.isEmpty { shareQueueError = ShareInboxError.missingContext.localizedDescription; error = shareQueueError }
            shareQueueRevision += 1
            return
        }
        let ownKey = data.collaboration.map { "trip:\($0.tripID.uuidString)" } ?? "local:\(data.albumID)"
        guard context.tripKey == ownKey else {
            shareQueueError = "Die geteilten Beiträge gehören zu einer anderen Reise."
            shareQueueRevision += 1
            return
        }
        for var item in queued where item.state != .cancelled {
            if item.lastErrorCode == "queue-decode-failed" {
                Self.logger.error("Corrupted share queue item skipped: \(item.id, privacy: .public)")
                shareQueueError = "Ein geteilter Beitrag ist beschädigt. Erneut versuchen oder verwerfen."
                continue
            }
            // A single app-group inbox can contain items for another trip.
            // Leave those entries untouched until that trip becomes active.
            // Vor dem Einladen geteilte Beiträge tragen noch den Schlüssel der rein lokalen Reise.
            guard item.tripKey == ownKey || item.tripKey == "local:\(data.albumID)" else { continue }
            do {
                if let url = item.url {
                    _ = try addCollectionPost(text: "", url: url, caption: item.payload, deterministicID: item.id)
                } else {
                    _ = try addCollectionPost(text: item.payload, deterministicID: item.id)
                }
                try inbox.remove(item)
            } catch {
                item.attemptCount += 1
                item.state = .failed
                item.lastErrorCode = String(describing: error)
                do { try inbox.update(item); shareQueueError = "Ein geteilter Beitrag wartet auf einen erneuten Versuch." } catch { shareQueueError = error.localizedDescription }
            }
        }
        shareQueueRevision += 1
    }

    @discardableResult func discardCorruptedShareQueueItems() -> Int {
        let corrupted = shareInbox.items().filter { $0.lastErrorCode == "queue-decode-failed" }
        var removed = 0
        for item in corrupted {
            do {
                try shareInbox.remove(item)
                removed += 1
            } catch {
                Self.logger.error("Failed to remove corrupted share queue item \(item.id, privacy: .public): \(error.localizedDescription, privacy: .public)")
                shareQueueError = "Der beschädigte Beitrag konnte nicht entfernt werden."
            }
        }
        if removed > 0 {
            drainShareQueue()
        } else {
            shareQueueRevision += 1
        }
        return removed
    }

    var isShared: Bool { data.collaboration != nil }
    var inviteURL: URL? {
        guard data.collaboration?.requiresInvitation != true, let token = data.collaboration?.inviteToken else { return nil }
        return InvitationLink.make(token: token)
    }

    /// Holt die Meldung ab. Wer sie selbst zeigt, verhindert damit ein zweites Fenster.
    func takeError() -> String? {
        defer { error = nil }
        return error
    }

    @discardableResult func persist() -> Bool {
        // Nach dem Reisewechsel kann bereits eine neue Instanz denselben Ordner besitzen.
        guard callbacksActive, !loadFailed else { return false }
        do { try JSONEncoder().encode(data).write(to: root.appendingPathComponent("album.json"), options: .atomic); return true }
        catch { self.error = "Speichern fehlgeschlagen: \(error.localizedDescription)"; return false }
    }

    /// Synchronous half of `shutdown()`, used immediately before replacing a
    /// store from the library. Realtime transport shutdown is awaited by the
    /// async method; delayed local work must stop first.
    func stopOwnedCallbacks() {
        callbacksActive = false
        shareContextActive = false
        lifecycleGeneration &+= 1
        pendingSync?.cancel()
        pendingSync = nil
        pendingRetry?.cancel()
        pendingRetry = nil
        photoResolutionCoordinator?.cancel()
    }

    /// Enables the app-group context only after TripLibrary has validated and
    /// activated this folder. Staged invitation stores never call this.
    func activateShareContext() {
        guard callbacksActive, !loadFailed else { return }
        shareContextActive = true
    }

    /// Mit Tag darf nur der nächste offene Stopp bestätigt werden. Das Ortsblatt arbeitet unabhängig vom Tagesplan.
    @discardableResult func markVisited(placeID: String, on day: TripDay? = nil) -> Bool {
        guard callbacksActive, !loadFailed, visitsInProgress.insert(placeID).inserted else { return false }
        defer { visitsInProgress.remove(placeID) }
        guard var place = data.places.first(where: { $0.id == placeID }), !place.deleted, place.franked else {
            error = "Dieser Ort steht nicht mehr auf dem Reiseplan."
            return false
        }
        guard !place.visited else { return false }
        if let day {
            guard tripCalendar.contains(day), place.plannedDate == day,
                  plan(for: day).first(where: { !$0.visited })?.id == placeID else {
                error = "Der Tagesplan hat sich geändert. Bitte prüfe den nächsten Stopp."
                return false
            }
        }
        place.visited = true
        guard upsert(place) else { return false }
        VisitTimes.record(placeID, albumID: data.albumID, at: tripCalendar.currentDate)
        return true
    }

    @discardableResult func unmarkVisited(placeID: String) -> Bool {
        guard callbacksActive, !loadFailed,
              var place = data.places.first(where: { $0.id == placeID && !$0.deleted }), place.visited else { return false }
        place.visited = false
        guard upsert(place) else { return false }
        VisitTimes.clear(placeID, albumID: data.albumID)
        return true
    }

    @discardableResult func upsert(_ input: Place, photoAutomation: PhotoAutomationIntent = .automatic) -> Bool {
        var place = input; place.updatedAt = Date()
        if photoAutomation == .suppress { place.automaticPhotoSuppressed = true }
        if photoAutomation != .suppress, PlaceImageService.isUserChosen(place.image) { place.automaticPhotoSuppressed = false }
        let previous = data
        let existingPlace = data.places.first(where: { $0.id == place.id })
        let previousContext = existingPlace.map { tripRegionContext(for: $0) }
        let identityChanged = existingPlace.map { Self.photoIdentityChanged($0, place) } ?? true
        if place.deleted { VisitTimes.clear(place.id, albumID: data.albumID) }
        var oldImageToRemove: UploadedPlaceImage?
        if let index = data.places.firstIndex(where: { $0.id == place.id }) {
            let existing = data.places[index]
            if place.franked != existing.franked || place.plannedDate != existing.plannedDate
                || place.day != existing.day || place.dayOrder != existing.dayOrder
                || place.planningSchemaVersion != existing.planningSchemaVersion {
                place.planningUpdatedAt = Date()
            }
            if !place.deleted, case .uploaded(let oldImage) = data.places[index].image,
               case .uploaded(let newImage) = place.image, oldImage.id == newImage.id {
            } else if case .uploaded(let oldImage) = data.places[index].image {
                oldImageToRemove = oldImage
                if let path = oldImage.storagePath { data.dirty.insert("image-delete:" + path) }
                if place.deleted { place.image = nil }
            }
            data.places[index] = place
        } else {
            if place.franked || place.plannedDate != nil || place.day != nil || place.dayOrder != nil {
                place.planningUpdatedAt = place.planningUpdatedAt ?? Date()
            }
            data.places.append(place)
        }
        data.dirty.insert(place.id)
        let saved = persist()
        if saved {
            if let oldImageToRemove { PlaceImageStorage.remove(oldImageToRemove, root: root) }
            scheduleSync()
            let context = tripRegionContext(for: place)
            let contextChanged = previousContext.map { $0 != context } ?? false
            switch photoAutomation {
            case .suppress:
                photoResolutionCoordinator?.suppress(place: place, context: context)
            case .automaticResult:
                break
            case .automatic:
                if place.deleted {
                    photoResolutionCoordinator?.suppress(place: place, context: context)
                } else if place.automaticPhotoSuppressed {
                    photoResolutionCoordinator?.suppress(place: place, context: context)
                } else if existingPlace == nil || identityChanged || contextChanged {
                    photoResolutionCoordinator?.enqueue(place: place, context: context)
                }
            }
        } else {
            data = previous
        }
        return saved
    }

    /// Schreibt mehrere Orte in einem Schritt: alle oder keiner. Zum Löschen bleibt `upsert`, weil es Bilder aufräumt.
    @discardableResult func saveTogether(_ inputs: [Place]) -> Bool {
        guard !loadFailed, !inputs.isEmpty, !inputs.contains(where: \.deleted) else { return false }
        let previous = data
        let commitDate = Date()
        for input in inputs {
            var place = input
            place.updatedAt = commitDate
            let index = data.places.firstIndex { $0.id == place.id }
            let existing = index.map { data.places[$0] }
            if place.franked != (existing?.franked ?? false) || place.plannedDate != existing?.plannedDate
                || place.day != existing?.day || place.dayOrder != existing?.dayOrder {
                place.planningUpdatedAt = commitDate
            }
            if let index { data.places[index] = place } else { data.places.append(place) }
            data.dirty.insert(place.id)
        }
        guard persist() else {
            data = previous
            return false
        }
        scheduleSync()
        for place in inputs where place.image == nil && !place.automaticPhotoSuppressed {
            photoResolutionCoordinator?.enqueue(place: place, context: tripRegionContext(for: place))
        }
        return true
    }

    /// Resumes persisted automatic work after launch, foregrounding or sync.
    func resumeAutomaticPhotoResolution() {
        // Older stores predate the sidecar queue. Bootstrap eligible existing
        // places once per fingerprint; enqueue is idempotent and preserves
        // existing backoff/no-match jobs.
        for place in places where !place.deleted && !place.automaticPhotoSuppressed
                && !PlaceImageService.isUserChosen(place.image)
                && shouldBootstrapAutomaticPhoto(for: place) {
            // Ideen ohne Bild warten nicht eine Woche auf den nächsten Versuch: Der Rückfall auf Straßenansicht
            // oder Karte liefert jetzt auch ohne Wikimedia-Treffer ein Bild.
            let stuckWithoutImage = place.image == nil && photoResolutionCoordinator?.job(for: place.id)?.state == .noMatch
            photoResolutionCoordinator?.enqueue(place: place, context: tripRegionContext(for: place), force: stuckWithoutImage)
        }
        photoResolutionCoordinator?.resume()
    }

    private func shouldBootstrapAutomaticPhoto(for place: Place) -> Bool {
        guard let image = place.image else { return true }
        if case .external(let external) = image,
           external.userSelected != true,
           let resolvedFor = external.resolvedFor,
           resolvedFor.matches(place),
           (external.provider == .sourcePreview || (external.provider == .wikimedia && (external.ranking ?? 1) >= PlaceImageService.ranking)) {
            return false
        }
        return PlaceImageService.shouldSearch(for: place, force: false)
    }

    func pauseAutomaticPhotoResolution() {
        photoResolutionCoordinator?.cancel()
    }

    /// Deterministic hook for unit tests; production uses the lifecycle method above.
    func drainAutomaticPhotoResolutionForTesting() async {
        await photoResolutionCoordinator?.drainForTesting()
    }

    func automaticPhotoJob(for placeID: String) -> PhotoResolutionQueueJob? {
        photoResolutionCoordinator?.job(for: placeID)
    }

    private static func photoIdentityChanged(_ old: Place, _ new: Place) -> Bool {
        old.title != new.title || old.address != new.address || old.category != new.category
            || old.sourceURL != new.sourceURL || old.lat != new.lat || old.lng != new.lng
            || old.deleted != new.deleted
    }

    var tripMemories: [TripMemoryPhoto] { data.tripMemories.filter { !$0.deleted }.sorted { $0.createdAt > $1.createdAt } }

    func tripMemoryURL(for photo: TripMemoryPhoto, thumbnail: Bool = false) -> URL {
        TripMemoryStorage.localURL(for: photo, thumbnail: thumbnail, root: root)
    }

    @discardableResult func addTripMemory(data source: Data, caption: String = "", placeID: String? = nil) -> TripMemoryPhoto? {
        guard !loadFailed else { return nil }
        let previous = data
        do {
            let photo = TripMemoryStorage.tripScoped(
                try TripMemoryStorage.save(source, root: root, placeID: placeID, caption: caption, authorName: me), calendar: tripCalendar)
            data.tripMemories.append(photo)
            data.tripMemorySync[photo.id] = TripMemorySyncMetadata(serverVersion: nil, mutationToken: UUID().uuidString)
            data.dirty.insert("photo-" + photo.id)
            guard persist() else { data = previous; TripMemoryStorage.remove(photo, root: root); return nil }
            scheduleSync()
            return photo
        } catch {
            self.error = "Foto konnte nicht gespeichert werden: \(error.localizedDescription)"
            return nil
        }
    }

    @discardableResult func updateTripMemory(_ input: TripMemoryPhoto) -> Bool {
        guard !loadFailed, let index = data.tripMemories.firstIndex(where: { $0.id == input.id && !$0.deleted }) else { return false }
        let previous = data
        data.tripMemories[index] = input
        data.tripMemorySync[input.id] = TripMemorySyncMetadata(serverVersion: data.tripMemorySync[input.id]?.serverVersion,
                                                               mutationToken: UUID().uuidString)
        data.dirty.insert("photo-" + input.id)
        guard persist() else { data = previous; return false }
        scheduleSync()
        return true
    }

    @discardableResult func deleteTripMemory(id: String) -> Bool {
        guard !loadFailed, let index = data.tripMemories.firstIndex(where: { $0.id == id && !$0.deleted }) else { return false }
        let previous = data
        data.tripMemories[index].deleted = true
        data.tripMemorySync[id] = TripMemorySyncMetadata(serverVersion: data.tripMemorySync[id]?.serverVersion,
                                                         mutationToken: UUID().uuidString)
        data.dirty.insert("photo-" + id)
        guard persist() else { data = previous; return false }
        scheduleSync()
        return true
    }

    /// Saves assistant place recommendations into the shared Ideas inbox in one local commit.
    /// Existing suggestions are reused by title or source URL, so retrying is idempotent.
    func saveAssistantIdeas(_ suggestions: [AssistantPlace]) -> (added: Int, restored: Int, existing: Int) {
        guard !loadFailed, !suggestions.isEmpty else { return (0, 0, 0) }
        let previous = data
        var added = 0
        var restored = 0
        var existingCount = 0
        var photoQueuePlaces: [Place] = []

        for suggestion in suggestions {
            let title = suggestion.title.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !title.isEmpty else { continue }
            let normalizedTitle = title.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US_POSIX"))
            let matchIndex = data.places.firstIndex { place in
                let sameTitle = place.title.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US_POSIX")) == normalizedTitle
                let suggestedURL = suggestion.sourceURL ?? ""
                let sameSource = !suggestedURL.isEmpty && place.sourceURL == suggestedURL
                return sameTitle || sameSource
            }

            if let matchIndex {
                var place = data.places[matchIndex]
                guard place.deleted || place.deferred || place.passedBy.contains(me) else { existingCount += 1; continue }
                place.deleted = false
                place.deferred = false
                place.passedBy.removeAll { $0 == me }
                place.updatedAt = Date()
                data.places[matchIndex] = place
                restored += 1
                data.dirty.insert(place.id)
                photoQueuePlaces.append(place)
            } else {
                let place = Place(
                    title: title,
                    note: "Vom Reise-Assistenten vorgeschlagen.",
                    sourceURL: suggestion.sourceURL ?? "",
                    category: "Idee",
                    author: me,
                    address: suggestion.address
                )
                data.places.append(place)
                data.dirty.insert(place.id)
                photoQueuePlaces.append(place)
                added += 1
            }
        }

        guard added + restored > 0 else { return (added, restored, existingCount) }
        guard persist() else {
            data = previous
            return (0, 0, 0)
        }
        scheduleSync()
        for place in photoQueuePlaces {
            photoResolutionCoordinator?.enqueue(place: place, context: tripRegionContext(for: place))
        }
        return (added, restored, existingCount)
    }

    func scheduleCollectionSync() { scheduleSync() }

    /// Stops every callback owned by this store before its trip folder is
    /// switched or the store is discarded. Realtime transports supplied by
    /// tests may use the protocol's no-op default.
    func shutdown() async {
        callbacksActive = false
        shareContextActive = false
        lifecycleGeneration &+= 1
        pendingSync?.cancel()
        pendingSync = nil
        pendingRetry?.cancel()
        pendingRetry = nil
        photoResolutionCoordinator?.cancel()
        await syncService?.stopRealtime()
        syncService = nil
        storedDiscoverySession = nil
    }

    private func scheduleSync() {
        guard callbacksActive, isShared else { return }
        pendingSync?.cancel()
        pendingSync = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(1)) } catch { return }
            await self?.sync()
        }
    }

    func deferPlace(_ place: Place) {
        // Die Ansicht kann eine ältere Kopie halten; Notizen und Stimmen von inzwischen bleiben.
        guard var current = places.first(where: { $0.id == place.id }) else { return }
        current.deferred = true
        upsert(current)
    }
    func restoreDeferred(_ place: Place) {
        guard deferred.contains(where: { $0.id == place.id }),
              var current = places.first(where: { $0.id == place.id }) else { return }
        current.deferred = false
        current.passedBy.removeAll { $0 == me }
        upsert(current)
    }
    func restoreDeferred() {
        for place in deferred { restoreDeferred(place) }
    }

    /// Setzt einen Ort ans Ende eines Reisetags (oder nimmt ihn aus der Tagesplanung).
    func assign(_ place: Place, toDate date: TripDay?) {
        guard callbacksActive, !loadFailed else { return }
        if let date, !tripCalendar.contains(date) { return }
        var p: Place
        if let existing = data.places.first(where: { $0.id == place.id }) {
            guard !existing.deleted else { return }
            p = existing
        } else {
            p = place
        }
        p.plannedDate = date
        p.franked = true
        p.planningSchemaVersion = 2
        p.planningUpdatedAt = Date()
        p.day = nil
        p.dayOrder = date.map { day in
            (franked.filter { $0.plannedDate == day && $0.id != p.id }.compactMap(\.dayOrder).max() ?? -1) + 1
        }
        upsert(p)
    }

    /// Neue Reihenfolge eines Reisetags nach dem Verschieben in der Liste.
    func reorder(date: TripDay, ids: [String]) {
        guard callbacksActive, !loadFailed, tripCalendar.contains(date) else { return }
        let previous = data
        let commitDate = Date()
        var changed = false
        var seen = Set<String>()
        var order = 0
        for id in ids {
            guard seen.insert(id).inserted,
                  let placeIndex = data.places.firstIndex(where: { $0.id == id && !$0.deleted }),
                  data.places[placeIndex].franked,
                  data.places[placeIndex].plannedDate == date else { continue }
            let nextOrder = order
            order += 1
            guard data.places[placeIndex].dayOrder != nextOrder else { continue }
            data.places[placeIndex].dayOrder = nextOrder
            data.places[placeIndex].planningSchemaVersion = 2
            data.places[placeIndex].planningUpdatedAt = commitDate
            data.places[placeIndex].updatedAt = commitDate
            data.dirty.insert(id)
            changed = true
        }
        guard changed else { return }
        if persist() {
            scheduleSync()
        } else {
            data = previous
        }
    }

    /// Optionale Startkoordinate aus einer echten bestätigten Unterkunft, niemals als Schwerpunkt anderer Orte.
    var hotelCoordinate: CLLocationCoordinate2D? { hotelCoordinate(for: nil) }

    private var plannedAccommodations: [Place] {
        places.filter {
            $0.franked && $0.category.localizedCaseInsensitiveCompare("Unterkunft") == .orderedSame && $0.coordinate != nil
        }
    }

    private func hotelCoordinate(for date: TripDay?) -> CLLocationCoordinate2D? {
        let accommodations = plannedAccommodations
        if let date, let sameDay = accommodations.first(where: { $0.plannedDate == date }) {
            return sameDay.coordinate
        }
        return accommodations.first?.coordinate
    }

    /// Beschlossene Orte und dazu die genannten Ideen.
    private func plannable(including ideas: Set<String>) -> [Place] {
        franked + places.filter { !$0.franked && !$0.deferred && ideas.contains($0.id) }
    }

    func currentDayPlan(keepAssigned: Bool, including ideas: Set<String>) -> DayPlanProposal {
        let accommodations = plannedAccommodations
        var hotelsByDay: [TripDay: CLLocationCoordinate2D] = [:]
        for hotel in accommodations {
            if let day = hotel.plannedDate, hotelsByDay[day] == nil { hotelsByDay[day] = hotel.coordinate }
        }
        var proposal = DayPlanGenerator.plan(places: plannable(including: ideas), hotel: accommodations.first?.coordinate,
                                             flights: data.trip.flights ?? [], calendar: tripCalendar,
                                             keepAssigned: keepAssigned, hotelsByDay: hotelsByDay)
        proposal.sourceAlbumID = data.albumID
        proposal.included = ideas
        return proposal
    }

    /// Holt fehlende Öffnungszeiten (einmal pro Ort) und rechnet einen Tagesplan-Vorschlag.
    func proposeDayPlan(keepAssigned: Bool, including ideas: Set<String> = []) async -> DayPlanProposal {
        let generation = lifecycleGeneration
        let candidates = plannable(including: ideas).filter { $0.openingHours == nil && $0.coordinate != nil && $0.category != "Unterkunft" }
        let resolver = openingHoursResolver
        var results: [OpeningHoursFetchResult] = []

        // Drei gleichzeitige Abfragen begrenzen die Netzlast; fehlende Ergebnisse bleiben offen.
        for batchStart in stride(from: 0, to: candidates.count, by: 3) {
            guard isActive(generation), !Task.isCancelled else {
                return currentDayPlan(keepAssigned: keepAssigned, including: ideas)
            }
            let batch = Array(candidates[batchStart..<min(batchStart + 3, candidates.count)])
            let batchResults = await withTaskGroup(of: OpeningHoursFetchResult.self) { group in
                for place in batch {
                    guard let latitude = place.lat, let longitude = place.lng else { continue }
                    let request = OpeningHoursRequest(
                        id: place.id,
                        title: place.title,
                        address: place.address,
                        category: place.category,
                        latitude: latitude,
                        longitude: longitude
                    )
                    let automatedTestStore = isAutomatedTestStore
                    group.addTask { @MainActor in
                        guard !Task.isCancelled else { return OpeningHoursFetchResult(id: request.id, hours: nil) }
                        let requestPlace = Place(id: request.id, title: request.title, category: request.category,
                                                  address: request.address, lat: request.latitude, lng: request.longitude,
                                                  franked: true)
                        let hours: String? = if let resolver {
                            await resolver(requestPlace)
                        } else if automatedTestStore {
                            nil
                        } else {
                            await OpeningHoursService.fetch(for: requestPlace)
                        }
                        return OpeningHoursFetchResult(id: request.id, hours: hours)
                    }
                }
                var collected: [OpeningHoursFetchResult] = []
                while let result = await group.next() {
                    if Task.isCancelled || !isActive(generation) {
                        group.cancelAll()
                    } else {
                        collected.append(result)
                    }
                }
                return collected
            }
            guard isActive(generation), !Task.isCancelled else {
                return currentDayPlan(keepAssigned: keepAssigned, including: ideas)
            }
            results.append(contentsOf: batchResults)
        }

        guard isActive(generation), !loadFailed, !Task.isCancelled else {
            return currentDayPlan(keepAssigned: keepAssigned, including: ideas)
        }

        let previous = data
        let commitDate = Date()
        var hoursChanged = false
        for result in results {
            guard let hours = result.hours,
                  let place = candidates.first(where: { $0.id == result.id }),
                  let index = data.places.firstIndex(where: { $0.id == place.id }) else { continue }
            let current = data.places[index]
            guard !current.deleted,
                  current.title == place.title,
                  current.address == place.address,
                  current.lat == place.lat,
                  current.lng == place.lng,
                  current.category == place.category,
                  current.openingHours == place.openingHours,
                  current.openingHours != hours else { continue }
            data.places[index].openingHours = hours
            data.places[index].updatedAt = commitDate
            data.dirty.insert(place.id)
            hoursChanged = true
        }
        if hoursChanged {
            if persist() {
                scheduleSync()
            } else {
                data = previous
            }
        }
        return currentDayPlan(keepAssigned: keepAssigned, including: ideas)
    }

    /// Übernimmt den Vorschlag als einen atomaren Persistenzschritt.
    /// Ein Vorschlag gilt nur für das Album und den Reisezeitraum, aus dem er berechnet wurde.
    @discardableResult func apply(_ proposal: DayPlanProposal) -> Bool {
        guard callbacksActive, !loadFailed else { return false }
        guard proposal.sourceAlbumID == nil || proposal.sourceAlbumID == data.albumID else {
            error = "Der Vorschlag gehört zu einer anderen Reise."
            return false
        }
        guard proposal.calendarSnapshot == tripCalendar.snapshot,
              proposal.days.keys.allSatisfy({ tripCalendar.contains($0) }) else {
            error = "Der Reisezeitraum hat sich geändert. Bitte prüfe den neuen Vorschlag."
            return false
        }
        let stopIDs = proposal.days.values.flatMap { $0.map(\.id) }
        guard Set(stopIDs).count == stopIDs.count else {
            error = "Der Vorschlag enthält einen Ort mehrfach. Bitte neu berechnen."
            return false
        }
        let previous = data
        let commitDate = Date()
        var changed = false
        for (day, stops) in proposal.days {
            for (index, stop) in stops.enumerated() {
                // Vorschläge dürfen keine veralteten, gelöschten oder nicht mehr beschlossenen Orte schreiben.
                guard var place = plannable(including: proposal.included).first(where: { $0.id == stop.id }) else { continue }
                guard place.plannedDate != day || place.dayOrder != index || !place.franked
                        || place.day != nil || place.planningSchemaVersion != 2 else { continue }
                place.plannedDate = day
                place.franked = true
                place.planningSchemaVersion = 2
                place.day = nil
                place.dayOrder = index
                place.planningUpdatedAt = commitDate
                place.updatedAt = commitDate
                if let placeIndex = data.places.firstIndex(where: { $0.id == place.id }) {
                    data.places[placeIndex] = place
                    data.dirty.insert(place.id)
                    changed = true
                }
            }
        }
        guard changed else { return true }
        guard persist() else {
            data = previous
            return false
        }
        scheduleSync()
        return true
    }

    /// Atomically restores only the day fields recorded by AssistantActions.
    /// All other fields, including edits made to unrelated places, are retained.
    /// This is a local optimistic commit; the existing sync layer does not expose
    /// a server-side CAS for place rows yet.
    @discardableResult func applyAssistantDayAssignments(_ assignments: [AssistantActions.DayAssignment]) -> Bool {
        let ids = assignments.map(\.placeID)
        guard callbacksActive, !loadFailed, Set(ids).count == ids.count,
              assignments.allSatisfy({ assignment in
                  data.places.contains(where: { $0.id == assignment.placeID && !$0.deleted })
                      && (assignment.date.map { tripCalendar.contains($0) } ?? true)
              }) else {
            return false
        }

        let previous = data
        let commitDate = Date()
        var changed = false
        for assignment in assignments {
            guard let index = data.places.firstIndex(where: { $0.id == assignment.placeID }) else {
                data = previous
                return false
            }
            let current = data.places[index]
            guard current.plannedDate != assignment.date || current.dayOrder != assignment.dayOrder
                    || current.day != assignment.legacyDay else {
                continue
            }
            data.places[index].plannedDate = assignment.date
            data.places[index].planningSchemaVersion = 2
            data.places[index].day = assignment.legacyDay
            data.places[index].dayOrder = assignment.dayOrder
            data.places[index].planningUpdatedAt = commitDate
            data.places[index].updatedAt = commitDate
            data.dirty.insert(assignment.placeID)
            changed = true
        }
        guard changed else { return true }
        guard persist() else {
            data = previous
            return false
        }
        scheduleSync()
        return true
    }

    /// Orte eines Reisetags in geplanter Reihenfolge.
    func plan(for date: TripDay) -> [Place] {
        franked.filter { $0.plannedDate == date }.sorted { ($0.dayOrder ?? .max, $0.title) < ($1.dayOrder ?? .max, $1.title) }
    }

    func stops(for date: TripDay, calendar suppliedCalendar: TripCalendar? = nil) -> [PlanStop] {
        let calendar = suppliedCalendar ?? tripCalendar
        let window = DayPlanGenerator.windows(flights: data.trip.flights ?? [], calendar: calendar)[date]
            ?? DayPlanGenerator.Window(start: 10 * 60, end: 22 * 60)
        let ordered = plan(for: date)
        return DayPlanGenerator.timeline(ordered, day: date, window: window,
                                       start: hotelCoordinate(for: date) ?? ordered.first?.coordinate,
                                       calendar: calendar)
    }

    @discardableResult func saveExpense(_ expense: TravelExpense) -> Bool {
        var trip = data.trip
        var entries = trip.expenses ?? []
        var saved = expense
        if let index = entries.firstIndex(where: { $0.id == expense.id }) {
            let existing = entries[index]
            guard existing.deletedAt == nil else { return false }
            saved.createdAt = existing.createdAt
            saved.deletedAt = nil
            saved.updatedAt = max(Date(), existing.updatedAt.addingTimeInterval(0.001))
            entries[index] = saved
        } else {
            saved.updatedAt = Date()
            entries.append(saved)
        }
        trip.expenses = entries
        return updateTrip(trip)
    }

    @discardableResult func deleteExpense(id: String, now: Date = Date()) -> Bool {
        var trip = data.trip
        guard var entries = trip.expenses,
              let index = entries.firstIndex(where: { $0.id == id }), entries[index].deletedAt == nil else { return false }
        let timestamp = max(now, entries[index].updatedAt.addingTimeInterval(0.001))
        entries[index].deletedAt = timestamp
        entries[index].updatedAt = timestamp
        trip.expenses = entries
        return updateTrip(trip)
    }

    /// Verschiebt sich die ganze Reise, wandern die geplanten Tage mit. Schon Besuchtes bleibt, wann es war.
    private func movePlan(by days: Int, within calendar: TripCalendar) {
        let now = Date()
        for index in data.places.indices {
            let place = data.places[index]
            guard !place.deleted, !place.visited, let day = place.plannedDate, calendar.contains(day),
                  let moved = day.adding(days: days) else { continue }
            data.places[index].plannedDate = moved
            data.places[index].planningUpdatedAt = now
            data.places[index].updatedAt = now
            data.dirty.insert(place.id)
        }
    }

    /// Speichert ein Formular mit Reisedaten. Was die anderen währenddessen geändert haben, bleibt erhalten;
    /// eine geänderte Unterkunft wandert auch auf der Karte mit.
    @discardableResult func saveTripEdits(_ edited: TripInfo, since baseline: TripInfo) -> Bool {
        let hotelChanged = edited.hotel != baseline.hotel || edited.hotelDetails != baseline.hotelDetails
        guard updateTrip(edited.applyingChanges(since: baseline, to: data.trip)) else { return false }
        guard hotelChanged, let details = data.trip.hotelDetails, let id = placeHotel(details, bookingNumber: data.trip.bookingNumber,
                                                                                     previousName: baseline.hotel) else { return true }
        Task { await locateHotel(id) }
        return true
    }

    /// Legt die Unterkunft als Ort an oder zieht den vorhandenen nach.
    private func placeHotel(_ hotel: HotelDetails, bookingNumber: String?, previousName: String? = nil) -> String? {
        guard let name = hotel.name, let address = hotel.address else { return nil }
        let id = "hotel-" + (bookingNumber ?? name).lowercased().filter { $0.isLetter || $0.isNumber }
        let known = places.first { $0.id == id }
            ?? places.first { $0.id.hasPrefix("hotel-") && $0.title == previousName }
        var place = known ?? Place(id: id, title: name, note: "", category: "Unterkunft", author: "Wir")
        if place.address != address { place.lat = nil; place.lng = nil }
        place.title = name; place.address = address; place.franked = true; place.deferred = false
        let stayParts = [
            hotel.checkIn.map { "Check-in \($0)" },
            hotel.checkOut.map { "Check-out \($0)" }
        ].compactMap { $0 }
        if !stayParts.isEmpty {
            place.note = stayParts.joined(separator: " · ")
        }
        return upsert(place) ? place.id : nil
    }

    private func locateHotel(_ id: String) async {
        guard let place = places.first(where: { $0.id == id }), place.coordinate == nil,
              let coordinate = await geocodeAddress(place.address),
              var current = places.first(where: { $0.id == id }),
              current.title == place.title, current.address == place.address, current.coordinate == nil else { return }
        current.lat = coordinate.latitude; current.lng = coordinate.longitude
        _ = upsert(current)
    }

    /// Nimmt einen irrtümlich bestätigten Ausgleich zurück. Der Eintrag bleibt mit null Euro stehen,
    /// damit die Rücknahme auch auf den anderen iPhones gilt.
    @discardableResult func revokeSettlement(id: String) -> Bool {
        var trip = data.trip
        guard let index = trip.settlements?.firstIndex(where: { $0.id == id && $0.amountCents != 0 }) else { return false }
        trip.settlements?[index].amountCents = 0
        trip.settlements?[index].updatedAt = Date()
        return updateTrip(trip)
    }

    @discardableResult func updateTrip(_ trip: TripInfo) -> Bool {
        guard tripDateValidationError(trip) == nil else { return false }
        let previous = data
        let previousContexts = Dictionary(uniqueKeysWithValues: places.map { ($0.id, tripRegionContext(for: $0)) })
        let oldDestination = data.trip.destination ?? tripName
        if let days = trip.shift(from: data.trip) { movePlan(by: days, within: tripCalendar) }
        data.trip = trip; data.trip.updatedAt = Date(); data.trip.planningSchemaVersion = 2
        data.schemaVersion = 2; data.dirty.insert("trip")
        if persist() {
            if oldDestination != (trip.destination ?? tripName) { storedDiscoverySession?.destinationDidChange() }
            for place in places {
                let context = tripRegionContext(for: place)
                if previousContexts[place.id] != context {
                    photoResolutionCoordinator?.enqueue(place: place, context: context)
                }
            }
            scheduleSync()
            return true
        } else {
            data = previous
            return false
        }
    }

    func discoveryAdoptionStatus(_ item: DiscoveryItem) -> DiscoveryAdoptionResult? {
        let placeID = "discovery-\(item.qid.lowercased())"
        let normalized = Self.normalizedDiscoveryTitle(item.name)
        guard let existing = data.places.first(where: { place in
            if place.id == placeID || Self.isDiscoverySource(place.sourceURL, qid: item.qid) { return true }
            guard let coordinate = place.coordinate, Self.normalizedDiscoveryTitle(place.title) == normalized else { return false }
            return CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)
                .distance(from: CLLocation(latitude: item.latitude, longitude: item.longitude)) <= 100
        }) else { return nil }
        return existing.deleted ? .removed(placeID: existing.id)
            : .alreadyPresent(placeID: existing.id, planned: existing.plannedDate != nil || existing.day != nil)
    }

    static func normalizedDiscoveryTitle(_ value: String) -> String {
        let folded = value.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US_POSIX"))
        let scalars = folded.unicodeScalars.map { CharacterSet.alphanumerics.contains($0) ? Character($0) : " " }
        return String(scalars).split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    private static func isDiscoverySource(_ value: String, qid: String) -> Bool {
        guard let url = URLComponents(string: value), url.scheme?.lowercased() == "https",
              url.host?.lowercased() == "www.wikidata.org" else { return false }
        return url.path.trimmingCharacters(in: CharacterSet(charactersIn: "/")) == "wiki/\(qid)"
    }

    @discardableResult func restoreDiscoveryPlace(id: String) -> Bool {
        guard let index = data.places.firstIndex(where: { $0.id == id && $0.deleted }) else { return false }
        var place = data.places[index]; place.deleted = false
        return upsert(place)
    }

    @discardableResult func adoptDiscoveryItem(_ item: DiscoveryItem) -> DiscoveryAdoptionResult {
        let placeID = "discovery-\(item.qid.lowercased())"
        let canonical = "https://www.wikidata.org/wiki/\(item.qid)"
        if let status = discoveryAdoptionStatus(item) { return status }
        var place = Place(id: placeID, title: item.name, sourceURL: canonical,
                          category: item.interests.contains(.viewpoints) ? "Aussicht" : "Sehenswert",
                          author: me, lat: item.latitude, lng: item.longitude)
        if let image = item.image, image.confidence == .verified {
            place.image = .external(ExternalPlaceImage(
                imageURL: image.imageURL.absoluteString, sourceURL: image.sourceURL.absoluteString,
                credit: image.credit, provider: .wikimedia, licenseName: image.licenseName,
                licenseURL: image.licenseURL.absoluteString, providerPlaceID: item.qid,
                resolvedFor: ResolvedPlaceIdentity(title: item.name, latitude: item.latitude,
                                                   longitude: item.longitude, category: place.category, address: ""),
                ranking: PlaceImageService.ranking, userSelected: false))
        }
        guard upsert(place) else { return .failed }
        return .added(placeID: placeID)
    }

    func placeImageStatus(for placeID: String) -> PlaceImageStatus {
        if let status = placeImageStatuses[placeID] { return status }
        guard let place = places.first(where: { $0.id == placeID }) else { return .idle }
        return place.image == nil ? .idle : .ready
    }

    func refreshPlaceImages(force: Bool = false, automatic: Bool = false) async {
        let generation = lifecycleGeneration
        var attempted = 0
        let orderedPlaces = places.enumerated().sorted { left, right in
            let leftPriority = left.element.image == nil && Self.isMapProviderSource(left.element.sourceURL)
            let rightPriority = right.element.image == nil && Self.isMapProviderSource(right.element.sourceURL)
            if leftPriority != rightPriority { return leftPriority }
            return left.offset < right.offset
        }.map(\.element)
        for place in orderedPlaces {
            guard isActive(generation), !Task.isCancelled, attempted < 5 else { return }
            let context = tripRegionContext(for: place)
            if place.coordinate == nil {
                let snapshot = PlaceResolutionSnapshot(title: place.title, address: place.address,
                                                       category: place.category, context: context,
                                                       albumID: data.albumID, trip: data.trip)
                if !force, placeResolutionAttempts.contains(place.id), placeResolutionSnapshots[place.id] == snapshot { continue }
            } else {
                if PlaceImageService.isUserChosen(place.image) { continue }
                let imageKey = "\(place.id)|\(place.title)|\(place.lat ?? 0)|\(place.lng ?? 0)|\(place.category)|\(place.address)|\(contextAttemptKey(context))"
                if !force, placeImageAttempts.contains(imageKey) { continue }
                if !force, !PlaceImageService.shouldSearch(for: place, force: false), !PlaceImageService.needsGallery(place) { continue }
            }
            attempted += 1
            await refreshPlaceImage(id: place.id, force: force, automatic: automatic)
        }
    }

    func refreshPlaceImage(id: String, force: Bool = false, automatic: Bool = false) async {
        let generation = lifecycleGeneration
        guard isActive(generation), !placeImageInFlight.contains(id), let requested = places.first(where: { $0.id == id }) else { return }
        var context = tripRegionContext(for: requested)
        var snapshot = PlaceResolutionSnapshot(title: requested.title, address: requested.address,
                                               category: requested.category, context: context,
                                               albumID: data.albumID, trip: data.trip)
        if requested.coordinate == nil {
            if !force, placeResolutionAttempts.contains(id), placeResolutionSnapshots[id] == snapshot { return }
            placeResolutionAttempts.insert(id)
            placeResolutionSnapshots[id] = snapshot
            placeImageInFlight.insert(id)
            placeImageStatuses[id] = .resolvingPlace
            defer { placeImageInFlight.remove(id) }

            let outcome: PlaceResolutionOutcome
            if let resolver = placeResolutionResolver {
                outcome = await resolver(requested, context)
            } else if isAutomatedTestStore {
                outcome = context.source == .none ? .needsReview([], .missingContext) : .failed(retryable: false)
            } else {
                outcome = await PlaceResolver.resolve(place: requested, context: context)
            }
            guard isActive(generation), !Task.isCancelled else {
                placeImageStatuses[id] = .idle
                placeResolutionAttempts.remove(id)
                placeResolutionSnapshots[id] = nil
                return
            }
            guard isCurrentResolutionRequest(requested, snapshot: snapshot) else {
                placeImageStatuses[id] = .idle
                placeResolutionAttempts.remove(id)
                placeResolutionSnapshots[id] = nil
                return
            }
            switch outcome {
            case .resolved(let candidate):
                guard Self.valid(candidate) else { placeImageStatuses[id] = .failed(retryable: false); return }
                guard apply(candidate, to: requested), let updated = places.first(where: { $0.id == id }) else {
                    placeImageStatuses[id] = .failed(retryable: true); return
                }
                context = tripRegionContext(for: updated)
                snapshot = PlaceResolutionSnapshot(title: updated.title, address: updated.address,
                                                   category: updated.category, context: context,
                                                   albumID: data.albumID, trip: data.trip)
                placeResolutionSnapshots[id] = nil
                placeResolutionAttempts.remove(id)
            case .needsReview(let candidates, let reason):
                placeImageStatuses[id] = .needsReview(Array(candidates.prefix(5)), reason)
                return
            case .notFound:
                placeImageStatuses[id] = .notFound
                return
            case .failed(let retryable):
                placeImageStatuses[id] = .failed(retryable: retryable)
                return
            }
        }

        guard let current = places.first(where: { $0.id == id }), current.coordinate != nil else { return }
        if PlaceImageService.isUserChosen(current.image) {
            placeImageStatuses[id] = .ready
            return
        }
        let imageKey = "\(id)|\(current.title)|\(current.lat ?? 0)|\(current.lng ?? 0)|\(current.category)|\(current.address)|\(contextAttemptKey(context))"
        if !force, placeImageAttempts.contains(imageKey) { return }
        if !force, !PlaceImageService.shouldSearch(for: current, force: false), !PlaceImageService.needsGallery(current) {
            placeImageStatuses[id] = .ready
            return
        }
        placeImageAttempts.insert(imageKey)
        placeImageInFlight.insert(id)
        placeImageStatuses[id] = .loadingPhoto
        defer { placeImageInFlight.remove(id) }

        do {
            var result: PlaceImageSearchResult?
            var searchFailed = false
            do {
                if let resolver = placeImageSearchResolver {
                    result = try await resolver(current, context)
                } else if isAutomatedTestStore {
                    result = .init(image: nil, candidates: [], selectionVersion: PlaceImageService.ranking)
                } else {
                    result = try await PlaceImageService.search(for: current, region: context.name,
                                                                languageCode: context.preferredLanguageCode,
                                                                mode: automatic ? .automatic : .manual,
                                                                tripID: data.collaboration?.tripID.uuidString,
                                                                placeID: automatic ? id : nil,
                                                                revision: automatic ? PhotoResolutionCoordinator.serverRevision(place: current, context: context) : nil)
                }
            } catch let error as PlaceImageService.RequestError {
                switch error {
                case .retryable(let retryAfter):
                    placeImageStatuses[id] = .deferred(retryAfter: max(retryAfter ?? 60, 1))
                }
                return
            } catch {
                searchFailed = true
            }
            guard isActive(generation), !Task.isCancelled else {
                placeImageStatuses[id] = .idle
                placeImageAttempts.remove(imageKey)
                return
            }
            guard let latest = places.first(where: { $0.id == id }),
                  PlaceImageService.matchesRequest(current, latest), latest.image == current.image,
                  data.albumID == snapshot.albumID, data.trip == snapshot.trip,
                  tripRegionContext(for: latest) == context else {
                placeImageStatuses[id] = .idle
                placeImageAttempts.remove(imageKey)
                return
            }
            if let deferred = result?.deferredRetryAfter {
                placeImageStatuses[id] = .deferred(retryAfter: deferred)
                return
            }
            let found = result?.automaticImages ?? []
            let needsImage = PlaceImageService.shouldSearch(for: current, force: force)
            var updated = latest
            var resolvedImage = false
            if needsImage, let best = found.first {
                updated.image = best.asset(for: updated)
                // Automatic work adopts only the first sufficient result. Gallery
                // candidates remain an explicit image-picker action.
                updated.gallery = latest.gallery
                resolvedImage = true
            } else if needsImage, PlaceImageService.canUseSourcePreview(for: latest) {
                let preview: PlaceImage?
                if let resolver = placeSourcePreviewResolver {
                    preview = await resolver(latest, context)
                } else if isAutomatedTestStore {
                    preview = nil
                } else {
                    preview = await PlaceImageService.sourcePreview(for: latest)
                }
                guard isActive(generation), !Task.isCancelled else {
                    placeImageStatuses[id] = .idle
                    placeImageAttempts.remove(imageKey)
                    return
                }
                guard let latestAfterPreview = places.first(where: { $0.id == id }),
                      PlaceImageService.matchesRequest(current, latestAfterPreview),
                      latestAfterPreview.sourceURL == current.sourceURL,
                      PlaceImageService.canUseSourcePreview(for: latestAfterPreview), latestAfterPreview.image == latest.image,
                      data.albumID == snapshot.albumID, data.trip == snapshot.trip,
                      tripRegionContext(for: latestAfterPreview) == context else {
                    placeImageStatuses[id] = .idle
                    placeImageAttempts.remove(imageKey)
                    return
                }
                if let preview, preview.provider == .sourcePreview, preview.confidence == .suggested {
                    updated = latestAfterPreview
                    updated.image = preview.asset(for: updated)
                    updated.gallery = []
                    resolvedImage = true
                }
            }
            var newlySavedImage: UploadedPlaceImage?
            if !resolvedImage, needsImage, result?.isCurrent == true, found.isEmpty,
                      Self.isStaleAutomaticWikimedia(updated.image) {
                // A current ranking response supersedes old automatic Wikimedia assets; failures do not.
                updated.image = nil
                updated.gallery = []
                resolvedImage = true
            } else if !resolvedImage, needsImage, !isAutomatedTestStore,
                      !PlaceImageService.canRetain(updated.image, for: updated),
                      let coordinate = updated.coordinate {
                let local = await PlaceImageResolver.localSnapshot(at: coordinate)
                guard isActive(generation), !Task.isCancelled else {
                    placeImageStatuses[id] = .idle
                    placeImageAttempts.remove(imageKey)
                    return
                }
                guard data.albumID == snapshot.albumID, data.trip == snapshot.trip,
                      tripRegionContext(for: updated) == context,
                      let latestAfterSnapshot = places.first(where: { $0.id == id }),
                      PlaceImageService.matchesRequest(current, latestAfterSnapshot),
                      latestAfterSnapshot.image == latest.image else {
                    placeImageStatuses[id] = .idle
                    placeImageAttempts.remove(imageKey)
                    return
                }
                if let local {
                    updated = latestAfterSnapshot
                    var uploaded = try PlaceImageStorage.save(local.data, root: root)
                    newlySavedImage = uploaded
                    uploaded.resolvedFor = ResolvedPlaceIdentity(title: updated.title, latitude: coordinate.latitude,
                                                                  longitude: coordinate.longitude, category: updated.category,
                                                                  address: updated.address)
                    uploaded.generatedSource = local.source
                    updated.image = .uploaded(uploaded)
                    updated.gallery = []
                    resolvedImage = true
                }
            }
            if updated != latest, !upsert(updated, photoAutomation: .automaticResult) {
                if let newlySavedImage { PlaceImageStorage.remove(newlySavedImage, root: root) }
                placeImageStatuses[id] = .failed(retryable: true)
                return
            }
            if searchFailed, updated == latest {
                placeImageStatuses[id] = .failed(retryable: true)
            } else {
                placeImageStatuses[id] = (updated.displayImage == nil && needsImage) ? .notFound : .ready
            }
        } catch let error as PlaceImageService.RequestError {
            switch error {
            case .retryable(let retryAfter):
                placeImageStatuses[id] = .deferred(retryAfter: max(retryAfter ?? 60, 1))
            }
        } catch {
            if Task.isCancelled || !isActive(generation) {
                placeImageStatuses[id] = .idle
                placeImageAttempts.remove(imageKey)
            } else {
                placeImageStatuses[id] = .failed(retryable: true)
            }
        }
    }

    func acceptPlaceResolution(placeID: String, candidate: PlaceResolutionCandidate) async {
        guard case .needsReview(let candidates, _) = placeImageStatus(for: placeID),
              candidates.contains(candidate), Self.valid(candidate),
              let place = places.first(where: { $0.id == placeID }), place.coordinate == nil,
              let snapshot = placeResolutionSnapshots[placeID], isCurrentResolutionRequest(place, snapshot: snapshot),
              apply(candidate, to: place) else { return }
        placeResolutionSnapshots[placeID] = nil
        placeResolutionAttempts.remove(placeID)
        await refreshPlaceImage(id: placeID, force: true, automatic: true)
    }

    private func contextAttemptKey(_ context: TripRegionContext) -> String {
        let region = context.region.map {
            "\($0.center.latitude),\($0.center.longitude),\($0.span.latitudeDelta),\($0.span.longitudeDelta)"
        } ?? "none"
        return "\(context.source)|\(context.name ?? "")|\(region)|\(context.preferredLanguageCode ?? "")"
    }

    private func isActive(_ generation: Int) -> Bool {
        callbacksActive && lifecycleGeneration == generation
    }

    private static func isMapProviderSource(_ value: String) -> Bool {
        guard let url = URL(string: value) else { return false }
        return PlaceLinkMetadata.isMapProviderURL(url)
    }

    private func isCurrentResolutionRequest(_ requested: Place, snapshot: PlaceResolutionSnapshot) -> Bool {
        guard let current = places.first(where: { $0.id == requested.id }) else { return false }
        return current.coordinate == nil && current.title == snapshot.title && current.address == snapshot.address
            && current.category == snapshot.category && data.albumID == snapshot.albumID
            && data.trip == snapshot.trip && tripRegionContext(for: current) == snapshot.context
    }

    private func apply(_ candidate: PlaceResolutionCandidate, to requested: Place) -> Bool {
        guard var current = places.first(where: { $0.id == requested.id }), current.coordinate == nil,
              current.title == requested.title, current.address == requested.address,
              Self.valid(candidate) else { return false }
        current.lat = candidate.latitude
        current.lng = candidate.longitude
        if !candidate.address.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { current.address = candidate.address }
        if !PlaceImageService.isUserChosen(current.image), PlaceImageService.shouldDiscardImageAfterLocationMove(current.image) {
            current.image = nil
            current.gallery = nil
        }
        return upsert(current)
    }

    private static func isStaleAutomaticWikimedia(_ asset: PlaceImageAsset?) -> Bool {
        guard case .external(let image) = asset else { return false }
        return image.provider == .wikimedia && image.userSelected != true
            && (image.ranking ?? 1) < PlaceImageService.ranking
    }

    private static func valid(_ candidate: PlaceResolutionCandidate) -> Bool {
        candidate.latitude.isFinite && candidate.longitude.isFinite
            && (-90...90).contains(candidate.latitude) && (-180...180).contains(candidate.longitude)
    }

    /// Beim Öffnen eines PDFs von außen gelesen; die Startansicht bietet es zum Übernehmen an.
    var pendingExtraction: ExtractedTrip?

    /// Liest Flüge, Hotel und Buchungsdaten aus einem gespeicherten PDF.
    func extraction(from document: TravelDocument) -> ExtractedTrip {
        TripDocumentParser.parse(document.extractedText)
    }

    /// Übernimmt Gelesenes in die Reisedaten und legt das Hotel als Unterkunft auf die Karte.
    @discardableResult func applyExtraction(_ extracted: ExtractedTrip) async -> Bool {
        guard updateTrip(extracted.applied(to: data.trip)) else { return false }
        guard extracted.hotel.name != nil, extracted.hotel.address != nil else { return true }
        guard let id = placeHotel(extracted.hotel, bookingNumber: extracted.bookingNumber) else { return false }
        await locateHotel(id)
        // Bilder dürfen nachkommen; dafür muss niemand vor dem Blatt warten.
        Task { await refreshPlaceImages(automatic: true) }
        return true
    }

    private func geocodeAddress(_ address: String) async -> CLLocationCoordinate2D? {
        if let geocodeAddressResolver { return await geocodeAddressResolver(address) }
        if isAutomatedTestStore { return nil }
        do {
            let placemarks = try await CLGeocoder().geocodeAddressString(address)
            return placemarks.first?.location?.coordinate
        } catch {
            return nil
        }
    }

    func importPDF(_ url: URL, id: String = UUID().uuidString) throws {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        guard let document = PDFDocument(url: url) else {
            throw NSError(domain: "Album", code: 2, userInfo: [NSLocalizedDescriptionKey: "Diese Datei lässt sich nicht als PDF öffnen. Lade die Buchung noch einmal herunter und versuche es erneut."])
        }
        guard !document.isLocked else {
            throw NSError(domain: "Album", code: 3, userInfo: [NSLocalizedDescriptionKey: "Dieses PDF ist mit einem Passwort geschützt. Speichere es ohne Passwort und füge es dann noch einmal hinzu."])
        }
        let size = (try url.resourceValues(forKeys: [.fileSizeKey])).fileSize ?? 0
        guard size <= 25_000_000 else { throw NSError(domain: "Album", code: 1, userInfo: [NSLocalizedDescriptionKey: "Bitte ein PDF unter 25 MB verwenden."]) }
        let name = id + ".pdf"
        let destination = root.appendingPathComponent(name)
        let copiedDestination = !FileManager.default.fileExists(atPath: destination.path)
        if copiedDestination { try FileManager.default.copyItem(at: url, to: destination) }
        let previous = data
        if !data.documents.contains(where: { $0.id == id }) {
            data.documents.append(TravelDocument(id: id, name: url.deletingPathExtension().lastPathComponent, filename: name, extractedText: String((document.string ?? "").prefix(100_000))))
        }
        data.dirty.insert("doc-" + id)
        if !persist() {
            data = previous
            if copiedDestination { try? FileManager.default.removeItem(at: destination) }
            throw CocoaError(.fileWriteUnknown)
        }
        scheduleSync()
    }

    /// Entfernt eine Unterlage mit ihrer Datei. In einer geteilten Reise geht die Löschung an alle.
    @discardableResult func deleteDocument(id: String) -> Bool {
        guard callbacksActive, !loadFailed, let document = data.documents.first(where: { $0.id == id }) else { return false }
        let previous = data
        data.documents.removeAll { $0.id == id }
        data.dirty.remove("doc-" + id)
        if isShared { data.dirty.insert("doc-delete:" + id) }
        guard persist() else { data = previous; return false }
        if TravelDocument.isSafeFilename(document.filename) {
            try? FileManager.default.removeItem(at: root.appendingPathComponent(document.filename))
        }
        scheduleSync()
        return true
    }

    /// Refreshes the local view before a user-confirmed assistant mutation.
    /// A successful return means the current sync pass completed; it is still a
    /// best-effort freshness check because place writes have no server CAS yet.
    @discardableResult func refreshForAssistantApply() async -> Bool {
        guard !loadFailed else { return false }
        guard isShared else { return true }
        return await syncNow()
    }

    /// Wahr, sobald kein Abgleich mehr läuft; falsch, wenn er nach der Frist noch läuft.
    func waitForSync(upTo limit: Duration) async -> Bool {
        let deadline = ContinuousClock.now + limit
        while syncing {
            guard ContinuousClock.now < deadline, (try? await Task.sleep(for: .milliseconds(50))) != nil else { return false }
        }
        return true
    }

    /// Für Knöpfe, die ein Ergebnis versprechen: Läuft schon ein Abgleich, wartet dieser hier und holt danach den
    /// neuesten Stand, statt den laufenden als Fehlschlag zu melden.
    @discardableResult func syncNow() async -> Bool {
        while syncing {
            guard await waitForSync(upTo: .seconds(30)) else { return false }
        }
        return await sync()
    }

    @discardableResult func sync() async -> Bool {
        guard callbacksActive else { return false }
        guard isShared, !loadFailed else { return !loadFailed }
        #if DEBUG
        // Die nur im Test geteilte Reise gibt es auf dem Server nicht, sie bleibt auf dem Gerät.
        if isAutomatedTestStore, ProcessInfo.processInfo.environment["ALBUM_DEMO_AGREE"] == "1" { return true }
        #endif
        let generation = lifecycleGeneration
        if syncing {
            syncRequestedWhileRunning = true
            return false
        }
        pendingRetry?.cancel()
        pendingRetry = nil
        syncing = true; syncStatus = "Album wird abgeglichen …"
        let revision = invitationRevision
        var succeeded = false
        var accessAlreadyLost = false
        defer {
            syncing = false
            if (succeeded || revision != invitationRevision) && syncRequestedWhileRunning {
                syncRequestedWhileRunning = false
                scheduleSync()
            } else if !succeeded {
                syncRequestedWhileRunning = false
            }
        }
        let before = data.places
        let beforeByID = Dictionary(uniqueKeysWithValues: before.map { ($0.id, $0) })
        let beforeContexts = Dictionary(uniqueKeysWithValues: before.map { ($0.id, tripRegionContext(for: $0)) })
        let oldDestination = data.trip.destination ?? tripName
        do {
            let service = try service()
            try await service.sync(store: self)
            guard callbacksActive, lifecycleGeneration == generation else { return false }
            enqueueAutomaticPhotosAfterSync(beforeByID: beforeByID, beforeContexts: beforeContexts)
            if oldDestination != (data.trip.destination ?? tripName) { storedDiscoverySession?.destinationDidChange() }
            // Beim ersten Abgleich ist alles neu; das ist keine Neuigkeit der anderen Person.
            if !before.isEmpty { syncChange = SyncChange.between(before: before, after: data.places, me: me) ?? syncChange }
            if shareContextActive { service.startRealtime { [weak self] in await self?.sync() } }
            // A successful sync can add or update confirmed places. Resume the
            // durable photo queue after that merge, without coupling queue
            // state to the server sync transaction itself.
            if shareContextActive { photoResolutionCoordinator?.resume() }
            if data.collaboration?.requiresInvitation == true {
                data.collaboration?.requiresInvitation = nil
                guard persist() else { throw CocoaError(.fileWriteUnknown) }
            }
            syncStatus = service.hasMissingFiles ? "Synchronisiert · Einzelne Dateien fehlen noch" : "Synchronisiert"
            lastSyncAlert = nil
            retryDelay = nil
            succeeded = true
            registerMe()
            await publishName(with: service)
        } catch {
            guard isActive(generation), revision == invitationRevision else { return false }
            switch error {
            case AlbumSyncError.membershipLost:
                accessAlreadyLost = data.collaboration?.requiresInvitation == true
                data.collaboration?.requiresInvitation = true
                syncStatus = "Lokal gespeichert · Gültige Einladung erneut öffnen"
            case AlbumSyncError.syncConflict:
                syncStatus = "Lokal gespeichert · Änderungen noch nicht abgeglichen"
            default:
                syncStatus = "Lokal gespeichert · Synchronisierung nicht erreichbar"
            }
            for id in data.dirty.compactMap({ $0.hasPrefix("collection:") ? String($0.dropFirst("collection:".count)) : nil }) {
                if var metadata = data.collectionSync[id] { metadata.lastErrorCode = String(describing: error); data.collectionSync[id] = metadata }
            }
            _ = persist()
            // Dass der Zugang fehlt, steht ab dann in den Einstellungen und nicht bei jedem Start im Weg.
            if !accessAlreadyLost { presentSyncError(error) }
            scheduleRetry(after: error)
        }
        return succeeded
    }

    /// Vorgemerkte Änderungen sollen auch ohne neuen Anlass ankommen, aber einen gestörten Server nicht bedrängen.
    private func scheduleRetry(after failure: Error) {
        guard callbacksActive, !data.dirty.isEmpty, data.collaboration?.requiresInvitation != true else { return }
        switch failure {
        case AlbumSyncError.membershipLost, AlbumSyncError.protocolUpgradeRequired, AlbumSyncError.missingConfiguration: return
        default: break
        }
        let delay = retryDelay ?? firstRetryDelay
        retryDelay = min(delay * 2, .seconds(300))
        pendingRetry = Task { [weak self] in
            do { try await Task.sleep(for: delay) } catch { return }
            // Ab hier gehört der Durchgang sich selbst und bricht sich beim Aufräumen nicht ab.
            self?.pendingRetry = nil
            await self?.sync()
        }
    }

    @ObservationIgnored private var lastSyncAlert: String?

    /// Kein Netz und kurze Serverfehler gehören unterwegs zum Alltag. Sie stehen im Abgleichstatus und lösen sich
    /// beim nächsten Durchlauf; ein Hinweisfenster gibt es nur, wenn jemand etwas tun muss, und nur einmal je Anlass.
    private func presentSyncError(_ failure: Error) {
        Self.logger.error("Sync failed: \(failure.localizedDescription, privacy: .public)")
        let message: String?
        switch failure {
        case AlbumSyncError.syncConflict: message = nil
        case is AlbumSyncError, is CocoaError: message = failure.localizedDescription
        default: message = (failure as NSError).domain == "Album" ? failure.localizedDescription : nil
        }
        guard let message, message != lastSyncAlert else { return }
        lastSyncAlert = message
        error = message
    }

    /// Erst nach einem gelungenen Abgleich, damit eine noch leere Kopie nie den Stand der Gruppe überschreibt.
    private func registerMe() {
        let previous = data
        guard data.registerTraveler(me) else { return }
        guard persist() else { data = previous; return }
        // Der laufende Durchgang ist fertig; der nächste bringt den Namen zu den anderen.
        scheduleSync()
    }

    @ObservationIgnored private var publishedName: (trip: UUID, name: String)?

    /// Damit die Person, die die Reise erstellt hat, in der Mitgliederliste Namen statt Kennungen sieht.
    /// Scheitert das, versucht es der nächste Abgleich erneut.
    private func publishName(with service: AlbumSyncService) async {
        let name = me
        guard let id = data.collaboration?.tripID, name != "Ich",
              publishedName?.trip != id || publishedName?.name != name else { return }
        if (try? await service.publishName(name, tripID: id)) != nil { publishedName = (id, name) }
    }

    /// Nach einem Funkloch: abgleichen, sobald wieder Netz da ist, ohne dass jemand die App neu öffnet.
    func connectionRestored() {
        guard isShared, data.collaboration?.requiresInvitation != true else { return }
        scheduleSync()
    }

    /// Ändert den eigenen Namen in dieser Reise mit; andere Reisen übernimmt `TripLibrary.renameMe`.
    @discardableResult func renameMe(from old: String, to new: String) -> Bool {
        guard callbacksActive, !loadFailed else { return false }
        let previous = data
        let renamed = data.renameParticipant(from: old, to: new)
        // Wer erst nach dem Beitreten einen Namen angibt, kommt damit auch bei den anderen an.
        let registered = isShared && data.registerTraveler(new)
        guard renamed || registered else { return false }
        guard persist() else { data = previous; return false }
        scheduleSync()
        return true
    }

    /// SupabaseSync merges remote rows directly so that its conflict resolver
    /// can preserve field-level timestamps. Reconcile the local photo queue
    /// after that merge instead of coupling the sync implementation to it.
    private func enqueueAutomaticPhotosAfterSync(beforeByID: [String: Place], beforeContexts: [String: TripRegionContext]) {
        for place in data.places where !place.deleted && !place.automaticPhotoSuppressed && !PlaceImageService.isUserChosen(place.image) {
            let context = tripRegionContext(for: place)
            let identityChanged = beforeByID[place.id].map { Self.photoIdentityChanged($0, place) } ?? true
            let contextChanged = beforeContexts[place.id].map { $0 != context } ?? false
            if identityChanged || contextChanged {
                photoResolutionCoordinator?.enqueue(place: place, context: context)
            }
        }
    }

    func invitationStatus() async throws -> TripInvitationStatus {
        guard let id = data.collaboration?.tripID, !loadFailed else { throw AlbumSyncError.missingTrip }
        let generation = lifecycleGeneration
        let status = try await service().invitationStatus(tripID: id)
        guard isActive(generation), data.collaboration?.tripID == id, status.tripID == id else {
            throw CancellationError()
        }
        return status
    }

    private var renewingInvitation = false

    func renewInvitation(confirmed status: TripInvitationStatus) async throws {
        guard callbacksActive, !loadFailed, let grant = data.collaboration,
              grant.tripID == status.tripID, status.role == .owner, status.supportsRenewal else {
            throw AlbumSyncError.invitationRenewalDenied
        }
        guard !renewingInvitation else { throw AlbumSyncError.invitationChanged }
        renewingInvitation = true
        defer { renewingInvitation = false }
        let generation = lifecycleGeneration
        let revision = invitationRevision
        let next = try await service().renewInvitation(tripID: grant.tripID, expectedHash: status.tokenHash)
        guard isActive(generation), revision == invitationRevision, data.collaboration?.tripID == grant.tripID else {
            throw CancellationError()
        }
        guard next.tripID == grant.tripID, let token = next.inviteToken,
              let url = InvitationLink.make(token: token), InvitationLink.token(from: url) == token else {
            throw AlbumSyncError.invalidInvitation
        }
        // The server already revoked the previous link. Never restore it on a write failure.
        data.collaboration = next
        invitationRevision += 1
        guard persist() else { throw CocoaError(.fileWriteUnknown) }
    }

    func tripGroup() async throws -> TripGroup? {
        guard let id = data.collaboration?.tripID, !loadFailed else { throw AlbumSyncError.missingTrip }
        #if DEBUG
        if isAutomatedTestStore, ProcessInfo.processInfo.environment["ALBUM_DEMO_AGREE"] == "1" {
            return TripGroup(members: [.init(id: UUID(), name: "Mia"), .init(id: UUID(), name: "")],
                             blocked: [.init(id: UUID(), name: "Tom")])
        }
        #endif
        let generation = lifecycleGeneration
        let group = try await service().tripGroup(tripID: id)
        guard isActive(generation), data.collaboration?.tripID == id else { throw CancellationError() }
        return group
    }

    func removeMember(_ person: TripGroup.Person) async throws {
        guard callbacksActive, !loadFailed, let id = data.collaboration?.tripID else { throw AlbumSyncError.missingTrip }
        guard !renewingInvitation else { throw AlbumSyncError.invitationChanged }
        renewingInvitation = true
        defer { renewingInvitation = false }
        let generation = lifecycleGeneration
        let next = try await service().removeMember(tripID: id, userID: person.id)
        guard isActive(generation), data.collaboration?.tripID == id else { throw CancellationError() }
        // Der Server hat den bisherigen Link schon gesperrt, deshalb gilt der neue auch bei einem Schreibfehler.
        data.collaboration = next
        invitationRevision += 1
        if !TravelLedger.isSamePerson(person.name, me) { data.forgetTraveler(person.name) }
        guard persist() else { throw CocoaError(.fileWriteUnknown) }
        scheduleSync()
    }

    func readmitMember(_ person: TripGroup.Person) async throws {
        guard let id = data.collaboration?.tripID, !loadFailed else { throw AlbumSyncError.missingTrip }
        try await service().readmitMember(tripID: id, userID: person.id)
    }

    func createSharedTrip() async throws -> URL {
        guard !loadFailed else { throw CocoaError(.fileReadCorruptFile) }
        let generation = lifecycleGeneration
        let discovery = discoverySession
        let service = try service()
        data.dirty.formUnion(data.places.map(\.id))
        data.dirty.formUnion(data.documents.map { "doc-" + $0.id })
        data.dirty.insert("trip")
        data.registerTraveler(me)
        guard persist() else { throw CocoaError(.fileWriteUnknown) }
        data.collaboration = try await service.createTrip(store: self)
        guard isActive(generation) else { throw CancellationError() }
        discovery.switchToCurrentScope(copyLocal: true)
        publishShareContext()
        guard persist() else { throw CocoaError(.fileWriteUnknown) }
        if shareContextActive { service.startRealtime { [weak self] in await self?.sync() } }
        guard let url = inviteURL else { throw AlbumSyncError.invalidInvitation }
        syncStatus = "Album kann geteilt werden"
        // Fotos, PDFs und alles, was beim Erstellen nicht mehr hinausging, folgen gleich.
        if !data.dirty.isEmpty { scheduleSync() }
        return url
    }

    /// Der Zugang zur Gruppe ist weg, etwa nach dem Entfernen oder nach dem Löschen des Kontos. Die Kopie auf diesem
    /// iPhone wird zu einer eigenen Reise, die sich bearbeiten und neu teilen lässt.
    @discardableResult func continueAsOwnTrip() async -> Bool {
        guard callbacksActive, !loadFailed, isShared, await waitForSync(upTo: .seconds(10)), callbacksActive else { return false }
        let discovery = discoverySession
        let previous = data
        data.continueAsOwnTrip { FileManager.default.fileExists(atPath: root.appendingPathComponent($0).path) }
        guard persist() else { data = previous; return false }
        invitationRevision += 1
        pendingSync?.cancel(); pendingSync = nil
        pendingRetry?.cancel(); pendingRetry = nil
        if error == AlbumSyncError.membershipLost.localizedDescription { error = nil }
        syncStatus = "Auf diesem iPhone gespeichert"
        discovery.switchToCurrentScope(copyLocal: true)
        publishShareContext()
        await syncService?.stopRealtime()
        return true
    }

    /// Only adopt the grant verified by the staging store. The existing album owns its pending edits.
    func acceptVerifiedInvitation(_ grant: CollaborationState) async throws {
        guard callbacksActive, !loadFailed, let previous = data.collaboration,
              previous.tripID == grant.tripID else { throw AlbumSyncError.missingTrip }
        data.collaboration = grant
        guard persist() else {
            data.collaboration = previous
            throw CocoaError(.fileWriteUnknown)
        }
        invitationRevision += 1
        if error == AlbumSyncError.membershipLost.localizedDescription { error = nil }
        syncStatus = "Album verbunden"
        await sync()
    }

    func joinSharedTrip(url: URL) async throws {
        guard let token = InvitationLink.token(from: url) else { throw AlbumSyncError.invalidInvitation }
        let generation = lifecycleGeneration
        let service = try service()
        let discovery = discoverySession
        data.collaboration = try await service.joinTrip(token: token)
        guard isActive(generation) else { throw CancellationError() }
        publishShareContext()
        guard persist() else { throw CocoaError(.fileWriteUnknown) }
        let beforeByID = Dictionary(uniqueKeysWithValues: data.places.map { ($0.id, $0) })
        let beforeContexts = Dictionary(uniqueKeysWithValues: data.places.map { ($0.id, tripRegionContext(for: $0)) })
        try await service.sync(store: self)
        guard isActive(generation) else { throw CancellationError() }
        if shareContextActive {
            enqueueAutomaticPhotosAfterSync(beforeByID: beforeByID, beforeContexts: beforeContexts)
            photoResolutionCoordinator?.resume()
        }
        discovery.switchToCurrentScope(copyLocal: false)
        if shareContextActive { service.startRealtime { [weak self] in await self?.sync() } }
        syncStatus = "Album verbunden"
        registerMe()
    }

    private func service() throws -> AlbumSyncService {
        if let syncService { return syncService }
        let service = try SupabaseSync.configured()
        syncService = service
        return service
    }

    func refreshAuthenticatedUserID() async {
        guard isShared else { authenticatedUserID = nil; return }
        do { authenticatedUserID = try await service().authenticatedUserID().lowercased() }
        catch { authenticatedUserID = nil }
    }
}
