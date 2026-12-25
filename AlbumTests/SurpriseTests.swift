import XCTest
@testable import Album

@MainActor final class SurpriseTests: XCTestCase {
    private var roots: [URL] = []

    override func tearDown() async throws {
        for root in roots { try? FileManager.default.removeItem(at: root) }
        roots = []
    }

    /// Stadt mit je einem Ort pro Thema in der Liste, in dieser Reihenfolge.
    private func city(_ id: String, _ themes: [TrendTheme], counts: [Int?] = []) -> TrendCity {
        let places = themes.enumerated().map { index, theme in
            TrendPlace(id: "\(id)-\(index)", name: "\(id) \(index)", theme: theme, latitude: 0, longitude: 0, note: "Test",
                       videoCount: index < counts.count ? counts[index] : nil, signal: nil, sourceID: nil)
        }
        return TrendCity(id: id, name: id, country: "Testland", aliases: [], timeZoneIdentifier: "Europe/Berlin",
                         latitude: 0, longitude: 0, videoTotal: nil, sources: [], places: places, trips: [])
    }

    private func ids(_ moods: Set<SurpriseMood>, _ cities: [TrendCity]) -> [String] {
        SurpriseRanking.suggestions(for: moods, in: cities).map(\.id)
    }

    // MARK: Sortierung

    func testShareCountsMoreThanNumberOfPlaces() {
        // 3 von 10 sind weniger als 2 von 4.
        let many = city("viele", [.view, .view, .view] + Array(repeating: .food, count: 7))
        let dense = city("dicht", [.view, .view, .food, .food])
        XCTAssertEqual(ids([.view], [many, dense]), ["dicht", "viele"])
    }

    func testEqualSharesPreferMorePlacesThenCatalogOrder() {
        let small = city("klein", [.view, .food])
        let big = city("gross", [.view, .view, .food, .food])
        let second = city("zweite", [.food, .view])
        XCTAssertEqual(ids([.view], [small, big, second]), ["gross", "klein", "zweite"])
        XCTAssertEqual(ids([.view], [second, big, small]), ["gross", "zweite", "klein"])
    }

    func testSeveralMoodsAddUpAndCitiesWithoutMatchAreLeftOut() {
        let art = city("kunst", [.culture, .shopping, .shopping, .shopping])
        let both = city("beides", [.culture, .view, .shopping, .shopping])
        let unrelated = city("nichts", [.food, .cafes])
        XCTAssertEqual(ids([.art], [unrelated, art, both]), ["kunst", "beides"])
        XCTAssertEqual(ids([.art, .view], [unrelated, art, both]), ["beides", "kunst"])
        XCTAssertEqual(ids([], [art, both, unrelated]), [])
    }

    func testMatchingPlacesShowTheMostSeenFirst() throws {
        let one = city("eins", [.food, .view, .cafes, .food, .food], counts: [1, 9, 5, nil, 7])
        let suggestion = try XCTUnwrap(SurpriseRanking.suggestions(for: [.food], in: [one]).first)
        XCTAssertEqual(suggestion.matching.map(\.id), ["eins-4", "eins-2", "eins-0", "eins-3"])
        XCTAssertEqual(suggestion.examples, "eins 4, eins 2, eins 0")
        XCTAssertEqual(suggestion.reason, "4 von 5 Orten in unserer Liste passen zu deiner Wahl.")
    }

    func testEveryThemeBelongsToExactlyOneMood() {
        let themes = SurpriseMood.allCases.flatMap { Array($0.themes) }
        XCTAssertEqual(themes.count, TrendTheme.allCases.count)
        XCTAssertEqual(Set(themes), Set(TrendTheme.allCases))
    }

    func testBundledCatalogIsSortedByShareForEveryMood() throws {
        let cities = try XCTUnwrap(TrendCatalog.bundled).cities
        for mood in SurpriseMood.allCases {
            let found = SurpriseRanking.suggestions(for: [mood], in: cities)
            XCTAssertFalse(found.isEmpty, mood.id)
            XCTAssertEqual(found.map(\.id), ids([mood], cities), mood.id)
            let shares = found.map { Double($0.matching.count) / Double($0.city.places.count) }
            XCTAssertEqual(shares, shares.sorted(by: >), mood.id)
        }
    }

    // MARK: Stapel

    func testDeckRemembersAnswersAndUndoesTheLast() throws {
        let cities = [city("a", [.view]), city("b", [.view]), city("c", [.view])]
        var deck = SurpriseDeck(cards: SurpriseRanking.suggestions(for: [.view], in: cities))
        XCTAssertNil(deck.destination(picked: nil))
        deck.answer(true)
        deck.answer(false)
        deck.answer(true)
        deck.answer(true)
        XCTAssertNil(deck.current)
        XCTAssertEqual(deck.answers.count, 3)
        XCTAssertEqual(deck.liked.map(\.id), ["a", "c"])
        XCTAssertEqual(deck.destination(picked: nil)?.id, "c")
        XCTAssertEqual(deck.destination(picked: "a")?.id, "a")
        deck.undo()
        XCTAssertEqual(deck.current?.id, "c")
        XCTAssertEqual(deck.destination(picked: "c")?.id, "a")
        deck.undo()
        deck.undo()
        deck.undo()
        XCTAssertEqual(deck.current?.id, "a")
        XCTAssertEqual(deck.upcoming?.id, "b")
    }

    // MARK: Neue Reise

    func testGoingCreatesAndOpensATripThatFindsItsReadyTrips() throws {
        let catalog = try XCTUnwrap(TrendCatalog.bundled)
        for city in catalog.cities { XCTAssertEqual(catalog.city(for: city.name)?.id, city.id) }

        let root = FileManager.default.temporaryDirectory.appendingPathComponent("Surprise-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        roots.append(root)
        let library = TripLibrary(root: root.appendingPathComponent("AlbumLibrary"),
                                  legacyRoot: root.appendingPathComponent("Album"),
                                  shareInbox: ShareInbox(root: root.appendingPathComponent("share")))
        let rome = try XCTUnwrap(catalog.city(for: "Rom"))
        XCTAssertTrue(library.startSurpriseTrip(to: rome))
        let store = try XCTUnwrap(library.activeStore)
        XCTAssertEqual(store.data.trip.destination, "Rom")
        XCTAssertNil(store.data.trip.startDate)
        XCTAssertTrue(store.places.isEmpty)
        XCTAssertTrue(library.takeReadyTripsRequest())
        XCTAssertFalse(library.takeReadyTripsRequest())
    }
}
