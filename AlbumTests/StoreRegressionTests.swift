import XCTest
import PDFKit
import CoreLocation
import ImageIO
import UIKit
import UniformTypeIdentifiers
@testable import Album

@MainActor
final class StoreRegressionTests: XCTestCase {
    private var roots: [URL] = []

    override func tearDownWithError() throws {
        for root in roots { try? FileManager.default.removeItem(at: root) }
        roots.removeAll()
        try super.tearDownWithError()
    }

    func testClearingConversationCanKeepPreferencesAcrossRelaunch() throws {
        let root = makeRoot()
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let store = makeStore(at: root)
        let session = AssistantSession(store: store)
        session.messages = [AssistantMessage(role: "user", text: "Wo essen wir?", reply: nil)]
        session.remember("Vegetarisch")
        XCTAssertEqual(AssistantSession(store: store).messages.count, 1)
        session.clear(keepingPreferences: true)
        let restored = AssistantSession(store: store)
        XCTAssertTrue(restored.messages.isEmpty)
        XCTAssertEqual(restored.preferences, ["Vegetarisch"])
        restored.clear()
        XCTAssertTrue(AssistantSession(store: store).preferences.isEmpty)
    }

    private func makeRoot() -> URL {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("store-regression-\(UUID().uuidString)", isDirectory: true)
        roots.append(root)
        return root
    }

    private func makeStore(at root: URL) -> AlbumStore {
        AlbumStore(root: root, shareInbox: ShareInbox(root: makeRoot()))
    }

    private func makePersistenceBlocker(for root: URL) throws {
        let albumFile = root.appendingPathComponent("album.json")
        try FileManager.default.removeItem(at: albumFile)
        try FileManager.default.createDirectory(at: albumFile, withIntermediateDirectories: false)
    }

    func testMarkVisitedUsesLatestDetailsAndOnlySavesOnce() throws {
        let root = makeRoot()
        let store = makeStore(at: root)
        store.data.trip = .legacyPrague()
        let day = TripInfo.legacyPragueStart
        let original = Place(title: "Museum", image: .bundled(name: "imgPhotoOldTown"), franked: true,
                             plannedDate: day, planningSchemaVersion: 2, dayOrder: 1)
        store.data.places = [original]
        store.data.places[0].note = "Treffen am anderen Eingang"
        var expected = store.data.places[0]
        XCTAssertTrue(store.markVisited(placeID: original.id, on: day))
        let saved = try XCTUnwrap(store.places.first)
        expected.visited = true
        expected.updatedAt = saved.updatedAt
        XCTAssertEqual(saved, expected)
        XCTAssertTrue(store.data.dirty.contains(original.id))
        XCTAssertFalse(store.markVisited(placeID: original.id))
        XCTAssertEqual(store.places.first, saved)
        XCTAssertNil(store.error)
        XCTAssertEqual(makeStore(at: root).places.first, saved)
    }

    func testMarkVisitedRejectsUnconfirmedDeletedAndMissingPlaces() {
        let store = makeStore(at: makeRoot())
        let deleted = Place(title: "Gelöscht", franked: true, deleted: true)
        let idea = Place(title: "Nur eine Idee")
        store.data.places = [deleted, idea]
        let dirty = store.data.dirty
        for id in [deleted.id, idea.id, "unbekannt"] {
            XCTAssertFalse(store.markVisited(placeID: id))
        }
        XCTAssertEqual(store.data.places, [deleted, idea])
        XCTAssertEqual(store.data.dirty, dirty)
        XCTAssertNotNil(store.error)
    }

    func testMarkVisitedRechecksDayOrderingAndActiveTrip() {
        let store = makeStore(at: makeRoot())
        let day = TripInfo.legacyPragueStart
        store.data.trip = .legacyPrague()
        let first = Place(title: "Erster Ort", franked: true, plannedDate: day, dayOrder: 0)
        let next = Place(title: "Zweiter Ort", franked: true, plannedDate: day, dayOrder: 1)
        store.data.places = [next, first]
        XCTAssertFalse(store.markVisited(placeID: first.id, on: TripInfo.legacyPragueEnd))
        XCTAssertFalse(store.markVisited(placeID: next.id, on: day))
        XCTAssertEqual(store.data.places, [next, first])
        XCTAssertTrue(store.markVisited(placeID: next.id), "Das Ortsblatt darf einen späteren Ort ausdrücklich abhaken.")
        store.stopOwnedCallbacks()
        XCTAssertFalse(store.markVisited(placeID: first.id))
        XCTAssertEqual(store.places.last, first)
    }

    func testMarkVisitedRollsBackOnWriteFailureAndAllowsRetry() throws {
        let root = makeRoot()
        let store = makeStore(at: root)
        let stop = Place(title: "Markt", franked: true)
        store.data.places = [stop]
        XCTAssertTrue(store.persist())
        let dirty = store.data.dirty
        try makePersistenceBlocker(for: root)
        XCTAssertFalse(store.markVisited(placeID: stop.id))
        XCTAssertEqual(store.places.first, stop)
        XCTAssertEqual(store.data.dirty, dirty)
        XCTAssertNotNil(store.error)
        try FileManager.default.removeItem(at: root.appendingPathComponent("album.json"))
        XCTAssertTrue(store.markVisited(placeID: stop.id))
        XCTAssertEqual(makeStore(at: root).places.first?.visited, true)
    }

