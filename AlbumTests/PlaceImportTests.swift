import CoreLocation
import XCTest
@testable import Album

private actor SearchGauge {
    private(set) var running = 0
    private(set) var peak = 0
    func enter() { running += 1; peak = max(peak, running) }
    func leave() { running -= 1 }
}

@MainActor final class PlaceImportTests: XCTestCase {
    private var roots: [URL] = []

    override func tearDown() async throws {
        for root in roots { try? FileManager.default.removeItem(at: root) }
        roots = []
    }

    private func prague() throws -> TrendCity { try XCTUnwrap(TrendCatalog.bundled?.city(for: "Prag")) }

    private func parse(_ text: String, city: String = "Prag") -> PlaceMentions {
        PlaceMentionParser.parse([text], city: TrendCatalog.bundled?.city(for: city), destination: city)
    }

    private func catalogIDs(_ mentions: PlaceMentions) -> [String] { mentions.catalog.map(\.place.id) }

    private func makeStore() throws -> (AlbumStore, URL) {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("PlaceImport-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        roots.append(root)
        let store = AlbumStore(root: root)
        store.data.places = []
        var trip = TripInfo()
        trip.destination = "Prag"
        XCTAssertTrue(store.updateTrip(trip))
        return (store, root)
    }

    private func makePost(_ store: AlbumStore, caption: String) throws -> CollectionEntry {
        let post = try store.addCollectionPost(text: "", url: "https://example.com/reel/\(UUID().uuidString)")
        XCTAssertTrue(store.updateCollectionMetadata(id: post.id, caption: caption))
        return post
    }

    // MARK: Parser

    func testPinsNumbersAndHeadingsWithCatalogFirst() {
        let mentions = parse("Unsere Tage in Prag 🇨🇿\n📍 Café Savoy, Vítězná 5\n📍 Kino Světozor\n1. Karlsbrücke früh am Morgen\n2. Bistro Dvanáct: bestes Frühstück\n3) Vnitroblock\n#prag #reisetipps")
        XCTAssertEqual(catalogIDs(mentions), ["prag-cafe-savoy", "prag-karlsbruecke"])
        XCTAssertEqual(mentions.others.map(\.name), ["Kino Světozor", "Bistro Dvanáct", "Vnitroblock"])
    }

    func testNumberedListInOneLineAndKeycaps() {
        let inline = parse("Top 3 in Prag: 1. Café Savoy 2. Lokál Dlouhááá 3. Manifesto Market")
        XCTAssertEqual(catalogIDs(inline), ["prag-cafe-savoy", "prag-lokal"])
        XCTAssertEqual(inline.others.map(\.name), ["Manifesto Market"])

        let keycaps = parse("1️⃣ Cross Club 2️⃣ Vinohradský Pivovar")
        XCTAssertEqual(catalogIDs(keycaps), ["prag-cross-club"])
        XCTAssertEqual(keycaps.others.map(\.name), ["Vinohradský Pivovar"])
    }

    func testHandlesAndHashtagsButNoCredits() {
        let mentions = parse("📍 @cafe_louvre\nthanks @lisa_travels\n📸 @max.foto\n@crossclubprague\n#cafesavoy")
        XCTAssertEqual(catalogIDs(mentions), ["prag-cross-club", "prag-cafe-savoy"])
        XCTAssertEqual(mentions.others.map(\.name), ["Cafe Louvre"])
    }

    func testCatalogNamesAreFoundInProse() {
        let mentions = parse("Gestern waren wir im Café Savoy und später auf der Karlsbrücke.")
        XCTAssertEqual(catalogIDs(mentions), ["prag-cafe-savoy", "prag-karlsbruecke"])
        XCTAssertTrue(mentions.others.isEmpty)
    }

    func testLongerNameIsNotTheCatalogPlaceInsideIt() {
        let mentions = parse("📍 Café Louvre\n📍 Louvre Museum", city: "Paris")
        XCTAssertEqual(catalogIDs(mentions), ["paris-louvre"])
        XCTAssertEqual(mentions.others.map(\.name), ["Café Louvre"])
    }

    func testOrdinaryWordsCitiesAndHeadingsAreNoPlaces() {
        XCTAssertEqual(parse("We had a walk in the park. Such a nice escape.", city: "Lissabon").count, 0)
        XCTAssertEqual(parse("📍 Prag\n📍 Tschechien\n1. Öffis fahren\n10 Things to do in Prague\nMeine Tipps für 3 Tage").count, 0)
    }

    func testTwoPlacesInOneEntry() {
        let mentions = parse("📍 Karlsbrücke und Kampa\n📍 Prager Burg und Goldenes Gässchen")
        XCTAssertEqual(catalogIDs(mentions), ["prag-karlsbruecke", "prag-goldenes-gaesschen"])
        XCTAssertEqual(mentions.others.map(\.name), ["Kampa"])
    }

    func testInstagramPreambleAndCallToActionAreRemoved() {
        let mentions = parse("1,234 likes, 56 comments - someone on May 1, 2026: \"Meine Liste\nKino Světozor\nPalác Lucerna\nFolgt mir für mehr\".")
        XCTAssertEqual(mentions.others.map(\.name), ["Kino Světozor", "Palác Lucerna"])
    }

    func testListsWorkWithoutCatalogCity() {
        let mentions = parse("Porto Liste:\n• Livraria Lello\n• Mercado do Bolhão\n• Ponte Dom Luís I", city: "Porto")
        XCTAssertTrue(mentions.catalog.isEmpty)
        XCTAssertEqual(mentions.others.map(\.name), ["Livraria Lello", "Mercado do Bolhão", "Ponte Dom Luís I"])
    }

    func testMentionsAreCappedAtForty() {
        let text = (1...60).map { "📍 Ort Nummer\($0)" }.joined(separator: "\n")
        XCTAssertEqual(parse(text).count, PlaceMentionParser.limit)
    }

    // MARK: Übernehmen

    func testImportSavesIdeasWithoutVoteAndLinksThemToThePost() async throws {
        let (store, root) = try makeStore()
        let post = try makePost(store, caption: "📍 Café Savoy\n📍 Karlsbrücke\n📍 Kino Světozor\n📍 Nirgendwo Bar")
        let search: PlaceImport.Search = { candidate, _ in
            guard candidate.query == "Kino Světozor" else { return nil }
            return CollectionPlaceSuggestion(id: candidate.id, candidate: candidate, name: "Kino Světozor", address: "Vodičkova 41, Praha",
                                             coordinate: CLLocationCoordinate2D(latitude: 50.0817, longitude: 14.4252))
        }
        let scan = store.scanPlaces(inPost: post.id)
        XCTAssertEqual(scan.rows.map(\.place.title), ["Café Savoy", "Karlsbrücke"])
        let result = await store.resolvePlaces(scan, postID: post.id, search: search)
        XCTAssertEqual(result.rows.map(\.place.title), ["Café Savoy", "Karlsbrücke", "Kino Světozor"])
        XCTAssertTrue(result.rows.allSatisfy(\.preselected))
        XCTAssertEqual(result.missing, ["Nirgendwo Bar"])
        XCTAssertTrue(store.places.isEmpty, "Suchen allein speichert nichts")

        XCTAssertEqual(store.importPlaces(result.rows.map(\.place), from: post.id), 3)
        XCTAssertEqual(store.places.count, 3)
        XCTAssertTrue(store.places.allSatisfy { $0.approvals.isEmpty && $0.passedBy.isEmpty && !$0.franked })
        XCTAssertTrue(store.places.allSatisfy { $0.sourceURL == post.url })
        XCTAssertEqual(store.collectionPlaces(for: post.id).count, 3)

        let restarted = AlbumStore(root: root)
        XCTAssertEqual(restarted.collectionPlaces(for: post.id).count, 3)
    }

    func testRepeatedImportSkipsDuplicatesAndBringsBackRemovedPlaces() throws {
        let (store, _) = try makeStore()
        let savoy = try XCTUnwrap(try prague().places.first { $0.id == "prag-cafe-savoy" })
        XCTAssertTrue(store.upsert(Place(title: "cafe savoy", lat: savoy.latitude, lng: savoy.longitude)))
        let post = try makePost(store, caption: "📍 Café Savoy\n📍 Karlsbrücke")

        let first = store.scanPlaces(inPost: post.id).rows
        XCTAssertEqual(first.map(\.status), [.existing, .new])
        XCTAssertEqual(first.map(\.preselected), [false, true])
        XCTAssertEqual(store.importPlaces(first.map(\.place), from: post.id), 1)
        XCTAssertEqual(store.importPlaces(first.map(\.place), from: post.id), 0)
        XCTAssertEqual(store.places.count, 2)

        var bridge = try XCTUnwrap(store.places.first { $0.id == "trend-prag-karlsbruecke" })
        bridge.deleted = true
        XCTAssertTrue(store.upsert(bridge))
        let again = store.scanPlaces(inPost: post.id).rows
        XCTAssertEqual(again.map(\.status), [.existing, .removed])
        XCTAssertEqual(again.map(\.preselected), [false, false])
        XCTAssertEqual(store.importPlaces([again[1].place], from: post.id), 1)
        XCTAssertEqual(store.places.count, 2)
        XCTAssertEqual(store.data.places.count, 2)
    }

    func testSameNameFarApartStaysSeparate() {
        let here = Place(title: "Costa Coffee", lat: 50.08, lng: 14.42)
        XCTAssertTrue(PlaceImport.isSame(here, Place(title: "costa coffee", lat: 50.0805, lng: 14.4205)))
        XCTAssertFalse(PlaceImport.isSame(here, Place(title: "Costa Coffee", lat: 50.10, lng: 14.45)))
        XCTAssertFalse(PlaceImport.isSame(here, Place(title: "Costa Bar", lat: 50.08, lng: 14.42)))
    }

    func testFailedSaveLeavesNeitherIdeaNorLink() throws {
        let (store, _) = try makeStore()
        let post = try makePost(store, caption: "📍 Café Savoy")
        let entries = store.data.collectionEntries
        store.stopOwnedCallbacks()
        XCTAssertNil(store.importPlaces(store.scanPlaces(inPost: post.id).rows.map(\.place), from: post.id))
        XCTAssertTrue(store.places.isEmpty)
        XCTAssertEqual(store.data.collectionEntries, entries)
    }

    func testSearchKeepsOrderAndRunsAtMostThreeAtOnce() async {
        let gauge = SearchGauge()
        let candidates = (1...10).map { CollectionPlaceCandidate(id: "\($0)", query: "Ort \($0)", context: "") }
        let context = TripRegionContext(name: "Prag", region: nil, preferredLanguageCode: nil, source: .destinationOnly)
        let found = await PlaceImport.searchAll(candidates, context: context) { candidate, _ in
            await gauge.enter()
            try? await Task.sleep(for: .milliseconds(20))
            await gauge.leave()
            return CollectionPlaceSuggestion(id: candidate.id, candidate: candidate, name: candidate.query, address: "",
                                             coordinate: CLLocationCoordinate2D(latitude: 50, longitude: 14))
        }
        XCTAssertEqual(found.map { $0?.name }, candidates.map { $0.query })
        let peak = await gauge.peak
        XCTAssertGreaterThan(peak, 1)
        XCTAssertLessThanOrEqual(peak, PlaceImport.parallelSearches)
    }
}
