import XCTest
@testable import Album

@MainActor
final class IdeaDecisionTests: XCTestCase {
    private var roots: [URL] = []

    override func tearDownWithError() throws {
        for root in roots { try? FileManager.default.removeItem(at: root) }
        roots.removeAll()
        try super.tearDownWithError()
    }

    private func makeStore() -> AlbumStore {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        roots.append(root)
        let store = AlbumStore(root: root, shareInbox: ShareInbox(root: root.appendingPathComponent("inbox")),
                               publishesShareContext: false)
        store.data.places = [Place(id: "idea", title: "Museum", planningSchemaVersion: 2)]
        store.data.dirty = []
        return store
    }

    func testDirectionRequiresClearInitialAxisAndReleaseInSameDirection() {
        XCTAssertNil(IdeaChoice.direction(CGSize(width: 23, height: 0)))
        XCTAssertNil(IdeaChoice.direction(CGSize(width: 60, height: -58)))
        XCTAssertNil(IdeaChoice.direction(CGSize(width: 0, height: 150)))
        XCTAssertEqual(IdeaChoice.direction(CGSize(width: -24, height: 0)), .no)
        XCTAssertEqual(IdeaChoice.direction(CGSize(width: 3, height: -25)), .later)
        XCTAssertFalse(IdeaChoice.yes.commits(CGSize(width: 130, height: 0), predicted: CGSize(width: -150, height: 0)))
        XCTAssertFalse(IdeaChoice.later.commits(CGSize(width: 110, height: -95), predicted: CGSize(width: 0, height: -150)))
    }

    func testAllThreeDirectionsUseRealAndProjectedThresholds() {
        for choice in [IdeaChoice.yes, .no, .later] {
            XCTAssertFalse(choice.commits(choice.offset(44), predicted: choice.offset(200)))
            XCTAssertFalse(choice.commits(choice.offset(89), predicted: choice.offset(129)))
            XCTAssertTrue(choice.commits(choice.offset(45), predicted: choice.offset(130)))
            XCTAssertTrue(choice.commits(choice.offset(90), predicted: choice.offset(90)))
        }
    }

    func testLaterNeverWritesAVoteAndSoloApprovalDoesNotScheduleOrMatch() throws {
        let store = makeStore()
        let place = store.data.places[0]
        let later = try IdeaDecision.apply(.later, to: place.id, in: store)
        try later.undo(in: store)
        XCTAssertEqual(store.places, [place])
        XCTAssertTrue(store.data.dirty.isEmpty)
        store.data.trip.travelers = ["A", "B"]
        let yes = try IdeaDecision.apply(.yes, to: place.id, in: store)
        XCTAssertNil(yes.match)
        XCTAssertNil(store.places.first?.plannedDate)
        XCTAssertFalse(store.data.places[0].franked)
        let reopened = AlbumStore(root: store.root, shareInbox: store.shareInbox, publishesShareContext: false)
        XCTAssertEqual(reopened.places.first?.approvals, [store.me])
    }

    func testUndoPreservesNewRemoteVoteDetailsAndPlanOnDisk() throws {
        let store = makeStore()
        let decision = try IdeaDecision.apply(.yes, to: "idea", in: store)
        var remote = store.data.places[0]
        remote.approvals.append("Remote")
        remote.note = "Eingang am Fluss"
        remote.plannedDate = TripDay(rawValue: "2027-07-12")
        remote.franked = true
        remote.dayOrder = 3
        store.data.places[0] = remote
        try decision.undo(in: store)
        let reopened = AlbumStore(root: store.root, shareInbox: store.shareInbox, publishesShareContext: false)
        let saved = try XCTUnwrap(reopened.places.first)
        XCTAssertEqual(saved.approvals, ["Remote"])
        XCTAssertEqual(saved.note, remote.note)
        XCTAssertEqual(saved.plannedDate, remote.plannedDate)
        XCTAssertTrue(saved.franked)
        XCTAssertEqual(saved.dayOrder, 3)
    }

    func testUndoRestoresOwnRejectionAndReleasedDeferral() throws {
        let store = makeStore()
        store.data.places[0].deferred = true
        store.data.places[0].passedBy = [store.me]
        let decision = try IdeaDecision.apply(.yes, to: "idea", in: store)
        XCTAssertFalse(store.data.places[0].deferred)
        store.data.places[0].passedBy.append("Remote")
        try decision.undo(in: store)
        XCTAssertTrue(store.data.places[0].deferred)
        XCTAssertTrue(store.data.places[0].approvals.isEmpty)
        XCTAssertEqual(Set(store.data.places[0].passedBy), [store.me, "Remote"])
    }

    func testUndoExpiresAfterOwnVoteChangesOrDeletion() throws {
        let store = makeStore()
        let first = try IdeaDecision.apply(.no, to: "idea", in: store)
        let second = try IdeaDecision.apply(.yes, to: "idea", in: store)
        XCTAssertThrowsError(try first.undo(in: store))
        XCTAssertEqual(store.data.places[0].approvals, [store.me])
        store.data.places[0].deleted = true
        XCTAssertThrowsError(try second.undo(in: store))
        XCTAssertThrowsError(try IdeaDecision.apply(.later, to: "idea", in: store))
        XCTAssertTrue(store.places.isEmpty)
    }

    func testFailedVoteAndFailedUndoLeaveStateUnchanged() throws {
        let store = makeStore()
        let file = store.root.appendingPathComponent("album.json")
        let place = store.data.places[0]
        try FileManager.default.removeItem(at: file)
        try FileManager.default.createDirectory(at: file, withIntermediateDirectories: false)
        XCTAssertThrowsError(try IdeaDecision.apply(.yes, to: "idea", in: store))
        XCTAssertEqual(store.data.places, [place])
        XCTAssertTrue(store.data.dirty.isEmpty)
        try FileManager.default.removeItem(at: file)
        let retry = try IdeaDecision.apply(.no, to: "idea", in: store)
        try FileManager.default.removeItem(at: file)
        try FileManager.default.createDirectory(at: file, withIntermediateDirectories: false)
        XCTAssertThrowsError(try retry.undo(in: store))
        XCTAssertEqual(store.data.places[0].passedBy, [store.me])
    }

    func testMatchCountsDistinctUncontestedVotesOnly() {
        XCTAssertNil(IdeaDecision.matchTitle(approvals: ["A", " a ", "Wir", ""], passedBy: [], voter: "A"))
        XCTAssertNil(IdeaDecision.matchTitle(approvals: ["A", "B"], passedBy: ["B"], voter: "A"))
        XCTAssertNil(IdeaDecision.matchTitle(approvals: ["A", "B"], passedBy: [], voter: "C"))
        XCTAssertEqual(IdeaDecision.matchTitle(approvals: ["A", "B"], passedBy: [], voter: "A"), "Ihr seid beide dafür")
        XCTAssertEqual(IdeaDecision.matchTitle(approvals: ["A", "B", "C"], passedBy: [], voter: "A"), "Gemeinsam dafür")
    }

    func testSharedApprovalMatchesOnlyOnNewSuccessfulVote() async throws {
        let store = makeStore()
        store.data.collaboration = CollaborationState(tripID: UUID(), inviteToken: nil)
        store.data.places[0].approvals = ["Remote"]
        let yes = try IdeaDecision.apply(.yes, to: "idea", in: store)
        await store.shutdown()
        XCTAssertNotNil(yes.match)
        XCTAssertThrowsError(try IdeaDecision.apply(.yes, to: "idea", in: store))
        XCTAssertNil(store.data.places[0].plannedDate)
    }
}
