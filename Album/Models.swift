import Foundation
import CoreLocation
import MapKit

enum TripRegionSource: Equatable {
    case sameDayAccommodation
    case accommodation
    case confirmedPlaces
    case destinationOnly
    case none
}

struct TripRegionContext: Equatable {
    var name: String?
    var region: MKCoordinateRegion?
    var preferredLanguageCode: String?
    var source: TripRegionSource

    static func == (lhs: TripRegionContext, rhs: TripRegionContext) -> Bool {
        guard lhs.name == rhs.name,
              lhs.preferredLanguageCode == rhs.preferredLanguageCode,
              lhs.source == rhs.source else { return false }
        switch (lhs.region, rhs.region) {
        case (nil, nil): return true
        case let (left?, right?):
            return left.center.latitude == right.center.latitude
                && left.center.longitude == right.center.longitude
                && left.span.latitudeDelta == right.span.latitudeDelta
                && left.span.longitudeDelta == right.span.longitudeDelta
        default: return false
        }
    }
}

struct PlaceResolutionCandidate: Identifiable, Equatable {
    let id: String
    let title: String
    let address: String
    let latitude: Double
    let longitude: Double
    let category: String?
}

enum PlaceResolutionReviewReason: Equatable {
    case ambiguous
    case genericConcept
    case weakMatch
    case missingContext
}

enum PlaceResolutionOutcome: Equatable {
    case resolved(PlaceResolutionCandidate)
    case needsReview([PlaceResolutionCandidate], PlaceResolutionReviewReason)
    case notFound
    case failed(retryable: Bool)
}

enum PlaceImageStatus: Equatable {
    case idle
    case resolvingPlace
    case loadingPhoto
    case deferred(retryAfter: TimeInterval)
    case ready
    case notFound
    case needsReview([PlaceResolutionCandidate], PlaceResolutionReviewReason)
    case failed(retryable: Bool)
}

enum PlaceImageProvider: String, Codable, Equatable {
    case sourcePreview
    case wikimedia
    case tripadvisor
    case legacy
}

struct ResolvedPlaceIdentity: Codable, Equatable {
    let title: String
    let latitude: Double
    let longitude: Double
    var category: String?
    var address: String?

    func matches(_ place: Place) -> Bool {
        guard let coordinate = place.coordinate else { return false }
        let sameTitle = title.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            == place.title.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
        return sameTitle && abs(latitude - coordinate.latitude) < 0.0001 && abs(longitude - coordinate.longitude) < 0.0001
            && (category == nil || category == place.category) && (address == nil || address == place.address)
    }
}

struct ExternalPlaceImage: Codable, Equatable {
    let imageURL: String
    let sourceURL: String
    let credit: String
    let provider: PlaceImageProvider
    var licenseName: String?
    var licenseURL: String?
    var providerPlaceID: String?
    var resolvedFor: ResolvedPlaceIdentity?
    /// Version der Foto-Auswahl, mit der das Bild gefunden wurde. Ältere Bilder werden einmal neu gesucht.
    var ranking: Int?
    var userSelected: Bool?
}

enum GeneratedPlaceImageSource: String, Codable, Equatable {
    case lookAround
    case mapSnapshot

    var credit: String {
        switch self {
        case .lookAround: "Apple Karten · Straßenansicht"
        case .mapSnapshot: "Apple Karten · Kartenansicht"
        }
    }
}

struct UploadedPlaceImage: Codable, Equatable {
    let id: String
    var storagePath: String?
    let pixelWidth: Int
    let pixelHeight: Int
    var resolvedFor: ResolvedPlaceIdentity?
    /// Nur von der App erzeugte Ansichten tragen eine Quelle; eigene Fotos bleiben nil.
    var generatedSource: GeneratedPlaceImageSource? = nil

    /// `id` kommt auch aus Einträgen von Mitreisenden und darf den Bildordner nicht verlassen. Gewöhnliche IDs bleiben unverändert.
    var filename: String {
        let unsafe = pathSeparatorsAndControls.union(CharacterSet(charactersIn: "%"))
        let safeID = id.unicodeScalars.map { unsafe.contains($0) ? "%" + String($0.value, radix: 16) : String($0) }.joined()
        return "place-image-\(safeID).jpg"
    }
    var hasSafeID: Bool { filename == "place-image-\(id).jpg" }
}

private let pathSeparatorsAndControls = CharacterSet.controlCharacters.union(CharacterSet(charactersIn: "/\\"))

/// A photo shared with the trip, whether or not it has been linked to a place.
struct TripMemoryPhoto: Codable, Equatable, Identifiable {
    let id: String
    var placeID: String?
    var caption: String
    var authorID: String
    var authorName: String
    var createdAt: Date
    /// Aufnahmezeitpunkt und -ort aus den Bilddaten; fehlen bei Kamerafotos ohne GPS und bei älteren Fotos.
    var takenAt: Date?
    var latitude: Double?
    var longitude: Double?
    var width: Int
    var height: Int
    let filename: String
    let thumbnailFilename: String
    var sha256: String
    var thumbnailSHA256: String
    var storagePath: String?
    var deleted: Bool

    var photoFilename: String { "\(id).jpg" }
    var thumbnailPhotoFilename: String { "\(id)-thumb.jpg" }
    var coordinate: CLLocationCoordinate2D? {
        guard let latitude, let longitude, latitude.isFinite, longitude.isFinite,
              (-90...90).contains(latitude), (-180...180).contains(longitude) else { return nil }
        return .init(latitude: latitude, longitude: longitude)
    }

    enum CodingKeys: String, CodingKey {
        case id, placeID, caption, authorID, authorName, width, height, filename, thumbnailFilename
        case sha256, thumbnailSHA256, storagePath, deleted
        case createdAt, takenAt, latitude, longitude
    }

    init(id: String = UUID().uuidString.lowercased(), placeID: String? = nil, caption: String = "", authorID: String = "", authorName: String, createdAt: Date = Date(), takenAt: Date? = nil, latitude: Double? = nil, longitude: Double? = nil, width: Int, height: Int, sha256: String, thumbnailSHA256: String, storagePath: String? = nil, deleted: Bool = false) {
        self.id = id; self.placeID = placeID; self.caption = caption; self.authorID = authorID
        self.authorName = authorName; self.createdAt = createdAt; self.width = width; self.height = height
        self.takenAt = takenAt; self.latitude = latitude; self.longitude = longitude
        filename = "\(id).jpg"; thumbnailFilename = "\(id)-thumb.jpg"
        self.sha256 = sha256; self.thumbnailSHA256 = thumbnailSHA256; self.storagePath = storagePath; self.deleted = deleted
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decode(String.self, forKey: .id)
        placeID = try values.decodeIfPresent(String.self, forKey: .placeID)
        caption = try values.decode(String.self, forKey: .caption)
        authorID = try values.decode(String.self, forKey: .authorID)
        authorName = try values.decode(String.self, forKey: .authorName)
        createdAt = Date(timeIntervalSince1970: try values.decode(Double.self, forKey: .createdAt))
        takenAt = try values.decodeIfPresent(Double.self, forKey: .takenAt).map(Date.init(timeIntervalSince1970:))
        latitude = try values.decodeIfPresent(Double.self, forKey: .latitude)
        longitude = try values.decodeIfPresent(Double.self, forKey: .longitude)
        width = try values.decode(Int.self, forKey: .width); height = try values.decode(Int.self, forKey: .height)
        filename = try values.decode(String.self, forKey: .filename)
        thumbnailFilename = try values.decode(String.self, forKey: .thumbnailFilename)
        sha256 = try values.decode(String.self, forKey: .sha256); thumbnailSHA256 = try values.decode(String.self, forKey: .thumbnailSHA256)
        storagePath = try values.decodeIfPresent(String.self, forKey: .storagePath)
        deleted = try values.decodeIfPresent(Bool.self, forKey: .deleted) ?? false
    }

    func encode(to encoder: Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(id, forKey: .id); try values.encode(placeID, forKey: .placeID)
        try values.encode(caption, forKey: .caption); try values.encode(authorID, forKey: .authorID)
        try values.encode(authorName, forKey: .authorName); try values.encode(createdAt.timeIntervalSince1970, forKey: .createdAt)
        try values.encodeIfPresent(takenAt?.timeIntervalSince1970, forKey: .takenAt)
        try values.encodeIfPresent(latitude, forKey: .latitude); try values.encodeIfPresent(longitude, forKey: .longitude)
        try values.encode(width, forKey: .width); try values.encode(height, forKey: .height)
        try values.encode(filename, forKey: .filename); try values.encode(thumbnailFilename, forKey: .thumbnailFilename)
        try values.encode(sha256, forKey: .sha256); try values.encode(thumbnailSHA256, forKey: .thumbnailSHA256)
        try values.encodeIfPresent(storagePath, forKey: .storagePath); try values.encode(deleted, forKey: .deleted)
    }
}

