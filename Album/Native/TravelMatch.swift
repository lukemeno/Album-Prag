import SwiftUI
import Foundation
import Supabase

// Travel Match
//
// 1. Matches aus den vorhandenen Stimmen (`Place.approvals` / `Place.passedBy`) und ein konkreter Ortsvorschlag.
// 2. Freiwillige Gäste-Abstimmung über einen eigenen, ablaufenden und widerrufbaren HTTPS-Link. Gäste brauchen
//    keine App und kein Konto. Der Link ist von der Album-Einladung getrennt und zeigt nur die vom Besitzer gewählten
//    Orte (Titel, Kategorie, auf Wunsch Adresse). Backend: supabase/functions/travel-match, Doku: TRAVEL-MATCH.md.
//
// Einbau: `.sheet(isPresented: $show) { TravelMatchView() }` mit `AlbumStore` in der Umgebung. Das Sheet schließt sich selbst.
// Für die Miniatur: `TravelMatchEngine.highlights(store:limit:)` und `Notification.Name.travelMatchDidChange`.

// MARK: - Matches aus vorhandenen Stimmen

enum TravelMatchTier: Int, Comparable {
    /// Mindestens zwei sind dafür, niemand dagegen.
    case match
    /// Mindestens eine Zustimmung und mindestens ein Nein.
    case contested
    /// Genau eine Zustimmung, kein Nein.
    case solo
    /// Nur Neins.
    case passed
    static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }
}

struct TravelMatchEntry: Identifiable, Equatable {
    var place: Place
    var yes: [String]
    var no: [String]
    /// Bekannte Mitreisende, die sich zu diesem Ort noch nicht geäußert haben.
    var pending: [String]
    var tier: TravelMatchTier
    var id: String { place.id }
    var score: Int { yes.count * 2 - no.count * 3 + (pending.isEmpty && !yes.isEmpty ? 1 : 0) }
}

struct TravelMatchSuggestion: Equatable {
    var entry: TravelMatchEntry
    var reason: String
}

enum TravelMatchEngine {
    /// Mitreisende kennt die App nur über die Namen in den Stimmen, plus die eigene Person.
    static func participants(places: [Place], me: String) -> [String] {
        var seen = Set<String>(), names: [String] = []
        for name in [me] + places.flatMap({ $0.approvals + $0.passedBy }) where seen.insert(name).inserted { names.append(name) }
        return names
    }

    static func entries(places: [Place], me: String) -> [TravelMatchEntry] {
        let live = places.filter { !$0.deleted }
        let everyone = participants(places: live, me: me)
        return live.compactMap { place -> TravelMatchEntry? in
            let yes = unique(place.approvals), no = unique(place.passedBy).filter { !yes.contains($0) }
            guard !yes.isEmpty || !no.isEmpty else { return nil }
            let tier: TravelMatchTier = yes.isEmpty ? .passed : (no.isEmpty ? (yes.count >= 2 ? .match : .solo) : .contested)
            return TravelMatchEntry(place: place, yes: yes, no: no, pending: everyone.filter { !yes.contains($0) && !no.contains($0) }, tier: tier)
        }
        .sorted { ($0.tier, -$0.score, $0.place.title) < ($1.tier, -$1.score, $1.place.title) }
    }

    /// Ein konkreter Vorschlag: bester Match, der noch nicht fest eingeplant oder besucht ist; sonst die beste Einzelstimme.
    static func suggestion(places: [Place], me: String) -> TravelMatchSuggestion? {
        let open = entries(places: places, me: me).filter { !$0.place.visited && $0.place.plannedDate == nil && !$0.place.franked }
        guard let best = open.first(where: { $0.tier == .match }) ?? open.first(where: { $0.tier == .solo }) else { return nil }
        let reason: String
        if best.tier == .match {
            reason = best.pending.isEmpty ? "Alle \(best.yes.count) sind dafür." : "\(joined(best.yes)) sind dafür. \(joined(best.pending)) \(best.pending.count == 1 ? "hat" : "haben") noch nicht entschieden."
        } else {
            reason = "\(joined(best.yes)) ist dafür. Die anderen haben noch nicht entschieden."
        }
        return TravelMatchSuggestion(entry: best, reason: reason)
    }

