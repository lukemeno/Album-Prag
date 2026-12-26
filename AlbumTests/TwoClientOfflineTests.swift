import Foundation
import XCTest
@testable import Album

@MainActor
final class TwoClientOfflineTests: XCTestCase {
    // Ein Name aus einem früheren Test würde sich sonst als Mitreisender eintragen.
    override func setUp() {
        super.setUp()
        UserDefaults.standard.removeObject(forKey: "album.myName")
    }

    func testEveryoneOnASharedTripAppearsAsCompanion() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let server = OfflineTripServer()
        server.online = true
        server.trip.title = "Porto"
        var stores: [AlbumStore] = []
        for name in ["Lena", "Marek"] {
            let folder = root.appendingPathComponent(name)
            let store = AlbumStore(root: folder, shareInbox: ShareInbox(root: folder.appendingPathComponent("inbox")),
                                   publishesShareContext: false, localName: name)
            store.syncService = OfflineTripClient(server)
            store.data.collaboration = CollaborationState(tripID: server.id, inviteToken: nil)
            store.data.trip = server.trip
            store.data.dirty = []
            stores.append(store)
        }
        for store in stores + stores + stores {
            let synced = await store.sync()
            XCTAssertTrue(synced, store.error ?? "")
        }
        XCTAssertEqual(server.trip.title, "Porto")
        XCTAssertEqual(Set(server.trip.travelers ?? []), ["Lena", "Marek"])
        XCTAssertEqual(ReiseInitialen.companions(stores[0].data.trip.travelers ?? [], me: "Lena"), ["Marek"])
        XCTAssertEqual(ReiseInitialen.companions(stores[1].data.trip.travelers ?? [], me: "Marek"), ["Lena"])
        XCTAssertTrue(stores.allSatisfy { $0.data.dirty.isEmpty })
        for store in stores { await store.shutdown() }
    }

    func testRegisteringKeepsBookingNamesAndConcurrentTripEdits() {
        var data = AlbumData()
        data.trip.travelers = ["Mia Muster", "Tom Beispiel"]
        XCTAssertFalse(data.registerTraveler("Mia"), "Dieselbe Person steht schon aus der Buchung da")
        XCTAssertFalse(data.registerTraveler("Ich"))
        XCTAssertEqual(ReiseInitialen.companions(data.trip.travelers ?? [], me: "Mia"), ["Tom Beispiel"])
        data.trip.updatedAt = Date(timeIntervalSince1970: 100)
        XCTAssertTrue(data.registerTraveler("Ada"))
        var edited = data.trip
        edited.title = "Neuer Titel"
        edited.travelers = nil
        edited.updatedAt = Date(timeIntervalSince1970: 101)
        XCTAssertEqual(AlbumMerge.trip(local: data.trip, remote: edited).title, "Neuer Titel")
    }

    func testOfflineRestartAndRepeatedSyncPreserveBothLedgersAndOneIdea() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let server = OfflineTripServer()

        func open(_ name: String) -> AlbumStore {
            let folder = root.appendingPathComponent(name)
            let store = AlbumStore(root: folder, shareInbox: ShareInbox(root: folder.appendingPathComponent("inbox")),
                                   publishesShareContext: false)
            store.syncService = OfflineTripClient(server)
            return store
        }

        for name in ["A", "B"] {
            let store = open(name)
            store.data.collaboration = CollaborationState(tripID: server.id, inviteToken: nil)
            store.data.trip = server.trip
            store.data.dirty = []
            if name == "A" {
                XCTAssertTrue(store.upsert(Place(id: "idea", title: "Museum", planningSchemaVersion: 2),
                                           photoAutomation: .suppress))
            }
            XCTAssertTrue(store.saveExpense(TravelExpense(id: name, title: "Ticket " + name,
                                                          amountCents: name == "A" ? 300 : 500,
                                                          payer: name, participants: ["A", "B"])))
            let synced = await store.sync()
            XCTAssertFalse(synced)
            XCTAssertNil(store.error, "Kein Netz ist unterwegs normal und öffnet kein Hinweisfenster")
            await store.shutdown()
        }
        XCTAssertEqual(server.writes, 0)
        let a = open("A")
        let b = open("B")
        XCTAssertEqual(a.data.dirty, ["trip", "idea"])
        XCTAssertEqual(b.data.dirty, ["trip"])
        XCTAssertEqual(a.data.trip.expenses?.map(\.id), ["A"])
        XCTAssertEqual(b.data.trip.expenses?.map(\.id), ["B"])
        XCTAssertTrue(b.data.places.isEmpty)
        server.online = true
        for store in [a, b, a, b, a] {
            let synced = await store.sync()
            XCTAssertTrue(synced, store.error ?? "")
        }
        XCTAssertEqual(server.writes, 2)
        XCTAssertEqual(server.places.count, 1)
        XCTAssertEqual(server.trip.expenses?.count, 2)
        for store in [a, b] { await store.shutdown() }

        for name in ["A", "B"] {
            let store = open(name)
            XCTAssertTrue(store.data.dirty.isEmpty)
            XCTAssertEqual(store.data.places.map(\.id), ["idea"])
            XCTAssertEqual(store.data.places.first?.title, "Museum")
            let expenses = try XCTUnwrap(store.data.trip.expenses).sorted { $0.id < $1.id }
            XCTAssertEqual(expenses.map(\.id), ["A", "B"])
            XCTAssertEqual(expenses.map(\.amountCents), [300, 500])
            await store.shutdown()
        }
    }

    /// Eine Person ändert die Unterkunft, die andere gleichzeitig ohne Netz die Notizen, dazu verschiedene Felder desselben Orts.
    func testEditsToDifferentFieldsOnTwoPhonesBothSurvive() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let server = OfflineTripServer()
        server.online = true
        func open(_ name: String) -> AlbumStore {
            let folder = root.appendingPathComponent(name)
            let store = AlbumStore(root: folder, shareInbox: ShareInbox(root: folder.appendingPathComponent("inbox")),
                                   publishesShareContext: false, localName: name)
            store.syncService = OfflineTripClient(server)
            store.data.collaboration = CollaborationState(tripID: server.id, inviteToken: nil)
            store.data.trip = server.trip
            store.data.places = []
            store.data.dirty = []
            return store
        }
        let a = open("Ada"), b = open("Ben")
        XCTAssertTrue(a.upsert(Place(id: "museum", title: "Museum", planningSchemaVersion: 2), photoAutomation: .suppress))
        for store in [a, b, a, b, a] { _ = await store.sync() }
        XCTAssertEqual(b.places.map(\.id), ["museum"])

        func edit(_ store: AlbumStore, _ change: (inout TripInfo, inout Place) -> Void) throws {
            var trip = store.data.trip
            var place = try XCTUnwrap(store.places.first)
            change(&trip, &place)
            XCTAssertTrue(store.updateTrip(trip))
            XCTAssertTrue(store.upsert(place, photoAutomation: .suppress))
        }
        try edit(b) { trip, place in trip.notes = "Pässe einpacken"; place.note = "Montags zu" }
        try edit(a) { trip, place in trip.hotel = "Hotel am Fluss"; place.address = "Hauptstraße 1" }
        for store in [a, b, a, b] {
            let synced = await store.sync()
            XCTAssertTrue(synced, store.error ?? "")
        }
        for store in [a, b] {
            XCTAssertEqual(store.data.trip.hotel, "Hotel am Fluss")
            XCTAssertEqual(store.data.trip.notes, "Pässe einpacken")
            XCTAssertEqual(store.places.first?.address, "Hauptstraße 1")
            XCTAssertEqual(store.places.first?.note, "Montags zu")
            await store.shutdown()
        }
    }

    func testLaterServerWriteDoesNotAcknowledgeNewerOfflineTripEdit() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let server = OfflineTripServer()
        server.online = true
        server.trip.notes = "Älterer Entwurf"
        server.trip.updatedAt = Date(timeIntervalSince1970: 100)
        server.writtenAt = Date(timeIntervalSince1970: 300)
        let store = AlbumStore(root: root, shareInbox: ShareInbox(root: root.appendingPathComponent("inbox")),
                               publishesShareContext: false)
        store.syncService = OfflineTripClient(server)
        store.data.collaboration = CollaborationState(tripID: server.id, inviteToken: nil)
        store.data.trip = server.trip
        store.data.trip.notes = "Lokale Änderung"
        store.data.trip.updatedAt = Date(timeIntervalSince1970: 200)
        store.data.dirty = ["trip"]
        XCTAssertTrue(store.persist())

        for _ in 0..<2 {
            let synced = await store.sync()
            XCTAssertTrue(synced, store.error ?? "")
            XCTAssertEqual(server.trip.notes, "Lokale Änderung")
            XCTAssertEqual(server.writes, 1)
            XCTAssertTrue(store.data.dirty.isEmpty)
        }

        store.data.trip.notes = "Überholt"
        store.data.trip.updatedAt = Date(timeIntervalSince1970: 350)
        store.data.dirty = ["trip"]
        server.trip.notes = "Neuer auf dem anderen Gerät"
        server.trip.updatedAt = Date(timeIntervalSince1970: 400)
        server.writtenAt = Date(timeIntervalSince1970: 450)
        let synced = await store.sync()
        XCTAssertTrue(synced)
        XCTAssertEqual(store.data.trip.notes, "Neuer auf dem anderen Gerät")
        XCTAssertEqual(server.writes, 1)
        XCTAssertTrue(store.data.dirty.isEmpty)
        await store.shutdown()
    }

    func testResponseAfterTripSwitchDoesNotReachNewTripOrRestartRealtime() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let library = TripLibrary(root: root.appendingPathComponent("library"),
                                  legacyRoot: root.appendingPathComponent("legacy"),
                                  shareInbox: ShareInbox(root: root.appendingPathComponent("inbox")))
        let first = try XCTUnwrap(library.createBlankTrip(title: "Erste"))
        let second = try XCTUnwrap(library.createBlankTrip(title: "Zweite"))
        XCTAssertTrue(library.open(first))
        let previous = try XCTUnwrap(library.activeStore)
        let server = OfflineTripServer()
        server.online = true
        server.places["late"] = Place(id: "late", title: "Nur erste Reise", planningSchemaVersion: 2)
        let client = OfflineTripClient(server)
        previous.syncService = client
        previous.data.collaboration = CollaborationState(tripID: server.id, inviteToken: nil)
        XCTAssertTrue(previous.persist())
        client.beforeResponse = { XCTAssertTrue(library.open(second)) }

        let accepted = await previous.sync()
        XCTAssertFalse(accepted)
        XCTAssertEqual(client.receivedPlaceIDs, ["late"])
        XCTAssertTrue(previous.data.places.isEmpty)
        XCTAssertEqual(server.writes, 0)
        XCTAssertEqual(client.realtimeStarts, 0)
        XCTAssertEqual(library.activeID, second)
        let active = try XCTUnwrap(library.activeStore)
        XCTAssertTrue(active.data.places.isEmpty)
        XCTAssertNil(active.data.collaboration)
        XCTAssertTrue(library.showLibrary())
        XCTAssertTrue(library.open(second))
        let current = try XCTUnwrap(library.activeStore)
        XCTAssertTrue(current.data.places.isEmpty)
        XCTAssertNil(current.data.collaboration)
        XCTAssertEqual(current.data.trip.title, "Zweite")
        XCTAssertTrue(library.open(first))
        XCTAssertEqual(library.activeStore?.data.places, [])
        XCTAssertEqual(library.activeStore?.data.collaboration?.tripID, server.id)
        XCTAssertTrue(library.showLibrary())
    }
}