struct TripMemorySyncMetadata: Codable, Equatable {
    var serverVersion: Int64?
    var mutationToken: String
}

/// Beendet Weiterleitungen, die aus dem öffentlichen Netz ins Heimnetz führen. Die Antwort bleibt dann die Weiterleitung selbst.
final class PublicRedirectGuard: NSObject, URLSessionTaskDelegate, Sendable {
    static let shared = PublicRedirectGuard()

    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest) async -> URLRequest? {
        SyncedImageAddress.pageURL(request.url?.absoluteString) == nil ? nil : request
    }
}

/// Adressen aus Einträgen von Mitreisenden sind fremde Eingaben: nur öffentliche Web-Adressen werden geladen,
/// nie lokale Dateien oder Geräte im Heimnetz. Die Werte bleiben unverändert, damit der Abgleich keine Daten umschreibt.
enum SyncedImageAddress {
    static func imageURL(_ raw: String?, allowsLocalFiles: Bool = isolatedTestStore) -> URL? {
        guard let raw, let url = URL(string: raw) else { return nil }
        if url.isFileURL { return allowsLocalFiles ? url : nil }
        return url.scheme?.lowercased() == "https" && isPublicWebAddress(url) ? url : nil
    }

    static func pageURL(_ raw: String?) -> URL? {
        guard let raw, let url = URL(string: raw),
              ["http", "https"].contains(url.scheme?.lowercased() ?? ""), isPublicWebAddress(url) else { return nil }
        return url
    }

    /// IP-Adressen fallen komplett heraus, auch Schreibweisen wie `2130706433` oder `0x7f.1`: Eine echte Domain endet auf Buchstaben.
    /// Die letzte Stufe muss ASCII sein, weil der Abruf `router.ⓛan` zu `router.lan` umwandelt. Entspricht `album_is_public_web_address` auf dem Server.
    private static func isPublicWebAddress(_ url: URL) -> Bool {
        guard url.user == nil, url.password == nil,
              let host = url.host?.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: ".")),
              !host.contains(":"), !host.contains("%"), host.contains("."),
              let lastLabel = host.split(separator: ".").last,
              lastLabel.allSatisfy(\.isASCII), lastLabel.contains(where: \.isLetter), !lastLabel.hasPrefix("0x"),
              !homeNetworkEndings.contains(String(lastLabel)),
              host != "fritz.box", !host.hasSuffix(".fritz.box") else { return false }
        return host.allSatisfy(\.isASCII) || lastLabel != "box"
    }

    /// `.box` ist dagegen eine echte Endung, deshalb oben nur der Router-Name mit Unterdomains wie `nas.fritz.box`.
    private static let homeNetworkEndings: Set = ["localhost", "local", "lan", "home", "internal", "intranet", "corp", "localdomain", "arpa", "nas", "ip"]

    /// Die QA-Fixtures legen ihre Bilder lokal ab; außerhalb eines isolierten Test-Stores gibt es diesen Weg nicht.
    private static var isolatedTestStore: Bool {
        #if DEBUG
        ProcessInfo.processInfo.environment["ALBUM_TEST_STORE"] != nil
        #else
        false
        #endif
    }
}

enum PlaceImageAsset: Codable, Equatable {
    case bundled(name: String)
    case linkPreview(pageURL: String, thumbnailURL: String?, credit: String?)
    case external(ExternalPlaceImage)
    case uploaded(UploadedPlaceImage)

    func displayImageURL(width: Int? = nil) -> URL? {
        SyncedImageAddress.imageURL(width.flatMap { remoteURL(width: $0) } ?? remoteURL)
    }

    var previewPageURL: URL? {
        guard case .linkPreview(let pageURL, _, _) = self else { return nil }
        return SyncedImageAddress.pageURL(pageURL)
    }

    var remoteURL: String? {
        switch self {
        case .linkPreview(_, let thumbnailURL, _): thumbnailURL
        case .external(let image): image.imageURL
        default: nil
        }
    }

    /// Kleinere Fassung für Vorschaubilder („…/500px-Datei.jpg“). Wikimedia liefert nur feste Breiten aus,
    /// andere enden mit HTTP 400; deshalb die nächste erlaubte Breite ab der gewünschten.
    func remoteURL(width: Int) -> String? {
        guard let url = remoteURL else { return nil }
        guard case .external(let image) = self, image.provider == .wikimedia else { return url }
        let allowed = [120, 250, 330, 500, 960, 1280, 1920]
        let bucket = allowed.first { $0 >= width } ?? allowed.last ?? width
        return url.replacingOccurrences(of: #"/\d+px-"#, with: "/\(bucket)px-", options: .regularExpression)
    }

    var bundledName: String {
        if case .bundled(let name) = self { return name }
        return ""
    }

    var sourceURL: String? {
        switch self {
        case .linkPreview(let pageURL, _, _): pageURL
        case .external(let image): image.sourceURL
        default: nil
        }
    }

    var credit: String? {
        switch self {
        case .linkPreview(_, _, let credit): credit
        case .external(let image): image.credit
        case .uploaded(let image): image.generatedSource?.credit
        default: nil
        }
    }

    var resolvedFor: ResolvedPlaceIdentity? {
        switch self {
        case .external(let image): image.resolvedFor
        case .uploaded(let image): image.resolvedFor
        case .bundled, .linkPreview: nil
        }
    }

    var isUploaded: Bool {
        if case .uploaded = self { return true }
        return false
    }
}

struct Place: Codable, Identifiable, Equatable {
    var id: String = UUID().uuidString
    var title: String
    var note = ""
    var sourceURL = ""
    var category = "Idee"
    var author = "Wir"
    var image: PlaceImageAsset?
    var address = ""
    var lat: Double?
    var lng: Double?
    var franked = false
    var deferred = false
    var deleted = false
    var visited = false
    /// Synchronisierte Sperre nach bewusstem Entfernen des automatischen Ortsfotos.
    var automaticPhotoSuppressed = false
    /// Geplanter Reisetag. `day` bleibt nur zum Lesen und Migrieren alter Daten.
    var plannedDate: TripDay?
    var planningSchemaVersion: Int?
    /// Timestamp for the plan-specific fields, independent of votes and metadata edits.
    var planningUpdatedAt: Date?
    var day: Int?
    /// Von neueren Clients gesetzte Google-Auswahl; unverändert weitergeben, damit der Server sie nicht verliert.
    var selectedGooglePlace: PreservedJSON?
    /// Reihenfolge innerhalb eines Tages (kleiner = früher).
    var dayOrder: Int?
    /// Namen derer, die „Dafür“ gesagt haben.
    var approvals: [String] = []
    /// Namen derer, die bei einem Vorschlag der anderen „Nein“ gesagt haben.
    var passedBy: [String] = []
    /// Öffnungszeiten aus OpenStreetMap; "" heißt: nachgesehen, nichts gefunden. Nil: noch nicht nachgesehen.
    var openingHours: String?
    /// Weitere Fotos neben `image` für den Foto-Streifen (höchstens zwei). Nil: noch nicht gesucht.
    var gallery: [ExternalPlaceImage]?
    var updatedAt = Date()
    /// Stand eines Formulars, übertragen auf den inzwischen gespeicherten Ort. Nur im Formular geänderte Felder gewinnen;
    /// Stimmen, Fotos und Planung, die währenddessen dazukamen, bleiben erhalten.
    func applyingChanges(since baseline: Place, to current: Place) -> Place {
        var result = current
        func take<Value: Equatable>(_ field: WritableKeyPath<Place, Value>) {
            if self[keyPath: field] != baseline[keyPath: field] { result[keyPath: field] = self[keyPath: field] }
        }
        take(\.title); take(\.note); take(\.sourceURL); take(\.category); take(\.author)
        // Titel, Adresse und Koordinate beschreiben gemeinsam einen Ort.
        if address != baseline.address || lat != baseline.lat || lng != baseline.lng {
            result.address = address; result.lat = lat; result.lng = lng
        }
        if image != baseline.image || gallery != baseline.gallery {
            result.image = image; result.gallery = gallery
        }
        take(\.automaticPhotoSuppressed); take(\.openingHours); take(\.selectedGooglePlace)
        take(\.deleted); take(\.visited); take(\.approvals); take(\.passedBy)
        if franked != baseline.franked || deferred != baseline.deferred || plannedDate != baseline.plannedDate
            || day != baseline.day || dayOrder != baseline.dayOrder {
            result.franked = franked; result.deferred = deferred
            result.plannedDate = plannedDate; result.day = day; result.dayOrder = dayOrder
            result.planningSchemaVersion = planningSchemaVersion
        }
        return result
    }

