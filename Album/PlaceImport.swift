import CoreLocation
import Foundation
import MapKit

enum PlaceImportStatus: Equatable {
    case new, existing, removed
}

/// Eine Zeile der Prüfliste.
struct PlaceImportRow: Identifiable, Equatable {
    /// Die Idee, die beim Übernehmen gespeichert wird.
    let place: Place
    /// Adresse oder Beleg aus der Liste der Reisestadt.
    let detail: String
    /// Textstelle im Beitrag.
    let evidence: String
    let status: PlaceImportStatus
    /// Sichere Treffer sind vorab angehakt.
    let sure: Bool

    var id: String { place.id }
    var preselected: Bool { sure && status == .new }
}

/// Was der Beitrag ohne Netz hergibt und was Apple Karten noch suchen muss.
struct PlaceImportScan {
    struct Open {
        let mention: PlaceMention
        let sure: Bool
    }

    var rows: [PlaceImportRow] = []
    var open: [Open] = []
    var context = TripRegionContext(name: nil, region: nil, preferredLanguageCode: nil, source: .none)
}

struct PlaceImportResult: Equatable {
    var rows: [PlaceImportRow]
    /// Genannte Namen, zu denen Apple Karten nichts Passendes hat.
    var missing: [String]
}

enum PlaceImport {
    typealias Search = @Sendable (CollectionPlaceCandidate, TripRegionContext) async -> CollectionPlaceSuggestion?

    /// Apple Maps drosselt bei vielen Anfragen gleichzeitig.
    static let parallelSearches = 3

    static let mapSearch: Search = { candidate, context in
        await CollectionPlaceResolver.resolve([candidate], context: context, limit: 1).first
    }

    /// Gleiche Kennung, oder gleicher Name an derselben Stelle. Filialen und Nachbarn bleiben getrennt.
    static func isSame(_ left: Place, _ right: Place) -> Bool {
        if left.id == right.id { return true }
        let name = PlaceMentionParser.normalized(left.title).replacingOccurrences(of: " ", with: "")
        guard !name.isEmpty, name == PlaceMentionParser.normalized(right.title).replacingOccurrences(of: " ", with: "") else { return false }
        guard let a = left.coordinate, let b = right.coordinate else { return true }
        return CLLocation(latitude: a.latitude, longitude: a.longitude)
            .distance(from: CLLocation(latitude: b.latitude, longitude: b.longitude)) <= 250
    }

    /// Vorhandene Orte haben Vorrang vor entfernten.
    static func match(_ place: Place, in places: [Place]) -> Place? {
        places.first { !$0.deleted && isSame($0, place) } ?? places.first { $0.deleted && isSame($0, place) }
    }

    static func status(of place: Place, in places: [Place]) -> PlaceImportStatus {
        guard let found = match(place, in: places) else { return .new }
        return found.deleted ? .removed : .existing
    }

    /// Sucht alle offenen Namen, höchstens drei gleichzeitig. Das Ergebnis behält die Reihenfolge.
    static func searchAll(_ candidates: [CollectionPlaceCandidate], context: TripRegionContext, using lookup: @escaping Search) async -> [CollectionPlaceSuggestion?] {
        var found = [CollectionPlaceSuggestion?](repeating: nil, count: candidates.count)
        await withTaskGroup(of: (Int, CollectionPlaceSuggestion?).self) { group in
            var pending = candidates.enumerated().makeIterator()
            for _ in 0..<parallelSearches {
                guard let next = pending.next() else { break }
                group.addTask {
                    let suggestion = await lookup(next.element, context)
                    return (next.offset, suggestion)
                }
            }
            while let (index, suggestion) = await group.next() {
                found[index] = suggestion
                guard !Task.isCancelled, let next = pending.next() else { continue }
                group.addTask {
                    let suggestion = await lookup(next.element, context)
                    return (next.offset, suggestion)
                }
            }
        }
        return found
    }
}