    /// Orte, die nach einer Gäste-Runde als Gewinner infrage kommen: mehr Ja als Nein, absteigend nach Abstand.
    static func winners(in results: TravelMatchResults, limit: Int = 5) -> [TravelMatchResults.Candidate] {
        Array(results.candidates.filter { $0.yes > $0.no }.sorted { ($0.yes - $0.no, $0.yes) > ($1.yes - $1.no, $1.yes) }.prefix(limit))
    }

    private static func unique(_ names: [String]) -> [String] {
        var seen = Set<String>()
        return names.filter { seen.insert($0).inserted }
    }
    private static func joined(_ names: [String]) -> String {
        names.count <= 1 ? (names.first ?? "") : names.dropLast().joined(separator: ", ") + " und " + names.last!
    }
}

// MARK: - Schnittstelle für die Miniatur

extension Notification.Name {
    /// Wird nach jeder Aktualisierung der Gäste-Ergebnisse oder Übernahme gepostet; `object` ist die Dokumentwurzel (`AlbumStore.root`).
    static let travelMatchDidChange = Notification.Name("album.travelMatch.didChange")
}

struct TravelMatchHighlight: Identifiable, Equatable {
    enum Source: Equatable { case travelers, guests }
    var placeID: String
    var title: String
    var yes: Int
    var no: Int
    var source: Source
    var id: String { source == .travelers ? "t-" + placeID : "g-" + placeID }
}

extension TravelMatchEngine {
    /// Beste Orte für eine Kachel oder Anzeige: Matches der Mitreisenden und, aus dem zuletzt geladenen Stand, Gewinner der Gäste.
    /// Liest nur lokale Daten, löst keine Netzanfrage aus.
    @MainActor static func highlights(store: AlbumStore, limit: Int = 3) -> [TravelMatchHighlight] {
        let travelers = entries(places: store.places, me: store.me).filter { $0.tier == .match }
            .map { TravelMatchHighlight(placeID: $0.place.id, title: $0.place.title, yes: $0.yes.count, no: $0.no.count, source: .travelers) }
        let guests = TravelMatchSessionStore.load(root: store.root).flatMap { record -> [TravelMatchHighlight] in
            guard record.isOpen, let results = record.lastResults, results.status == "open" else { return [] }
            return winners(in: results).map { TravelMatchHighlight(placeID: $0.placeID, title: $0.title, yes: $0.yes, no: $0.no, source: .guests) }
        }
        return Array((travelers + guests).prefix(limit))
    }
}

// MARK: - Gäste-Runden: Datenmodelle

struct TravelMatchResults: Codable, Equatable {
    struct Candidate: Codable, Equatable, Identifiable {
        var placeID: String
        var title: String
        var yes: Int
        var no: Int
        var yesNames: [String]
        var noNames: [String]
        var id: String { placeID }
        enum CodingKeys: String, CodingKey { case placeID = "place_id", title, yes, no, yesNames = "yes_names", noNames = "no_names" }
    }
    var sessionID: String
    var title: String
    /// "open", "expired" oder "revoked".
    var status: String
    var voterCount: Int
    var maxVoters: Int
    var candidates: [Candidate]
    enum CodingKeys: String, CodingKey { case sessionID = "session_id", title, status, voterCount = "voter_count", maxVoters = "max_voters", candidates }
}

/// Lokal gemerkte Runde. Der Link-Klartext existiert nur hier; der Server kennt nur seinen Hash.
struct TravelMatchSessionRecord: Codable, Equatable, Identifiable {
    var sessionID: String
    var token: String
    var title: String
    var createdAt: Date
    var expiresAt: Date
    var placeIDs: [String]
    var revoked = false
    var lastResults: TravelMatchResults?
    var lastRefreshedAt: Date?
    var promotedPlaceIDs: [String] = []
    var id: String { sessionID }
    var isOpen: Bool { !revoked && expiresAt > Date() }
}

/// Liegt als `travel-match.json` neben `album.json` im Ordner der Reise.
enum TravelMatchSessionStore {
    static func url(root: URL) -> URL { root.appendingPathComponent("travel-match.json") }

    static func load(root: URL) -> [TravelMatchSessionRecord] {
        guard let data = try? Data(contentsOf: url(root: root)) else { return [] }
        let decoder = JSONDecoder(); decoder.dateDecodingStrategy = .iso8601
        return (try? decoder.decode([TravelMatchSessionRecord].self, from: data)) ?? []
    }