    var coordinate: CLLocationCoordinate2D? {
        guard let lat, let lng, lat.isFinite, lng.isFinite,
              (-90...90).contains(lat), (-180...180).contains(lng) else { return nil }
        return .init(latitude: lat, longitude: lng)
    }
    var sourceLabel: String {
        guard let host = URL(string: sourceURL)?.host?.lowercased() else { return "Gesammelt" }
        if host == "tiktok.com" || host.hasSuffix(".tiktok.com") { return "TikTok" }
        if host == "instagram.com" || host.hasSuffix(".instagram.com") { return "Instagram" }
        return host.replacingOccurrences(of: "www.", with: "")
    }

    /// Vorhandene Orts- oder Nutzerfotos haben Vorrang, dann die Vorschau des Links.
    /// Der Kartenausschnitt ist der letzte Rückfall, damit jede Idee mit Ort ein Bild hat.
    var displayImage: PlaceImageAsset? {
        var mapSnapshot: PlaceImageAsset?
        if let image {
            switch image {
            case .uploaded(let uploaded) where uploaded.generatedSource == .mapSnapshot:
                mapSnapshot = image
            case .linkPreview(let pageURL, _, _) where URL(string: pageURL).map(PlaceLinkMetadata.isMapProviderURL) == true:
                break
            default:
                return image
            }
        }
        guard let url = URL(string: sourceURL),
              ["http", "https"].contains(url.scheme?.lowercased() ?? ""),
              url.host != nil,
              !PlaceLinkMetadata.isMapProviderURL(url) else { return mapSnapshot }
        return .linkPreview(pageURL: url.absoluteString, thumbnailURL: nil, credit: sourceLabel)
    }

    init(id: String = UUID().uuidString, title: String, note: String = "", sourceURL: String = "", category: String = "Idee", author: String = "Wir", image: PlaceImageAsset? = nil, address: String = "", lat: Double? = nil, lng: Double? = nil, franked: Bool = false, deferred: Bool = false, deleted: Bool = false, visited: Bool = false, plannedDate: TripDay? = nil, planningSchemaVersion: Int? = nil, planningUpdatedAt: Date? = nil, day: Int? = nil, dayOrder: Int? = nil, approvals: [String] = [], passedBy: [String] = [], updatedAt: Date = Date(), automaticPhotoSuppressed: Bool = false) {
        self.id = id; self.title = title; self.note = note; self.sourceURL = sourceURL; self.category = category; self.author = author
        self.image = image; self.address = address; self.lat = lat; self.lng = lng; self.franked = franked; self.deferred = deferred
        self.deleted = deleted; self.visited = visited; self.automaticPhotoSuppressed = automaticPhotoSuppressed; self.plannedDate = plannedDate
        self.planningSchemaVersion = planningSchemaVersion; self.planningUpdatedAt = planningUpdatedAt; self.day = day; self.dayOrder = dayOrder
        self.approvals = approvals; self.passedBy = passedBy; self.updatedAt = updatedAt
    }

    private enum CodingKeys: String, CodingKey {
        case id, title, note, sourceURL, category, author, image, address, lat, lng, selectedGooglePlace, franked, deferred, deleted, visited, automaticPhotoSuppressed, plannedDate, planningSchemaVersion, planningUpdatedAt, day, dayOrder, approvals, passedBy, openingHours, gallery, updatedAt
        case imageName, remoteImage, imageSourceURL, imageCredit
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decodeIfPresent(String.self, forKey: .id) ?? UUID().uuidString
        title = try values.decode(String.self, forKey: .title)
        note = try values.decodeIfPresent(String.self, forKey: .note) ?? ""
        sourceURL = try values.decodeIfPresent(String.self, forKey: .sourceURL) ?? ""
        category = try values.decodeIfPresent(String.self, forKey: .category) ?? "Idee"
        author = try values.decodeIfPresent(String.self, forKey: .author) ?? "Wir"
        address = try values.decodeIfPresent(String.self, forKey: .address) ?? ""
        lat = try values.decodeIfPresent(Double.self, forKey: .lat)
        lng = try values.decodeIfPresent(Double.self, forKey: .lng)
        franked = try values.decodeIfPresent(Bool.self, forKey: .franked) ?? false
        deferred = try values.decodeIfPresent(Bool.self, forKey: .deferred) ?? false
        deleted = try values.decodeIfPresent(Bool.self, forKey: .deleted) ?? false
        visited = try values.decodeIfPresent(Bool.self, forKey: .visited) ?? false
        automaticPhotoSuppressed = try values.decodeIfPresent(Bool.self, forKey: .automaticPhotoSuppressed) ?? false
        plannedDate = try values.decodeIfPresent(TripDay.self, forKey: .plannedDate)
        planningSchemaVersion = try values.decodeIfPresent(Int.self, forKey: .planningSchemaVersion)
        planningUpdatedAt = try values.decodeIfPresent(Date.self, forKey: .planningUpdatedAt)
        day = try values.decodeIfPresent(Int.self, forKey: .day)
        selectedGooglePlace = try values.decodeIfPresent(PreservedJSON.self, forKey: .selectedGooglePlace)
        dayOrder = try values.decodeIfPresent(Int.self, forKey: .dayOrder)
        approvals = try values.decodeIfPresent([String].self, forKey: .approvals) ?? []
        passedBy = try values.decodeIfPresent([String].self, forKey: .passedBy) ?? []
        openingHours = try values.decodeIfPresent(String.self, forKey: .openingHours)
        gallery = try values.decodeIfPresent([ExternalPlaceImage].self, forKey: .gallery)
        updatedAt = try values.decodeIfPresent(Date.self, forKey: .updatedAt) ?? Date()
        if let current = try values.decodeIfPresent(PlaceImageAsset.self, forKey: .image) {
            image = current
        } else if let remote = try values.decodeIfPresent(String.self, forKey: .remoteImage) {
            image = .external(ExternalPlaceImage(
                imageURL: remote,
                sourceURL: try values.decodeIfPresent(String.self, forKey: .imageSourceURL) ?? sourceURL,
                credit: try values.decodeIfPresent(String.self, forKey: .imageCredit) ?? "Quelle",
                provider: .legacy
            ))
        } else if let name = try values.decodeIfPresent(String.self, forKey: .imageName), !name.isEmpty {
            image = .bundled(name: name)
        }
    }

    func encode(to encoder: Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(id, forKey: .id); try values.encode(title, forKey: .title); try values.encode(note, forKey: .note)
        try values.encode(sourceURL, forKey: .sourceURL); try values.encode(category, forKey: .category); try values.encode(author, forKey: .author)
        try values.encodeIfPresent(image, forKey: .image); try values.encode(address, forKey: .address); try values.encodeIfPresent(lat, forKey: .lat)
        try values.encodeIfPresent(lng, forKey: .lng); try values.encode(franked, forKey: .franked); try values.encode(deferred, forKey: .deferred)
        try values.encode(deleted, forKey: .deleted); try values.encode(visited, forKey: .visited)
        try values.encode(automaticPhotoSuppressed, forKey: .automaticPhotoSuppressed)
        try values.encodeIfPresent(plannedDate, forKey: .plannedDate); try values.encodeIfPresent(planningSchemaVersion, forKey: .planningSchemaVersion)
        try values.encodeIfPresent(planningUpdatedAt, forKey: .planningUpdatedAt)
        try values.encodeIfPresent(day, forKey: .day); try values.encodeIfPresent(selectedGooglePlace, forKey: .selectedGooglePlace)
        try values.encodeIfPresent(dayOrder, forKey: .dayOrder); try values.encode(approvals, forKey: .approvals); try values.encode(passedBy, forKey: .passedBy)
        try values.encodeIfPresent(openingHours, forKey: .openingHours); try values.encodeIfPresent(gallery, forKey: .gallery)
        try values.encode(updatedAt, forKey: .updatedAt)
    }