    func testUpsertRollsBackWithoutDeletingCallerOwnedImageWhenPersistenceFails() throws {
        let root = makeRoot()
        let store = makeStore(at: root)
        let oldImage = UploadedPlaceImage(id: "old", storagePath: nil, pixelWidth: 1, pixelHeight: 1)
        let newImage = UploadedPlaceImage(id: "new", storagePath: nil, pixelWidth: 1, pixelHeight: 1)
        let images = root.appendingPathComponent("images", isDirectory: true)
        try FileManager.default.createDirectory(at: images, withIntermediateDirectories: true)
        try Data("old".utf8).write(to: PlaceImageStorage.localURL(for: oldImage, root: root))
        try Data("new".utf8).write(to: PlaceImageStorage.localURL(for: newImage, root: root))

        let original = Place(id: "photo-place", title: "Vorher", image: .uploaded(oldImage))
        store.data.places = [original]
        XCTAssertTrue(store.persist())
        try makePersistenceBlocker(for: root)

        var replacement = original
        replacement.title = "Nachher"
        replacement.image = .uploaded(newImage)
        XCTAssertFalse(store.upsert(replacement))
        XCTAssertEqual(store.data.places.first, original)
        XCTAssertTrue(FileManager.default.fileExists(atPath: PlaceImageStorage.localURL(for: oldImage, root: root).path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: PlaceImageStorage.localURL(for: newImage, root: root).path))
    }

    func testSuccessfulImageReplacementRemovesOldFileAfterCommit() throws {
        let root = makeRoot()
        let store = makeStore(at: root)
        let oldImage = UploadedPlaceImage(id: "old", storagePath: nil, pixelWidth: 1, pixelHeight: 1)
        let newImage = UploadedPlaceImage(id: "new", storagePath: nil, pixelWidth: 1, pixelHeight: 1)
        let images = root.appendingPathComponent("images", isDirectory: true)
        try FileManager.default.createDirectory(at: images, withIntermediateDirectories: true)
        try Data("old".utf8).write(to: PlaceImageStorage.localURL(for: oldImage, root: root))
        try Data("new".utf8).write(to: PlaceImageStorage.localURL(for: newImage, root: root))
        let original = Place(id: "photo-place", title: "Vorher", image: .uploaded(oldImage))
        store.data.places = [original]
        XCTAssertTrue(store.persist())

        var replacement = original
        replacement.title = "Nachher"
        replacement.image = .uploaded(newImage)
        XCTAssertTrue(store.upsert(replacement))
        XCTAssertFalse(FileManager.default.fileExists(atPath: PlaceImageStorage.localURL(for: oldImage, root: root).path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: PlaceImageStorage.localURL(for: newImage, root: root).path))
    }

    func testTripAndPDFMutationsRollBackTogetherWithCopiedPDF() throws {
        let root = makeRoot()
        let store = makeStore(at: root)
        store.data.trip.notes = "Vorher"
        XCTAssertTrue(store.persist())

        let pdf = PDFDocument()
        pdf.insert(PDFPage(), at: 0)
        let sourceRoot = makeRoot()
        try FileManager.default.createDirectory(at: sourceRoot, withIntermediateDirectories: true)
        let source = sourceRoot.appendingPathComponent("booking.pdf")
        let sourceData = try XCTUnwrap(pdf.dataRepresentation())
        try sourceData.write(to: source)
        try makePersistenceBlocker(for: root)

        var changedTrip = store.data.trip
        changedTrip.notes = "Nachher"
        XCTAssertFalse(store.updateTrip(changedTrip))
        XCTAssertEqual(store.data.trip.notes, "Vorher")

        XCTAssertThrowsError(try store.importPDF(source, id: "booking"))
        XCTAssertTrue(store.data.documents.isEmpty)
        XCTAssertFalse(FileManager.default.fileExists(atPath: root.appendingPathComponent("booking.pdf").path))
    }

    func testUpdateTripReturnsTrueAndPersistsCommittedTrip() throws {
        let root = makeRoot()
        let store = makeStore(at: root)
        var changedTrip = store.data.trip
        changedTrip.notes = "Gespeichert"

        XCTAssertTrue(store.updateTrip(changedTrip))
        XCTAssertEqual(AlbumStore(root: root).data.trip.notes, "Gespeichert")
    }

    func testOpeningHoursResolverUsesBoundedConcurrency() async throws {
        let store = makeStore(at: makeRoot())
        store.data.places = (0..<6).map { index in
            Place(id: "hours-\(index)", title: "Ort \(index)", category: "Essen & Trinken",
                  lat: 50.08 + Double(index) * 0.001, lng: 14.42, franked: true)
        }
        var active = 0
        var maxActive = 0
        var calls = 0
        store.openingHoursResolver = { _ in
            calls += 1
            active += 1
            maxActive = max(maxActive, active)
            try? await Task.sleep(for: .milliseconds(100))
            active -= 1
            return "09:00–18:00"
        }

        _ = await store.proposeDayPlan(keepAssigned: true)

        XCTAssertEqual(calls, 6)
        XCTAssertGreaterThanOrEqual(maxActive, 2, "Der Fake muss echte Überlappung zeigen")
        XCTAssertLessThanOrEqual(maxActive, 3, "Die Öffnungszeiten-Abfragen müssen begrenzt bleiben")
        XCTAssertEqual(active, 0)
    }

    func testOpeningHoursCancellationPropagatesToCooperativeResolvers() async throws {
        let store = makeStore(at: makeRoot())
        store.data.places = (0..<6).map { index in
            Place(id: "cooperative-hours-\(index)", title: "Ort \(index)", category: "Essen & Trinken",
                  lat: 50.08 + Double(index) * 0.001, lng: 14.42, franked: true)
        }
        var starts = 0
        var cancellations = 0
        store.openingHoursResolver = { _ in
            starts += 1
            do {
                try await Task.sleep(for: .seconds(30))
                return "09:00–18:00"
            } catch {
                cancellations += 1
                return nil
            }
        }

        let task = Task { await store.proposeDayPlan(keepAssigned: true) }
        while starts < 3 { await Task.yield() }
        task.cancel()
        _ = await task.value

        XCTAssertEqual(starts, 3)
        XCTAssertEqual(cancellations, 3, "Structured Cancellation muss alle aktiven Resolver erreichen")
        XCTAssertTrue(store.data.places.allSatisfy { $0.openingHours == nil })
    }