    @discardableResult static func save(_ records: [TravelMatchSessionRecord], root: URL) -> Bool {
        let encoder = JSONEncoder(); encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(records) else { return false }
        do { try data.write(to: url(root: root), options: [.atomic, .completeFileProtection]); return true } catch { return false }
    }
}

// MARK: - Link

enum TravelMatchLink {
    static func guestPageBase(bundle: Bundle = .main) -> URL? {
        guard let raw = bundle.object(forInfoDictionaryKey: "TravelMatchGuestPageURL") as? String,
              let url = URL(string:raw), url.scheme == "https", url.host != nil,
              url.user == nil, url.password == nil, url.fragment == nil else { return nil }
        return url
    }

    /// Der Token steht im Fragment: Es geht weder an Server noch Referrer.
    static func make(base: URL, token: String) -> URL? {
        guard var components = URLComponents(url: base, resolvingAgainstBaseURL: false), components.scheme == "https" else { return nil }
        components.fragment = "t=" + token
        return components.url
    }


}

// MARK: - Dienst

enum TravelMatchError: LocalizedError, Equatable {
    case notConfigured, notAllowed, invalid, limit, closed, notFound, offline, server
    var errorDescription: String? {
        switch self {
        case .notConfigured: return "Supabase ist noch nicht eingerichtet."
        case .notAllowed: return "Das ist mit diesem Konto nicht erlaubt."
        case .invalid: return "Die Auswahl ist ungültig. Bitte wähle 2 bis 30 Orte."
        case .limit: return "Es sind schon zu viele Abstimmungen offen. Beende zuerst eine."
        case .closed: return "Diese Abstimmung ist beendet."
        case .notFound: return "Diese Abstimmung gibt es nicht mehr."
        case .offline: return "Keine Verbindung. Bitte versuche es noch einmal."
        case .server: return "Der Server hat nicht geantwortet. Bitte versuche es später noch einmal."
        }
    }
    static func from(status: Int) -> Self {
        switch status {
        case 400: return .invalid
        case 401, 403: return .notAllowed
        case 404: return .notFound
        case 410: return .closed
        case 429: return .limit
        default: return .server
        }
    }
}

struct TravelMatchCreateRequest: Equatable {
    var title: String
    var expiresInHours: Int
    var maxVoters: Int
    var showAddress: Bool
    var tripID: UUID?
    var places: [Place]
}

struct TravelMatchCreated: Decodable, Equatable {
    var sessionID: String
    var token: String
    var expiresAt: Date
    enum CodingKeys: String, CodingKey { case sessionID = "session_id", token, expiresAt = "expires_at" }
    init(sessionID: String, token: String, expiresAt: Date) { self.sessionID = sessionID; self.token = token; self.expiresAt = expiresAt }
    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        sessionID = try values.decode(String.self, forKey: .sessionID)
        token = try values.decode(String.self, forKey: .token)
        let raw = try values.decode(String.self, forKey: .expiresAt)
        guard let date = TravelMatchDates.parse(raw) else {
            throw DecodingError.dataCorruptedError(forKey: .expiresAt, in: values, debugDescription: "Datum ungültig")
        }
        expiresAt = date
    }
}

enum TravelMatchDates {
    /// Postgres liefert Mikrosekunden, `ISO8601DateFormatter` kommt nur mit Millisekunden zurecht.
    static func parse(_ raw: String) -> Date? {
        let trimmed = raw.replacingOccurrences(of: #"(\.\d{3})\d+"#, with: "$1", options: .regularExpression)
        let fractional = ISO8601DateFormatter(); fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return fractional.date(from: trimmed) ?? ISO8601DateFormatter().date(from: trimmed)
    }
}

@MainActor protocol TravelMatchService: AnyObject {
    func create(_ request: TravelMatchCreateRequest) async throws -> TravelMatchCreated
    func results(sessionID: String) async throws -> TravelMatchResults
    func revoke(sessionID: String) async throws
}

private struct TravelMatchWire: Encodable {
    struct Candidate: Encodable { var id: String; var title: String; var category: String; var address: String? }
    var action: String
    var sessionID: String?
    var tripID: UUID?
    var title: String?
    var expiresInHours: Int?
    var maxVoters: Int?
    var showAddress: Bool?
    var candidates: [Candidate]?
    enum CodingKeys: String, CodingKey {
        case action, title, candidates
        case sessionID = "session_id", tripID = "trip_id", expiresInHours = "expires_in_hours", maxVoters = "max_voters", showAddress = "show_address"
    }
}

/// Spricht mit der Edge Function `travel-match` mit der Anmeldung des Besitzers. Teilt die (anonyme) Sitzung der App,
/// weil beide Clients denselben Schlüsselbund-Eintrag nutzen; fehlt sie noch, legt dieser Dienst sie an.
@MainActor final class SupabaseTravelMatchService: TravelMatchService {
    private let client: SupabaseClient