    static let examples: [Place] = [
        Place(id: "example-letna", title: "Letná Park", note: "Park mit Blick über die Moldau.", category: "Aussicht", image: .bundled(name: "imgPhotoLetna"), lat: 50.0966, lng: 14.4165, updatedAt: .distantPast),
        Place(id: "example-oldtown", title: "Altstädter Ring", note: "Route durch die Altstadt planen.", category: "Sehenswert", image: .bundled(name: "imgPhotoOldTown"), lat: 50.0875, lng: 14.4213, updatedAt: .distantPast),
        Place(id: "example-cafe", title: "Café auswählen", note: "Café oder Restaurant als Idee ergänzen.", category: "Essen & Trinken", image: .bundled(name: "imgThumbCafe"), updatedAt: .distantPast),
        Place(id: "prague-genesis-second-hand", title: "Genesis Second Hand", note: "Second-Hand-Laden; genaue Filiale noch auswählen.", sourceURL: "https://www.glamourcabaret.cz/m/nejlepsi-prazske-second-handy-obchody-s-vintage-recyklovanou-modou", category: "Shopping", updatedAt: .distantPast),
        Place(id: "prague-3some-vintage", title: "3SOME Vintage", note: "Vintage-Shop; genaue Adresse vor dem Besuch prüfen.", sourceURL: "https://www.glamourcabaret.cz/m/nejlepsi-prazske-second-handy-obchody-s-vintage-recyklovanou-modou", category: "Shopping", updatedAt: .distantPast),
        Place(id: "prague-old-czech-chimney-cake", title: "Old Czech Chimney Cake · Karlova 25", note: "Trdelník / Chimney Cake.", sourceURL: "https://www.oldczechchimney.com/", category: "Essen & Trinken", address: "Karlova 145/25, 110 00 Praha 1", updatedAt: .distantPast),
        Place(id: "prague-our-lady-victorious", title: "Church of Our Lady Victorious", note: "Kirche mit dem Prager Jesulein (Infant Jesus of Prague).", sourceURL: "https://prague.eu/en/objevujte/church-of-our-lady-victorious-church-of-the-infant-jesus-kostel-panny-marie-vitezne/", category: "Sehenswert", address: "Karmelitská 9, 118 00 Praha 1", updatedAt: .distantPast),
        Place(id: "prague-st-nicholas-old-town", title: "St Nicholas Church · Old Town", note: "Nikolauskirche am Altstädter Ring.", sourceURL: "https://prague.eu/en/objevujte/st-nicholas-church-kostel-sv-mikulase/", category: "Sehenswert", address: "Staroměstské náměstí, 110 00 Praha 1", updatedAt: .distantPast),
        Place(id: "prague-orthodox-cathedral-cyril-methodius", title: "Orthodox Cathedral of Saints Cyril and Methodius", note: "Orthodoxe Kathedrale und Gedenkstätte der Heydrich-Attentäter.", sourceURL: "https://prague.eu/en/spiritual-prague/pilgrimage-routes/cyril-and-methodius-route/", category: "Sehenswert", address: "Resslova 9a, 120 00 Praha 2", updatedAt: .distantPast),
        Place(id: "prague-venice-cruise", title: "Prague Venice · Čertovka", note: "Bootsfahrt durch die Prager Kanäle und Čertovka (Little Venice).", sourceURL: "https://www.prague-venice.cz/en/detail", category: "Idee", address: "Křižovnické náměstí, 110 00 Praha 1", updatedAt: .distantPast),
        Place(id: "prague-planetum-program", title: "Planetarium Prag", note: "Planetarium mit modernisiertem LED-Dome.", sourceURL: "https://prague.eu/de/objevujte/planetarium-prag-planetarium-praha/", category: "Idee", address: "Královská obora 233, 170 21 Praha 7", updatedAt: .distantPast),
        Place(id: "prague-alchemiae", title: "Speculum Alchemiae", note: "Alchemie-Museum in der Prager Altstadt.", sourceURL: "http://alchemiae.cz/cs", category: "Sehenswert", updatedAt: .distantPast),
        Place(id: "prague-ghost-legends-tour", title: "Geister- und Legenden-Tour", note: "Atmosphärischer Abendspaziergang; Treffpunkt Kožná 500/6 in der Altstadt.", sourceURL: "https://spectrumtours.cz/de/tours/ghost-and-legends-tour", category: "Idee", address: "Kožná 500/6, 110 00 Praha 1", updatedAt: .distantPast),
        Place(id: "prague-premyslids-exhibition", title: "Die Přemysliden · Nationalmuseum", note: "Sonderausstellung vom 24. April bis 15. Oktober 2026.", sourceURL: "https://www.nm.cz/en/program/exhibitions/the-premyslids-a-ruling-dynasty-and-its-age", category: "Idee", address: "Václavské náměstí 68, 110 00 Praha 1", updatedAt: .distantPast),
        Place(id: "prague-alchemists-magicians-museum", title: "Alchemisten- und Magiermuseum", note: "Museum nahe der Prager Burg im Haus, in dem Alchemist Edward Kelley lebte.", sourceURL: "https://prague.eu/de/objevujte/alchymisten-und-magier-museum-des-alten-prags-muzeum-alchymistu-a-magu-stare-prahy/", category: "Idee", address: "Jánský vršek 8, 118 00 Praha 1", updatedAt: .distantPast),
        Place(id: "prague-franz-kafka-museum", title: "Franz Kafka Museum", note: "Ausstellung zu Leben und Werk Franz Kafkas in der Herget-Ziegelei.", sourceURL: "https://kafkamuseum.cz/de", category: "Idee", address: "Cihelná 2b, 118 00 Praha 1", updatedAt: .distantPast),
        suggestion("knedelin", "Knedlín", category: "Essen & Trinken"),
        suggestion("koncept-bar", "Koncept Bar", category: "Essen & Trinken", note: "Matcha"),
        suggestion("pasta-fresca", "Pasta Fresca", category: "Essen & Trinken"),
        suggestion("jun-matcha", "Jun Matcha", category: "Essen & Trinken", note: "Matcha"),
        suggestion("na-prikope", "Na Příkopě", category: "Shopping", note: "Einkaufsstraße"),
        suggestion("kolacherie", "Sweet Treat at Kolacherie", category: "Essen & Trinken"),
        suggestion("prague-castle", "Prague Castle", category: "Sehenswert"),
        suggestion("golden-lane", "Golden Lane", category: "Sehenswert"),
        suggestion("charles-bridge-sunset", "Charles Bridge · Sunset", category: "Aussicht", note: "Sonnenuntergang an der Karlsbrücke"),
        suggestion("pho-bar", "Pho Bar", category: "Essen & Trinken"),
        suggestion("void-cafe", "Void Cafe", category: "Essen & Trinken"),
        suggestion("bistro-monk", "Bistro Monk", category: "Essen & Trinken"),
        suggestion("coffee-cube", "Coffee Cube", category: "Essen & Trinken"),
        suggestion("coffee-room", "Coffee Room", category: "Essen & Trinken"),
        suggestion("golden-egg", "Golden Egg", category: "Essen & Trinken"),
        suggestion("v-zahrade", "V Zahradě Restaurant", category: "Essen & Trinken"),
        Place(id: "prague-staromestske-namesti-cafe", title: "Café · Staroměstské náměstí 4/1", note: "Café an der angegebenen Adresse.", sourceURL: "https://www.google.com/maps/search/?api=1&query=Starom%C4%9Bstsk%C3%A9+n%C3%A1m%C4%9Bst%C3%AD+4%2F1+Prague", category: "Essen & Trinken", address: "Staroměstské náměstí 4/1, 110 00 Praha 1", updatedAt: .distantPast),
        suggestion("national-museum", "National Museum", category: "Sehenswert"),
        suggestion("state-opera", "State Opera", category: "Sehenswert"),
        suggestion("u-mateje", "U Matěje", category: "Essen & Trinken"),
        suggestion("historic-tram-42", "Historic Tram Line 42", category: "Idee", note: "Sightseeing mit der historischen Straßenbahn"),
        suggestion("municipal-library", "Municipal Library of Prague", category: "Sehenswert"),
        suggestion("anezsky-klaster", "Anežský klášter", category: "Sehenswert"),
        suggestion("jan-hus-memorial", "Jan Hus Memorial", category: "Sehenswert"),
        suggestion("astronomical-clock", "Prague Astronomical Clock", category: "Sehenswert"),
        suggestion("our-lady-before-tyn", "Church of Our Lady before Týn", category: "Sehenswert"),
        suggestion("head-of-franz-kafka", "Head of Franz Kafka", category: "Sehenswert"),
        suggestion("sigmund-freud-sculpture", "Man Hanging Out · Sigmund Freud Sculpture", category: "Sehenswert"),
        suggestion("havels-market", "Havels Market", category: "Shopping"),
        suggestion("cafe-letka", "Café Letka", category: "Essen & Trinken"),
        suggestion("natureza-vegetarian-house", "Natureza Vegetarian House", category: "Essen & Trinken"),
        suggestion("bokovka", "Bokovka Bar", category: "Essen & Trinken"),
        suggestion("etapa", "Etapa", category: "Essen & Trinken"),
        suggestion("ema-espresso", "Ema Espresso", category: "Essen & Trinken"),
        suggestion("bjukitchen", "Bjukitchen", category: "Essen & Trinken"),
        suggestion("baracnicka-rychta", "Baráčnická rychta", category: "Essen & Trinken"),
        suggestion("di-tutti", "di tutti", category: "Essen & Trinken"),
        suggestion("cafe-savoy", "Café Savoy", category: "Essen & Trinken"),
        suggestion("st-vitus-cathedral", "St Vitus Cathedral", category: "Sehenswert"),
        suggestion("lennon-wall", "Lennon Wall", category: "Sehenswert"),
        suggestion("eska", "Eska", category: "Essen & Trinken"),
        suggestion("riegrovy-sady", "Riegrovy Sady", category: "Aussicht"),
        suggestion("petrin-hill", "Petřín Hill", category: "Aussicht"),
        suggestion("petrin-tower", "Petřín Tower", category: "Aussicht"),
        suggestion("strahov-library", "Strahov Monastery Library", category: "Sehenswert"),
        suggestion("the-vintage-prague", "The Vintage Prague", category: "Shopping"),
        suggestion("vintage-therapy", "Vintage Therapy", category: "Shopping"),
        suggestion("almo-vintage", "Almo Vintage", category: "Shopping"),
        suggestion("old-town-hall-tower", "Old Town Hall Tower", category: "Aussicht"),
        suggestion("jazz-republic", "Jazz Republic", category: "Essen & Trinken"),
        suggestion("waldstein-gardens", "Waldstein Gardens · Valdštejnská zahrada", category: "Sehenswert"),
        suggestion("strelecky-island", "Střelecký Island", category: "Sehenswert"),
        suggestion("pilsner-urquell-experience", "Pilsner Urquell Experience", category: "Sehenswert"),
        suggestion("st-wenceslas-vineyard", "St Wenceslas Vineyard", category: "Aussicht"),
        suggestion("mala-strana", "Malá Strana", category: "Sehenswert"),
        suggestion("havlickovy-sady-grebovka", "Havlíčkovy Sady · Grébovka", category: "Aussicht"),
        suggestion("vysehrad-citadel", "Vyšehrad Citadel", category: "Sehenswert"),
        suggestion("naplavka", "Náplavka", category: "Sehenswert"),
        suggestion("josefov", "Josefov", category: "Sehenswert"),
        suggestion("kampa-island", "Kampa Island", category: "Sehenswert"),
        suggestion("dancing-house", "Dancing House", category: "Sehenswert"),
        suggestion("stare-mesto", "Staré Město", category: "Sehenswert"),
        suggestion("karlstejn-castle", "Karlštejn Castle", category: "Sehenswert", note: "Tagesausflug ab Prag", query: "Karlštejn Castle, Czechia"),
        suggestion("kutna-hora", "Kutná Hora", category: "Sehenswert", note: "Tagesausflug ab Prag", query: "Kutná Hora, Czechia"),
        suggestion("sedlec-ossuary", "Sedlec Ossuary", category: "Sehenswert", note: "Beinhaus in Sedlec bei Kutná Hora", query: "Sedlec Ossuary, Kutná Hora, Czechia")
    ]