    func testOpeningHoursCancellationStopsAfterCurrentBoundedBatchWithoutWrites() async throws {
        let store = makeStore(at: makeRoot())
        store.data.places = (0..<6).map { index in
            Place(id: "cancel-hours-\(index)", title: "Ort \(index)", category: "Essen & Trinken",
                  lat: 50.08 + Double(index) * 0.001, lng: 14.42, franked: true)
        }
        let gate = OpeningHoursBatchGate()
        store.openingHoursResolver = { _ in await gate.wait() }

        let task = Task { await store.proposeDayPlan(keepAssigned: true) }
        while gate.requestedCount < 3 { await Task.yield() }
        task.cancel()
        // Der Fake ignoriert Cancellation absichtlich; freigeben, damit die aktuelle Batch sauber ausläuft.
        gate.resumeAll("09:00–18:00")
        _ = await task.value

        XCTAssertEqual(gate.requestedCount, 3, "Nach Cancellation darf keine zweite Batch gestartet werden")
        XCTAssertTrue(store.data.places.allSatisfy { $0.openingHours == nil }, "Cancellation darf keine verspäteten Ergebnisse schreiben")
    }

    func testOpeningHoursResultIsDroppedWhenPlaceChangedWhileRequestWasInFlight() async throws {
        let root = makeRoot()
        let store = makeStore(at: root)
        let place = Place(id: "cafe", title: "Café", category: "Essen & Trinken", lat: 50.08, lng: 14.42, franked: true)
        XCTAssertTrue(store.upsert(place))
        let gate = AsyncValueGate<String?>()
        store.openingHoursResolver = { _ in await gate.wait() }

        let task = Task { await store.proposeDayPlan(keepAssigned: true) }
        while !gate.requested { await Task.yield() }
        var edited = place
        edited.title = "Neues Café"
        XCTAssertTrue(store.upsert(edited))
        gate.resume("09:00–18:00")
        _ = await task.value

        let current = try XCTUnwrap(store.data.places.first(where: { $0.id == place.id }))
        XCTAssertEqual(current.title, "Neues Café")
        XCTAssertNil(current.openingHours)
    }

    func testGeocodeResultIsDroppedWhenHotelAddressChangedWhileRequestWasInFlight() async throws {
        let root = makeRoot()
        let store = makeStore(at: root)
        let gate = AsyncValueGate<CLLocationCoordinate2D?>()
        store.geocodeAddressResolver = { _ in await gate.wait() }
        var extracted = ExtractedTrip()
        extracted.hotel.name = "Hotel A"
        extracted.hotel.address = "Alte Straße"

        let task = Task { await store.applyExtraction(extracted) }
        while !gate.requested { await Task.yield() }
        let hotelID = "hotel-" + "Hotel A".lowercased().filter { $0.isLetter || $0.isNumber }
        var edited = try XCTUnwrap(store.data.places.first(where: { $0.id == hotelID }))
        edited.address = "Neue Straße"
        XCTAssertTrue(store.upsert(edited))
        gate.resume(CLLocationCoordinate2D(latitude: 50.08, longitude: 14.42))
        await task.value

        let current = try XCTUnwrap(store.data.places.first(where: { $0.id == hotelID }))
        XCTAssertEqual(current.address, "Neue Straße")
        XCTAssertNil(current.coordinate)
    }

    func testCreateJoinStartRealtimeAndOverlappingSyncRunsOneFollowUp() async throws {
        let createStore = makeStore(at: makeRoot())
        let createService = StoreSyncProbe()
        createStore.syncService = createService
        let invitation = try await createStore.createSharedTrip()
        XCTAssertEqual(createService.realtimeStarts, 1)

        let joinStore = makeStore(at: makeRoot())
        let joinService = StoreSyncProbe()
        joinStore.syncService = joinService
        try await joinStore.joinSharedTrip(url: invitation)
        XCTAssertEqual(joinService.realtimeStarts, 1)
        XCTAssertEqual(joinService.syncCount, 1)

        let store = makeStore(at: makeRoot())
        let service = StoreSyncProbe()
        service.pauseFirstSync = true
        store.syncService = service
        store.data.places = [Place(id: "sync-place", title: "Sync place")]
        XCTAssertTrue(store.persist())
        store.data.collaboration = CollaborationState(tripID: UUID(), inviteToken: nil)
        XCTAssertTrue(store.persist())
        let first = Task { await store.sync() }
        while !service.firstSyncEntered { await Task.yield() }

        var changed = store.places[0]
        changed.note = "Während des Abgleichs geändert"
        XCTAssertTrue(store.upsert(changed))
        await store.sync()
        service.resumeFirstSync()
        await first.value
        for _ in 0..<100 where service.syncCount < 2 { try await Task.sleep(for: .milliseconds(20)) }
        XCTAssertEqual(service.syncCount, 2)
    }

    func testFailedSyncRetriesPendingChangesOnItsOwn() async throws {
        let store = makeStore(at: makeRoot())
        let service = StoreSyncProbe()
        service.failNextSync = true
        store.syncService = service
        store.firstRetryDelay = .milliseconds(100)
        store.data.collaboration = CollaborationState(tripID: UUID(), inviteToken: nil)
        store.data.dirty = ["trip"]
        XCTAssertTrue(store.persist())
        let first = await store.sync()
        XCTAssertFalse(first)
        for _ in 0..<40 where service.syncCount < 2 { try await Task.sleep(for: .milliseconds(50)) }
        XCTAssertGreaterThanOrEqual(service.syncCount, 2)
    }

