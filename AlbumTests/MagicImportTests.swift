import XCTest
@testable import Album

@MainActor
final class MagicImportTests: XCTestCase {
    private var root: URL!
    private var defaults: UserDefaults!
    private let suite = "magic-import-" + UUID().uuidString

    override func setUpWithError() throws {
        try super.setUpWithError()
        root = FileManager.default.temporaryDirectory.appendingPathComponent(suite, isDirectory: true)
        defaults = try XCTUnwrap(UserDefaults(suiteName:suite))
    }

    override func tearDownWithError() throws {
        defaults?.removePersistentDomain(forName:suite)
        try? FileManager.default.removeItem(at: root)
        try super.tearDownWithError()
    }

    func testViewCanBeCreatedWithoutArguments() {
        _ = MagicImportView()
    }

    func testMissingPreviewStillFindsAPlaceInThePastedText() throws {
        let fields = MagicImportText.caption(title: nil, description: nil, paste: "Karlsbrücke: morgens", recognized: "")
        XCTAssertNil(fields.title)
        let candidates = CollectionPlaceExtractor.candidates(title: fields.title, caption: fields.body, comments: [])
        XCTAssertTrue(candidates.contains { $0.query == "Karlsbrücke" })
        let proposal = try XCTUnwrap(MagicImportPlanner.proposals(
            candidates: candidates.filter { $0.query == "Karlsbrücke" },
            outcomes: Dictionary(uniqueKeysWithValues: candidates.filter { $0.query == "Karlsbrücke" }.map { ($0.id, resolved("Karlsbrücke", "Prag", 50.0865, 14.4114)) }),
            places: []
        ).first)
        XCTAssertEqual(proposal.confidence, .sure)
        XCTAssertTrue(proposal.confirmed)
        XCTAssertEqual(MagicImportPlanner.ideas(from: [proposal], sourceURL: "", sourceNote: "").map(\.title), ["Karlsbrücke"])
    }

    func testBroadCityTextDoesNotBecomeAnIdea() {
        let candidates = CollectionPlaceExtractor.candidates(title: "Prag", caption: "Wochenende in Prag", comments: [])
        XCTAssertFalse(candidates.contains { MagicImportDuplicates.fold($0.query) == "prag" })
    }

    func testAmbiguousMatchWaitsForAChoiceAndSureMatchCanBeCleared() {
        let candidate = CollectionPlaceCandidate(id: "cafe", query: "Café Savoy", context: "Café Savoy")
        let outcome = PlaceResolutionOutcome.needsReview([
            mapItem("a", "Café Savoy", "Prag 1", 50.08, 14.41),
            mapItem("b", "Café Savoy", "Prag 2", 50.09, 14.42)
        ], .ambiguous)
        var proposal = MagicImportPlanner.proposals(candidates: [candidate], outcomes: ["cafe": outcome], places: []).first!
        XCTAssertEqual(proposal.confidence, .ambiguous)
        XCTAssertFalse(proposal.confirmed)
        XCTAssertTrue(MagicImportPlanner.ideas(from: [proposal], sourceURL: "", sourceNote: "").isEmpty)
        proposal.choose("a")
        XCTAssertTrue(proposal.confirmed)
        XCTAssertEqual(MagicImportPlanner.ideas(from: [proposal], sourceURL: "https://example.com/a", sourceNote: "Quelle: Ada").first?.title, "Café Savoy")
        XCTAssertEqual(MagicImportPlanner.ideas(from: [proposal], sourceURL: "", sourceNote: "Quelle: Ada").first?.note, "Quelle: Ada")
        proposal.choose("a")
        XCTAssertFalse(proposal.confirmed)

        var sure = MagicImportPlanner.proposals(
            candidates: [candidate],
            outcomes: ["cafe": resolved("Café Savoy", "Vítězná 5", 50.08, 14.40)],
            places: []
        ).first!
        XCTAssertTrue(sure.confirmed)
        sure.setConfirmed(false)
        XCTAssertTrue(MagicImportPlanner.ideas(from: [sure], sourceURL: "", sourceNote: "").isEmpty)
    }