    private static func suggestion(_ id: String, _ title: String, category: String, note: String = "", query: String? = nil) -> Place {
        let searchTerm = query ?? "\(title) Prague"
        let encodedQuery = searchTerm.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? searchTerm
        return Place(
            id: "prague-\(id)",
            title: title,
            note: note,
            sourceURL: "https://www.google.com/maps/search/?api=1&query=\(encodedQuery)",
            category: category,
            updatedAt: .distantPast
        )
    }
}

struct TripInfo: Codable, Equatable {
    // Reisekalender (Planungsschema 2). Optional, damit ältere Daten weiter geladen werden.
    var title: String? = nil
    var destination: String? = nil
    var startDate: TripDay? = nil
    var endDate: TripDay? = nil
    var timeZoneIdentifier: String? = nil
    var planningSchemaVersion: Int? = nil
    var hotel = ""
    var outbound = ""
    var arrival = ""
    var route = ""
    var flightNumber = ""
    var notes = ""
    var updatedAt = Date.distantPast
    // Aus Reiseunterlagen gelesen. Optional, damit ältere Daten weiter geladen werden.
    var flights: [FlightLeg]?
    var hotelDetails: HotelDetails?
    var bookingNumber: String?
    var travelers: [String]?
    /// Optional ledger fields keep older album JSON files decodable.
    var expenses: [TravelExpense]?
    var settlements: [TravelSettlement]?

    private enum CodingKeys: String, CodingKey {
        case title, destination, startDate, endDate, timeZoneIdentifier, planningSchemaVersion
        case hotel, outbound, arrival, route, flightNumber, notes, updatedAt, flights, hotelDetails, bookingNumber, travelers
        case expenses, settlements
    }

    init() {}

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        title = try values.decodeIfPresent(String.self, forKey: .title)
        destination = try values.decodeIfPresent(String.self, forKey: .destination)
        startDate = try values.decodeIfPresent(TripDay.self, forKey: .startDate)
        endDate = try values.decodeIfPresent(TripDay.self, forKey: .endDate)
        timeZoneIdentifier = try values.decodeIfPresent(String.self, forKey: .timeZoneIdentifier)
        planningSchemaVersion = try values.decodeIfPresent(Int.self, forKey: .planningSchemaVersion)
        hotel = try values.decodeIfPresent(String.self, forKey: .hotel) ?? ""
        outbound = try values.decodeIfPresent(String.self, forKey: .outbound) ?? ""
        arrival = try values.decodeIfPresent(String.self, forKey: .arrival) ?? ""
        route = try values.decodeIfPresent(String.self, forKey: .route) ?? ""
        flightNumber = try values.decodeIfPresent(String.self, forKey: .flightNumber) ?? ""
        notes = try values.decodeIfPresent(String.self, forKey: .notes) ?? ""
        updatedAt = try values.decodeIfPresent(Date.self, forKey: .updatedAt) ?? .distantPast
        flights = try values.decodeIfPresent([FlightLeg].self, forKey: .flights)
        hotelDetails = try values.decodeIfPresent(HotelDetails.self, forKey: .hotelDetails)
        bookingNumber = try values.decodeIfPresent(String.self, forKey: .bookingNumber)
        travelers = try values.decodeIfPresent([String].self, forKey: .travelers)
        expenses = try values.decodeIfPresent([TravelExpense].self, forKey: .expenses)
        settlements = try values.decodeIfPresent([TravelSettlement].self, forKey: .settlements)
    }

    /// Die ursprüngliche Prag-Reise, auf die alte Tageszahlen 4…9 verweisen.
    static let legacyPragueStart = TripDay(rawValue: "2026-10-04")!
    static let legacyPragueEnd = TripDay(rawValue: "2026-10-09")!

    static func legacyPrague() -> TripInfo {
        var trip = TripInfo()
        trip.title = "Prag"
        trip.destination = "Prag"
        trip.startDate = legacyPragueStart
        trip.endDate = legacyPragueEnd
        trip.timeZoneIdentifier = "Europe/Prague"
        trip.planningSchemaVersion = 2
        return trip
    }
}

/// Felder, die beim Zusammenführen gemeinsam gelten, etwa Beginn und Ende einer Reise.
struct MergeGroup<Root> {
    private let checks: [(Root, Root) -> Bool]
    private let copies: [(Root, inout Root) -> Void]

    init<each Value: Equatable>(_ path: repeat WritableKeyPath<Root, each Value>) {
        var checks: [(Root, Root) -> Bool] = [], copies: [(Root, inout Root) -> Void] = []
        func add<V: Equatable>(_ path: WritableKeyPath<Root, V>) {
            checks.append { $0[keyPath: path] == $1[keyPath: path] }
            copies.append { $1[keyPath: path] = $0[keyPath: path] }
        }
        repeat add(each path)
        self.checks = checks
        self.copies = copies
    }

    func isSame(_ a: Root, _ b: Root) -> Bool { checks.allSatisfy { $0(a, b) } }
    func copy(from source: Root, to target: inout Root) { for copy in copies { copy(source, &target) } }

    /// Drei-Wege-Vergleich gegen den letzten gemeinsamen Stand: Wer als Einziger geändert hat, gewinnt.
    /// Haben beide dasselbe Feld geändert, bleibt, was schon in `result` steht.
    func resolve(local: Root, remote: Root, base: Root, into result: inout Root) {
        if isSame(local, base) { copy(from: remote, to: &result) }
        else if isSame(remote, base) { copy(from: local, to: &result) }
    }
}