    func testRequestedSyncWaitsForTheRunningOneInsteadOfReportingFailure() async throws {
        let store = makeStore(at: makeRoot())
        let service = StoreSyncProbe()
        service.pauseFirstSync = true
        store.syncService = service
        store.data.collaboration = CollaborationState(tripID: UUID(), inviteToken: nil)
        XCTAssertTrue(store.persist())
        let running = Task { await store.sync() }
        while !service.firstSyncEntered { await Task.yield() }
        let requested = Task { await store.syncNow() }
        await Task.yield()
        service.resumeFirstSync()
        _ = await running.value
        let result = await requested.value
        XCTAssertTrue(result)
        XCTAssertGreaterThanOrEqual(service.syncCount, 2)
    }

    func testDeletedDocumentIsGoneLocallyAndMarkedForTheGroup() throws {
        let root = makeRoot()
        let store = makeStore(at: root)
        let source = root.appendingPathComponent("quelle.pdf")
        try UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 100, height: 100)).pdfData { $0.beginPage() }.write(to: source)
        try store.importPDF(source, id: "allein")
        XCTAssertTrue(store.deleteDocument(id: "allein"))
        XCTAssertTrue(store.data.documents.isEmpty)
        XCTAssertFalse(FileManager.default.fileExists(atPath: root.appendingPathComponent("allein.pdf").path))
        XCTAssertFalse(store.data.dirty.contains { $0.hasPrefix("doc") })

        store.syncService = StoreSyncProbe()
        store.data.collaboration = CollaborationState(tripID: UUID(), inviteToken: nil)
        try store.importPDF(source, id: "geteilt")
        XCTAssertTrue(store.deleteDocument(id: "geteilt"))
        XCTAssertTrue(store.data.dirty.contains("doc-delete:geteilt"))
        XCTAssertFalse(store.data.dirty.contains("doc-geteilt"))
    }

    func testUnreadablePDFExplainsWhatToDo() throws {
        let root = makeRoot()
        let store = makeStore(at: root)
        let file = root.appendingPathComponent("kaputt.pdf")
        try Data("kein pdf".utf8).write(to: file)
        XCTAssertThrowsError(try store.importPDF(file)) {
            XCTAssertTrue($0.localizedDescription.contains("nicht als PDF öffnen"), $0.localizedDescription)
        }
        let locked = root.appendingPathComponent("gesperrt.pdf")
        let page = UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 100, height: 100)).pdfData { $0.beginPage() }
        XCTAssertTrue(try XCTUnwrap(PDFDocument(data: page)).write(to: locked, withOptions: [.userPasswordOption: "geheim", .ownerPasswordOption: "geheim"]))
        XCTAssertThrowsError(try store.importPDF(locked)) {
            XCTAssertTrue($0.localizedDescription.contains("Passwort"), $0.localizedDescription)
        }
    }

    func testMovingTheWholeTripMovesThePlanAlong() throws {
        let store = makeStore(at: makeRoot())
        var trip = TripInfo()
        trip.startDate = TripDay(rawValue: "2027-02-26"); trip.endDate = TripDay(rawValue: "2027-03-01")
        XCTAssertTrue(store.updateTrip(trip))
        store.data.places = [
            Place(id: "plan", title: "Museum", franked: true, plannedDate: TripDay(rawValue: "2027-02-28")),
            Place(id: "erledigt", title: "Café", franked: true, visited: true, plannedDate: TripDay(rawValue: "2027-02-27")),
            Place(id: "offen", title: "Idee")
        ]
        store.data.dirty = []
        var moved = store.data.trip
        moved.startDate = TripDay(rawValue: "2027-03-26"); moved.endDate = TripDay(rawValue: "2027-03-29")
        XCTAssertTrue(store.updateTrip(moved))
        func day(_ id: String) -> String? { store.places.first { $0.id == id }?.plannedDate?.rawValue }
        XCTAssertEqual(day("plan"), "2027-03-28")
        XCTAssertEqual(day("erledigt"), "2027-02-27")
        XCTAssertNil(day("offen"))
        XCTAssertEqual(store.data.dirty, ["trip", "plan"])

        moved = store.data.trip
        moved.endDate = TripDay(rawValue: "2027-03-27")
        XCTAssertTrue(store.updateTrip(moved))
        XCTAssertEqual(day("plan"), "2027-03-28", "Beim Kürzen bleibt der Tag stehen und der Ort als außerhalb sichtbar")
        XCTAssertEqual(store.outOfRangePlannedPlaces.map(\.id).sorted(), ["erledigt", "plan"])
    }

    func testSavingTripDetailsKeepsWhatOthersChangedMeanwhile() throws {
        let store = makeStore(at: makeRoot())
        var trip = TripInfo()
        trip.hotel = "Altes Hotel"
        trip.hotelDetails = HotelDetails(name: "Altes Hotel", address: "Alte Straße 1")
        XCTAssertTrue(store.updateTrip(trip))
        let opened = store.data.trip
        XCTAssertTrue(store.saveExpense(TravelExpense(id: "taxi", title: "Taxi", amountCents: 900, payer: "A", participants: ["A", "B"])))
        var other = store.data.trip
        other.notes = "Von Mia"
        XCTAssertTrue(store.updateTrip(other))

        var edited = opened
        edited.setHotel(name: "Neues Hotel", address: "Neue Straße 2")
        XCTAssertTrue(store.saveTripEdits(edited, since: opened))
        XCTAssertEqual(store.data.trip.hotel, "Neues Hotel")
        XCTAssertEqual(store.data.trip.hotelDetails?.name, "Neues Hotel")
        XCTAssertEqual(store.data.trip.notes, "Von Mia")
        XCTAssertEqual(store.data.trip.expenses?.map(\.id), ["taxi"])
        XCTAssertEqual(store.places.filter { $0.category == "Unterkunft" }.map(\.address), ["Neue Straße 2"])
    }

    func testRevokedSettlementRestoresTheDebtOnEveryPhone() throws {
        let store = makeStore(at: makeRoot())
        XCTAssertTrue(store.saveExpense(TravelExpense(id: "essen", title: "Essen", amountCents: 2_000, payer: "A", participants: ["A", "B"])))
        var trip = store.data.trip
        trip.settlements = [TravelSettlement(id: "s", from: "B", to: "A", amountCents: 1_000, updatedAt: Date(timeIntervalSince1970: 1))]
        XCTAssertTrue(store.updateTrip(trip))
        let elsewhere = store.data.trip
        func open(_ trip: TripInfo) -> [TravelTransfer] {
            TravelLedger.transfers(expenses: trip.expenses ?? [], settlements: trip.settlements ?? [])
        }
        XCTAssertTrue(open(store.data.trip).isEmpty)
        XCTAssertTrue(store.revokeSettlement(id: "s"))
        XCTAssertEqual(open(store.data.trip).map(\.amountCents), [1_000])
        XCTAssertEqual(open(AlbumMerge.trip(local: elsewhere, remote: store.data.trip)).map(\.amountCents), [1_000])
        XCTAssertFalse(store.revokeSettlement(id: "s"))
    }

    func testExportedTripDataCannotBeUsedToJoin() throws {
        let root = makeRoot()
        let store = makeStore(at: root)
        let token = String(repeating: "g", count: 43)
        store.data.places = [Place(id: "ort", title: "Rathaus")]
        store.data.collaboration = CollaborationState(tripID: UUID(), inviteToken: token)
        XCTAssertTrue(store.persist())
        let file = try TripDataFile(source: root.appendingPathComponent("album.json"), name: "Köln/Bonn").write()
        defer { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }
        let text = try String(contentsOf: file, encoding: .utf8)
        XCTAssertTrue(text.contains("Rathaus"))
        XCTAssertFalse(text.contains(token))
        XCTAssertEqual(file.lastPathComponent, "Reise Köln Bonn.json")
    }

    func testDeferringKeepsChangesTheViewHasNotSeen() {
        let store = makeStore(at: makeRoot())
        let seen = Place(id: "idea", title: "Idee")
        XCTAssertTrue(store.upsert(seen))
        var newer = seen
        newer.note = "Reserviert"
        XCTAssertTrue(store.upsert(newer))
        store.deferPlace(seen)
        XCTAssertEqual(store.places.first?.note, "Reserviert")
        XCTAssertEqual(store.places.first?.deferred, true)
    }

    func testFailedSyncDoesNotCreateAutomaticRetryLoop() async throws {
        let store = makeStore(at: makeRoot())
        let service = StoreSyncProbe()
        service.failNextSync = true
        store.syncService = service
        store.data.collaboration = CollaborationState(tripID: UUID(), inviteToken: nil)
        XCTAssertTrue(store.persist())
        await store.sync()
        try await Task.sleep(for: .milliseconds(1_100))
        XCTAssertEqual(service.syncCount, 1)
    }

    func testTripMemorySavesWithoutPlaceAndSurvivesRestart() throws {
        let root = makeRoot()
        let store = makeStore(at: root)
        let placeCount = store.places.count
        let photo = try XCTUnwrap(store.addTripMemory(data: tinyJPEG(), caption: "Gruppe"))
        XCTAssertNil(photo.placeID)
        XCTAssertTrue(FileManager.default.fileExists(atPath: store.tripMemoryURL(for: photo).path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: store.tripMemoryURL(for: photo, thumbnail: true).path))
        XCTAssertTrue(store.data.dirty.contains("photo-" + photo.id))

        let reloaded = makeStore(at: root)
        XCTAssertEqual(reloaded.tripMemories.map(\.id), [photo.id])
        XCTAssertEqual(reloaded.tripMemories.first?.caption, "Gruppe")
        XCTAssertEqual(reloaded.places.count, placeCount)
    }

    func testLinkingTripMemoryDoesNotMarkPlaceVisited() throws {
        let root = makeRoot()
        let store = makeStore(at: root)
        var place = Place(id: "cafe", title: "Café Savoy", author: store.me)
        place.visited = false
        store.data.places = [place]
        XCTAssertTrue(store.persist())
        let photo = try XCTUnwrap(store.addTripMemory(data: tinyJPEG()))
        var linked = photo
        linked.placeID = place.id
        XCTAssertTrue(store.updateTripMemory(linked))
        XCTAssertEqual(store.tripMemories.first?.placeID, place.id)
        XCTAssertFalse(store.places.first?.visited ?? true)

        linked.placeID = nil
        XCTAssertTrue(store.updateTripMemory(linked))
        XCTAssertNil(store.tripMemories.first?.placeID)
    }

    func testDeletedTripMemoryDisappearsButKeepsFilesForSync() throws {
        let root = makeRoot()
        let store = makeStore(at: root)
        let photo = try XCTUnwrap(store.addTripMemory(data: tinyJPEG()))
        XCTAssertTrue(store.deleteTripMemory(id: photo.id))
        XCTAssertTrue(store.tripMemories.isEmpty)
        XCTAssertTrue(FileManager.default.fileExists(atPath: store.tripMemoryURL(for: photo).path))
        let reloaded = makeStore(at: root)
        XCTAssertTrue(reloaded.tripMemories.isEmpty)
        XCTAssertTrue(reloaded.data.tripMemories.contains { $0.id == photo.id && $0.deleted })
    }

    func testTripMemoryCaptureMetadataParsesEXIFAndGPS() throws {
        let northEast = try jpegWithMetadata(
            dateTimeOriginal: "2026:10:04 14:30:00",
            offsetTimeOriginal: "+02:00",
            latitude: 50.0875, latitudeRef: "N",
            longitude: 14.4213, longitudeRef: "E"
        )
        let parsedNE = TripMemoryStorage.captureMetadata(northEast)
        let expectedDate = try XCTUnwrap(ISO8601DateFormatter().date(from: "2026-10-04T12:30:00Z"))
        XCTAssertEqual(parsedNE.date, expectedDate)
        XCTAssertEqual(try XCTUnwrap(parsedNE.latitude), 50.0875, accuracy: 0.0001)
        XCTAssertEqual(try XCTUnwrap(parsedNE.longitude), 14.4213, accuracy: 0.0001)

        let southWest = try jpegWithMetadata(
            dateTimeOriginal: nil,
            offsetTimeOriginal: nil,
            latitude: 33.8688, latitudeRef: "S",
            longitude: 151.2093, longitudeRef: "W"
        )
        let parsedSW = TripMemoryStorage.captureMetadata(southWest)
        XCTAssertNil(parsedSW.date)
        XCTAssertEqual(try XCTUnwrap(parsedSW.latitude), -33.8688, accuracy: 0.0001)
        XCTAssertEqual(try XCTUnwrap(parsedSW.longitude), -151.2093, accuracy: 0.0001)

        let empty = TripMemoryStorage.captureMetadata(Data())
        XCTAssertNil(empty.date)
        XCTAssertNil(empty.latitude)
        XCTAssertNil(empty.longitude)
    }

    func testDayPlanGeneratorClampsLateEveningClockAndStaysStableAcrossDays() throws {
        var trip = TripInfo()
        let day1 = try XCTUnwrap(TripDay(rawValue: "2027-05-01"))
        let day2 = try XCTUnwrap(TripDay(rawValue: "2027-05-02"))
        let day3 = try XCTUnwrap(TripDay(rawValue: "2027-05-03"))
        trip.startDate = day1
        trip.endDate = day3
        trip.timeZoneIdentifier = "Europe/Berlin"
        let calendar = TripCalendar(trip: trip)
        let hotel = CLLocationCoordinate2D(latitude: 50.0898, longitude: 14.4318)

        let lateStops = (0..<5).map { index in
            Place(id: "late-\(index)", title: "Lokal \(index)", category: "Essen & Trinken",
                  lat: 50.08 + Double(index) * 0.005, lng: 14.42, franked: true, plannedDate: day1,
                  planningSchemaVersion: 2, dayOrder: index)
        }
        let timeline = DayPlanGenerator.timeline(
            lateStops, day: day1, window: .init(start: 22 * 60, end: 23 * 60 + 30), start: hotel, calendar: calendar
        )
        XCTAssertEqual(timeline.map(\.id), lateStops.map(\.id))
        let arrivals = try timeline.map { try XCTUnwrap($0.arrivalMinute) }
        XCTAssertTrue(arrivals.allSatisfy { (0...(24 * 60)).contains($0) },
                      "Uhrzeiten dürfen 24:00 (1440 Minuten) nicht überschreiten: \(arrivals)")
        XCTAssertTrue(zip(arrivals, arrivals.dropFirst()).allSatisfy { $0 <= $1 })
        XCTAssertTrue(timeline.allSatisfy { !$0.slot.isEmpty && ($0.durationMinutes ?? 0) > 0 })

        let multiDayPlaces = (0..<15).map { index in
            let day = [day1, day2, day3][index % 3]
            return Place(id: "multi-\(index)", title: "Ort \(index)", category: "Sehenswert",
                         lat: 50.08 + Double(index) * 0.001, lng: 14.42, franked: true,
                         plannedDate: day, planningSchemaVersion: 2, dayOrder: index / 3)
        }
        let firstPlan = DayPlanGenerator.plan(places: multiDayPlaces, hotel: hotel, calendar: calendar, keepAssigned: true)
        let secondPlan = DayPlanGenerator.plan(places: multiDayPlaces, hotel: hotel, calendar: calendar, keepAssigned: true)
        XCTAssertEqual(firstPlan, secondPlan)
        let allIDs = firstPlan.days.values.flatMap { $0.map(\.id) }
        XCTAssertEqual(allIDs.count, multiDayPlaces.count)
        XCTAssertEqual(Set(allIDs).count, multiDayPlaces.count)
    }

    func testTripLibraryTrimsWhitespaceOnlyTitleAndFallsBackSafely() throws {
        let library = TripLibrary(root: makeRoot(), legacyRoot: makeRoot(), shareInbox: ShareInbox(root: makeRoot()))
        let fallbackID = try XCTUnwrap(library.createBlankTrip(title: "   \t\n  "))
        XCTAssertEqual(library.entries.first(where: { $0.id == fallbackID })?.title, "Neue Reise")

        let destinationID = try XCTUnwrap(library.createBlankTrip(title: "   \t\n  ", destination: "Wien"))
        XCTAssertEqual(library.entries.first(where: { $0.id == destinationID })?.title, "Wien")

        let id = try XCTUnwrap(library.createBlankTrip(title: "Prag"))
        XCTAssertTrue(library.open(id))
        let store = try XCTUnwrap(library.activeStore)
        var changed = store.data.trip
        changed.title = "   \n  "
        changed.destination = nil
        XCTAssertTrue(store.updateTrip(changed))
        library.refreshActiveEntry()
        XCTAssertEqual(library.entries.first(where: { $0.id == id })?.title, "Prag")
    }

    func testPlaceDeletionRollsBackImageRemovalOnPersistenceFailureAndHandlesMissingFile() throws {
        let root = makeRoot()
        let store = makeStore(at: root)
        let image = UploadedPlaceImage(id: "del-img", storagePath: "trip-1/del-place/del-img.jpg", pixelWidth: 1, pixelHeight: 1)
        let images = root.appendingPathComponent("images", isDirectory: true)
        try FileManager.default.createDirectory(at: images, withIntermediateDirectories: true)
        let fileURL = PlaceImageStorage.localURL(for: image, root: root)
        try Data("jpeg".utf8).write(to: fileURL)

        let original = Place(id: "del-place", title: "Ort mit Bild", image: .uploaded(image))
        store.data.places = [original]
        XCTAssertTrue(store.persist())
        try makePersistenceBlocker(for: root)

        var deleted = original
        deleted.deleted = true
        XCTAssertFalse(store.upsert(deleted))
        XCTAssertEqual(store.data.places.first, original)
        XCTAssertFalse(store.data.dirty.contains("image-delete:trip-1/del-place/del-img.jpg"))
        XCTAssertTrue(FileManager.default.fileExists(atPath: fileURL.path))

        try FileManager.default.removeItem(at: root.appendingPathComponent("album.json"))
        XCTAssertTrue(store.upsert(deleted))
        XCTAssertTrue(store.data.dirty.contains("image-delete:trip-1/del-place/del-img.jpg"))
        XCTAssertFalse(FileManager.default.fileExists(atPath: fileURL.path))

        // Erneutes Entfernen einer bereits gelöschten Datei bleibt ein sicherer No-Op.
        PlaceImageStorage.remove(image, root: root)
        XCTAssertFalse(FileManager.default.fileExists(atPath: fileURL.path))
    }

    func testApplySkipsUnfrankedIdeaDeferredAfterProposalAndAllowsReplanningAfterRestore() async throws {
        let root = makeRoot()
        let store = AlbumStore(root: root, shareInbox: ShareInbox(root: makeRoot()),
                               publishesShareContext: false, localName: "Luke")
        store.data.trip = TripInfo.legacyPrague()
        store.data.trip.planningSchemaVersion = 2
        store.data.schemaVersion = 2
        store.openingHoursResolver = { _ in nil }

        let confirmed = Place(id: "confirmed", title: "Altstädter Ring", category: "Sehenswert",
                              lat: 50.0870, lng: 14.4200, franked: true)
        let idea = Place(id: "deferred-after-proposal", title: "Café Slavia", category: "Essen & Trinken",
                         lat: 50.0875, lng: 14.4213, franked: false, deferred: false, approvals: ["Luke"])
        store.data.places = [confirmed, idea]
        XCTAssertTrue(store.persist())

        let initialIncluding = Set(DayPlanPreview.agreedIdeas(in: store).map(\.id))
        XCTAssertEqual(initialIncluding, [idea.id])
        let proposal = await store.proposeDayPlan(keepAssigned: true, including: initialIncluding)
        let proposedIDs = Set(proposal.days.values.flatMap { $0.map(\.id) })
        XCTAssertEqual(proposedIDs, [confirmed.id, idea.id])

        store.deferPlace(idea)
        XCTAssertTrue(store.deferred.contains(where: { $0.id == idea.id }))
        store.data.dirty = []
        XCTAssertTrue(store.persist())

        XCTAssertTrue(store.apply(proposal))
        let savedConfirmed = try XCTUnwrap(store.data.places.first(where: { $0.id == confirmed.id }))
        XCTAssertNotNil(savedConfirmed.plannedDate)
        XCTAssertNotNil(savedConfirmed.dayOrder)
        XCTAssertTrue(store.data.dirty.contains(confirmed.id))

        let savedDeferred = try XCTUnwrap(store.data.places.first(where: { $0.id == idea.id }))
        XCTAssertFalse(savedDeferred.franked)
        XCTAssertTrue(savedDeferred.deferred)
        XCTAssertNil(savedDeferred.plannedDate)
        XCTAssertNil(savedDeferred.dayOrder)
        XCTAssertFalse(store.data.dirty.contains(idea.id))

        let reopenedAfterSkip = AlbumStore(root: root, shareInbox: ShareInbox(root: makeRoot()),
                                           publishesShareContext: false, localName: "Luke")
        XCTAssertNil(reopenedAfterSkip.data.places.first(where: { $0.id == idea.id })?.plannedDate)
        XCTAssertEqual(reopenedAfterSkip.data.places.first(where: { $0.id == idea.id })?.deferred, true)

        store.restoreDeferred(savedDeferred)
        XCTAssertFalse(store.deferred.contains(where: { $0.id == idea.id }))
        let restoredIncluding = Set(DayPlanPreview.agreedIdeas(in: store).map(\.id))
        XCTAssertEqual(restoredIncluding, [idea.id])

        let nextProposal = await store.proposeDayPlan(keepAssigned: true, including: restoredIncluding)
        XCTAssertTrue(store.apply(nextProposal))
        let replanned = try XCTUnwrap(store.data.places.first(where: { $0.id == idea.id }))
        XCTAssertTrue(replanned.franked)
        XCTAssertFalse(replanned.deferred)
        XCTAssertNotNil(replanned.plannedDate)
        XCTAssertEqual(replanned.approvals, ["Luke"])
    }

    func testDeferredFilterAndRestoreRespectFrankedAndPassedByContract() throws {
        let root = makeRoot()
        let store = AlbumStore(root: root, shareInbox: ShareInbox(root: makeRoot()),
                               publishesShareContext: false, localName: "Luke")
        store.data.trip = TripInfo.legacyPrague()
        let unfrankedDeferred = Place(id: "unfranked-deferred", title: "Idee zurückgestellt",
                                      category: "Sehenswert", lat: 50.0870, lng: 14.4200,
                                      franked: false, deferred: true, approvals: ["Luke"])
        let frankedDeferred = Place(id: "franked-deferred", title: "Bestätigt und markiert",
                                    category: "Sehenswert", lat: 50.0872, lng: 14.4205,
                                    franked: true, deferred: true, approvals: ["Luke"])
        let frankedPassedByMe = Place(id: "franked-passed-by-me", title: "Bestätigt mit Pass",
                                      category: "Aussicht", lat: 50.0874, lng: 14.4210,
                                      franked: true, deferred: false, approvals: ["Mia"], passedBy: ["Luke", "Mia"])
        let unfrankedOtherPass = Place(id: "unfranked-other-pass", title: "Fremdes Veto",
                                       category: "Essen & Trinken", lat: 50.0876, lng: 14.4215,
                                       franked: false, deferred: true, approvals: ["Luke"], passedBy: ["Mia"])
        store.data.places = [unfrankedDeferred, frankedDeferred, frankedPassedByMe, unfrankedOtherPass]
        XCTAssertTrue(store.persist())

        XCTAssertEqual(Set(store.deferred.map(\.id)), [
            unfrankedDeferred.id,
            frankedPassedByMe.id,
            unfrankedOtherPass.id
        ])
        XCTAssertTrue(DayPlanPreview.agreedIdeas(in: store).isEmpty)

        store.restoreDeferred()

        let reopened = AlbumStore(root: root, shareInbox: ShareInbox(root: makeRoot()),
                                  publishesShareContext: false, localName: "Luke")
        let restoredIdea = try XCTUnwrap(reopened.data.places.first(where: { $0.id == unfrankedDeferred.id }))
        XCTAssertFalse(restoredIdea.deferred)
        XCTAssertTrue(restoredIdea.passedBy.isEmpty)
        XCTAssertEqual(restoredIdea.approvals, ["Luke"])

        let untouchedFranked = try XCTUnwrap(reopened.data.places.first(where: { $0.id == frankedDeferred.id }))
        XCTAssertTrue(untouchedFranked.franked)
        XCTAssertTrue(untouchedFranked.deferred)

        let clearedOwnPass = try XCTUnwrap(reopened.data.places.first(where: { $0.id == frankedPassedByMe.id }))
        XCTAssertTrue(clearedOwnPass.franked)
        XCTAssertEqual(clearedOwnPass.passedBy, ["Mia"])

        let keptOtherPass = try XCTUnwrap(reopened.data.places.first(where: { $0.id == unfrankedOtherPass.id }))
        XCTAssertFalse(keptOtherPass.deferred)
        XCTAssertEqual(keptOtherPass.passedBy, ["Mia"])
        XCTAssertEqual(keptOtherPass.approvals, ["Luke"])
        XCTAssertFalse(reopened.deferred.contains(where: { $0.id == unfrankedOtherPass.id }))
        XCTAssertEqual(Set(DayPlanPreview.agreedIdeas(in: reopened).map(\.id)), [unfrankedDeferred.id])
    }

    private func jpegWithMetadata(dateTimeOriginal: String?, offsetTimeOriginal: String?,
                                  latitude: Double, latitudeRef: String,
                                  longitude: Double, longitudeRef: String) throws -> Data {
        let image = try XCTUnwrap(UIGraphicsImageRenderer(size: CGSize(width: 4, height: 4)).image { context in
            UIColor.blue.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 4, height: 4))
        }.cgImage)
        let output = NSMutableData()
        let destination = try XCTUnwrap(CGImageDestinationCreateWithData(output, UTType.jpeg.identifier as CFString, 1, nil))
        var properties: [CFString: Any] = [
            kCGImagePropertyGPSDictionary: [
                kCGImagePropertyGPSLatitude: latitude,
                kCGImagePropertyGPSLatitudeRef: latitudeRef,
                kCGImagePropertyGPSLongitude: longitude,
                kCGImagePropertyGPSLongitudeRef: longitudeRef
            ]
        ]
        if let dateTimeOriginal {
            var exif: [CFString: Any] = [kCGImagePropertyExifDateTimeOriginal: dateTimeOriginal]
            if let offsetTimeOriginal { exif[kCGImagePropertyExifOffsetTimeOriginal] = offsetTimeOriginal }
            properties[kCGImagePropertyExifDictionary] = exif
        }
        CGImageDestinationAddImage(destination, image, properties as CFDictionary)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
        return output as Data
    }

    private func tinyJPEG() -> Data {
        let image = UIGraphicsImageRenderer(size: CGSize(width: 8, height: 8)).image { context in
            UIColor.red.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 8, height: 8))
        }
        return image.jpegData(compressionQuality: 0.8) ?? Data()
    }
}

