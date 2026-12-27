import Foundation
import CoreLocation

enum AssistantServiceError: LocalizedError {
    case unavailable
    case invalidResponse
    case server(String)
    case cancelled

    var errorDescription: String? {
        switch self {
        case .unavailable: return "Der Reise-Assistent ist gerade nicht erreichbar."
        case .invalidResponse: return "Die Antwort konnte nicht gelesen werden."
        case .server(let message): return message
        case .cancelled: return "Anfrage abgebrochen."
        }
    }
}

@MainActor struct AssistantService {
    private let session: URLSession

    static var isLocal: Bool {
        #if ALBUM_ENABLE_PAID_ASSISTANT
        #if DEBUG
        let environment = ProcessInfo.processInfo.environment
        return environment["ALBUM_TEST_STORE"] != nil || environment["XCTestConfigurationFilePath"] != nil
        #else
        return false
        #endif
        #else
        return true
        #endif
    }

    static var allowsLocation: Bool {
        guard !isLocal, let reason = Bundle.main.object(forInfoDictionaryKey: "NSLocationWhenInUseUsageDescription") as? String else { return false }
        return !reason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    init(session: URLSession = .shared) { self.session = session }

    func send(store: AlbumStore, message: String, history: [AssistantMessage], preferences: [String], location: CLLocationCoordinate2D?, webSearch: Bool) async throws -> AssistantReply {
        #if DEBUG
        if ProcessInfo.processInfo.environment["ALBUM_TEST_STORE"] != nil,
           let fixture = ProcessInfo.processInfo.environment["ALBUM_ASSISTANT_FIXTURE"], !fixture.isEmpty {
            if let data = fixture.data(using: .utf8), let reply = try? JSONDecoder().decode(AssistantReply.self, from: data) { return reply }
            return AssistantReply(answer: fixture, sources: [], places: [], plan: [], preferences: [], usage: nil)
        }
        #endif

        #if ALBUM_ENABLE_PAID_ASSISTANT
        if Self.isLocal { return LocalTravelHelp.reply(to: message, store: store) }
        do {
            let trimmedMessage = String(message.trimmingCharacters(in: .whitespacesAndNewlines).prefix(4_000))
            guard !trimmedMessage.isEmpty else {
                throw AssistantServiceError.server("Bitte gib zuerst eine Nachricht ein.")
            }
            let client = try SupabaseConfiguration.client()
            let authSession = try await SupabaseConfiguration.sessionOrSignIn(for: client)
            guard let endpointValue = Bundle.main.object(forInfoDictionaryKey: "SupabaseURL") as? String else {
                throw AssistantServiceError.unavailable
            }
            let trimmedEndpoint = endpointValue.trimmingCharacters(in: .whitespacesAndNewlines)
            guard let baseURL = URL(string: trimmedEndpoint),
                  let scheme = baseURL.scheme?.lowercased(), ["https", "http"].contains(scheme),
                  let host = baseURL.host, !host.isEmpty,
                  !trimmedEndpoint.contains("YOUR_PROJECT") else {
                throw AssistantServiceError.unavailable
            }
            let endpoint = baseURL.appendingPathComponent("functions/v1/assistant-chat")
            var request = URLRequest(url: endpoint, timeoutInterval: 60)
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.setValue("Bearer \(authSession.accessToken)", forHTTPHeaderField: "Authorization")
            let context = AssistantContextBuilder.make(store: store, message: trimmedMessage)
            let validHistory = history
                .compactMap { entry -> AssistantWireRequest.History? in
                    let text = entry.text.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !text.isEmpty else { return nil }
                    return .init(role: entry.role == "assistant" ? "assistant" : "user", text: String(text.prefix(1_300)))
                }
                .suffix(12)
            let validPreferences = preferences
                .compactMap { preference -> String? in
                    let trimmed = preference.trimmingCharacters(in: .whitespacesAndNewlines)
                    return trimmed.isEmpty ? nil : String(trimmed.prefix(200))
                }
                .prefix(30)
            let validLocation = location.flatMap { coordinate in
                CLLocationCoordinate2DIsValid(coordinate)
                    ? AssistantWireRequest.Location(latitude: coordinate.latitude, longitude: coordinate.longitude)
                    : nil
            }
            let body = AssistantWireRequest(
                protocolVersion: AssistantProtocol.version,
                requestID: UUID().uuidString,
                tripID: store.data.collaboration?.tripID,
                message: trimmedMessage,
                history: Array(validHistory),
                context: context,
                preferences: Array(validPreferences),
                location: validLocation,
                webSearch: webSearch
            )
            request.httpBody = try JSONEncoder().encode(body)
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse else { throw AssistantServiceError.unavailable }
            if !(200..<300).contains(http.statusCode) {
                if let apiError = try? JSONDecoder().decode(AssistantAPIError.self, from: data) {
                    if apiError.code == "billing_required" || apiError.code == "credit_balance_exhausted" {
                        throw AssistantServiceError.server("Der Reise-Assistent ist vorübergehend nicht verfügbar.")
                    }
                    if apiError.code == "timeout" {
                        throw AssistantServiceError.server("Die Anfrage hat zu lange gedauert. Bitte erneut versuchen.")
                    }
                    let serverMessage = apiError.error.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !serverMessage.isEmpty {
                        throw AssistantServiceError.server(serverMessage)
                    }
                }
                if http.statusCode == 408 || http.statusCode == 504 {
                    throw AssistantServiceError.server("Die Anfrage hat zu lange gedauert. Bitte erneut versuchen.")
                }
                if http.statusCode == 429 {
                    throw AssistantServiceError.server("Zu viele Anfragen in kurzer Zeit. Bitte später erneut versuchen.")
                }
                if (500..<600).contains(http.statusCode) {
                    throw AssistantServiceError.unavailable
                }
                throw AssistantServiceError.server("Die Anfrage konnte nicht verarbeitet werden.")
            }
            guard let reply = try? JSONDecoder().decode(AssistantReply.self, from: data),
                  reply.protocolVersion == AssistantProtocol.version else { throw AssistantServiceError.invalidResponse }
            return reply
        } catch is CancellationError {
            throw AssistantServiceError.cancelled
        } catch let error as AssistantServiceError {
            throw error
        } catch let error as URLError {
            switch error.code {
            case .cancelled:
                throw AssistantServiceError.cancelled
            case .timedOut:
                throw AssistantServiceError.server("Die Anfrage hat zu lange gedauert. Bitte erneut versuchen.")
            default:
                throw AssistantServiceError.server("Keine Verbindung zum Reise-Assistenten.")
            }
        } catch is EncodingError {
            throw AssistantServiceError.server("Die Anfrage konnte nicht vorbereitet werden.")
        } catch AlbumSyncError.missingConfiguration {
            throw AssistantServiceError.unavailable
        } catch {
            throw AssistantServiceError.server("Die Anmeldung für den Reise-Assistenten hat nicht geklappt. Bitte erneut versuchen.")
        }
        #else
        return LocalTravelHelp.reply(to: message, store: store)
        #endif
    }
}

private struct AssistantWireRequest: Encodable {
    struct History: Encodable { let role: String; let text: String }
    struct Location: Encodable { let latitude: Double; let longitude: Double }
    let protocolVersion: Int
    let requestID: String
    let tripID: UUID?
    let message: String
    let history: [History]
    let context: AssistantRequestContext
    let preferences: [String]
    let location: Location?
    let webSearch: Bool
    enum CodingKeys: String, CodingKey {
        case protocolVersion = "protocol_version", requestID = "request_id", tripID = "trip_id", message, history, context, preferences, location
        case webSearch = "web_search"
    }
}

private struct AssistantRequestContext: Encodable {
    let trip: TripInfo
    let places: [ContextPlace]
    let documents: [ContextDocument]
    let collection: [ContextCollection]
}

private struct ContextPlace: Encodable {
    let id: String; let title: String; let note: String; let category: String; let address: String
    let lat: Double?; let lng: Double?; let plannedDate: TripDay?; let franked: Bool; let openingHours: String?
    enum CodingKeys: String, CodingKey { case id, title, note, category, address, lat, lng, franked; case plannedDate = "planned_date"; case openingHours = "opening_hours" }
}
private struct ContextDocument: Encodable { let id: String; let name: String; let text: String }
private struct ContextCollection: Encodable { let id: String; let text: String; let url: String? }
private struct AssistantAPIError: Decodable { let error: String; let code: String? }

@MainActor private enum AssistantContextBuilder {
    static func make(store: AlbumStore, message: String) -> AssistantRequestContext {
        var trip = store.data.trip
        trip.hotel = String(trip.hotel.prefix(300)); trip.outbound = String(trip.outbound.prefix(300)); trip.arrival = String(trip.arrival.prefix(300))
        trip.route = String(trip.route.prefix(300)); trip.flightNumber = String(trip.flightNumber.prefix(150)); trip.notes = String(trip.notes.prefix(2_000))
        let calendar = store.tripCalendar
        // Unvollständige oder verdrehte Reisedaten lehnt der Server ab; sie gehen nicht als Zeitraum mit.
        if !calendar.isValidRange {
            trip.startDate = nil
            trip.endDate = nil
        }
        // Der Server lehnt Daten außerhalb des Reisezeitraums und IDs über 200 Zeichen ab.
        var contextPlaces = Array(store.places.compactMap { place -> ContextPlace? in
            let id = place.id.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !id.isEmpty, id.count <= 200 else { return nil }
            let validLat = place.lat.flatMap { $0.isFinite && (-90...90).contains($0) ? $0 : nil }
            let validLng = place.lng.flatMap { $0.isFinite && (-180...180).contains($0) ? $0 : nil }
            let hasPair = validLat != nil && validLng != nil
            return ContextPlace(
                id: id,
                title: String(place.title.prefix(180)),
                note: String(place.note.prefix(500)),
                category: String(place.category.prefix(100)),
                address: String(place.address.prefix(300)),
                lat: hasPair ? validLat : nil,
                lng: hasPair ? validLng : nil,
                plannedDate: place.plannedDate.flatMap { calendar.contains($0) ? $0 : nil },
                franked: place.franked,
                openingHours: place.openingHours.map { String($0.prefix(400)) }
            )
        }.prefix(150))
        let keywords = Set(message.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init).filter { $0.count > 3 })
        var docs = Array(store.data.documents.compactMap { doc -> ContextDocument? in
            let id = doc.id.trimmingCharacters(in: .whitespacesAndNewlines)
            let name = doc.name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !id.isEmpty, id.count <= 200, !name.isEmpty else { return nil }
            let hits = keywords.filter { doc.extractedText.range(of: $0, options: .caseInsensitive) != nil || name.range(of: $0, options: .caseInsensitive) != nil }
            guard !hits.isEmpty || keywords.contains(where: { ["flug", "hotel", "unterlagen", "buchung", "dokument", "checkin"].contains($0) }) else { return nil }
            let excerpt: String
            if let keyword = hits.sorted().first,
               let range = doc.extractedText.range(of: keyword, options: .caseInsensitive) {
                let start = doc.extractedText.index(range.lowerBound, offsetBy: -min(700, doc.extractedText.distance(from: doc.extractedText.startIndex, to: range.lowerBound)))
                let end = doc.extractedText.index(range.upperBound, offsetBy: min(1_800, doc.extractedText.distance(from: range.upperBound, to: doc.extractedText.endIndex)))
                excerpt = String(doc.extractedText[start..<end])
            } else { excerpt = String(doc.extractedText.prefix(2_500)) }
            return ContextDocument(id: id, name: String(name.prefix(500)), text: String((excerpt.isEmpty ? doc.extractedText : excerpt).prefix(1_500)))
        }.prefix(5))
        var contextCollection = Array(store.data.collectionEntries.compactMap { entry -> ContextCollection? in
            guard !entry.deleted else { return nil }
            let id = entry.id.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !id.isEmpty, id.count <= 200 else { return nil }
            guard let text = [entry.text, entry.caption, entry.displayTitle]
                .compactMap({ $0?.trimmingCharacters(in: .whitespacesAndNewlines) })
                .first(where: { !$0.isEmpty }) else { return nil }
            let url = [entry.url, entry.canonicalURL]
                .compactMap({ $0?.trimmingCharacters(in: .whitespacesAndNewlines) })
                .first(where: { !$0.isEmpty })
                .map { String($0.prefix(1_000)) }
            return ContextCollection(id: id, text: String(text.prefix(700)), url: url)
        }.prefix(100))
        var context = AssistantRequestContext(trip: trip, places: contextPlaces, documents: docs, collection: contextCollection)
        while encodedSize(context) > 40_000 {
            if !docs.isEmpty { docs.removeLast() }
            else if !contextCollection.isEmpty { contextCollection.removeLast() }
            else if !contextPlaces.isEmpty { contextPlaces.removeLast() }
            else if trip.expenses != nil || trip.settlements != nil {
                trip.expenses = nil
                trip.settlements = nil
            } else if !trip.notes.isEmpty {
                trip.notes = String(trip.notes.prefix(trip.notes.count / 2))
            } else { break }
            context = AssistantRequestContext(trip: trip, places: contextPlaces, documents: docs, collection: contextCollection)
        }
        return context
    }