extension TripInfo {
    /// Alles außer Ausgaben, Ausgleich und Mitreisenden; die werden einzeln vereint.
    static let mergeGroups: [MergeGroup<TripInfo>] = [
        .init(\.title), .init(\.destination, \.timeZoneIdentifier), .init(\.startDate, \.endDate),
        .init(\.hotel, \.hotelDetails), .init(\.flights, \.outbound, \.arrival, \.route, \.flightNumber),
        .init(\.bookingNumber), .init(\.notes)
    ]

    /// Trägt die Unterkunft so ein, dass Karte, Übersicht und Unterlagen dasselbe zeigen.
    mutating func setHotel(name: String, address: String) {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let address = address.trimmingCharacters(in: .whitespacesAndNewlines)
        hotel = name
        guard !name.isEmpty || !address.isEmpty else { hotelDetails = nil; return }
        guard hotelDetails != nil || !address.isEmpty else { return }
        var details = hotelDetails ?? HotelDetails()
        details.name = name.isEmpty ? nil : name
        details.address = address.isEmpty ? nil : address
        hotelDetails = details
    }

    /// Tage, um die sich eine gleich lange Reise verschoben hat. Nil, wenn sich mehr als der Beginn geändert hat.
    func shift(from previous: TripInfo) -> Int? {
        guard let oldStart = previous.startDate, let oldEnd = previous.endDate, let start = startDate, let end = endDate,
              start != oldStart, let days = oldStart.days(until: start), oldEnd.days(until: end) == days else { return nil }
        return days
    }

    /// Stand eines Formulars, übertragen auf die inzwischen gespeicherte Reise. Nur im Formular geänderte Felder gewinnen.
    func applyingChanges(since baseline: TripInfo, to current: TripInfo) -> TripInfo {
        var result = current
        for group in Self.mergeGroups where !group.isSame(self, baseline) { group.copy(from: self, to: &result) }
        return result
    }
}

extension Place {
    /// Alles außer Stimmen und Planung, die eigene Regeln haben.
    static let mergeGroups: [MergeGroup<Place>] = [
        .init(\.title), .init(\.note), .init(\.sourceURL), .init(\.category), .init(\.author),
        // Titel und Fundort dürfen einzeln wechseln, Adresse und Koordinate nur zusammen.
        .init(\.address, \.lat, \.lng), .init(\.image, \.gallery), .init(\.automaticPhotoSuppressed),
        .init(\.openingHours), .init(\.selectedGooglePlace), .init(\.deleted), .init(\.visited), .init(\.deferred)
    ]
}

/// Beliebiger JSON-Wert, der nur gelesen und unverändert wieder geschrieben wird.
enum PreservedJSON: Codable, Equatable {
    case null
    case bool(Bool)
    case number(Double)
    case string(String)
    case array([PreservedJSON])
    case object([String: PreservedJSON])

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() { self = .null }
        else if let value = try? container.decode(Bool.self) { self = .bool(value) }
        else if let value = try? container.decode(Double.self) { self = .number(value) }
        else if let value = try? container.decode(String.self) { self = .string(value) }
        else if let value = try? container.decode([PreservedJSON].self) { self = .array(value) }
        else { self = .object(try container.decode([String: PreservedJSON].self)) }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .null: try container.encodeNil()
        case .bool(let value): try container.encode(value)
        case .number(let value): try container.encode(value)
        case .string(let value): try container.encode(value)
        case .array(let value): try container.encode(value)
        case .object(let value): try container.encode(value)
        }
    }
}

struct FlightLeg: Codable, Equatable, Identifiable {
    enum Direction: String, Codable { case outbound, inbound }
    var direction: Direction
    var number: String
    var airline: String?
    var from: String
    var to: String
    /// Datum als „04.10.2026“.
    var date: String
    var departure: String
    var arrival: String
    /// Spätestens am Flughafen sein.
    var arriveBy: String?
    var bookingCode: String?
    var id: String { direction.rawValue + number }
    var route: String { "\(from) → \(to)" }
}

struct HotelDetails: Codable, Equatable {
    var name: String?
    var address: String?
    var checkIn: String?
    var checkOut: String?
    var included: [String] = []
}

struct TravelDocument: Codable, Identifiable {
    var id = UUID().uuidString
    var name: String
    var filename: String
    var extractedText: String
    var updatedAt = Date()

    /// Der Name aus dem Abgleich wird zum Dateipfad im Reiseordner, deshalb nur ein einzelner PDF-Name.
    static func isSafeFilename(_ name: String) -> Bool {
        name.lowercased().hasSuffix(".pdf") && !name.hasPrefix(".") && name.rangeOfCharacter(from: pathSeparatorsAndControls) == nil
    }
}

struct CollaborationState: Codable, Equatable {
    var tripID: UUID
    var inviteToken: String?
    var requiresInvitation: Bool?
}

struct AlbumData: Codable {
    var albumID = UUID().uuidString
    /// 2 = Orte planen mit `plannedDate`; nil = alte Tageszahlen, einmalig zu migrieren.
    var schemaVersion: Int? = nil
    var places: [Place] = []
    var trip = TripInfo()
    var documents: [TravelDocument] = []
    var dirty: Set<String> = []
    var collaboration: CollaborationState?
    var collectionEntries: [CollectionEntry] = []
    var collectionSync: [String: CollectionSyncMetadata] = [:]
    var tripMemories: [TripMemoryPhoto] = []
    var tripMemorySync: [String: TripMemorySyncMetadata] = [:]
    /// Frühere eigene Namen in dieser Reise. Nur lokal: Stimmen unter diesen Namen gehören weiter zu diesem iPhone.
    var formerNames: [String] = []

    private enum CodingKeys: String, CodingKey {
        case albumID, schemaVersion, places, trip, documents, dirty, collaboration, collectionEntries, collectionSync, tripMemories, tripMemorySync, formerNames
    }

    /// Trennt die Kopie von der Gruppe: Alles bleibt, gehört ab jetzt aber nur noch zu dieser Reise und kann neu
    /// geteilt werden. `hasFile` bekommt Pfade im Reiseordner; was nie geladen wurde, kann niemand weitergeben.
    mutating func continueAsOwnTrip(hasFile: (String) -> Bool) {
        collaboration = nil
        places.removeAll(where: \.deleted)
        for index in places.indices {
            guard case .uploaded(var image) = places[index].image else { continue }
            image.storagePath = nil
            places[index].image = .uploaded(image)
        }
        documents.removeAll { !hasFile($0.filename) }
        collectionEntries.removeAll(where: \.deleted)
        collectionSync = Dictionary(uniqueKeysWithValues: collectionEntries.map {
            ($0.id, CollectionSyncMetadata(serverVersion: nil, mutationToken: UUID().uuidString, lastErrorCode: nil))
        })
        tripMemories.removeAll { $0.deleted || !hasFile("trip-memories/" + $0.filename) || !hasFile("trip-memories/" + $0.thumbnailFilename) }
        for index in tripMemories.indices {
            tripMemories[index].authorID = ""
            tripMemories[index].storagePath = nil
        }
        tripMemorySync = Dictionary(uniqueKeysWithValues: tripMemories.map {
            ($0.id, TripMemorySyncMetadata(serverVersion: nil, mutationToken: UUID().uuidString))
        })
        dirty = everythingDirty
    }

    /// Merker für alles, was beim Teilen auf den Server gehört.
    var everythingDirty: Set<String> {
        Set(places.map(\.id)).union(documents.map { "doc-" + $0.id })
            .union(collectionEntries.map { "collection:" + $0.id })
            .union(tripMemories.map { "photo-" + $0.id }).union(["trip"])
    }