@MainActor
private final class OfflineTripClient: AlbumSyncService {
    let server: OfflineTripServer
    let syncEngine: SupabaseSync
    var beforeResponse: (() -> Void)?
    var realtimeStarts = 0
    var receivedPlaceIDs: [String] = []

    init(_ server: OfflineTripServer) {
        self.server = server
        syncEngine = SupabaseSync(writeTransport: server)
    }

    func sync(store: AlbumStore) async throws {
        guard store.data.collaboration?.tripID == server.id else { throw AlbumSyncError.missingTrip }
        guard server.online else { throw URLError(.notConnectedToInternet) }
        beforeResponse?()
        syncEngine.reconcileTripForTesting(store: store, remote: server.trip, tripID: server.id, writtenAt: server.writtenAt)
        for place in server.places.values {
            receivedPlaceIDs.append(place.id)
            try await syncEngine.reconcilePlaceForTesting(store: store, remote: place, tripID: server.id)
        }
        syncEngine.seedRevisionCacheForTesting(server.revision, tripID: server.id, store: store)
        try await syncEngine.pushDirtyForTesting(store: store, tripID: server.id)
        guard store.persist() else { throw CocoaError(.fileWriteUnknown) }
    }

    func startRealtime(onChange: @escaping @MainActor @Sendable () async -> Void) { realtimeStarts += 1 }
    func createTrip(store: AlbumStore) async throws -> CollaborationState { throw AlbumSyncError.missingConfiguration }
    func joinTrip(token: String) async throws -> CollaborationState { throw AlbumSyncError.missingConfiguration }
}