    func testMissingDestinationAndUnavailableStayUnconfirmedUntilRemembered() {
        let candidate = CollectionPlaceCandidate(id: "burg", query: "Prager Burg", context: "Prager Burg")
        let missing = MagicImportPlanner.proposals(
            candidates: [candidate],
            outcomes: ["burg": .needsReview([], .missingContext)],
            places: []
        ).first!
        XCTAssertEqual(missing.confidence, .needsDestination)
        XCTAssertFalse(missing.confirmed)
        var remembered = missing
        remembered.remember(true)
        let ideas = MagicImportPlanner.ideas(from: [remembered], sourceURL: "", sourceNote: "")
        XCTAssertEqual(ideas.map(\.title), ["Prager Burg"])
        XCTAssertNil(ideas.first?.latitude)

        let unavailable = MagicImportPlanner.proposals(
            candidates: [candidate],
            outcomes: ["burg": .failed(retryable: true)],
            places: []
        ).first!
        XCTAssertEqual(unavailable.confidence, .unavailable)
        XCTAssertFalse(unavailable.confirmed)
    }

    func testDuplicateNamesAreNotSavedEvenIfMarkedConfirmed() {
        let existing = Place(id: "bridge", title: "Karlsbrücke", lat: 35.0, lng: 139.0)
        let candidate = CollectionPlaceCandidate(id: "bridge", query: "Karlsbrücke", context: "Karlsbrücke")
        let proposal = MagicImportPlanner.proposals(
            candidates: [candidate],
            outcomes: ["bridge": resolved("Karlsbrücke", "Prag", 50.0865, 14.4114)],
            places: [existing]
        ).first!
        XCTAssertEqual(proposal.duplicateTitle, "Karlsbrücke")
        XCTAssertFalse(proposal.confirmed)
        var forced = proposal
        forced.confirmed = true
        forced.selectedChoiceID = proposal.choices.first?.id
        XCTAssertTrue(MagicImportPlanner.ideas(from: [forced], sourceURL: "", sourceNote: "").isEmpty)
    }

    func testNeighboringPlaceWithAnotherNameIsNotADuplicate() {
        let louvre = Place(title: "Café Louvre", lat: 50.081, lng: 14.421)
        XCTAssertNil(MagicImportDuplicates.match(title: "Café Savoy", places: [louvre]))
        XCTAssertEqual(MagicImportDuplicates.match(title: "Café Savoy", places: [Place(title: "Café Savoy", lat: 48.8, lng: 2.3)])?.title, "Café Savoy")
    }

    func testCommitCollapsesTheSamePlaceAndTruncatesLongNotes() {
        let choice = MagicImportChoice(id: "1", title: "Letná", address: "Prag", latitude: 50.09, longitude: 14.41)
        let first = MagicImportProposal(id: "a", query: "Letná", excerpt: "Letná", confidence: .sure, choices: [choice], selectedChoiceID: "1", confirmed: true, rememberWithoutPlace: false, duplicateTitle: nil)
        let second = MagicImportProposal(id: "b", query: "Letna", excerpt: "Letna", confidence: .sure, choices: [choice], selectedChoiceID: "1", confirmed: true, rememberWithoutPlace: false, duplicateTitle: nil)
        XCTAssertEqual(MagicImportPlanner.ideas(from: [first, second], sourceURL: "", sourceNote: "").count, 1)
        let long = String(repeating: "Abend ", count: 40)
        let noted = MagicImportProposal(id: "c", query: "Ort", excerpt: long, confidence: .unmatched, choices: [], selectedChoiceID: nil, confirmed: true, rememberWithoutPlace: true, duplicateTitle: nil)
        let note = MagicImportPlanner.ideas(from: [noted], sourceURL: "", sourceNote: "").first?.note ?? ""
        XCTAssertLessThanOrEqual(note.count, 161)
        XCTAssertTrue(note.hasPrefix("Abend"))
    }