@MainActor
private final class AsyncValueGate<Value> {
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
private final class OpeningHoursBatchGate {
    private(set) var requestedCount = 0
    private var continuations: [CheckedContinuation<String?, Never>] = []

    func wait() async -> String? {
        requestedCount += 1
        return await withCheckedContinuation { continuation in
            continuations.append(continuation)
        }
    }

    func resumeAll(_ value: String?) {
        let pending = continuations
        continuations.removeAll()
        pending.forEach { $0.resume(returning: value) }
    }
}

@MainActor
private final class StoreSyncProbe: AlbumSyncService {
    let tripID = UUID()
    var syncCount = 0
    var realtimeStarts = 0
    var pauseFirstSync = false
    var firstSyncEntered = false
    var failNextSync = false
    private var continuation: CheckedContinuation<Void, Never>?

    func createTrip(store: AlbumStore) async throws -> CollaborationState {
        CollaborationState(tripID: tripID, inviteToken: String(repeating: "t", count: 43))
    }

    func joinTrip(token: String) async throws -> CollaborationState {
        CollaborationState(tripID: tripID, inviteToken: nil)
    }

    func sync(store: AlbumStore) async throws {
        syncCount += 1
        if failNextSync {
            failNextSync = false
            throw NSError(domain: "StoreSyncProbe", code: 1)
        }
        if pauseFirstSync && syncCount == 1 {
            firstSyncEntered = true
            await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in self.continuation = continuation }
        }
    }

    func startRealtime(onChange: @escaping @MainActor @Sendable () async -> Void) {
        realtimeStarts += 1
    }

    func resumeFirstSync() {
        continuation?.resume()
        continuation = nil
    }
}