    init(client: SupabaseClient? = nil) throws {
        self.client = try client ?? SupabaseConfiguration.client()
    }

    func create(_ request: TravelMatchCreateRequest) async throws -> TravelMatchCreated {
        // Nur Titel, Kategorie und – auf Wunsch – Adresse verlassen das iPhone. Keine Notizen, Bilder, Links, Koordinaten.
        let candidates = request.places.map {
            TravelMatchWire.Candidate(id: $0.id, title: $0.title, category: $0.category, address: request.showAddress && !$0.address.isEmpty ? $0.address : nil)
        }
        func wire(trip: UUID?) -> TravelMatchWire {
            TravelMatchWire(action: "owner.create", tripID: trip, title: request.title, expiresInHours: request.expiresInHours,
                            maxVoters: request.maxVoters, showAddress: request.showAddress, candidates: candidates)
        }
        do { return try await send(wire(trip: request.tripID)) }
        catch TravelMatchError.notAllowed where request.tripID != nil { return try await send(wire(trip: nil)) }
    }

    func results(sessionID: String) async throws -> TravelMatchResults {
        try await send(TravelMatchWire(action: "owner.results", sessionID: sessionID))
    }

    func revoke(sessionID: String) async throws {
        struct Done: Decodable { var revoked: Bool }
        let _: Done = try await send(TravelMatchWire(action: "owner.revoke", sessionID: sessionID))
    }

    private func send<T: Decodable & Sendable>(_ body: TravelMatchWire) async throws -> T {
        if (try? await client.auth.session) == nil { _ = try await client.auth.signInAnonymously() }
        do {
            return try await client.functions.invoke("travel-match", options: FunctionInvokeOptions(body: body))
        } catch FunctionsError.httpError(let code, _) {
            throw TravelMatchError.from(status: code)
        } catch is URLError {
            throw TravelMatchError.offline
        }
    }
}

// MARK: - Modell

@MainActor @Observable final class TravelMatchModel {
    private let store: AlbumStore
    private var service: TravelMatchService?
    private(set) var sessions: [TravelMatchSessionRecord]
    var busy = false
    var message: String?

    init(store: AlbumStore, service: TravelMatchService? = nil) {
        self.store = store
        self.service = service
        self.sessions = TravelMatchSessionStore.load(root: store.root).sorted { $0.createdAt > $1.createdAt }
    }

    var guestPageBase: URL? { TravelMatchLink.guestPageBase() }

    func link(for record: TravelMatchSessionRecord) -> URL? {
        guestPageBase.flatMap { TravelMatchLink.make(base: $0, token: record.token) }
    }

    /// Orte, die als Kandidaten infrage kommen: nicht gelöscht, nicht besucht; offene Ideen zuerst.
    var candidatePlaces: [Place] {
        store.places.filter { !$0.visited }.sorted { ($0.franked ? 1 : 0, $0.title) < ($1.franked ? 1 : 0, $1.title) }
    }

    private func resolvedService() throws -> TravelMatchService {
        if let service { return service }
        do { let made = try SupabaseTravelMatchService(); service = made; return made }
        catch { throw TravelMatchError.notConfigured }
    }

    @discardableResult private func persist() -> Bool {
        guard TravelMatchSessionStore.save(sessions, root: store.root) else {
            message = "Die Änderung konnte auf diesem iPhone nicht gesichert werden. Prüfe den freien Speicherplatz."
            return false
        }
        NotificationCenter.default.post(name: .travelMatchDidChange, object: store.root)
        return true
    }