    func testInstagramAndTikTokLinksStayOnTheExistingImportPath() throws {
        let instagram = try XCTUnwrap(MagicImportLinks.accepted(in: "Schau https://www.instagram.com/reel/AbC123/?igsh=1"))
        XCTAssertEqual(MagicImportLinks.sourceName(for: instagram), "Instagram")
        let canonicalInstagram = try XCTUnwrap(CollectionURL.canonicalize(instagram.absoluteString))
        XCTAssertEqual(canonicalInstagram.host, "www.instagram.com")
        XCTAssertEqual(canonicalInstagram.path, "/reel/AbC123")
        XCTAssertNil(canonicalInstagram.query)

        let tiktok = try XCTUnwrap(MagicImportLinks.accepted(in: "https://vm.tiktok.com/not-a-video"))
        XCTAssertEqual(MagicImportLinks.sourceName(for: tiktok), "TikTok")
        XCTAssertTrue(MagicImportLinks.blocksImport("Siehe https://127.0.0.1/secret"))
        XCTAssertFalse(MagicImportLinks.blocksImport("Karlsbrücke am Morgen"))
        let mixed = try XCTUnwrap(MagicImportLinks.accepted(in: "https://127.0.0.1/secret https://www.instagram.com/p/ZZTop/"))
        XCTAssertEqual(mixed.host, "www.instagram.com")
        XCTAssertNil(MagicImportLinks.readableTitle(OEmbedService.Preview(title: "Instagram"), url: instagram))
        XCTAssertTrue(MagicImportLinks.metadataIsMissing(OEmbedService.Preview(title: "TikTok"), url: tiktok))
        XCTAssertFalse(MagicImportLinks.metadataIsMissing(OEmbedService.Preview(title: "Café Savoy", description: "Frühstück"), url: instagram))
        XCTAssertTrue(MagicImportLinks.effective(attached: "https://www.tiktok.com/@a/video/99", paste: "Karlsbrücke")?.contains("tiktok.com") == true)
        XCTAssertTrue(MagicImportLinks.effective(attached: "https://www.tiktok.com/@a/video/99", paste: "Neu https://www.instagram.com/reel/Other/")?.contains("instagram.com") == true)
    }

    func testShareIntakeKeepsThisTripAndRejectsUnsafeOrForeignItems() throws {
        let inbox = ShareInbox(root: root)
        let context = ShareContext(tripKey: "local:album", albumID: "album")
        try inbox.saveContext(context)
        let own = ShareQueueItem(id: "own-item", payload: "Karlsbrücke", url: "https://www.tiktok.com/@a/video/7", tripKey: "local:album")
        let foreign = ShareQueueItem(id: "other-item", payload: "Louvre", url: "https://example.com/x", tripKey: "local:other")
        var cancelled = ShareQueueItem(id: "cancelled-item", payload: "Weg", url: nil, tripKey: "local:album")
        cancelled.state = .cancelled
        try inbox.save(own)
        try inbox.save(foreign)
        try inbox.save(cancelled)
        let sidecar = MagicImportSidecar(tripKey: "local:album", url: nil, note: MagicImportShareFiles.screenshotMarker, createdAt: Date().addingTimeInterval(10))
        try MagicImportShareFiles.write(image: Data("jpeg".utf8), sidecar: sidecar, id: "shot-1", inbox: inbox)
        try MagicImportShareFiles.write(image: Data("no".utf8), sidecar: MagicImportSidecar(tripKey: "local:other", url: nil, note: "Fremd", createdAt: Date()), id: "shot-2", inbox: inbox)
        try Data("nope".utf8).write(to: root.appendingPathComponent("MagicImport-not safe.json"))

        let preferred = try XCTUnwrap(MagicImportShareFiles.preferred(inbox: inbox, tripKey: "local:album", skipped: []))
        XCTAssertEqual(preferred.0.shareItemID, "shot-1")
        XCTAssertEqual(preferred.0.imageData, Data("jpeg".utf8))
        XCTAssertEqual(preferred.0.text, "")
        XCTAssertEqual(preferred.0.origin, .sidecar)
        XCTAssertEqual(preferred.1, 1)
        XCTAssertFalse(MagicImportShareFiles.isSafeID("../etc"))
        XCTAssertFalse(MagicImportShareFiles.isSafeID("not safe"))
        MagicImportShareFiles.remove(id: "shot-1", inbox: inbox)
        XCTAssertFalse(FileManager.default.fileExists(atPath: root.appendingPathComponent("MagicImport-shot-1.jpg").path))
        XCTAssertNil(MagicImportShareFiles.preferred(inbox: inbox, tripKey: "local:album", skipped: ["own-item"]))
    }