    private static func encodedSize(_ context: AssistantRequestContext) -> Int {
        (try? JSONEncoder().encode(context).count) ?? .max
    }
}

@MainActor final class AssistantLocationProvider: NSObject, @preconcurrency CLLocationManagerDelegate {
    private lazy var manager: CLLocationManager = {
        let manager = CLLocationManager()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        return manager
    }()
    private var continuation: CheckedContinuation<CLLocationCoordinate2D?, Never>?
    private var requestID: UUID?
    private var timeoutTask: Task<Void, Never>?
    private var timedOut = false

    private func scheduleTimeout(for id: UUID) {
        timeoutTask?.cancel()
        timeoutTask = Task { @MainActor [weak self] in
            do { try await Task.sleep(for: .seconds(8)) } catch { return }
            guard let self, self.requestID == id, self.continuation != nil else { return }
            self.timedOut = true
            self.finish(requestID: id, with: nil)
        }
    }

    private func finish(requestID: UUID? = nil, with coordinate: CLLocationCoordinate2D?) {
        if let requestID, self.requestID != requestID { return }
        timeoutTask?.cancel()
        timeoutTask = nil
        self.requestID = nil
        manager.stopUpdatingLocation()
        guard let continuation else { return }
        self.continuation = nil
        continuation.resume(returning: coordinate)
    }