    private func run(_ work: () async throws -> Void) async {
        guard !busy else { return }
        busy = true; message = nil
        defer { busy = false }
        do { try await work() }
        catch let error as TravelMatchError { message = error.errorDescription }
        catch is CancellationError {}
        catch { message = TravelMatchError.server.errorDescription }
    }

    @discardableResult func create(title: String, hours: Int, maxVoters: Int, showAddress: Bool, places: [Place]) async -> TravelMatchSessionRecord? {
        var created: TravelMatchSessionRecord?
        await run {
            let clean = title.trimmingCharacters(in: .whitespacesAndNewlines)
            guard (2...30).contains(places.count), !clean.isEmpty else { throw TravelMatchError.invalid }
            let request = TravelMatchCreateRequest(title: String(clean.prefix(80)), expiresInHours: hours, maxVoters: maxVoters, showAddress: showAddress,
                                                   tripID: store.data.collaboration?.tripID, places: places)
            let response = try await resolvedService().create(request)
            let record = TravelMatchSessionRecord(sessionID: response.sessionID, token: response.token, title: request.title, createdAt: Date(),
                                                  expiresAt: response.expiresAt, placeIDs: places.map(\.id))
            sessions.insert(record, at: 0)
            guard persist() else {
                sessions.removeAll { $0.sessionID == record.sessionID }
                do {
                    try await resolvedService().revoke(sessionID:record.sessionID)
                } catch {
                    message = "Die Einladung konnte weder gesichert noch widerrufen werden. Der Link wurde nicht geteilt. Die Runde endet automatisch nach der gewählten Laufzeit."
                }
                return
            }
            created = record
        }
        return created
    }

    func refresh(_ sessionID: String) async {
        await run {
            let results = try await resolvedService().results(sessionID: sessionID)
            update(sessionID) { $0.lastResults = results; $0.lastRefreshedAt = Date(); $0.revoked = $0.revoked || results.status == "revoked" }
            persist()
        }
    }

    func revoke(_ sessionID: String) async {
        await run {
            do { try await resolvedService().revoke(sessionID: sessionID) }
            catch TravelMatchError.notFound { /* Server kennt die Runde nicht mehr: lokal trotzdem beenden. */ }
            update(sessionID) { $0.revoked = true }
            persist()
        }
    }

    /// Entfernt eine beendete Runde nur lokal; auf dem Server räumt `travel_match_purge` auf.
    func forget(_ sessionID: String) {
        guard let record = sessions.first(where: { $0.sessionID == sessionID }), !record.isOpen else { return }
        sessions.removeAll { $0.sessionID == sessionID }
        persist()
    }

    /// Übernimmt Gewinner nach Bestätigung durch die Person: Ort wird als gesetzt markiert und mit der eigenen Zustimmung versehen.
    /// Gäste-Namen landen bewusst nicht in `approvals`. Gibt die Zahl der geänderten Orte zurück.
    @discardableResult func promote(placeIDs: [String], from sessionID: String) -> Int {
        guard let record = sessions.first(where: { $0.sessionID == sessionID }) else { return 0 }
        let candidates = Set(record.placeIDs).subtracting(record.promotedPlaceIDs)
        var saved = Set<String>()
        for id in Set(placeIDs).intersection(candidates) {
            guard let place = store.places.first(where: { $0.id == id }) else { continue }
            var updated = store.decided(place, approve: true)
            updated.franked = true
            updated.deferred = false
            if store.upsert(updated) { saved.insert(id) }
        }
        guard !saved.isEmpty else { return 0 }
        update(sessionID) { $0.promotedPlaceIDs = Set($0.promotedPlaceIDs).union(saved).sorted() }
        persist()
        return saved.count
    }

    private func update(_ sessionID: String, _ change: (inout TravelMatchSessionRecord) -> Void) {
        guard let index = sessions.firstIndex(where: { $0.sessionID == sessionID }) else { return }
        change(&sessions[index])
    }
}

// MARK: - Ansicht

struct TravelMatchView: View {
    @Environment(AlbumStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var model: TravelMatchModel?
    @State private var tab = Tab.matches

    private enum Tab: String, CaseIterable, Identifiable {
        case matches = "Matches", guests = "Gäste"
        var id: String { rawValue }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Bereich", selection: $tab) { ForEach(Tab.allCases) { Text($0.rawValue).tag($0) } }
                    .pickerStyle(.segmented).padding(.horizontal, Stitch.Space.page).padding(.vertical, Stitch.Space.s)
                switch tab {
                case .matches: MatchesTab()
                case .guests: if let model { GuestsTab(model: model) } else { ProgressView().frame(maxHeight: .infinity) }
                }
            }
            .background(Stitch.paper.ignoresSafeArea())
            .navigationTitle("Travel Match")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fertig") { dismiss() } } }
        }
        .task { if model == nil { model = TravelMatchModel(store: store) } }
    }
}

