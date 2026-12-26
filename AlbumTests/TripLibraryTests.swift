import XCTest
@testable import Album

@MainActor
final class TripLibraryTests: XCTestCase {
    // Ein Name aus einem früheren Test würde sich sonst als Mitreisender eintragen.
    override func setUp() {
        super.setUp()
        UserDefaults.standard.removeObject(forKey: "album.myName")
    }

    func testIllustratedCardDatesKeepAmbiguousYears() {
        var trip = TripInfo()
        XCTAssertNil(ReiseStil.zeitraum(trip))
        trip.startDate = TripDay(rawValue: "2027-10-07")
        trip.endDate = TripDay(rawValue: "2027-10-10")
        XCTAssertEqual(ReiseStil.zeitraum(trip), "7. bis 10. Oktober")
        XCTAssertEqual(ReiseStil.zeitraum(trip, includeYear: true), "7. bis 10. Oktober 2027")
        trip.startDate = TripDay(rawValue: "2027-12-30")
        trip.endDate = TripDay(rawValue: "2028-01-02")
        XCTAssertEqual(ReiseStil.zeitraum(trip), "30. Dezember 2027 bis 2. Januar 2028")
    }

    @MainActor
    private final class LifecycleService: AlbumSyncService {
        var stopped = false
        func createTrip(store: AlbumStore) async throws -> CollaborationState { throw AlbumSyncError.missingConfiguration }
        func joinTrip(token: String) async throws -> CollaborationState { throw AlbumSyncError.missingConfiguration }
        func sync(store: AlbumStore) async throws { throw AlbumSyncError.missingConfiguration }
        func startRealtime(onChange: @escaping @MainActor @Sendable () async -> Void) {}
        func authenticatedUserID() async throws -> String { "test-user" }
        func stopRealtime() async { stopped = true }
    }

    @MainActor
    private final class JoinService: AlbumSyncService {
        final class Behavior {
            let remoteID: UUID
            var remoteTrip: TripInfo?
            var failNextJoin = false
            var membershipLost = false
            var syncRoots: [URL] = []
            var pauseNextJoin = false
            var joinStarted = false
            var pausedJoinCount = 0
            var releasePausedJoin = false
            var failPausedJoin = false
            init(remoteID: UUID) { self.remoteID = remoteID }
        }
        let behavior: Behavior
        init(behavior: Behavior) { self.behavior = behavior }
        func createTrip(store: AlbumStore) async throws -> CollaborationState { throw AlbumSyncError.missingConfiguration }
        func joinTrip(token: String) async throws -> CollaborationState {
            if behavior.pauseNextJoin {
                behavior.pauseNextJoin = false
                behavior.joinStarted = true
                behavior.pausedJoinCount += 1
                let failAfterPause = behavior.failPausedJoin
                while !behavior.releasePausedJoin { await Task.yield() }
                behavior.pausedJoinCount -= 1
                if behavior.pausedJoinCount == 0 { behavior.releasePausedJoin = false }
                if failAfterPause { throw AlbumSyncError.invalidInvitation }
            }
            if behavior.failNextJoin {
                behavior.failNextJoin = false
                throw AlbumSyncError.invalidInvitation
            }
            return CollaborationState(tripID: behavior.remoteID, inviteToken: token)
        }
        func sync(store: AlbumStore) async throws {
            behavior.syncRoots.append(store.root)
            if behavior.membershipLost { throw AlbumSyncError.membershipLost }
            if let remote = behavior.remoteTrip {
                store.data.trip = AlbumMerge.trip(local: store.data.trip, remote: remote)
            }
        }
        func startRealtime(onChange: @escaping @MainActor @Sendable () async -> Void) {}
        func authenticatedUserID() async throws -> String { "test-user" }
    }

    private func temporaryRoot(_ name: String = #function) throws -> URL {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("TripLibrary-\(name)-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: root) }
        return root
    }

    private func write(_ data: AlbumData, to legacy: URL, extraFile: String? = nil) throws {
        try FileManager.default.createDirectory(at: legacy, withIntermediateDirectories: true)
        try JSONEncoder().encode(data).write(to: legacy.appendingPathComponent("album.json"), options: .atomic)
        if let extraFile {
            let url = legacy.appendingPathComponent(extraFile)
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data("preserve-me".utf8).write(to: url)
        }
    }

    @MainActor
    private final class PausedCallbackService: AlbumSyncService {
        var syncEntered = false
        var releaseSync = false
        var realtimeStarts = 0
        var afterResume: ((AlbumStore) -> Void)?

        func createTrip(store: AlbumStore) async throws -> CollaborationState { throw AlbumSyncError.missingConfiguration }
        func joinTrip(token: String) async throws -> CollaborationState { throw AlbumSyncError.missingConfiguration }
        func sync(store: AlbumStore) async throws {
            syncEntered = true
            while !releaseSync { await Task.yield() }
            afterResume?(store)
        }
        func startRealtime(onChange: @escaping @MainActor @Sendable () async -> Void) {
            realtimeStarts += 1
        }
        func authenticatedUserID() async throws -> String { "test-user" }
    }

    @MainActor
    private final class PausedResultGate<Value> {
        private(set) var requested = false
        private var continuation: CheckedContinuation<Value, Never>?

        func wait() async -> Value {
            requested = true
            return await withCheckedContinuation { continuation = $0 }
        }

        func resume(_ value: Value) {
            continuation?.resume(returning: value)
            continuation = nil
        }
    }

    @MainActor
    private final class RemovalService: AlbumSyncService {
        var role: TripMemberRole?
        var failEnd = false
        var response: TripLifecycleResponse?
        var calls: [(UUID, Bool)] = []
        func createTrip(store: AlbumStore) async throws -> CollaborationState { throw AlbumSyncError.missingConfiguration }
        func joinTrip(token: String) async throws -> CollaborationState { throw AlbumSyncError.missingConfiguration }
        func sync(store: AlbumStore) async throws {}
        func startRealtime(onChange: @escaping @MainActor @Sendable () async -> Void) {}
        func tripRole(tripID: UUID) async throws -> TripMemberRole? { role }
        func endMembership(tripID: UUID, deleteForEveryone: Bool) async throws -> TripLifecycleResponse {
            if failEnd { throw URLError(.notConnectedToInternet) }
            calls.append((tripID, deleteForEveryone))
            return response ?? TripLifecycleResponse(status: deleteForEveryone ? .deleted : .left, storageCleanup: "complete")
        }
    }

