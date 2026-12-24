import XCTest
@testable import Album

@MainActor final class TravelMatchTests: XCTestCase {
    private func place(_ id: String, yes: [String] = [], no: [String] = [], franked: Bool = false, address: String = "") -> Place {
        Place(id: id, title: id.uppercased(), category: "Café", address: address, franked: franked,
              approvals: yes, passedBy: no, updatedAt: Date(timeIntervalSince1970: 1_700_000_000))
    }

    private func makeStore(_ places: [Place]) -> AlbumStore {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("TravelMatch-\(UUID().uuidString)")
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let store = AlbumStore(root: directory, shareInbox: ShareInbox(root: directory))
        store.myName = "Luke"
        store.data.places = places
        return store
    }

    // MARK: Matches

    func testTiersFollowApprovalsAndPasses() {
        let entries = TravelMatchEngine.entries(places: [
            place("a", yes: ["Luke", "Anna"]), place("b", yes: ["Luke"], no: ["Anna"]), place("c", yes: ["Luke"]),
            place("d", no: ["Anna"]), place("e"),
        ], me: "Luke")
        XCTAssertEqual(entries.map(\.place.id), ["a", "b", "c", "d"], "ohne Stimme kein Eintrag; Match zuerst, Abgelehnt zuletzt")
        XCTAssertEqual(entries.map(\.tier), [.match, .contested, .solo, .passed])
    }

    func testDuplicateNamesAndOverlapDoNotInflateTheMatch() {
        let entries = TravelMatchEngine.entries(places: [place("a", yes: ["Luke", "Luke"], no: ["Luke"])], me: "Luke")
        XCTAssertEqual(entries.first?.tier, .solo, "doppelter Name zählt einmal; wer zustimmt, hat nicht zugleich abgelehnt")
        XCTAssertEqual(entries.first?.no, [])
    }

    func testPendingParticipantsComeFromAllVotes() {
        let entries = TravelMatchEngine.entries(places: [place("a", yes: ["Luke", "Anna"]), place("b", yes: ["Ben"])], me: "Luke")
        XCTAssertEqual(entries.first { $0.place.id == "a" }?.pending, ["Ben"])
        XCTAssertEqual(entries.first { $0.place.id == "b" }?.pending, ["Luke", "Anna"])
    }

    func testDeletedPlacesAreIgnored() {
        var gone = place("x", yes: ["Luke", "Anna"]); gone.deleted = true
        XCTAssertTrue(TravelMatchEngine.entries(places: [gone], me: "Luke").isEmpty)
    }

    func testSuggestionPicksBestOpenMatchAndExplainsIt() {
        var planned = place("planned", yes: ["Luke", "Anna", "Ben"], franked: true); planned.plannedDate = TripDay(rawValue: "2026-10-05")
        let suggestion = TravelMatchEngine.suggestion(places: [planned, place("good", yes: ["Luke", "Anna"]), place("better", yes: ["Luke", "Anna", "Ben"])], me: "Luke")
        XCTAssertEqual(suggestion?.entry.place.id, "better")
        XCTAssertEqual(suggestion?.reason, "Alle 3 sind dafür.")
    }

    func testSuggestionFallsBackToSingleVoteAndNeverToVetoedPlaces() {
        XCTAssertEqual(TravelMatchEngine.suggestion(places: [place("solo", yes: ["Luke"])], me: "Luke")?.entry.place.id, "solo")
        XCTAssertNil(TravelMatchEngine.suggestion(places: [place("nein", yes: ["Luke"], no: ["Anna"]), place("weg", no: ["Luke"])], me: "Luke"))
        XCTAssertNil(TravelMatchEngine.suggestion(places: [], me: "Luke"))
    }

    // MARK: Gäste-Ergebnis

    private func results(_ rows: [(String, Int, Int)]) -> TravelMatchResults {
        TravelMatchResults(sessionID: "s", title: "T", status: "open", voterCount: 3, maxVoters: 20,
                           candidates: rows.map { .init(placeID: $0.0, title: $0.0, yes: $0.1, no: $0.2, yesNames: [], noNames: []) })
    }

    func testWinnersNeedMoreYesThanNoAndAreRanked() {
        let winners = TravelMatchEngine.winners(in: results([("a", 1, 1), ("b", 3, 0), ("c", 2, 0), ("d", 0, 2), ("e", 0, 0)]))
        XCTAssertEqual(winners.map(\.placeID), ["b", "c"])
        XCTAssertEqual(TravelMatchEngine.winners(in: results([("a", 5, 0), ("b", 4, 0), ("c", 3, 0)]), limit: 2).map(\.placeID), ["a", "b"])
    }