@MainActor
private final class OfflineTripServer: SupabaseSyncWriteTransport {
    let id = UUID()
    var online = false
    var writes = 0
    var trip = TripInfo()
    var writtenAt = Date()
    var places: [String: Place] = [:]
    var revision = V2SyncRevision(tripUpdatedAt: "initial", placeUpdatedAt: [:])

    init() { trip.planningSchemaVersion = 2 }

    func syncTripV2(tripID: UUID, tripPayload: TripInfo?, expectedTripUpdatedAt: String?,
                    places: [V2PlaceSyncPayload]) async throws -> V2SyncRevision {
        guard tripID == id, tripPayload == nil || expectedTripUpdatedAt == revision.tripUpdatedAt,
              places.allSatisfy({ $0.expectedUpdatedAt == revision.placeUpdatedAt[$0.id] })
        else { throw AlbumSyncError.syncConflict }
        writes += 1
        let stamp = "revision-\(writes)"
        if let tripPayload { trip = tripPayload }
        var versions = revision.placeUpdatedAt
        for row in places {
            self.places[row.id] = row.payload
            versions[row.id] = stamp
        }
        revision = V2SyncRevision(tripUpdatedAt: tripPayload == nil ? revision.tripUpdatedAt : stamp,
                                  placeUpdatedAt: versions)
        return revision
    }

    func updateTrip(tripID: UUID, payload: TripInfo) async throws { throw AlbumSyncError.missingConfiguration }
    func upsertPlace(id: String, tripID: UUID, payload: Place, updatedAt: Date, deleted: Bool) async throws {
        throw AlbumSyncError.missingConfiguration
    }
    func uploadImage(path: String, data: Data) async throws { throw AlbumSyncError.missingConfiguration }
    func removeImage(path: String) async throws { throw AlbumSyncError.missingConfiguration }
    func uploadDocument(path: String, data: Data) async throws { throw AlbumSyncError.missingConfiguration }
    func upsertDocument(id: String, tripID: UUID, name: String, filename: String, extractedText: String,
                        storagePath: String, updatedAt: Date) async throws { throw AlbumSyncError.missingConfiguration }
}