@MainActor
extension AlbumStore {
    /// Erster Schritt ohne Netz: Text lesen und mit der Liste der Reisestadt abgleichen.
    func scanPlaces(inPost postID: String, catalog: TrendCatalog? = TrendCatalog.bundled) -> PlaceImportScan {
        var scan = PlaceImportScan()
        guard let post = data.collectionEntries.first(where: { $0.id == postID && $0.kind == .post && !$0.deleted }) else { return scan }
        let destination = data.trip.destination?.nilIfEmpty ?? data.trip.title?.nilIfEmpty
        let city = destination.flatMap { catalog?.city(for: $0) }

        scan.context = tripRegionContext
        if scan.context.region == nil, let city {
            scan.context.region = MKCoordinateRegion(center: .init(latitude: city.latitude, longitude: city.longitude),
                                                     span: .init(latitudeDelta: 0.2, longitudeDelta: 0.2))
        }

        let caption = post.caption?.nilIfEmpty
        // Der Titel ist oft nur der gekürzte Anfang des Begleittexts.
        // Überschriften wie „… auf Instagram“ oder „TikTok-Link“ nennen keinen Ort.
        let title = post.displayTitle?.nilIfEmpty.flatMap { value -> String? in
            let key = PlaceMentionParser.normalized(value)
            if key.contains("instagram") || key.contains("tiktok") || caption?.contains(value) == true { return nil }
            return value
        }
        let notes = ([post.text] + collectionComments(for: postID).map(\.text)).compactMap { $0?.nilIfEmpty }
        let texts = [caption, title].compactMap { $0 } + notes
        let mentions = PlaceMentionParser.parse(texts, city: city, destination: destination)

        let link = post.url ?? post.canonicalURL ?? ""
        for hit in mentions.catalog {
            guard let city else { break }
            var place = trendIdea(hit.place, in: city)
            place.sourceURL = link
            addRow(PlaceImportRow(place: place, detail: city.reason(for: hit.place) ?? hit.place.theme.title,
                                  evidence: hit.evidence, status: PlaceImport.status(of: place, in: data.places), sure: true), to: &scan.rows)
        }
        scan.open = mentions.others.map { PlaceImportScan.Open(mention: $0, sure: true) }

        // Fließtext ohne Liste: die einfache Erkennung schlägt vor, angehakt wird nichts davon.
        if mentions.count < 2 {
            var known = mentions.others.map(\.id) + mentions.catalog.map { PlaceMentionParser.normalized($0.place.name) }
            let guesses = CollectionPlaceExtractor.candidates(title: title, caption: caption, comments: notes)
            for guess in guesses where scan.open.count < 6 {
                let key = " " + PlaceMentionParser.normalized(guess.query) + " "
                guard !known.contains(where: { key.contains(" \($0) ") || " \($0) ".contains(key) }) else { continue }
                known.append(PlaceMentionParser.normalized(guess.query))
                scan.open.append(PlaceImportScan.Open(mention: PlaceMention(name: guess.query, evidence: String(guess.context.prefix(120))), sure: false))
            }
        }
        return scan
    }

    /// Zweiter Schritt: die übrigen Namen bei Apple Karten suchen.
    func resolvePlaces(_ scan: PlaceImportScan, postID: String, search: @escaping PlaceImport.Search = PlaceImport.mapSearch) async -> PlaceImportResult {
        let candidates = scan.open.map { CollectionPlaceCandidate(id: $0.mention.id, query: $0.mention.name, context: $0.mention.evidence) }
        let found = await PlaceImport.searchAll(candidates, context: scan.context, using: search)
        var result = PlaceImportResult(rows: scan.rows, missing: [])
        let post = data.collectionEntries.first { $0.id == postID }
        let link = post?.url ?? post?.canonicalURL ?? ""
        for (entry, suggestion) in zip(scan.open, found) {
            guard let suggestion else {
                if entry.sure { result.missing.append(entry.mention.name) }
                continue
            }
            let place = Place(title: suggestion.name, note: "Aus dem Beitrag: \(entry.mention.evidence)", sourceURL: link, author: me,
                              address: suggestion.address, lat: suggestion.coordinate.latitude, lng: suggestion.coordinate.longitude)
            addRow(PlaceImportRow(place: place, detail: suggestion.address, evidence: entry.mention.evidence,
                                  status: PlaceImport.status(of: place, in: data.places), sure: entry.sure), to: &result.rows)
        }
        return result
    }

    /// Speichert neue Ideen ohne Stimme und verknüpft sie mit dem Beitrag, alle oder keine.
    /// Vorhandene Orte werden übersprungen, früher entfernte kommen zurück. Liefert die Zahl der gespeicherten Orte.
    func importPlaces(_ inputs: [Place], from postID: String) -> Int? {
        guard data.collectionEntries.contains(where: { $0.id == postID && $0.kind == .post && !$0.deleted }) else { return nil }
        var changes: [Place] = []
        for input in inputs {
            guard !changes.contains(where: { PlaceImport.isSame($0, input) }) else { continue }
            guard let found = PlaceImport.match(input, in: data.places) else {
                changes.append(input)
                continue
            }
            if found.deleted { changes.append(Self.reopened(found)) }
        }
        guard !changes.isEmpty else { return 0 }

        let previous = data
        let token = UUID().uuidString
        for place in changes {
            let link = CollectionEntry.placeLink(postID: postID, placeID: place.id, authorID: participantID, authorName: me)
            if let index = data.collectionEntries.firstIndex(where: { $0.id == link.id }) {
                data.collectionEntries[index] = link
            } else {
                data.collectionEntries.append(link)
            }
            data.collectionSync[link.id] = CollectionSyncMetadata(serverVersion: data.collectionSync[link.id]?.serverVersion, mutationToken: token, lastErrorCode: nil)
            data.dirty.insert("collection:" + link.id)
        }
        // `saveTogether` schreibt Orte und Verknüpfungen mit derselben Datei.
        guard saveTogether(changes) else {
            data = previous
            return nil
        }
        return changes.count
    }

    private func addRow(_ row: PlaceImportRow, to rows: inout [PlaceImportRow]) {
        if !rows.contains(where: { PlaceImport.isSame($0.place, row.place) }) { rows.append(row) }
    }
}