    func testOwnerSeesUnconfirmedStorageCleanupWithoutReopeningDeletedTrip() async throws {
        let service = RemovalService()
        service.role = .owner
        service.response = try JSONDecoder().decode(TripLifecycleResponse.self, from: Data(#"{"status":"deleted","storageCleanup":"incomplete"}"#.utf8))
        let (library, id, _) = try sharedTripLibrary(service)
        try await library.remove(id, as: .deleteForEveryone)
        XCTAssertTrue(library.entries.isEmpty)
        XCTAssertTrue(library.hasDiscardedTrips)
        XCTAssertTrue(library.error?.contains("noch Dateien") == true)
        XCTAssertNil(library.activeStore)
    }

    func testRepeatedDeletionDoesNotTreatMissingReceiptAsProofOfCleanup() throws {
        let gone = try JSONDecoder().decode(TripLifecycleResponse.self, from: Data(#"{"status":"gone"}"#.utf8))
        XCTAssertNotNil(gone.cleanupNotice)
        XCTAssertNotNil(TripLifecycleResponse(status: .gone, storageCleanup: "incomplete").cleanupNotice)
        XCTAssertNil(TripLifecycleResponse(status: .gone, storageCleanup: "complete").cleanupNotice)
        XCTAssertNil(TripLifecycleResponse(status: .left).cleanupNotice)
    }

    /// One local trip that is linked to a server trip.
    private func sharedTripLibrary(_ service: RemovalService, name: String = #function) throws -> (TripLibrary, UUID, UUID) {
        let root = try temporaryRoot(name)
        let library = TripLibrary(root: root.appendingPathComponent("AlbumLibrary"),
                                  legacyRoot: root.appendingPathComponent("Album"),
                                  shareInbox: ShareInbox(root: root.appendingPathComponent("share")),
                                  syncServiceFactory: { service })
        let id = try XCTUnwrap(library.createBlankTrip(title: "Lissabon"))
        XCTAssertTrue(library.open(id))
        let remote = UUID()
        library.activeStore?.data.collaboration = CollaborationState(tripID: remote, inviteToken: nil)
        XCTAssertTrue(library.activeStore?.persist() ?? false)
        library.refreshActiveEntry()
        library.showLibrary()
        return (library, id, remote)
    }

    func testOwnerDeletesSharedTripOnServerBeforeDevice() async throws {
        let service = RemovalService(); service.role = .owner
        let (library, id, remote) = try sharedTripLibrary(service)
        let kind = try await library.removal(for: id)
        XCTAssertEqual(kind, .deleteForEveryone)
        try await library.remove(id, as: kind)
        XCTAssertEqual(service.calls.map(\.0), [remote])
        XCTAssertEqual(service.calls.map(\.1), [true])
        XCTAssertFalse(library.entries.contains { $0.id == id })
    }

    func testMemberLeavesInsteadOfDeletingForEveryone() async throws {
        let service = RemovalService(); service.role = .member
        let (library, id, _) = try sharedTripLibrary(service)
        let kind = try await library.removal(for: id)
        XCTAssertEqual(kind, .leave)
        try await library.remove(id, as: kind)
        XCTAssertEqual(service.calls.map(\.1), [false])
        XCTAssertFalse(library.entries.contains { $0.id == id })
    }

    func testRemovedTripComesBackWithItsContent() throws {
        let root = try temporaryRoot()
        let folder = root.appendingPathComponent("Library"), legacy = root.appendingPathComponent("Legacy")
        let inbox = ShareInbox(root: root.appendingPathComponent("Share"))
        let library = TripLibrary(root: folder, legacyRoot: legacy, shareInbox: inbox)
        let id = try XCTUnwrap(library.createBlankTrip(title: "Porto"))
        XCTAssertTrue(library.open(id))
        XCTAssertTrue(library.activeStore?.upsert(Place(id: "ribeira", title: "Ribeira")) == true)
        XCTAssertTrue(library.removeTripFromDevice(id))
        XCTAssertEqual(library.discardedTrips.map(\.title), ["Porto"])

        XCTAssertEqual(library.restoreDiscardedTrip(try XCTUnwrap(library.discardedTrips.first)), id)
        XCTAssertTrue(library.discardedTrips.isEmpty)
        XCTAssertFalse(library.hasDiscardedTrips)
        XCTAssertEqual(library.entries.map(\.title), ["Porto"])
        XCTAssertTrue(library.open(id))
        XCTAssertEqual(library.activeStore?.places.map(\.id), ["ribeira"])
        let reopened = TripLibrary(root: folder, legacyRoot: legacy, shareInbox: inbox)
        XCTAssertEqual(reopened.entries.map(\.id), [id])
    }

    func testRestoredMigratedTripStaysAfterRestart() throws {
        let root = try temporaryRoot()
        let folder = root.appendingPathComponent("Library"), legacy = root.appendingPathComponent("Legacy")
        let inbox = ShareInbox(root: root.appendingPathComponent("Share"))
        try write(AlbumData(), to: legacy)
        let library = TripLibrary(root: folder, legacyRoot: legacy, shareInbox: inbox)
        let id = try XCTUnwrap(library.entries.first?.id)
        XCTAssertTrue(library.removeTripFromDevice(id))
        XCTAssertEqual(library.restoreDiscardedTrip(try XCTUnwrap(library.discardedTrips.first)), id)
        let reopened = TripLibrary(root: folder, legacyRoot: legacy, shareInbox: inbox)
        XCTAssertEqual(reopened.entries.map(\.id), [id])
        XCTAssertTrue(reopened.open(id))
    }

    /// Mit dem Entfernen endet der Zugang zur Gruppe. Die Kopie muss danach trotzdem vollständig und wieder teilbar sein.
    func testLeftTripComesBackAsOwnTrip() async throws {
        let service = RemovalService(); service.role = .member
        let (library, id, _) = try sharedTripLibrary(service)
        XCTAssertTrue(library.open(id))
        XCTAssertTrue(library.activeStore?.upsert(Place(id: "alfama", title: "Alfama")) == true)
        library.showLibrary()
        try await library.remove(id, as: .leave)
        let trip = try XCTUnwrap(library.discardedTrips.first)
        XCTAssertTrue(trip.wasShared)
        XCTAssertEqual(library.restoreDiscardedTrip(trip), id)
        XCTAssertNil(library.entries.first?.remoteTripID)
        XCTAssertTrue(library.open(id))
        let store = try XCTUnwrap(library.activeStore)
        XCTAssertFalse(store.isShared)
        XCTAssertEqual(store.places.map(\.id), ["alfama"])
        XCTAssertEqual(store.data.dirty, ["alfama", "trip"])
    }

    /// Ein kurzer Lesefehler darf eine Reise nicht für immer sperren, und ein Tipp braucht immer eine Antwort.
    func testUnreadableTripExplainsItselfAndOpensOnceReadable() throws {
        let root = try temporaryRoot()
        let library = TripLibrary(root: root.appendingPathComponent("Library"), legacyRoot: root.appendingPathComponent("Legacy"),
                                  shareInbox: ShareInbox(root: root.appendingPathComponent("Share")))
        let id = try XCTUnwrap(library.createBlankTrip(title: "Rom"))
        let file = library.root.appendingPathComponent("Trips/\(id.uuidString)/album.json")
        let bytes = try Data(contentsOf: file)
        try Data("kaputt".utf8).write(to: file)
        XCTAssertFalse(library.open(id))
        XCTAssertNotNil(library.error)
        library.error = nil
        XCTAssertFalse(library.open(id))
        XCTAssertNotNil(library.error)
        try bytes.write(to: file)
        XCTAssertTrue(library.open(id))
        XCTAssertNil(library.entries.first?.unavailableReason)
    }

    func testRemovingWaitsForTheRunningSync() async throws {
        let service = RemovalService(); service.role = .owner
        let (library, id, _) = try sharedTripLibrary(service)
        XCTAssertTrue(library.open(id))
        let store = try XCTUnwrap(library.activeStore)
        store.syncing = true
        library.removalPatience = .milliseconds(120)
        do {
            try await library.remove(id, as: .deleteForEveryone)
            XCTFail("Solange der Abgleich läuft, darf die Reise nicht verschwinden")
        } catch TripLibrary.RemovalFailure.busy {}
        XCTAssertEqual(library.activeID, id)
        library.removalPatience = .seconds(5)
        Task { try? await Task.sleep(for: .milliseconds(150)); store.syncing = false }
        try await library.remove(id, as: .deleteForEveryone)
        XCTAssertTrue(library.entries.isEmpty)
    }

    func testServerFailureKeepsTheTripOnDevice() async throws {
        let service = RemovalService(); service.role = .owner; service.failEnd = true
        let (library, id, _) = try sharedTripLibrary(service)
        do {
            try await library.remove(id, as: .deleteForEveryone)
            XCTFail("Ohne Server darf eine geteilte Reise nicht verschwinden")
        } catch {}
        XCTAssertTrue(library.entries.contains { $0.id == id })
        XCTAssertTrue(library.open(id))
    }

    func testTripAlreadyGoneOnServerIsRemovedLocallyOnly() async throws {
        let service = RemovalService(); service.role = nil
        let (library, id, _) = try sharedTripLibrary(service)
        let kind = try await library.removal(for: id)
        XCTAssertEqual(kind, .deviceOnly)
        try await library.remove(id, as: kind)
        XCTAssertTrue(service.calls.isEmpty)
        XCTAssertFalse(library.entries.contains { $0.id == id })
    }

    func testServerSuccessThenIndexFailureBlocksInvitationAcrossRestartAndAllowsLocalRetry() async throws {
        for kind in [TripLibrary.Removal.leave, .deleteForEveryone] {
            let service = RemovalService()
            let (library, id, remote) = try sharedTripLibrary(service)
            XCTAssertTrue(library.open(id))
            let store = try XCTUnwrap(library.activeStore)
            store.data.collaboration?.inviteToken = String(repeating: "a", count: 32)
            XCTAssertTrue(store.persist())
            XCTAssertTrue(library.showLibrary())
            let file = store.root.appendingPathComponent("album.json")
            let before = try Data(contentsOf: file)
            let failing = TripLibrary(root: library.root, legacyRoot: library.legacyRoot, shareInbox: library.shareInbox,
                                      indexWriter: { _, _ in throw CocoaError(.fileWriteOutOfSpace) },
                                      syncServiceFactory: { service })
            do {
                try await failing.remove(id, as: kind)
                XCTFail("Der lokale Fehler muss sichtbar bleiben")
            } catch TripLibrary.RemovalFailure.localAfterServer(let completed) {
                XCTAssertEqual(completed, kind)
            }
            XCTAssertEqual(service.calls.map(\.0), [remote])
            XCTAssertEqual(try Data(contentsOf: file), before)
            XCTAssertFalse(failing.open(id))
            let reopened = TripLibrary(root: library.root, legacyRoot: library.legacyRoot,
                                       shareInbox: library.shareInbox, syncServiceFactory: { service })
            XCTAssertFalse(reopened.restoreLastOpenedTrip())
            XCTAssertFalse(reopened.open(id))
            let retry = try await reopened.removal(for: id)
            XCTAssertEqual(retry, .deviceOnly)
            try await reopened.remove(id, as: retry)
            XCTAssertTrue(reopened.entries.isEmpty)
            XCTAssertTrue(reopened.hasDiscardedTrips)
            XCTAssertEqual(service.calls.count, 1)
        }
    }

    func testOnlySuccessfulExplicitRejoinUnlocksRetainedTripWithoutDuplicatingIt() async throws {
        let service = RemovalService()
        let (library, id, remote) = try sharedTripLibrary(service)
        let failing = TripLibrary(root: library.root, legacyRoot: library.legacyRoot, shareInbox: library.shareInbox,
                                  indexWriter: { _, _ in throw CocoaError(.fileWriteOutOfSpace) },
                                  syncServiceFactory: { service })
        do {
            try await failing.remove(id, as: .leave)
            XCTFail("Der lokale Fehler muss sichtbar bleiben")
        } catch TripLibrary.RemovalFailure.localAfterServer(.leave) {}
        let behavior = JoinService.Behavior(remoteID: remote)
        let reopened = TripLibrary(root: library.root, legacyRoot: library.legacyRoot, shareInbox: library.shareInbox,
                                   storeFactory: { path, inbox, publishes in
                                       let store = AlbumStore(root: path, shareInbox: inbox, publishesShareContext: publishes)
                                       store.syncService = JoinService(behavior: behavior)
                                       return store
                                   })
        let token = String(repeating: "d", count: 32)
        let link = try XCTUnwrap(InvitationLink.make(token: token))
        behavior.failNextJoin = true
        do {
            _ = try await reopened.joinInvitation(link)
            XCTFail("Ungültige Einladung angenommen")
        } catch AlbumSyncError.invalidInvitation {}
        XCTAssertFalse(reopened.open(id))
        let joined = try await reopened.joinInvitation(link)
        XCTAssertEqual(joined, id)
        XCTAssertEqual(reopened.entries.map(\.id), [id])
        XCTAssertEqual(reopened.activeStore?.tripName, "Lissabon")
        XCTAssertEqual(reopened.activeStore?.data.collaboration?.inviteToken, token)
    }

    func testFailedLeaveKeepsActiveTripAndInvitationUsable() async throws {
        let service = RemovalService()
        service.failEnd = true
        let (library, id, _) = try sharedTripLibrary(service)
        XCTAssertTrue(library.open(id))
        let token = String(repeating: "b", count: 32)
        library.activeStore?.data.collaboration?.inviteToken = token
        XCTAssertTrue(library.activeStore?.persist() == true)
        do {
            try await library.remove(id, as: .leave)
            XCTFail("Der fehlgeschlagene Austritt muss gemeldet werden")
        } catch is URLError {}
        XCTAssertEqual(library.activeID, id)
        XCTAssertEqual(library.activeStore?.data.collaboration?.inviteToken, token)
        XCTAssertFalse(library.hasDiscardedTrips)
        let reopened = TripLibrary(root: library.root, legacyRoot: library.legacyRoot, shareInbox: library.shareInbox)
        XCTAssertTrue(reopened.open(id))
        XCTAssertEqual(reopened.activeStore?.data.collaboration?.inviteToken, token)
    }

    func testMissingReceiptDoesNotDuplicateOrResurrectLegacyTrip() throws {
        let root = try temporaryRoot()
        let folder = root.appendingPathComponent("Library")
        let legacy = root.appendingPathComponent("Legacy")
        let inbox = ShareInbox(root: root.appendingPathComponent("Share"))
        try write(AlbumData(), to: legacy, extraFile: "original.pdf")
        let library = TripLibrary(root: folder, legacyRoot: legacy, shareInbox: inbox)
        let id = try XCTUnwrap(library.entries.first?.id)
        try FileManager.default.removeItem(at: folder.appendingPathComponent("legacy-migration.json"))
        let reopened = TripLibrary(root: folder, legacyRoot: legacy, shareInbox: inbox)
        XCTAssertEqual(reopened.entries.map(\.id), [id])
        XCTAssertTrue(reopened.removeTripFromDevice(id))
        try reopened.emptyTrash()
        XCTAssertTrue(TripLibrary(root: folder, legacyRoot: legacy, shareInbox: inbox).entries.isEmpty)
        XCTAssertEqual(try Data(contentsOf: legacy.appendingPathComponent("original.pdf")), Data("preserve-me".utf8))
    }

    func testJoinedTripWithoutReceiptDoesNotSuppressUnrelatedLegacyAlbum() async throws {
        let root = try temporaryRoot()
        let folder = root.appendingPathComponent("Library")
        let legacy = root.appendingPathComponent("Legacy")
        let inbox = ShareInbox(root: root.appendingPathComponent("Share"))
        let behavior = JoinService.Behavior(remoteID: UUID())
        let library = TripLibrary(root: folder, legacyRoot: legacy, shareInbox: inbox,
                                  storeFactory: { path, inbox, publishes in
                                      let store = AlbumStore(root: path, shareInbox: inbox, publishesShareContext: publishes)
                                      store.syncService = JoinService(behavior: behavior)
                                      return store
                                  })
        let link = try XCTUnwrap(InvitationLink.make(token: String(repeating: "a", count: 32)))
        let joined = try await library.joinInvitation(link)
        let unrelated = AlbumData()
        try write(unrelated, to: legacy)
        XCTAssertTrue(library.removeTripFromDevice(joined))
        XCTAssertFalse(FileManager.default.fileExists(atPath: folder.appendingPathComponent("legacy-migration.json").path))
        let reopened = TripLibrary(root: folder, legacyRoot: legacy, shareInbox: inbox)
        XCTAssertEqual(reopened.entries.map(\.albumID), [unrelated.albumID])
    }

    func testLegacyTimestampTrashWithOldReceiptCanBePurgedOnlyExplicitly() throws {
        for hasPlaceholder in [false, true] {
            let root = try temporaryRoot()
            let folder = root.appendingPathComponent("Library")
            let legacy = root.appendingPathComponent("Legacy")
            let inbox = ShareInbox(root: root.appendingPathComponent("Share"))
            let original = AlbumData()
            try write(original, to: legacy, extraFile: "original.pdf")
            let library = TripLibrary(root: folder, legacyRoot: legacy, shareInbox: inbox)
            let id = try XCTUnwrap(library.entries.first?.id)
            let trash = folder.appendingPathComponent("Trash")
            let archived = trash.appendingPathComponent(id.uuidString + "-1790000000")
            try FileManager.default.createDirectory(at: trash, withIntermediateDirectories: false)
            try FileManager.default.moveItem(at: folder.appendingPathComponent("Trips/" + id.uuidString), to: archived)
            let placeholder = TripLibraryEntry(id: id, albumID: original.albumID, origin: .migrated,
                                               title: "Nicht verfügbar", unavailableReason: "Die migrierte Reise fehlt.")
            let index = TripLibraryIndex(entries: hasPlaceholder ? [placeholder] : [])
            try JSONEncoder().encode(index).write(to: folder.appendingPathComponent("library.json"))
            let reopened = TripLibrary(root: folder, legacyRoot: legacy, shareInbox: inbox)
            XCTAssertTrue(reopened.entries.isEmpty)
            XCTAssertTrue(reopened.hasDiscardedTrips)
            XCTAssertTrue(FileManager.default.fileExists(atPath: archived.appendingPathComponent("original.pdf").path))
            try reopened.emptyTrash()
            XCTAssertFalse(reopened.hasDiscardedTrips)
            XCTAssertTrue(TripLibrary(root: folder, legacyRoot: legacy, shareInbox: inbox).entries.isEmpty)
            XCTAssertTrue(FileManager.default.fileExists(atPath: legacy.appendingPathComponent("original.pdf").path))
        }
    }

    func testLinkedTrashCannotReceiveOrPurgeTripFolders() throws {
        let root = try temporaryRoot()
        let folder = root.appendingPathComponent("Library")
        let library = TripLibrary(root: folder, legacyRoot: root.appendingPathComponent("Legacy"),
                                  shareInbox: ShareInbox(root: root.appendingPathComponent("Share")))
        let id = try XCTUnwrap(library.createBlankTrip(title: "Porto"))
        let other = root.appendingPathComponent("Other")
        let existing = other.appendingPathComponent(UUID().uuidString + "-1790000000")
        try write(AlbumData(), to: existing, extraFile: "original.pdf")
        try FileManager.default.createSymbolicLink(at: folder.appendingPathComponent("Trash"), withDestinationURL: other)
        XCTAssertFalse(library.removeTripFromDevice(id))
        XCTAssertThrowsError(try library.emptyTrash())
        XCTAssertTrue(library.open(id))
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: other.path), [existing.lastPathComponent])
        XCTAssertTrue(FileManager.default.fileExists(atPath: existing.appendingPathComponent("original.pdf").path))
    }

    func testAccountDeletionRetainsLocalCopiesAndEditsAndInvalidatesOnlySharedInvitations() throws {
        let root = try temporaryRoot()
        let library = TripLibrary(root: root.appendingPathComponent("library"),
                                  legacyRoot: root.appendingPathComponent("legacy"),
                                  shareInbox: ShareInbox(root: root.appendingPathComponent("share")))
        let local = try XCTUnwrap(library.createBlankTrip(title: "Privat"))
        XCTAssertTrue(library.open(local))
        let localFile = try XCTUnwrap(library.activeStore?.root.appendingPathComponent("album.json"))
        let shared = try XCTUnwrap(library.createBlankTrip(title: "Gemeinsam"))
        XCTAssertTrue(library.open(shared))
        let original = try Data(contentsOf: localFile)
        let store = try XCTUnwrap(library.activeStore)
        let id = UUID()
        store.data.collaboration = CollaborationState(tripID: id, inviteToken: String(repeating: "a", count: 43))
        store.data.dirty = ["offline"]
        store.data.places = [Place(id: "offline", title: "Lokal")]
        XCTAssertTrue(store.persist())
        XCTAssertFalse(library.invalidateSharedInvitations())
        XCTAssertTrue(library.showLibrary())
        library.isManagingAccount = true
        XCTAssertFalse(library.restoreLastOpenedTrip())
        XCTAssertTrue(library.invalidateSharedInvitations())
        library.isManagingAccount = false
        XCTAssertEqual(try Data(contentsOf: localFile), original)
        XCTAssertTrue(library.open(shared))
        XCTAssertEqual(library.activeStore?.data.collaboration?.tripID, id)
        XCTAssertNil(library.activeStore?.data.collaboration?.inviteToken)
        XCTAssertEqual(library.activeStore?.data.collaboration?.requiresInvitation, true)
        XCTAssertEqual(library.activeStore?.data.dirty, ["offline"])
        XCTAssertEqual(library.activeStore?.data.places.first?.title, "Lokal")
        XCTAssertTrue(library.open(local))
        XCTAssertEqual(library.activeStore?.data.trip.title, "Privat")
        XCTAssertEqual(library.entries.count, 2)
    }

    func testBlankTripIsTrulyEmptyAndIndependent() throws {
        let root = try temporaryRoot()
        let inboxRoot = root.appendingPathComponent("share")
        let library = TripLibrary(root: root.appendingPathComponent("AlbumLibrary"),
                                  legacyRoot: root.appendingPathComponent("Album"),
                                  shareInbox: ShareInbox(root: inboxRoot))
        let first = try XCTUnwrap(library.createBlankTrip(title: "Paris", destination: "Frankreich",
                                                          startDate: TripDay(rawValue: "2027-04-01"),
                                                          endDate: TripDay(rawValue: "2027-04-03")))
        let second = try XCTUnwrap(library.createBlankTrip(title: "Rom", destination: "Italien"))
        XCTAssertEqual(library.entries.count, 2)
        XCTAssertNotEqual(first, second)
        XCTAssertTrue(library.open(first))
        XCTAssertTrue(library.activeStore?.data.places.isEmpty == true)
        XCTAssertEqual(library.activeStore?.data.trip.hotel, "")
        XCTAssertEqual(library.activeStore?.data.trip.startDate?.rawValue, "2027-04-01")
        XCTAssertFalse(library.activeStore?.data.places.contains(where: { $0.id.hasPrefix("prague-") }) == true)
        XCTAssertTrue(library.showLibrary())
        XCTAssertTrue(library.open(second))
        XCTAssertTrue(library.activeStore?.data.places.isEmpty == true)
    }

    func testPurgeCannotRemoveActiveTripsOrReimportDiscardedLegacyData() throws {
        let root = try temporaryRoot()
        let folder = root.appendingPathComponent("Library")
        let legacy = root.appendingPathComponent("Legacy")
        let inbox = ShareInbox(root: root.appendingPathComponent("Share"))
        try write(AlbumData(), to: legacy, extraFile: "images/original.jpg")
        let library = TripLibrary(root: folder, legacyRoot: legacy, shareInbox: inbox)
        let old = try XCTUnwrap(library.entries.first?.id)
        let active = try XCTUnwrap(library.createBlankTrip(title: "Paris"))
        XCTAssertTrue(library.removeTripFromDevice(old))
        XCTAssertTrue(library.hasDiscardedTrips)
        XCTAssertTrue(library.open(active))
        let reopened = TripLibrary(root: folder, legacyRoot: legacy, shareInbox: inbox)
        XCTAssertEqual(reopened.entries.map(\.id), [active])
        XCTAssertTrue(reopened.hasDiscardedTrips)
        try reopened.emptyTrash()
        XCTAssertFalse(reopened.hasDiscardedTrips)
        XCTAssertFalse(FileManager.default.fileExists(atPath: folder.appendingPathComponent("Trash").path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: legacy.appendingPathComponent("images/original.jpg").path))
        let final = TripLibrary(root: folder, legacyRoot: legacy, shareInbox: inbox)
        XCTAssertEqual(final.entries.map(\.id), [active])
        XCTAssertTrue(final.open(active))
        XCTAssertEqual(final.activeStore?.tripName, "Paris")
    }

    func testRemovalRollsBackWhenIndexWriteFails() throws {
        let root = try temporaryRoot()
        let folder = root.appendingPathComponent("Library")
        let legacy = root.appendingPathComponent("Legacy")
        let inbox = ShareInbox(root: root.appendingPathComponent("Share"))
        let library = TripLibrary(root: folder, legacyRoot: legacy, shareInbox: inbox)
        let id = try XCTUnwrap(library.createBlankTrip(title: "Porto"))
        let failing = TripLibrary(root: folder, legacyRoot: legacy, shareInbox: inbox,
                                  indexWriter: { _, _ in throw CocoaError(.fileWriteOutOfSpace) })
        XCTAssertFalse(failing.removeTripFromDevice(id))
        XCTAssertFalse(failing.hasDiscardedTrips)
        XCTAssertTrue(failing.open(id))
        XCTAssertEqual(failing.activeStore?.tripName, "Porto")
    }

    func testMigrationCopiesAlbumFilesAndPreservesLegacy() throws {
        let root = try temporaryRoot()
        let libraryRoot = root.appendingPathComponent("AlbumLibrary")
        let legacy = root.appendingPathComponent("Album")
        var data = AlbumData()
        data.places = [Place(id: "real-place", title: "Museum", category: "Sehenswert")]
        data.trip.hotel = "A real hotel"
        try write(data, to: legacy, extraFile: "images/original.jpg")
        let original = try Data(contentsOf: legacy.appendingPathComponent("album.json"))

        let library = TripLibrary(root: libraryRoot, legacyRoot: legacy,
                                  shareInbox: ShareInbox(root: root.appendingPathComponent("share")))
        let entry = try XCTUnwrap(library.entries.first, library.error ?? "no library entry; index=\(library.entries)")
        XCTAssertEqual(entry.origin, .migrated)
        XCTAssertTrue(FileManager.default.fileExists(atPath: libraryRoot.appendingPathComponent("legacy-migration.json").path))
        XCTAssertTrue(library.open(entry.id))
        XCTAssertEqual(library.activeStore?.data.albumID, data.albumID)
        XCTAssertEqual(library.activeStore?.data.places.map(\.id), ["real-place"])
        XCTAssertEqual(try Data(contentsOf: legacy.appendingPathComponent("album.json")), original)
        XCTAssertTrue(FileManager.default.fileExists(atPath: libraryRoot.appendingPathComponent("Trips", isDirectory: true).appendingPathComponent(entry.id.uuidString).appendingPathComponent("images/original.jpg").path))
    }

    func testLegacyCleanupRemovesOnlyExactUntouchedTemplates() throws {
        let root = try temporaryRoot()
        let libraryRoot = root.appendingPathComponent("AlbumLibrary")
        let legacy = root.appendingPathComponent("Album")
        let pristine = try XCTUnwrap(Place.examples.first)
        var edited = pristine; edited.note = "Meine Notiz"
        var ownPhoto = pristine; ownPhoto.image = .bundled(name: "my-photo")
        var voted = pristine; voted.approvals = ["Luke"]
        var data = AlbumData(); data.places = [pristine, edited, ownPhoto, voted]
        try write(data, to: legacy)
        let library = TripLibrary(root: libraryRoot, legacyRoot: legacy,
                                  shareInbox: ShareInbox(root: root.appendingPathComponent("share")))
        let entry = try XCTUnwrap(library.entries.first)
        XCTAssertTrue(library.open(entry.id))
        let places = library.activeStore?.data.places ?? []
        XCTAssertFalse(places.contains(where: { $0 == pristine }))
        XCTAssertTrue(places.contains(where: { $0.note == "Meine Notiz" }))
        XCTAssertTrue(places.contains(where: { $0.image == .bundled(name: "my-photo") }))
        XCTAssertTrue(places.contains(where: { $0.approvals == ["Luke"] }))
        XCTAssertTrue(FileManager.default.fileExists(atPath: libraryRoot.appendingPathComponent("Trips", isDirectory: true)
            .appendingPathComponent(entry.id.uuidString).appendingPathComponent("legacy-pristine-cleanup-v1").path))
    }

    func testSharedLegacyCleanupUsesPlaceTombstones() throws {
        let root = try temporaryRoot()
        let libraryRoot = root.appendingPathComponent("AlbumLibrary")
        let legacy = root.appendingPathComponent("Album")
        let pristine = try XCTUnwrap(Place.examples.first)
        var data = AlbumData(); data.places = [pristine]
        data.collaboration = CollaborationState(tripID: UUID(), inviteToken: nil)
        try write(data, to: legacy)
        let library = TripLibrary(root: libraryRoot, legacyRoot: legacy,
                                  shareInbox: ShareInbox(root: root.appendingPathComponent("share")))
        let entry = try XCTUnwrap(library.entries.first)
        XCTAssertTrue(library.open(entry.id))
        let tombstone = try XCTUnwrap(library.activeStore?.data.places.first)
        XCTAssertTrue(tombstone.deleted)
        XCTAssertTrue(library.activeStore?.data.dirty.contains(tombstone.id) == true)
    }

    func testInterruptedCopyReusesReceiptIDOnRetry() throws {
        let root = try temporaryRoot()
        let libraryRoot = root.appendingPathComponent("AlbumLibrary")
        let legacy = root.appendingPathComponent("Album")
        try write(AlbumData(), to: legacy)
        var shouldFail = true
        let failing = TripLibrary(root: libraryRoot, legacyRoot: legacy,
                                  shareInbox: ShareInbox(root: root.appendingPathComponent("share")),
                                  copier: { source, destination in
                                      if shouldFail { shouldFail = false; throw CocoaError(.fileWriteOutOfSpace) }
                                      try FileManager.default.copyItem(at: source, to: destination)
                                  })
        XCTAssertTrue(failing.entries.isEmpty)
        let receiptData = try Data(contentsOf: libraryRoot.appendingPathComponent("legacy-migration.json"))
        let receipt = try JSONDecoder().decode(LegacyMigrationReceipt.self, from: receiptData)
        XCTAssertEqual(receipt.state, .copying)
        let retry = TripLibrary(root: libraryRoot, legacyRoot: legacy,
                                shareInbox: ShareInbox(root: root.appendingPathComponent("share")))
        XCTAssertEqual(retry.entries.map(\.id), [receipt.id])
    }

    func testCorruptIndexIsBackedUpAndRebuiltFromFolders() throws {
        let root = try temporaryRoot()
        let libraryRoot = root.appendingPathComponent("AlbumLibrary")
        let library = TripLibrary(root: libraryRoot, legacyRoot: root.appendingPathComponent("legacy"),
                                  shareInbox: ShareInbox(root: root.appendingPathComponent("share")))
        let id = try XCTUnwrap(library.createBlankTrip(title: "Test"))
        try Data("not json".utf8).write(to: libraryRoot.appendingPathComponent("library.json"), options: .atomic)
        let rebuilt = TripLibrary(root: libraryRoot, legacyRoot: root.appendingPathComponent("legacy"),
                                  shareInbox: ShareInbox(root: root.appendingPathComponent("share")))
        XCTAssertTrue(rebuilt.entries.contains(where: { $0.id == id }))
        let backups = try FileManager.default.contentsOfDirectory(at: libraryRoot, includingPropertiesForKeys: nil)
            .filter { $0.lastPathComponent.hasPrefix("library.corrupt-") }
        XCTAssertEqual(backups.count, 1)
    }

    func testIndexedCopyingReceiptCommitsModifiedTargetAndPreservesIndexMetadata() throws {
        let root = try temporaryRoot()
        let libraryRoot = root.appendingPathComponent("AlbumLibrary")
        let legacy = root.appendingPathComponent("Album")
        var data = AlbumData(); data.places = [Place(id: "source", title: "Source", category: "Sehenswert")]
        try write(data, to: legacy)
        let id = UUID()
        let target = libraryRoot.appendingPathComponent("Trips", isDirectory: true).appendingPathComponent(id.uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: legacy, to: target)
        var modified = data; modified.places = [Place(id: "stale", title: "Stale", category: "Sehenswert")]
        try JSONEncoder().encode(modified).write(to: target.appendingPathComponent("album.json"), options: .atomic)
        let editedBytes = try Data(contentsOf: target.appendingPathComponent("album.json"))
        let created = Date(timeIntervalSince1970: 123)
        let indexed = TripLibraryEntry(id: id, albumID: data.albumID, origin: .blank,
                                       title: "Curated title", createdAt: created)
        try FileManager.default.createDirectory(at: libraryRoot, withIntermediateDirectories: true)
        try JSONEncoder().encode(TripLibraryIndex(entries: [indexed])).write(to: libraryRoot.appendingPathComponent("library.json"), options: .atomic)
        let receipt = LegacyMigrationReceipt(id: id, state: .copying, sourceFiles: 1, sourceBytes: 1,
                                             places: 1, documents: 0, memories: 0, albumID: data.albumID, committedAt: nil)
        try JSONEncoder().encode(receipt).write(to: libraryRoot.appendingPathComponent("legacy-migration.json"), options: .atomic)

        let library = TripLibrary(root: libraryRoot, legacyRoot: legacy,
                                  shareInbox: ShareInbox(root: root.appendingPathComponent("share")))
        let entry = try XCTUnwrap(library.entries.first(where: { $0.id == id }))
        XCTAssertEqual(entry.origin, .blank)
        XCTAssertEqual(entry.createdAt, created)
        XCTAssertEqual(try Data(contentsOf: target.appendingPathComponent("album.json")), editedBytes)
        let committed = try JSONDecoder().decode(LegacyMigrationReceipt.self,
                                                  from: Data(contentsOf: libraryRoot.appendingPathComponent("legacy-migration.json")))
        XCTAssertEqual(committed.state, .committed)
    }

    func testUnindexedCopyingReceiptPreservesUncleanTargetAndSidecars() throws {
        let root = try temporaryRoot()
        let libraryRoot = root.appendingPathComponent("AlbumLibrary")
        let legacy = root.appendingPathComponent("Album")
        var source = AlbumData()
        source.places = [Place(id: "source", title: "Source", category: "Sehenswert")]
        try write(source, to: legacy)
        let id = UUID()
        let target = libraryRoot.appendingPathComponent("Trips", isDirectory: true)
            .appendingPathComponent(id.uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: target.appendingPathComponent("images"), withIntermediateDirectories: true)
        var edited = source
        edited.places[0].note = "Während der Migration ergänzt"
        try JSONEncoder().encode(edited).write(to: target.appendingPathComponent("album.json"), options: .atomic)
        let sidecar = target.appendingPathComponent("images/edited.jpg")
        let sidecarBytes = Data([0xFF, 0xD8, 0xEE, 0xD9])
        try sidecarBytes.write(to: sidecar)
        let receipt = LegacyMigrationReceipt(id: id, state: .copying, sourceFiles: 1, sourceBytes: 1,
                                             places: 1, documents: 0, memories: 0,
                                             albumID: source.albumID, committedAt: nil)
        try FileManager.default.createDirectory(at: libraryRoot, withIntermediateDirectories: true)
        try JSONEncoder().encode(receipt).write(to: libraryRoot.appendingPathComponent("legacy-migration.json"), options: .atomic)

        let library = TripLibrary(root: libraryRoot, legacyRoot: legacy,
                                  shareInbox: ShareInbox(root: root.appendingPathComponent("share")))
        let entry = try XCTUnwrap(library.entries.first(where: { $0.id == id }))
        XCTAssertNil(entry.unavailableReason)
        XCTAssertTrue(library.open(id))
        XCTAssertEqual(library.activeStore?.places.first?.note, "Während der Migration ergänzt")
        XCTAssertEqual(try Data(contentsOf: sidecar), sidecarBytes)
        let committed = try JSONDecoder().decode(LegacyMigrationReceipt.self,
                                                  from: Data(contentsOf: libraryRoot.appendingPathComponent("legacy-migration.json")))
        XCTAssertEqual(committed.state, .committed)
    }

    func testCommittedForeignAlbumIdentityIsUnavailableWithoutDeletingTarget() throws {
        let root = try temporaryRoot()
        let libraryRoot = root.appendingPathComponent("AlbumLibrary")
        let legacy = root.appendingPathComponent("Album")
        var source = AlbumData()
        source.places = [Place(id: "source", title: "Source", category: "Sehenswert")]
        try write(source, to: legacy)
        let id = UUID()
        let target = libraryRoot.appendingPathComponent("Trips", isDirectory: true)
            .appendingPathComponent(id.uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: target.appendingPathComponent("documents"), withIntermediateDirectories: true)
        var foreign = AlbumData()
        foreign.albumID = "foreign-album"
        foreign.places = [Place(id: "foreign", title: "Andere Reise", category: "Sehenswert")]
        let foreignBytes = try JSONEncoder().encode(foreign)
        try foreignBytes.write(to: target.appendingPathComponent("album.json"), options: .atomic)
        let document = target.appendingPathComponent("documents/keep.pdf")
        let documentBytes = Data("foreign-document".utf8)
        try documentBytes.write(to: document)
        let receipt = LegacyMigrationReceipt(id: id, state: .committed, sourceFiles: 1, sourceBytes: 1,
                                             places: 1, documents: 0, memories: 0,
                                             albumID: source.albumID, committedAt: Date())
        try FileManager.default.createDirectory(at: libraryRoot, withIntermediateDirectories: true)
        try JSONEncoder().encode(receipt).write(to: libraryRoot.appendingPathComponent("legacy-migration.json"), options: .atomic)

        let library = TripLibrary(root: libraryRoot, legacyRoot: legacy,
                                  shareInbox: ShareInbox(root: root.appendingPathComponent("share")))
        let entry = try XCTUnwrap(library.entries.first(where: { $0.id == id }))
        XCTAssertNotNil(entry.unavailableReason)
        XCTAssertEqual(try Data(contentsOf: target.appendingPathComponent("album.json")), foreignBytes)
        XCTAssertEqual(try Data(contentsOf: document), documentBytes)
        let preservedReceipt = try JSONDecoder().decode(LegacyMigrationReceipt.self,
                                                        from: Data(contentsOf: libraryRoot.appendingPathComponent("legacy-migration.json")))
        XCTAssertEqual(preservedReceipt.state, .committed)
    }

    func testCorruptExistingTargetIsUnavailableWithoutDeletingSidecars() throws {
        let root = try temporaryRoot()
        let libraryRoot = root.appendingPathComponent("AlbumLibrary")
        let legacy = root.appendingPathComponent("Album")
        var source = AlbumData(); source.places = [Place(id: "source", title: "Source", category: "Sehenswert")]
        try write(source, to: legacy)
        let legacyBytes = try Data(contentsOf: legacy.appendingPathComponent("album.json"))
        let id = UUID()
        let target = libraryRoot.appendingPathComponent("Trips", isDirectory: true).appendingPathComponent(id.uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: target.appendingPathComponent("images"), withIntermediateDirectories: true)
        try Data("corrupt-json".utf8).write(to: target.appendingPathComponent("album.json"))
        let sidecar = target.appendingPathComponent("images/keep.jpg")
        try Data([0xFF, 0xD8, 0xFF, 0xD9]).write(to: sidecar)
        try FileManager.default.createDirectory(at: libraryRoot, withIntermediateDirectories: true)
        let receipt = LegacyMigrationReceipt(id: id, state: .copying, sourceFiles: 1, sourceBytes: 1,
                                             places: 1, documents: 0, memories: 0, albumID: source.albumID, committedAt: nil)
        try JSONEncoder().encode(receipt).write(to: libraryRoot.appendingPathComponent("legacy-migration.json"), options: .atomic)

        let library = TripLibrary(root: libraryRoot, legacyRoot: legacy,
                                  shareInbox: ShareInbox(root: root.appendingPathComponent("share")))
        XCTAssertEqual(library.entries.first?.id, id)
        XCTAssertNotNil(library.entries.first?.unavailableReason)
        XCTAssertTrue(FileManager.default.fileExists(atPath: sidecar.path))
        XCTAssertEqual(try Data(contentsOf: sidecar), Data([0xFF, 0xD8, 0xFF, 0xD9]))
        XCTAssertEqual(try Data(contentsOf: legacy.appendingPathComponent("album.json")), legacyBytes)
    }

    func testInsufficientCapacityLeavesLegacyUntouched() throws {
        let root = try temporaryRoot()
        let legacy = root.appendingPathComponent("Album")
        try write(AlbumData(), to: legacy)
        let libraryRoot = root.appendingPathComponent("AlbumLibrary")
        let library = TripLibrary(root: libraryRoot, legacyRoot: legacy,
                                  shareInbox: ShareInbox(root: root.appendingPathComponent("share")),
                                  availableCapacity: { 1 })
        XCTAssertTrue(library.entries.isEmpty)
        XCTAssertTrue(FileManager.default.fileExists(atPath: legacy.appendingPathComponent("album.json").path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: libraryRoot.appendingPathComponent("legacy-migration.json").path))
    }

    func testForeignShareQueueItemsRemainForTheirTrip() throws {
        let root = try temporaryRoot()
        let inbox = ShareInbox(root: root.appendingPathComponent("share"))
        let storeRoot = root.appendingPathComponent("trip-a")
        var data = AlbumData(); data.places = []; data.albumID = "album-a"
        try FileManager.default.createDirectory(at: storeRoot, withIntermediateDirectories: true)
        try JSONEncoder().encode(data).write(to: storeRoot.appendingPathComponent("album.json"), options: .atomic)
        let store = AlbumStore(root: storeRoot, shareInbox: inbox, publishesShareContext: false)
        store.activateShareContext(); store.publishShareContext()
        let foreign = ShareQueueItem(payload: "other trip", url: nil, tripKey: "local:album-b")
        try inbox.save(foreign)
        store.drainShareQueue()
        XCTAssertEqual(inbox.items().first?.id, foreign.id)
        XCTAssertEqual(inbox.items().first?.state, .pending)
    }

    func testLibraryOverviewKeepsShareTargetAndTripQueue() throws {
        let root = try temporaryRoot()
        let inbox = ShareInbox(root: root.appendingPathComponent("share"))
        let library = TripLibrary(root: root.appendingPathComponent("library"),
                                  legacyRoot: root.appendingPathComponent("legacy"),
                                  shareInbox: inbox)
        let tripA = try XCTUnwrap(library.createBlankTrip(title: "A"))
        let tripB = try XCTUnwrap(library.createBlankTrip(title: "B"))
        XCTAssertTrue(library.open(tripA))
        let contextA = try XCTUnwrap(inbox.loadContext())
        try inbox.save(ShareQueueItem(payload: "A queue item", url: nil, tripKey: contextA.tripKey))
        XCTAssertTrue(library.showLibrary())
        XCTAssertEqual(inbox.loadContext()?.tripKey, contextA.tripKey)
        XCTAssertEqual(inbox.loadContext()?.tripTitle, "A")
        XCTAssertEqual(inbox.items().count, 1)
        XCTAssertTrue(library.open(tripB))
        XCTAssertNotEqual(inbox.loadContext()?.tripKey, contextA.tripKey)
        XCTAssertEqual(inbox.items().count, 1)
        XCTAssertTrue(library.open(tripA))
        XCTAssertEqual(inbox.loadContext()?.tripKey, contextA.tripKey)
        XCTAssertTrue(inbox.items().isEmpty)
        XCTAssertTrue(library.removeTripFromDevice(tripA))
        XCTAssertNil(inbox.loadContext(), "Eine entfernte Reise darf kein Teilen-Ziel bleiben")
    }

    func testShutdownStopsRealtimeAndLocalCallbacks() async throws {
        let root = try temporaryRoot()
        let store = AlbumStore(root: root.appendingPathComponent("trip"),
                               shareInbox: ShareInbox(root: root.appendingPathComponent("share")),
                               publishesShareContext: false)
        let service = LifecycleService()
        store.syncService = service
        await store.shutdown()
        XCTAssertTrue(service.stopped)
        let didSync = await store.sync()
        XCTAssertFalse(didSync)
    }

    func testStoppedStoreDropsPausedSyncCallbackAfterResume() async throws {
        let root = try temporaryRoot()
        let store = AlbumStore(root: root.appendingPathComponent("trip"),
                               shareInbox: ShareInbox(root: root.appendingPathComponent("share")),
                               publishesShareContext: false)
        let service = PausedCallbackService()
        store.syncService = service
        store.data.collaboration = CollaborationState(tripID: UUID(), inviteToken: nil)
        XCTAssertTrue(store.persist())
        store.activateShareContext()

        let task = Task { await store.sync() }
        while !service.syncEntered { await Task.yield() }
        store.stopOwnedCallbacks()
        service.releaseSync = true
        let syncResult = await task.value
        XCTAssertFalse(syncResult)
        XCTAssertEqual(service.realtimeStarts, 0)
    }

    func testStoppedStoreDropsPausedPhotoCallbackAfterResume() async throws {
        let root = try temporaryRoot()
        let store = AlbumStore(root: root.appendingPathComponent("trip"),
                               shareInbox: ShareInbox(root: root.appendingPathComponent("share")),
                               publishesShareContext: false)
        let place = Place(id: "paused-photo", title: "Museum", category: "Sehenswert", lat: 50.08, lng: 14.42)
        // Install directly so this focused callback test does not start the
        // durable coordinator worker as a second resolver.
        store.data.places = [place]
        XCTAssertTrue(store.persist())
        let gate = PausedResultGate<PlaceImageSearchResult>()
        store.placeImageSearchResolver = { _, _ in await gate.wait() }
        let task = Task { await store.refreshPlaceImage(id: place.id, force: true, automatic: true) }
        while !gate.requested { await Task.yield() }
        store.stopOwnedCallbacks()
        let lateImage = PlaceImage(imageURL: URL(fileURLWithPath: "/tmp/paused-photo.jpg"),
                                   sourceURL: URL(string: "https://commons.wikimedia.org/wiki/PausedPhoto")!,
                                   credit: "Fixture Wikimedia", provider: .wikimedia,
                                   licenseName: "CC0", licenseURL: nil,
                                   providerPlaceID: place.id, confidence: .verified,
                                   caption: place.title)
        gate.resume(PlaceImageSearchResult(image: lateImage, candidates: [], selectionVersion: PlaceImageService.ranking))
        await task.value
        // The resolver completed with a valid image after the store stopped;
        // the late callback must not publish that mutation.
        XCTAssertNil(store.places.first(where: { $0.id == place.id })?.image)
        if case .idle = store.placeImageStatus(for: place.id) {} else {
            XCTFail("A stopped store must not publish the paused photo result")
        }
    }

    func testJoinInvitationUsesStagingAndDeduplicatesRemoteTrip() async throws {
        let root = try temporaryRoot()
        let remoteID = UUID()
        let behavior = JoinService.Behavior(remoteID: remoteID)
        let library = TripLibrary(root: root.appendingPathComponent("library"),
                                  legacyRoot: root.appendingPathComponent("legacy"),
                                  shareInbox: ShareInbox(root: root.appendingPathComponent("share")),
                                  storeFactory: { path, inbox, publishes in
                                      let store = AlbumStore(root: path, shareInbox: inbox, publishesShareContext: publishes)
                                      store.syncService = JoinService(behavior: behavior)
                                      return store
                                  })
        let invite = try XCTUnwrap(InvitationLink.make(token: String(repeating: "a", count: 32)))
        let first = try await library.joinInvitation(invite)
        XCTAssertEqual(library.entries.count, 1)
        XCTAssertEqual(library.entries.first?.remoteTripID, remoteID)
        XCTAssertEqual(library.activeID, first)
        let contextBefore = library.shareInbox.loadContext()
        behavior.failNextJoin = true
        do {
            _ = try await library.joinInvitation(invite)
            XCTFail("Expected failed staged join")
        } catch {}
        XCTAssertEqual(library.activeID, first)
        XCTAssertEqual(library.entries.count, 1)
        XCTAssertEqual(library.shareInbox.loadContext(), contextBefore)
        let second = try await library.joinInvitation(invite)
        XCTAssertEqual(second, first)
        XCTAssertEqual(library.entries.count, 1)
        XCTAssertEqual(library.activeID, first)
    }

    private func invitationLibrary(root: URL, behavior: JoinService.Behavior) -> TripLibrary {
        TripLibrary(root: root.appendingPathComponent("library"),
                    legacyRoot: root.appendingPathComponent("legacy"),
                    shareInbox: ShareInbox(root: root.appendingPathComponent("share")),
                    storeFactory: { path, inbox, publishes in
            let store = AlbumStore(root: path, shareInbox: inbox, publishesShareContext: publishes)
            store.syncService = JoinService(behavior: behavior)
            return store
        })
    }

    func testJoiningUntouchedTripPreservesItsTitleDestinationAndDates() async throws {
        let root = try temporaryRoot()
        let behavior = JoinService.Behavior(remoteID: UUID())
        let library = invitationLibrary(root: root, behavior: behavior)
        let ownerID = try XCTUnwrap(library.createBlankTrip(title: "Aprilreise", destination: "Paris",
                                                           startDate: TripDay(rawValue: "2027-04-01"),
                                                           endDate: TripDay(rawValue: "2027-04-03")))
        XCTAssertTrue(library.open(ownerID))
        let remote = try XCTUnwrap(library.activeStore?.data.trip)
        XCTAssertEqual(remote.updatedAt, .distantPast)
        behavior.remoteTrip = remote
        let link = try XCTUnwrap(InvitationLink.make(token: String(repeating: "a", count: 32)))
        let joined = try await library.joinInvitation(link)
        XCTAssertNotEqual(joined, ownerID)
        XCTAssertTrue(library.showLibrary())
        XCTAssertTrue(library.open(joined))
        XCTAssertEqual(library.activeStore?.data.trip, remote)

        var local = remote
        local.title = "Eigener Titel"
        XCTAssertEqual(AlbumMerge.trip(local: local, remote: remote), local)
    }

    func testLateSyncCannotOverwriteRejoinedTripAndPendingChanges() async throws {
        let root = try temporaryRoot()
        let behavior = JoinService.Behavior(remoteID: UUID())
        let library = invitationLibrary(root: root, behavior: behavior)
        let first = try XCTUnwrap(InvitationLink.make(token: String(repeating: "a", count: 32)))
        let renewed = try XCTUnwrap(InvitationLink.make(token: String(repeating: "b", count: 32)))
        let id = try await library.joinInvitation(first)
        let previous = try XCTUnwrap(library.activeStore)
        let paused = PausedCallbackService()
        var staleWrite: Bool?
        paused.afterResume = { store in
            store.data.trip.notes = "Verspätete Antwort"
            staleWrite = store.persist()
        }
        previous.syncService = paused
        let pending = Task { await previous.sync() }
        defer { paused.releaseSync = true }
        for _ in 0..<1000 where !paused.syncEntered { await Task.yield() }
        XCTAssertTrue(paused.syncEntered)
        XCTAssertTrue(library.showLibrary())
        let rejoined = try await library.joinInvitation(renewed)
        XCTAssertEqual(rejoined, id)
        let fresh = try XCTUnwrap(library.activeStore)
        XCTAssertFalse(previous === fresh)
        XCTAssertEqual(previous.root, fresh.root)
        fresh.data.trip.notes = "Lokale Änderung"
        fresh.data.dirty = ["trip"]
        XCTAssertTrue(fresh.persist())
        paused.releaseSync = true
        let accepted = await pending.value
        XCTAssertFalse(accepted)
        XCTAssertEqual(staleWrite, false)
        XCTAssertEqual(paused.realtimeStarts, 0)
        XCTAssertTrue(library.showLibrary())
        XCTAssertTrue(library.open(id))
        XCTAssertEqual(library.activeStore?.inviteURL, renewed)
        XCTAssertEqual(library.activeStore?.data.trip.notes, "Lokale Änderung")
        XCTAssertEqual(library.activeStore?.data.dirty, ["trip"])
    }

    func testRejoiningRefreshesTheActiveGrantWithoutReplacingOfflineEdits() async throws {
        let root = try temporaryRoot()
        let behavior = JoinService.Behavior(remoteID: UUID())
        let library = invitationLibrary(root: root, behavior: behavior)
        let first = try XCTUnwrap(InvitationLink.make(token: String(repeating: "a", count: 32)))
        let renewed = try XCTUnwrap(InvitationLink.make(token: String(repeating: "b", count: 32)))
        let id = try await library.joinInvitation(first)
        let store = try XCTUnwrap(library.activeStore)
        store.data.places = [Place(id: "offline", title: "Lokal")]
        store.data.dirty = ["offline"]
        behavior.membershipLost = true
        let failed = await store.sync()
        XCTAssertFalse(failed)
        XCTAssertNil(store.inviteURL)
        XCTAssertTrue(library.showLibrary())
        XCTAssertTrue(library.open(id))
        let reopened = try XCTUnwrap(library.activeStore)
        XCTAssertNil(reopened.inviteURL)
        XCTAssertTrue(reopened.syncStatus.contains("Einladung"))
        behavior.membershipLost = false
        let rejoined = try await library.joinInvitation(renewed)
        XCTAssertEqual(rejoined, id)
        XCTAssertTrue(library.activeStore === reopened)
        XCTAssertEqual(behavior.syncRoots.last, reopened.root)
        XCTAssertEqual(reopened.inviteURL, renewed)
        XCTAssertEqual(reopened.syncStatus, "Synchronisiert")
        XCTAssertNil(reopened.error)
        XCTAssertTrue(library.showLibrary())
        XCTAssertTrue(library.open(id))
        XCTAssertEqual(library.activeStore?.inviteURL, renewed)
        XCTAssertEqual(library.activeStore?.data.places.first?.title, "Lokal")
        XCTAssertEqual(library.activeStore?.data.dirty, ["offline"])
        XCTAssertTrue(library.showLibrary())
        let inactive = try await library.joinInvitation(first)
        XCTAssertEqual(inactive, id)
        XCTAssertEqual(library.activeStore?.inviteURL, first)
        XCTAssertEqual(library.activeStore?.data.places.first?.title, "Lokal")
        XCTAssertEqual(library.entries.count, 1)
    }

    func testLostAccessAlertsOnceAndTheCopyCanContinueAsOwnTrip() async throws {
        let root = try temporaryRoot()
        let behavior = JoinService.Behavior(remoteID: UUID())
        let library = invitationLibrary(root: root, behavior: behavior)
        let id = try await library.joinInvitation(try XCTUnwrap(InvitationLink.make(token: String(repeating: "a", count: 32))))
        var store = try XCTUnwrap(library.activeStore)
        XCTAssertTrue(store.upsert(Place(id: "platz", title: "Marktplatz")))
        var photo = try XCTUnwrap(store.addTripMemory(data: jpeg()))
        photo.authorID = UUID().uuidString
        photo.storagePath = "gruppe/foto.jpg"
        store.data.tripMemories = [photo]
        store.data.documents = [TravelDocument(id: "fehlt", name: "Nie geladen", filename: "fehlt.pdf", extractedText: "")]
        behavior.membershipLost = true
        _ = await store.sync()
        XCTAssertNotNil(store.error)
        library.showLibrary()
        XCTAssertTrue(library.open(id))
        store = try XCTUnwrap(library.activeStore)
        _ = await store.sync()
        XCTAssertNil(store.error, "Der fehlende Zugang darf nicht bei jedem Start ein Fenster öffnen")

        let continued = await store.continueAsOwnTrip()
        XCTAssertTrue(continued)
        library.refreshActiveEntry()
        XCTAssertFalse(store.isShared)
        XCTAssertNil(library.entries.first?.remoteTripID)
        XCTAssertEqual(store.places.map(\.id), ["platz"])
        XCTAssertTrue(store.data.documents.isEmpty)
        XCTAssertEqual(store.tripMemories.first?.authorID, "")
        XCTAssertNil(store.tripMemories.first?.storagePath)
        XCTAssertEqual(store.data.dirty, ["platz", "trip", "photo-" + photo.id])
    }

    private func jpeg() -> Data {
        UIGraphicsImageRenderer(size: CGSize(width: 8, height: 8)).image { context in
            UIColor.blue.setFill(); context.fill(CGRect(x: 0, y: 0, width: 8, height: 8))
        }.jpegData(compressionQuality: 0.8) ?? Data()
    }

    func testFailedPausedInvitationCannotEraseConcurrentSuccessfulJoin() async throws {
        let root = try temporaryRoot()
        let remoteID = UUID()
        let behavior = JoinService.Behavior(remoteID: remoteID)
        let library = TripLibrary(root: root.appendingPathComponent("library"),
                                  legacyRoot: root.appendingPathComponent("legacy"),
                                  shareInbox: ShareInbox(root: root.appendingPathComponent("share")),
                                  storeFactory: { path, inbox, publishes in
                                      let store = AlbumStore(root: path, shareInbox: inbox, publishesShareContext: publishes)
                                      store.syncService = JoinService(behavior: behavior)
                                      return store
                                  })
        let invite = try XCTUnwrap(InvitationLink.make(token: String(repeating: "c", count: 32)))
        behavior.pauseNextJoin = true
        behavior.failPausedJoin = true
        let failedJoin = Task { try? await library.joinInvitation(invite) }
        while !behavior.joinStarted { await Task.yield() }

        let successfulID = try await library.joinInvitation(invite)
        XCTAssertEqual(library.entries.count, 1)
        XCTAssertEqual(library.activeID, successfulID)
        behavior.releasePausedJoin = true
        let failedResult = await failedJoin.value
        XCTAssertNil(failedResult)
        XCTAssertEqual(library.entries.count, 1)
        XCTAssertEqual(library.entries.first?.remoteTripID, remoteID)
        XCTAssertEqual(library.activeID, successfulID)
    }

    func testConcurrentSuccessfulInvitationsConvergeAfterStagedShutdown() async throws {
        let root = try temporaryRoot()
        let remoteID = UUID()
        let behavior = JoinService.Behavior(remoteID: remoteID)
        let library = TripLibrary(root: root.appendingPathComponent("library"),
                                  legacyRoot: root.appendingPathComponent("legacy"),
                                  shareInbox: ShareInbox(root: root.appendingPathComponent("share")),
                                  storeFactory: { path, inbox, publishes in
                                      let store = AlbumStore(root: path, shareInbox: inbox, publishesShareContext: publishes)
                                      store.syncService = JoinService(behavior: behavior)
                                      return store
                                  })
        let invite = try XCTUnwrap(InvitationLink.make(token: String(repeating: "d", count: 32)))
        behavior.pauseNextJoin = true
        let first = Task { try? await library.joinInvitation(invite) }
        while behavior.pausedJoinCount < 1 { await Task.yield() }
        behavior.pauseNextJoin = true
        let second = Task { try? await library.joinInvitation(invite) }
        while behavior.pausedJoinCount < 2 { await Task.yield() }
        behavior.releasePausedJoin = true

        let firstResult = await first.value
        let secondResult = await second.value
        let firstID = try XCTUnwrap(firstResult)
        let secondID = try XCTUnwrap(secondResult)
        XCTAssertEqual(firstID, secondID)
        XCTAssertEqual(library.entries.count, 1)
        XCTAssertEqual(library.entries.first?.remoteTripID, remoteID)
    }

    func testIndexCommitFailureRollsBackCreatedTripAndJoinedFolder() async throws {
        let root = try temporaryRoot()
        let inbox = ShareInbox(root: root.appendingPathComponent("share"))
        let failingWriter: (Data, URL) throws -> Void = { _, _ in throw CocoaError(.fileWriteUnknown) }
        let blankLibrary = TripLibrary(root: root.appendingPathComponent("blank-library"),
                                       legacyRoot: root.appendingPathComponent("blank-legacy"),
                                       shareInbox: inbox, indexWriter: failingWriter)
        XCTAssertNil(blankLibrary.createBlankTrip(title: "Rollback"))
        XCTAssertTrue(blankLibrary.entries.isEmpty)
        let blankTrips = try FileManager.default.contentsOfDirectory(at: blankLibrary.root.appendingPathComponent("Trips"), includingPropertiesForKeys: nil)
        XCTAssertTrue(blankTrips.isEmpty)

        let behavior = JoinService.Behavior(remoteID: UUID())
        let joinedLibrary = TripLibrary(root: root.appendingPathComponent("join-library"),
                                        legacyRoot: root.appendingPathComponent("join-legacy"),
                                        shareInbox: inbox,
                                        storeFactory: { path, shareInbox, publishes in
                                            let store = AlbumStore(root: path, shareInbox: shareInbox, publishesShareContext: publishes)
                                            store.syncService = JoinService(behavior: behavior)
                                            return store
                                        },
                                        indexWriter: failingWriter)
        let invite = try XCTUnwrap(InvitationLink.make(token: String(repeating: "b", count: 32)))
        do {
            _ = try await joinedLibrary.joinInvitation(invite)
            XCTFail("Expected index commit failure")
        } catch {}
        XCTAssertTrue(joinedLibrary.entries.isEmpty)
        let joinTrips = try FileManager.default.contentsOfDirectory(at: joinedLibrary.root.appendingPathComponent("Trips"), includingPropertiesForKeys: nil)
        XCTAssertTrue(joinTrips.isEmpty)
    }
}