    func testResultsDecodeServerPayload() throws {
        let json = #"{"session_id":"s","title":"T","status":"open","expires_at":"2026-12-16T10:00:00.123456+00:00","max_voters":20,"show_address":false,"voter_count":2,"candidates":[{"place_id":"p1","title":"Café","yes":2,"no":0,"yes_names":["Anna","Ben"],"no_names":[]}]}"#
        let decoded = try JSONDecoder().decode(TravelMatchResults.self, from: Data(json.utf8))
        XCTAssertEqual(decoded.candidates.first?.yesNames, ["Anna", "Ben"])
        XCTAssertEqual(decoded.voterCount, 2)
    }

    func testCreateResponseParsesMicrosecondAndMillisecondDates() throws {
        for stamp in ["2026-12-16T10:00:00.123Z", "2026-12-16T10:00:00.123456+00:00", "2026-12-16T10:00:00Z"] {
            let json = #"{"session_id":"s","token":"t","expires_at":"\#(stamp)"}"#
            XCTAssertNoThrow(try JSONDecoder().decode(TravelMatchCreated.self, from: Data(json.utf8)), stamp)
        }
        XCTAssertThrowsError(try JSONDecoder().decode(TravelMatchCreated.self, from: Data(#"{"session_id":"s","token":"t","expires_at":"morgen"}"#.utf8)))
    }

    // MARK: Link

    func testLinkPutsTokenInFragmentOnlyAndRequiresHTTPS() throws {
        let link = try XCTUnwrap(TravelMatchLink.make(base: URL(string: "https://match.example.com/m/")!, token: "abc-DEF_123"))
        XCTAssertEqual(link.absoluteString, "https://match.example.com/m/#t=abc-DEF_123")
        XCTAssertNil(link.query)
        XCTAssertNil(TravelMatchLink.make(base: URL(string: "http://match.example.com/")!, token: "x"))
    }

    func testGuestPageRequiresConfiguredHosting() {
        XCTAssertEqual(TravelMatchLink.guestPageBase(bundle: Bundle(for: Self.self)), nil, "Test-Bundle hat weder Seite noch Supabase-Adresse")
    }

    // MARK: Lokale Runden

    func testSessionStoreRoundTripKeepsToken() {
        let store = makeStore([])
        let record = TravelMatchSessionRecord(sessionID: "s1", token: "tok", title: "Abend", createdAt: Date(timeIntervalSince1970: 1_800_000_000),
                                              expiresAt: Date(timeIntervalSince1970: 1_800_100_000), placeIDs: ["a", "b"])
        XCTAssertTrue(TravelMatchSessionStore.save([record], root: store.root))
        XCTAssertEqual(TravelMatchSessionStore.load(root: store.root), [record])
        XCTAssertTrue(TravelMatchSessionStore.load(root: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)).isEmpty)
    }

    // MARK: Modell mit Testdienst

    @MainActor private final class FakeService: TravelMatchService {
        var created: [TravelMatchCreateRequest] = []
        var nextResults: TravelMatchResults?
        var error: TravelMatchError?
        var revoked: [String] = []
        func create(_ request: TravelMatchCreateRequest) async throws -> TravelMatchCreated {
            if let error { throw error }
            created.append(request)
            return TravelMatchCreated(sessionID: "s1", token: "token-token-token-token-token", expiresAt: Date().addingTimeInterval(3600))
        }
        func results(sessionID: String) async throws -> TravelMatchResults {
            if let error { throw error }
            return nextResults!
        }
        func revoke(sessionID: String) async throws { revoked.append(sessionID) }
    }

    func testModelCreateStoresRecordAndRejectsTooFewPlaces() async {
        let store = makeStore([place("a"), place("b"), place("c")])
        let service = FakeService()
        let model = TravelMatchModel(store: store, service: service)
        let none = await model.create(title: "x", hours: 24, maxVoters: 5, showAddress: false, places: Array(store.places.prefix(1)))
        XCTAssertNil(none); XCTAssertTrue(service.created.isEmpty); XCTAssertNotNil(model.message)
        let record = await model.create(title: "  Abend  ", hours: 24, maxVoters: 5, showAddress: false, places: Array(store.places.prefix(2)))
        XCTAssertEqual(record?.title, "Abend")
        XCTAssertEqual(service.created.first?.places.count, 2)
        XCTAssertEqual(TravelMatchSessionStore.load(root: store.root).first?.token, "token-token-token-token-token")
    }

    func testUnsavedInvitationIsRevokedBeforeItCanBeShared() async throws {
        let store = makeStore([])
        let url = TravelMatchSessionStore.url(root:store.root)
        try FileManager.default.createDirectory(at:url,withIntermediateDirectories:true)
        let service = FakeService()
        let model = TravelMatchModel(store:store,service:service)
        let created = await model.create(title:"Abend",hours:1,maxVoters:2,showAddress:false,
                                         places:[Place(title:"Markt"),Place(title:"Park")])
        XCTAssertNil(created)
        XCTAssertTrue(model.sessions.isEmpty)
        XCTAssertEqual(service.revoked, ["s1"])
        XCTAssertNotNil(model.message)
    }

    func testServerErrorsSurfaceWithoutCreatingRecords() async {
        let store = makeStore([place("a"), place("b")])
        let service = FakeService(); service.error = .limit
        let model = TravelMatchModel(store: store, service: service)
        let record = await model.create(title: "x", hours: 24, maxVoters: 5, showAddress: false, places: store.places)
        XCTAssertNil(record)
        XCTAssertEqual(model.message, TravelMatchError.limit.errorDescription)
        XCTAssertTrue(model.sessions.isEmpty)
    }

    func testRefreshCachesResultsForTheMiniatureAndPostsNotification() async throws {
        let store = makeStore([place("a"), place("b")])
        let service = FakeService(); let model = TravelMatchModel(store: store, service: service)
        _ = await model.create(title: "x", hours: 24, maxVoters: 5, showAddress: false, places: store.places)
        service.nextResults = results([("a", 3, 0), ("b", 0, 2)])
        let posted = expectation(forNotification: .travelMatchDidChange, object: store.root)
        await model.refresh("s1")
        await fulfillment(of: [posted], timeout: 1)
        let highlights = TravelMatchEngine.highlights(store: store)
        XCTAssertEqual(highlights.map(\.placeID), ["a"])
        XCTAssertEqual(highlights.first?.source, .guests)
    }

    func testRevokeSurvivesServerForgettingTheSession() async {
        let store = makeStore([place("a"), place("b")])
        let service = FakeService(); let model = TravelMatchModel(store: store, service: service)
        _ = await model.create(title: "x", hours: 24, maxVoters: 5, showAddress: false, places: store.places)
        await model.revoke("s1")
        XCTAssertEqual(service.revoked, ["s1"])
        XCTAssertTrue(model.sessions[0].revoked)
        XCTAssertFalse(model.sessions[0].isOpen)
        model.forget("s1")
        XCTAssertTrue(model.sessions.isEmpty)
    }

    func testPromoteMarksPlacesAsSetWithOwnApprovalAndNoGuestNames() async {
        let store = makeStore([place("a"), place("b"), place("c", yes: ["Anna"])])
        let model = TravelMatchModel(store: store, service: FakeService())
        _ = await model.create(title: "x", hours: 24, maxVoters: 5, showAddress: false, places: store.places)
        XCTAssertEqual(model.promote(placeIDs: ["a", "missing"], from: "s1"), 1)
        let promoted = try! XCTUnwrap(store.places.first { $0.id == "a" })
        XCTAssertTrue(promoted.franked)
        XCTAssertEqual(promoted.approvals, ["Luke"])
        XCTAssertEqual(store.places.first { $0.id == "b" }?.franked, false)
        XCTAssertEqual(model.sessions[0].promotedPlaceIDs, ["a"])
        XCTAssertEqual(model.promote(placeIDs: ["a", "a"], from: "s1"), 0)
        XCTAssertEqual(model.promote(placeIDs: ["b"], from: "another"), 0)
    }

    func testCandidatesExcludeVisitedAndDeletedPlaces() {
        var visited = place("v"); visited.visited = true
        var deleted = place("d"); deleted.deleted = true
        let model = TravelMatchModel(store: makeStore([place("a"), visited, deleted, place("f", franked: true)]), service: FakeService())
        XCTAssertEqual(model.candidatePlaces.map(\.id), ["a", "f"], "offene Ideen vor bereits gesetzten")
    }
}