    init() {}

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        albumID = try values.decodeIfPresent(String.self, forKey: .albumID) ?? UUID().uuidString
        schemaVersion = try values.decodeIfPresent(Int.self, forKey: .schemaVersion)
        places = try values.decodeIfPresent([Place].self, forKey: .places) ?? []
        trip = try values.decodeIfPresent(TripInfo.self, forKey: .trip) ?? TripInfo()
        documents = try values.decodeIfPresent([TravelDocument].self, forKey: .documents) ?? []
        dirty = try values.decodeIfPresent(Set<String>.self, forKey: .dirty) ?? []
        collaboration = try values.decodeIfPresent(CollaborationState.self, forKey: .collaboration)
        collectionEntries = try values.decodeIfPresent([CollectionEntry].self, forKey: .collectionEntries) ?? []
        collectionSync = try values.decodeIfPresent([String: CollectionSyncMetadata].self, forKey: .collectionSync) ?? [:]
        tripMemories = try values.decodeIfPresent([TripMemoryPhoto].self, forKey: .tripMemories) ?? []
        tripMemorySync = try values.decodeIfPresent([String: TripMemorySyncMetadata].self, forKey: .tripMemorySync) ?? [:]
        formerNames = try values.decodeIfPresent([String].self, forKey: .formerNames) ?? []
    }

    /// Trägt den eigenen Namen in die Reise ein, sonst sehen die anderen nicht, wer dabei ist.
    /// Der Zeitstempel rückt nur minimal vor, damit eine gleichzeitige Änderung an Titel oder Daten gewinnt.
    /// Geht der Eintrag dabei verloren, holt ihn der nächste Abgleich nach.
    /// Nimmt eine entfernte Person aus „Dabei“. Ihre Beiträge, Stimmen und Ausgaben bleiben.
    mutating func forgetTraveler(_ person: String) {
        let kept = (trip.travelers ?? []).filter { !TravelLedger.isSamePerson($0, person) }
        guard kept != trip.travelers ?? [] else { return }
        trip.travelers = kept
        trip.updatedAt = trip.updatedAt.addingTimeInterval(0.01)
        dirty.insert("trip")
    }

    @discardableResult mutating func registerTraveler(_ me: String) -> Bool {
        let name = me.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, name != "Ich" else { return false }
        var names = trip.travelers ?? []
        guard !names.contains(where: { TravelLedger.isSamePerson($0, name) }) else { return false }
        // Hat eine ältere Fassung der Reise die Umbenennung überschrieben, verschwindet der frühere Name wieder.
        names.removeAll { formerNames.contains($0) }
        trip.travelers = names + [name]
        trip.updatedAt = trip.updatedAt.addingTimeInterval(0.01)
        dirty.insert("trip")
        return true
    }

    /// Schreibt den eigenen Namen in Stimmen, Ideen und Ausgaben um. Ohne das zählt eine umbenannte Person doppelt.
    /// Heißt schon jemand anderes in der Reise so, bleibt alles stehen, damit keine fremden Einträge verschmelzen.
    @discardableResult mutating func renameParticipant(from old: String, to new: String, now: Date = Date()) -> Bool {
        guard !old.isEmpty, !new.isEmpty, old != new else { return false }
        let ledger = (trip.expenses ?? []).flatMap { [$0.payer] + $0.participants }
            + (trip.settlements ?? []).flatMap { [$0.from, $0.to] }
        let used = Set(places.flatMap { $0.approvals + $0.passedBy + [$0.author] } + ledger + (trip.travelers ?? []))
        guard used.contains(old), !used.contains(new) else { return false }
        func renamed(_ name: String) -> String { name == old ? new : name }

        for index in places.indices {
            let place = places[index]
            guard place.author == old || place.approvals.contains(old) || place.passedBy.contains(old) else { continue }
            places[index].author = renamed(place.author)
            places[index].approvals = place.approvals.map(renamed)
            places[index].passedBy = place.passedBy.map(renamed)
            places[index].updatedAt = max(now, place.updatedAt.addingTimeInterval(0.001))
            dirty.insert(place.id)
        }
        if ledger.contains(old) || trip.travelers?.contains(old) == true {
            trip.travelers = trip.travelers?.map(renamed)
            trip.expenses = trip.expenses?.map { expense in
                guard expense.payer == old || expense.participants.contains(old) else { return expense }
                var changed = expense
                changed.payer = renamed(expense.payer)
                changed.participants = expense.participants.map(renamed)
                changed.updatedAt = max(now, expense.updatedAt.addingTimeInterval(0.001))
                if expense.deletedAt != nil { changed.deletedAt = changed.updatedAt }
                return changed
            }
            trip.settlements = trip.settlements?.map { settlement in
                guard settlement.from == old || settlement.to == old else { return settlement }
                var changed = settlement
                changed.from = renamed(settlement.from)
                changed.to = renamed(settlement.to)
                changed.updatedAt = max(now, settlement.updatedAt.addingTimeInterval(0.001))
                return changed
            }
            trip.updatedAt = max(now, trip.updatedAt)
            dirty.insert("trip")
        }
        formerNames.removeAll { $0 == new }
        if !formerNames.contains(old) { formerNames.append(old) }
        return true
    }
}

enum AlbumMerge {
    /// Wem die lokalen Stimmen gehören. Der Server kennt zu jedem Ort nur Namenslisten; ohne diese Angabe
    /// lässt sich ein geändertes oder zurückgenommenes Ja nicht von einem fehlenden unterscheiden.
    enum VoteRule {
        /// Beide Listen vereinen, wenn keine Seite Vorrang hat.
        case union
        /// Hier steht nichts Eigenes aus: Der Serverstand gilt.
        case remote
        /// Hier steht noch eine Änderung aus: Die eigenen Stimmen gelten lokal, alle anderen kommen vom Server.
        case mine(Set<String>)
    }

    /// `base` ist der Stand, den beide Seiten zuletzt gemeinsam hatten. Mit ihm überleben Änderungen an
    /// verschiedenen Feldern, ohne ihn gilt die jüngere Fassung im Ganzen.
    static func place(local: Place?, remote: Place, base: Place? = nil, votes: VoteRule = .union) -> Place {
        guard let local else { return remote }
        var merged = remote.updatedAt > local.updatedAt ? remote : local
        if let base {
            for group in Place.mergeGroups { group.resolve(local: local, remote: remote, base: base, into: &merged) }
        }
        // Votes are independent of plan state; preserve both devices' decisions.
        switch votes {
        case .union:
            merged.approvals = union(local.approvals, remote.approvals)
            merged.passedBy = union(local.passedBy, remote.passedBy)
        case .remote:
            merged.approvals = remote.approvals
            merged.passedBy = remote.passedBy
        case .mine(let names):
            let decidedRemotely = Set(remote.approvals + remote.passedBy).subtracting(names)
            func combined(_ own: [String], _ other: [String]) -> [String] {
                union(own.filter { !decidedRemotely.contains($0) }, other.filter { !names.contains($0) })
            }
            merged.approvals = combined(local.approvals, remote.approvals)
            merged.passedBy = combined(local.passedBy, remote.passedBy)
        }

        // Plan fields form one group. A stamped edit wins over an unstamped
        // legacy row; two legacy rows retain the previous updatedAt last-writer rule.
        let localPlanWins: Bool
        switch (local.planningUpdatedAt, remote.planningUpdatedAt) {
        case let (left?, right?): localPlanWins = left > right
        case (_?, nil): localPlanWins = true
        case (nil, _?): localPlanWins = false
        case (nil, nil): localPlanWins = local.updatedAt >= remote.updatedAt
        }
        let plan = localPlanWins ? local : remote
        merged.franked = plan.franked
        merged.plannedDate = plan.plannedDate
        merged.day = plan.day
        merged.dayOrder = plan.dayOrder
        merged.planningSchemaVersion = plan.planningSchemaVersion
        merged.planningUpdatedAt = plan.planningUpdatedAt
        if base != nil, merged != remote, merged.updatedAt == remote.updatedAt {
            merged.updatedAt = remote.updatedAt.addingTimeInterval(0.001)
        }
        return merged
    }

    private static func union(_ a: [String], _ b: [String]) -> [String] {
        var seen = Set<String>()
        return (a + b).filter { seen.insert($0).inserted }
    }

    static func trip(local: TripInfo, remote: TripInfo, base: TripInfo? = nil) -> TripInfo {
        // A newly shared trip and the empty join placeholder can both have no edit timestamp.
        var placeholder = TripInfo()
        placeholder.planningSchemaVersion = local.planningSchemaVersion
        let takeRemote = remote.updatedAt > local.updatedAt || (remote.updatedAt == local.updatedAt && local == placeholder)
        var merged = takeRemote ? remote : local
        if let base {
            for group in TripInfo.mergeGroups { group.resolve(local: local, remote: remote, base: base, into: &merged) }
            let before = base.travelers ?? [], mine = local.travelers ?? [], others = remote.travelers ?? []
            let gone = Set(before).subtracting(mine)
            let travelers = others.filter { !gone.contains($0) } + mine.filter { !before.contains($0) && !others.contains($0) }
            merged.travelers = travelers.isEmpty && remote.travelers == nil ? nil : travelers
        }
        // Expenses and settlements are independent entries. Union them even when
        // another trip field was changed more recently on one device.
        merged.expenses = ledgerUnion(local.expenses, remote.expenses)
        merged.settlements = ledgerUnion(local.settlements, remote.settlements)
        // Treten zwei gleichzeitig bei, tragen beide Fassungen denselben Zeitstempel. Keiner darf den anderen verdrängen.
        if base == nil, !takeRemote, remote.updatedAt == local.updatedAt, let others = remote.travelers {
            merged.travelers = others + (local.travelers ?? []).filter { !others.contains($0) }
        }
        merged.updatedAt = max(local.updatedAt, remote.updatedAt)
        if base != nil, merged != remote, merged.updatedAt == remote.updatedAt {
            // Die zusammengeführte Fassung ist neuer als beide, sonst übernähme sie niemand.
            merged.updatedAt = remote.updatedAt.addingTimeInterval(0.001)
        }
        return merged
    }