private struct MatchesTab: View {
    @Environment(AlbumStore.self) private var store
    var body: some View {
        let entries = TravelMatchEngine.entries(places: store.places, me: store.me)
        let suggestion = TravelMatchEngine.suggestion(places: store.places, me: store.me)
        ScrollView {
            LazyVStack(alignment: .leading, spacing: Stitch.Space.m) {
                if let suggestion {
                    VStack(alignment: .leading, spacing: Stitch.Space.xs) {
                        Text("Vorschlag").font(Stitch.Face.caption).foregroundStyle(Stitch.inkSoft).textCase(.uppercase)
                        Text(suggestion.entry.place.title).font(Stitch.Face.section).foregroundStyle(Stitch.ink)
                        Text(suggestion.reason).font(Stitch.Face.subheadline).foregroundStyle(Stitch.inkSoft)
                        Button("Fest einplanen") {
                            var place = store.decided(suggestion.entry.place, approve: true)
                            place.franked = true; place.deferred = false
                            store.upsert(place)
                        }
                        .buttonStyle(StitchButton(primary: true)).padding(.top, Stitch.Space.xs)
                        .accessibilityHint("Markiert den Ort als gesetzt")
                    }
                    .padding(Stitch.Space.m).frame(maxWidth: .infinity, alignment: .leading)
                    .background(Stitch.card, in: RoundedRectangle(cornerRadius: Stitch.Radius.card))
                    .accessibilityElement(children: .contain)
                }
                if entries.isEmpty {
                    ContentUnavailableView("Noch keine Stimmen", systemImage: "hand.thumbsup",
                                           description: Text("Sobald ihr Ideen mit Dafür oder Nein bewertet, erscheinen hier eure Matches."))
                }
                ForEach(entries) { entry in EntryRow(entry: entry) }
            }
            .padding(.horizontal, Stitch.Space.page).padding(.bottom, Stitch.Space.xl)
        }
    }
}

private struct EntryRow: View {
    let entry: TravelMatchEntry
    private var label: String {
        switch entry.tier {
        case .match: "Match"
        case .contested: "Uneinig"
        case .solo: "Eine Stimme"
        case .passed: "Abgelehnt"
        }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(entry.place.title).font(Stitch.Face.headline).foregroundStyle(Stitch.ink)
                Spacer(minLength: Stitch.Space.xs)
                Text(label).font(Stitch.Face.caption).foregroundStyle(Stitch.inkSoft)
                    .padding(.horizontal, 8).padding(.vertical, 3).background(Stitch.selection, in: Capsule())
            }
            if !entry.yes.isEmpty { Text("Dafür: " + entry.yes.joined(separator: ", ")).font(Stitch.Face.footnote).foregroundStyle(Stitch.inkSoft) }
            if !entry.no.isEmpty { Text("Nein: " + entry.no.joined(separator: ", ")).font(Stitch.Face.footnote).foregroundStyle(Stitch.warning) }
            if !entry.pending.isEmpty && entry.tier != .passed {
                Text("Offen: " + entry.pending.joined(separator: ", ")).font(Stitch.Face.footnote).foregroundStyle(Stitch.inkSoft)
            }
        }
        .padding(Stitch.Space.m).frame(maxWidth: .infinity, alignment: .leading)
        .background(Stitch.card, in: RoundedRectangle(cornerRadius: Stitch.Radius.small))
        .accessibilityElement(children: .combine)
    }
}