    func testRecentSharedLinkExpiresAndSkipsAreBounded() throws {
        let store = AlbumStore(root: root, shareInbox: ShareInbox(root: root.appendingPathComponent("share", isDirectory: true)))
        let post = try store.addCollectionPost(text: "", url: "https://example.com/place")
        XCTAssertEqual(MagicImportShareFiles.recentLinkedPost(in: store, now: Date())?.id, post.id)
        store.data.collectionEntries[0].createdAt = Date().addingTimeInterval(-1000)
        XCTAssertNil(MagicImportShareFiles.recentLinkedPost(in: store, now: Date(), maxAge: 180))
        store.data.places = [Place(id: "p", title: "Ort")]
        store.data.collectionEntries[0].createdAt = Date()
        _ = try store.linkCollectionPlace(postID: post.id, placeID: "p")
        XCTAssertNil(MagicImportShareFiles.recentLinkedPost(in: store, now: Date()))

        let trip = UUID()
        store.data.collaboration = CollaborationState(tripID: trip, inviteToken: nil)
        XCTAssertEqual(MagicImportTrip.key(for: store.data), "trip:\(trip.uuidString)")
        store.data.collaboration = nil
        XCTAssertEqual(MagicImportTrip.key(for: store.data), "local:\(store.data.albumID)")

        for index in 0..<45 {
            MagicImportSkips.add(String(format: "skip-%02d", index), defaults: defaults)
        }
        XCTAssertEqual(MagicImportSkips.ids(defaults: defaults).count, 40)
        XCTAssertFalse(MagicImportSkips.ids(defaults: defaults).contains("skip-00"))
        XCTAssertTrue(MagicImportSkips.ids(defaults: defaults).contains("skip-44"))
        let intake = MagicImportIntake(text: "", url: "https://example.com/place", imageData: nil, shareItemID: "queue-1", createdAt: Date(), origin: .queue)
        MagicImportSkips.skip(intake, defaults: defaults)
        XCTAssertTrue(MagicImportSkips.ids(defaults: defaults).contains("queue-1"))
        XCTAssertTrue(MagicImportSkips.ids(defaults: defaults).contains(post.id))
    }

    func testSearchKeepsAtMostEightCandidates() {
        let many = (0..<9).map { CollectionPlaceCandidate(id: "p\($0)", query: "Ort \($0)", context: "Ort \($0)") }
        let limited = MagicImportPlanner.limit(many)
        XCTAssertEqual(limited.kept.count, 8)
        XCTAssertTrue(limited.truncated)
    }

    func testOCRRejectsEmptyAndGarbage() async {
        do {
            _ = try await MagicImportOCR.recognize(Data())
            XCTFail("Leere Daten müssen scheitern")
        } catch let error as MagicImportOCRError {
            XCTAssertEqual(error, .unreadable)
        } catch {
            XCTFail("Unerwartet \(error)")
        }
        do {
            _ = try await MagicImportOCR.recognize(Data([0x00, 0x01, 0x02]))
            XCTFail("Kein Bild")
        } catch is MagicImportOCRError {
        } catch {
            XCTFail("Unerwartet \(error)")
        }
    }

    private func resolved(_ title: String, _ address: String, _ latitude: Double, _ longitude: Double) -> PlaceResolutionOutcome {
        .resolved(mapItem("match", title, address, latitude, longitude))
    }

    private func mapItem(_ id: String, _ title: String, _ address: String, _ latitude: Double, _ longitude: Double) -> PlaceResolutionCandidate {
        PlaceResolutionCandidate(id: id, title: title, address: address, latitude: latitude, longitude: longitude, category: nil)
    }
}