    private static func ledgerUnion(_ local: [TravelExpense]?, _ remote: [TravelExpense]?) -> [TravelExpense]? {
        let all = (local ?? []) + (remote ?? [])
        guard !all.isEmpty else { return nil }
        var byID: [String: TravelExpense] = [:]
        for entry in all {
            guard let current = byID[entry.id] else { byID[entry.id] = entry; continue }
            if entry.updatedAt > current.updatedAt
                || (entry.updatedAt == current.updatedAt && entry.deletedAt != nil && current.deletedAt == nil) {
                byID[entry.id] = entry
            }
        }
        return byID.values.sorted { $0.id < $1.id }
    }

    private static func ledgerUnion(_ local: [TravelSettlement]?, _ remote: [TravelSettlement]?) -> [TravelSettlement]? {
        let all = (local ?? []) + (remote ?? [])
        guard !all.isEmpty else { return nil }
        var byID: [String: TravelSettlement] = [:]
        for entry in all where (byID[entry.id]?.updatedAt ?? .distantPast) <= entry.updatedAt { byID[entry.id] = entry }
        return byID.values.sorted { $0.id < $1.id }
    }

    static func document(local: TravelDocument?, remote: TravelDocument) -> TravelDocument {
        guard let local else { return remote }
        return remote.updatedAt > local.updatedAt ? remote : local
    }
}

enum InvitationLink {
    static func make(token: String) -> URL? {
        var components = URLComponents()
        components.scheme = "album"
        components.host = "join"
        components.path = "/" + token
        return components.url
    }

    /// `album://join/<Token>` oder, mit eigener Web-Adresse, `https://…/join#<Token>`.
    static func token(from url: URL, base: URL? = AlbumWeb.base) -> String? {
        parts(of: url, base: base)?.token
    }

    /// Wer einlädt und wohin. Nur zur Begrüßung: Der Text kommt aus dem Link und beweist nichts.
    struct Greeting: Equatable {
        var sender: String?
        var destination: String?

        static let maxLength = 40

        init(sender: String?, destination: String?) {
            self.sender = Self.clean(sender)
            self.destination = Self.clean(destination)
        }

        private static func clean(_ value: String?) -> String? {
            guard let name = value.flatMap({ SharedPlace.cleanName($0) }) else { return nil }
            return String(name.prefix(maxLength)).trimmingCharacters(in: .whitespaces).nilIfEmpty
        }
    }

    static func greeting(from url: URL, base: URL? = AlbumWeb.base) -> Greeting {
        let query = parts(of: url, base: base)?.query
        var components = URLComponents()
        components.percentEncodedQuery = query
        func value(_ name: String) -> String? { components.queryItems?.first { $0.name == name }?.value }
        return Greeting(sender: value("von"), destination: value("ziel"))
    }

    /// Der Link zum Verschicken, mit Begrüßung. Mit Web-Adresse steht alles im Anker, den kein Server sieht.
    static func share(token: String, greeting: Greeting, base: URL? = AlbumWeb.base) -> URL? {
        var components = URLComponents()
        components.queryItems = [URLQueryItem(name: "von", value: greeting.sender),
                                 URLQueryItem(name: "ziel", value: greeting.destination)].filter { $0.value != nil }
        // „+“ und „&“ in Namen dürfen die Angaben nicht verfälschen.
        let query = components.percentEncodedQuery.flatMap(\.nilIfEmpty)?.replacingOccurrences(of: "+", with: "%2B")
        if base != nil {
            return AlbumWeb.page("join", fragment: [token, query].compactMap { $0 }.joined(separator: "&"), base: base)
        }
        guard let link = make(token: token), var result = URLComponents(url: link, resolvingAgainstBaseURL: false) else { return nil }
        result.percentEncodedQuery = query
        return result.url
    }

    /// Findet den Einladungslink auch in einer ganzen kopierten Nachricht.
    static func find(in text: String, base: URL? = AlbumWeb.base) -> URL? {
        let edges = CharacterSet(charactersIn: "<>()[]„“”\"',;.!")
        return text.split(whereSeparator: \.isWhitespace).lazy
            .compactMap { URL(string: $0.trimmingCharacters(in: edges)) }
            .first { token(from: $0, base: base) != nil }
    }

    private static func parts(of url: URL, base: URL?) -> (token: String, query: String?)? {
        if url.scheme?.lowercased() == "album", url.host?.lowercased() == "join" {
            let token = url.pathComponents.dropFirst().first ?? ""
            guard token.count >= 32 else { return nil }
            return (token, URLComponents(url: url, resolvingAgainstBaseURL: false)?.percentEncodedQuery)
        }
        guard let fragment = AlbumWeb.fragment(of: url, page: "join", base: base) else { return nil }
        let pieces = fragment.split(separator: "&", maxSplits: 1, omittingEmptySubsequences: false).map(String.init)
        guard let token = pieces.first, (32...128).contains(token.count),
              token.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_") }) else { return nil }
        return (token, pieces.count > 1 ? pieces[1] : nil)
    }

    /// Die ganze Nachricht: wer, wohin, wann und was zu tun ist. Verständlich auch für Leute, die Album nicht kennen.
    static func message(token: String, greeting: Greeting, dates: String?,
                        base: URL? = AlbumWeb.base, appStore: URL? = AlbumWeb.appStore) -> String? {
        guard let link = share(token: token, greeting: greeting, base: base) else { return nil }
        let trip = [greeting.destination, dates].compactMap { $0 }.joined(separator: ", ")
        let first = greeting.sender.map { "\($0) plant eine Reise und möchte dich dabeihaben" } ?? "Du bist zu einer Reise eingeladen"
        var lines = [trip.isEmpty ? first + "." : "\(first): \(trip).",
                     "In Album stimmen wir ab, was wir machen, und sammeln danach unsere Fotos.", ""]
        if base == nil {
            // Eigene Links wie album:// lassen sich in vielen Messengern nicht antippen.
            var steps: [String] = []
            if let appStore { steps.append("Lade Album: \(appStore.absoluteString)") }
            steps.append("Kopiere diese Nachricht.")
            steps.append("Öffne Album und tippe auf „Einladungslink einsetzen“.")
            lines += steps.enumerated().map { "\($0.offset + 1). \($0.element)" } + [""]
        }
        lines.append(link.absoluteString)
        return lines.joined(separator: "\n")
    }
}

enum LinkValidation {
    /// Gültiger Link aus Eingabe. Ohne Schema wird https:// ergänzt („www.prague.eu“, „prague.eu/x“);
    /// steckt der Link in einem Satz, gilt der erste Link darin.
    static func url(_ text: String) -> URL? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if trimmed.contains(where: { $0.isWhitespace }) { return firstURL(in: trimmed) }
        if trimmed.contains("://") { return strict(trimmed) }
        // „mailto:…“, „javascript:…“ und ähnliche Schemas bleiben draußen.
        let beforePath = trimmed.prefix { $0 != "/" }
        guard !beforePath.contains(":"), !beforePath.contains("@") else { return nil }
        let candidate = strict("https://" + trimmed)
        guard let host = candidate?.host, host.contains("."),
              let tld = host.split(separator: ".").last, tld.count >= 2,
              tld.allSatisfy({ $0.isLetter }) else { return nil }
        return candidate
    }

    /// Links kommen auch aus Einträgen von Mitreisenden und werden abgerufen, deshalb nie ins Heimnetz.
    private static func strict(_ text: String) -> URL? {
        SyncedImageAddress.pageURL(text)
    }

    static func firstURL(in text: String) -> URL? {
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else { return nil }
        let range = NSRange(text.startIndex..., in: text)
        for match in detector.matches(in: text, range: range) {
            guard let matched = Range(match.range, in: text) else { continue }
            let literal = String(text[matched])
            if let found = url(literal) { return found }
        }
        return nil
    }
}