private struct GuestsTab: View {
    @Bindable var model: TravelMatchModel
    @State private var creating = false

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: Stitch.Space.m) {
                Text("Lass Freunde ohne App über ausgewählte Orte abstimmen. Der Link gilt nur für diese Runde, läuft ab und lässt sich jederzeit beenden. Er gibt keinen Zugang zu deinem Album.")
                    .font(Stitch.Face.footnote).foregroundStyle(Stitch.inkSoft)
                if model.guestPageBase != nil {
                    Button { creating = true } label: { Label("Neue Abstimmung", systemImage: "link.badge.plus") }
                        .buttonStyle(StitchButton(primary: true))
                } else {
                    Label("Gastlinks sind in dieser Version noch nicht freigeschaltet. Ihr könnt in der App unter „Ideen“ abstimmen.", systemImage: "person.2")
                        .font(Stitch.Face.subheadline).foregroundStyle(Stitch.inkSoft)
                        .padding().background(Stitch.card, in: RoundedRectangle(cornerRadius: Stitch.Radius.card))
                }
                if let message = model.message {
                    Text(message).font(Stitch.Face.footnote).foregroundStyle(Stitch.warning).accessibilityAddTraits(.isStaticText)
                }
                ForEach(model.sessions) { record in SessionCard(model: model, record: record) }
            }
            .padding(.horizontal, Stitch.Space.page).padding(.bottom, Stitch.Space.xl)
        }
        .sheet(isPresented: $creating) { NewSessionSheet(model: model) }
        .overlay { if model.busy { ProgressView().padding().background(.thinMaterial, in: RoundedRectangle(cornerRadius: 12)) } }
    }
}

private struct SessionCard: View {
    @Bindable var model: TravelMatchModel
    let record: TravelMatchSessionRecord
    @State private var confirming = false
    @State private var selection = Set<String>()
    @State private var confirmRevoke = false