    func request() async -> CLLocationCoordinate2D? {
        guard AssistantService.allowsLocation, continuation == nil, !Task.isCancelled else { return nil }
        let status = manager.authorizationStatus
        if status == .denied || status == .restricted { return nil }
        let id = UUID()
        return await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                if Task.isCancelled {
                    continuation.resume(returning: nil)
                    return
                }
                self.requestID = id
                self.continuation = continuation
                self.timedOut = false
                if status == .authorizedAlways || status == .authorizedWhenInUse {
                    manager.startUpdatingLocation()
                } else {
                    manager.requestWhenInUseAuthorization()
                }
                guard self.requestID == id, self.continuation != nil else { return }
                scheduleTimeout(for: id)
            }
        } onCancel: {
            Task { @MainActor [weak self] in
                self?.finish(requestID: id, with: nil)
            }
        }
    }
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        guard let id = requestID, continuation != nil else { return }
        if manager.authorizationStatus == .authorizedAlways || manager.authorizationStatus == .authorizedWhenInUse {
            manager.startUpdatingLocation()
            scheduleTimeout(for: id)
        } else if manager.authorizationStatus == .denied || manager.authorizationStatus == .restricted {
            finish(requestID: id, with: nil)
        }
    }
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let id = requestID, continuation != nil, !timedOut,
              let location = locations.last(where: { $0.horizontalAccuracy >= 0 && CLLocationCoordinate2DIsValid($0.coordinate) }) else { return }
        finish(requestID: id, with: location.coordinate)
    }
    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        guard let id = requestID, continuation != nil else { return }
        if let clError = error as? CLError, clError.code == .locationUnknown { return }
        finish(requestID: id, with: nil)
    }
}