    private var statusText: String {
        if record.revoked { return "Beendet" }
        if record.expiresAt <= Date() { return "Abgelaufen" }
        return "Offen bis " + record.expiresAt.formatted(date: .abbreviated, time: .shortened)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Stitch.Space.xs) {
            Text(record.title).font(Stitch.Face.headline).foregroundStyle(Stitch.ink)
            Text(statusText + " · " + "\(record.placeIDs.count) Orte").font(Stitch.Face.footnote).foregroundStyle(Stitch.inkSoft)
            if record.isOpen, let url = model.link(for: record) {
                ShareLink(item: url, subject: Text(record.title), message: Text("Stimme mit ab, du brauchst dafür keine App.")) {
                    Label("Link teilen", systemImage: "square.and.arrow.up")
                }.buttonStyle(StitchButton(primary: true))
                Button { UIPasteboard.general.string = url.absoluteString } label: { Label("Link kopieren", systemImage: "doc.on.doc") }
                    .buttonStyle(StitchButton())
            }
            if let results = record.lastResults {
                Text("\(results.voterCount) von \(results.maxVoters) Gästen haben abgestimmt").font(Stitch.Face.footnote).foregroundStyle(Stitch.inkSoft)
                ForEach(results.candidates) { candidate in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(candidate.title).font(Stitch.Face.subheadline.weight(.semibold)).foregroundStyle(Stitch.ink)
                        Text("Dafür \(candidate.yes) · Dagegen \(candidate.no)" + (candidate.yesNames.isEmpty ? "" : " · " + candidate.yesNames.joined(separator: ", ")))
                            .font(Stitch.Face.footnote).foregroundStyle(Stitch.inkSoft)
                        if record.promotedPlaceIDs.contains(candidate.placeID) {
                            Text("Übernommen").font(Stitch.Face.caption).foregroundStyle(Stitch.inkSoft)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            HStack {
                Button { Task { await model.refresh(record.sessionID) } } label: { Label("Ergebnis aktualisieren", systemImage: "arrow.clockwise") }
                    .buttonStyle(StitchButton())
                if let results = record.lastResults, !TravelMatchEngine.winners(in: results).isEmpty {
                    Button {
                        selection = Set(TravelMatchEngine.winners(in: results).map(\.placeID)); confirming = true
                    } label: { Label("Gewinner übernehmen", systemImage: "checkmark.seal") }.buttonStyle(StitchButton())
                }
            }
            if record.isOpen {
                Button("Abstimmung beenden", role: .destructive) { confirmRevoke = true }.buttonStyle(TextActionButton())
            } else {
                Button("Aus der Liste entfernen") { model.forget(record.sessionID) }.buttonStyle(TextActionButton())
            }
        }
        .padding(Stitch.Space.m).frame(maxWidth: .infinity, alignment: .leading)
        .background(Stitch.card, in: RoundedRectangle(cornerRadius: Stitch.Radius.card))
        .confirmationDialog("Abstimmung beenden?", isPresented: $confirmRevoke, titleVisibility: .visible) {
            Button("Beenden", role: .destructive) { Task { await model.revoke(record.sessionID) } }
        } message: { Text("Der Link funktioniert danach nicht mehr. Bereits abgegebene Stimmen bleiben für dich sichtbar.") }
        .sheet(isPresented: $confirming) {
            PromoteSheet(winners: record.lastResults.map { TravelMatchEngine.winners(in: $0) } ?? [], selection: $selection) {
                model.promote(placeIDs: Array(selection), from: record.sessionID)
            }
        }
    }
}

private struct PromoteSheet: View {
    @Environment(\.dismiss) private var dismiss
    let winners: [TravelMatchResults.Candidate]
    @Binding var selection: Set<String>
    let apply: () -> Void

    var body: some View {
        NavigationStack {
            List(winners) { winner in
                Toggle(isOn: Binding(get: { selection.contains(winner.placeID) },
                                     set: { if $0 { selection.insert(winner.placeID) } else { selection.remove(winner.placeID) } })) {
                    VStack(alignment: .leading) {
                        Text(winner.title).font(Stitch.Face.headline)
                        Text("Dafür \(winner.yes) · Dagegen \(winner.no)").font(Stitch.Face.footnote).foregroundStyle(Stitch.inkSoft)
                    }
                }
            }
            .navigationTitle("Gewinner übernehmen")
            .navigationBarTitleDisplayMode(.inline)
            .safeAreaInset(edge: .bottom) {
                Text("Die gewählten Orte werden in deinem Album als gesetzt markiert und mit deiner Zustimmung versehen.")
                    .font(Stitch.Face.footnote).foregroundStyle(Stitch.inkSoft).padding()
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Übernehmen") { apply(); dismiss() }.disabled(selection.isEmpty)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

private struct NewSessionSheet: View {
    @Environment(AlbumStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Bindable var model: TravelMatchModel
    @State private var title = ""
    @State private var hours = 72
    @State private var maxVoters = 20
    @State private var showAddress = false
    @State private var chosen = Set<String>()

    var body: some View {
        NavigationStack {
            Form {
                Section("Name") { TextField("z. B. Abendessen in Prag", text: $title) }
                Section("Orte (2 bis 30)") {
                    ForEach(model.candidatePlaces) { place in
                        Toggle(isOn: Binding(get: { chosen.contains(place.id) },
                                             set: { if $0 { chosen.insert(place.id) } else { chosen.remove(place.id) } })) {
                            VStack(alignment: .leading) { Text(place.title); Text(place.category).font(.footnote).foregroundStyle(.secondary) }
                        }
                        .disabled(!chosen.contains(place.id) && chosen.count >= 30)
                    }
                }
                Section {
                    Picker("Gültig für", selection: $hours) { Text("1 Tag").tag(24); Text("3 Tage").tag(72); Text("7 Tage").tag(168) }
                    Stepper("Höchstens \(maxVoters) Gäste", value: $maxVoters, in: 1...100)
                    Toggle("Adresse der Orte zeigen", isOn: $showAddress)
                } footer: {
                    Text("Gäste sehen nur Name, Kategorie und, wenn aktiviert, die Adresse der gewählten Orte. Keine Notizen, Fotos, Links oder Reisedaten.")
                }
                if let message = model.message { Section { Text(message).foregroundStyle(Stitch.warning) } }
            }
            .navigationTitle("Neue Abstimmung")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Erstellen") {
                        let places = model.candidatePlaces.filter { chosen.contains($0.id) }
                        Task { if await model.create(title: title, hours: hours, maxVoters: maxVoters, showAddress: showAddress, places: places) != nil { dismiss() } }
                    }
                    .disabled(model.busy || chosen.count < 2 || title.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear {
                model.message = nil
                if chosen.isEmpty {
                    chosen = Set(TravelMatchEngine.entries(places: store.places, me: store.me).filter { $0.tier != .passed && !$0.place.franked }.prefix(8).map(\.place.id))
                }
            }
        }
    }
}
