import XCTest
import PDFKit
import MapKit
@testable import Album

final class AlbumTests: XCTestCase {
    private let drawerExtents: [DrawerDetent: CGFloat] = [
        .collapsed: 150, .half: 400, .full: 800
    ]

    func testShortDrawerDragDoesNotFollowAnExtremeSystemProjection() {
        XCTAssertEqual(
            DrawerDetentResolver.target(
                from: .half,
                actualTranslation: 66,
                predictedTranslation: 560,
                extents: drawerExtents
            ),
            .half
        )
    }

    func testLongDrawerDragCanStillCrossMultipleDetents() {
        XCTAssertEqual(
            DrawerDetentResolver.target(
                from: .half,
                actualTranslation: 350,
                predictedTranslation: 560,
                extents: drawerExtents
            ),
            .collapsed
        )
    }

    func testCollapsedDrawerLongDragStaysCollapsedWithRealHeaderExtent() {
        let extents: [DrawerDetent: CGFloat] = [
            .collapsed: 210, .half: 400, .full: 800
        ]

        XCTAssertEqual(
            DrawerDetentResolver.target(
                from: .collapsed,
                actualTranslation: 130,
                predictedTranslation: 130,
                extents: extents
            ),
            .collapsed
        )
    }

    func testCollapsedDrawerShortDragStaysCollapsedWithRealHeaderExtent() {
        let extents: [DrawerDetent: CGFloat] = [
            .collapsed: 210, .half: 400, .full: 800
        ]

        XCTAssertEqual(
            DrawerDetentResolver.target(
                from: .collapsed,
                actualTranslation: 32,
                predictedTranslation: 32,
                extents: extents
            ),
            .collapsed
        )
    }

    func testTripCountdownAndTodayPlan() {
        var prague = Calendar(identifier: .gregorian)
        prague.timeZone = TimeZone(identifier: "Europe/Prague")!
        let date = { (month: Int, day: Int, hour: Int, minute: Int) in
            prague.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour, minute: minute))!
        }
        let calendar = { (now: Date) in TripCalendar(trip: .legacyPrague(), now: { now }) }
        XCTAssertEqual(calendar(date(9, 23, 23, 59)).daysUntilStart, 11)
        XCTAssertEqual(calendar(date(10, 3, 22, 0)).daysUntilStart, 1)
        XCTAssertEqual(calendar(date(10, 4, 6, 0)).daysUntilStart, 0)
        XCTAssertNil(calendar(date(10, 3, 23, 0)).todayInTrip)
        XCTAssertEqual(calendar(date(10, 4, 0, 0)).todayInTrip?.rawValue, "2026-10-04")
        XCTAssertEqual(calendar(date(10, 9, 23, 0)).todayInTrip?.rawValue, "2026-10-09")
        XCTAssertNil(calendar(date(10, 10, 0, 0)).todayInTrip)
        XCTAssertEqual(calendar(date(10, 3, 23, 0)).phase, .before)
        XCTAssertEqual(calendar(date(10, 4, 0, 0)).phase, .during)
        XCTAssertEqual(calendar(date(10, 9, 23, 0)).phase, .during)
        XCTAssertEqual(calendar(date(10, 10, 0, 0)).phase, .after)
        XCTAssertEqual(calendar(date(10, 6, 12, 0)).dayTitle(TripDay(rawValue: "2026-10-04")!), "Sonntag, 4. Oktober")
        XCTAssertEqual(calendar(date(10, 6, 12, 0)).rangeLabel(), "4.–9. Okt")
        XCTAssertEqual(calendar(date(10, 6, 12, 0)).rangeLabel(wideMonth: true), "4.–9. Oktober")
    }

    /// Anonymisiertes Muster im Aufbau einer Voyage-Privé-Reisebestätigung, inklusive zerstückeltem PDF-Text.
    private static let bookingSample = """
    I H R E  R E I S E D O K U M E N T E
    Prag - Tschechien
    Hotel Beispielhaus 4*
    Von Sonntag 04 Oktober 2026 bis Freitag 09 Oktober 2026
    BUCHUNGSNUMMER VOYAGE PRIVÉ
    123456789VPDEHin Flüge
    ONLINE CHECK -IN ERFORDERLICH
    Sie können zwischen 72 Stunden und 3 Stunden vor Abﬂug online einchecken.
    3 Geben Sie im Feld « Buchungscode » Ihre Buchungsref erenz ein: ABC12X
    Erwachsener 1 Herr MUSTER-MANN Max Geboren am 01/02/ 1990
    Erwachsener 2 Frau BEISPIEL Erika Geboren am 03/04/199 1
    Details
    KÖLN
    Cologne/Bonn
    PRAG
    Prague-Václav Havel
    BUCHUNGSNUMMER FLUGGESELLSCHAFT FLUGNR. KLASSE TERMINAL
    ABC12X EUROWINGS
     EW4241 Economy Class
    EINFINDUNGSZEIT ABFLUG ANKUNFT GEPÄCK
    04/10/2026 12:45 04/10/2026 - 14:45 04/10/2026 - 15:5 5 2 Handgepäck
    BUCHUNGSNUMMER VOYAGE PRIVÉ
    123456789VPDERück Flüge
    Details
    PRAG
    Prague-Václav Havel
    KÖLN
    Cologne/Bonn
    BUCHUNGSNUMMER FLUGGESELLSCHAFT FLUGNR. KLASSE TERMINAL
    ABC12X EUROWINGS
     EW773 Economy Class
    EINFINDUNGSZEIT ABFLUG ANKUNFT GEPÄCK
    09/10/2026 10:20 09/10/2026 - 12:20 09/10/2026 - 13:3 5 2 Handgepäck
    Hotel
    123456789VPDE
    BEISPIELHAUS
    04/10/2026 - 09/10/2026
    Musterstraße 12, Prague, Czech Republic 110 00
    Beinhaltet :
    Superior Zimmer
    Frühstück
    Beinhaltet nicht :
    - Persönliche Ausgaben
    Check-in: 14:00
    Check-out: 12:00
    Die T ourismusabgabe in Höhe von 2,20 € pro Person pro Nacht ist vor Ort zu zahlen.
    """

    func testBookingPDFTextIsRead() {
        let trip = TripDocumentParser.parse(Self.bookingSample)
        XCTAssertEqual(trip.flights.map(\.number), ["EW4241", "EW773"])
        let out = trip.flights[0], back = trip.flights[1]
        XCTAssertEqual(out.direction, .outbound); XCTAssertEqual(back.direction, .inbound)
        XCTAssertEqual(out.route, "Köln → Prag"); XCTAssertEqual(back.route, "Prag → Köln")
        XCTAssertEqual([out.date, out.departure, out.arrival, out.arriveBy], ["04.10.2026", "14:45", "15:55", "12:45"])
        XCTAssertEqual([back.date, back.departure, back.arrival, back.arriveBy], ["09.10.2026", "12:20", "13:35", "10:20"])
        XCTAssertEqual(out.bookingCode, "ABC12X"); XCTAssertEqual(out.airline, "Eurowings")
        XCTAssertEqual(trip.hotel.name, "Hotel Beispielhaus")
        XCTAssertEqual(trip.hotel.address, "Musterstraße 12, Prague, Czech Republic 110 00")
        XCTAssertEqual(trip.hotel.checkIn, "14:00"); XCTAssertEqual(trip.hotel.checkOut, "12:00")
        XCTAssertEqual(trip.hotel.included, ["Superior Zimmer", "Frühstück"])
        XCTAssertEqual(trip.bookingNumber, "123456789VPDE")
        XCTAssertEqual(trip.travelers, ["Max Muster-Mann", "Erika Beispiel"])
        XCTAssertTrue(trip.notes.contains { $0.contains("Tourismusabgabe") })
        XCTAssertTrue(trip.notes.contains { $0.contains("zwischen 72 und 3 Stunden") })
        // Geburtsdaten werden nirgends übernommen.
        let applied = trip.applied(to: TripInfo())
        XCTAssertFalse(String(describing: applied).contains("1990"))
        XCTAssertEqual(applied.flightNumber, "EW4241"); XCTAssertEqual(applied.route, "Köln → Prag")
        XCTAssertEqual(applied.hotel, "Hotel Beispielhaus")
    }

    func testSeparateReturnBookingKeepsOutboundFlightAndGroupNames() {
        func leg(_ number: String, _ from: String, _ to: String, _ date: String) -> FlightLeg {
            FlightLeg(direction: .outbound, number: number, airline: nil, from: from, to: to, date: date,
                      departure: "10:00", arrival: "11:00", arriveBy: nil, bookingCode: nil)
        }
        var trip = TripInfo()
        trip.travelers = ["Mia", "Tom"]
        trip = ExtractedTrip(flights: [leg("EW1", "Köln", "Prag", "04.10.2026")], travelers: ["Tom Beispiel"]).applied(to: trip)
        XCTAssertEqual(trip.travelers, ["Tom Beispiel", "Mia"])
        trip = ExtractedTrip(flights: [leg("LH2", "Prag", "Köln", "09.10.2026")]).applied(to: trip)
        XCTAssertEqual(trip.flights?.map(\.number), ["EW1", "LH2"])
        XCTAssertEqual(trip.flights?.map(\.direction), [.outbound, .inbound])
        XCTAssertEqual(trip.flightNumber, "EW1")
        trip = ExtractedTrip(flights: [leg("EW9", "Köln", "Prag", "04.10.2026")]).applied(to: trip)
        XCTAssertEqual(trip.flights?.map(\.number), ["EW9", "LH2"], "Eine Umbuchung ersetzt nur den Hinflug")
    }

    func testRealBookingPDFIfAvailable() throws {
        // Nur lokal: TEST_RUNNER_ALBUM_SAMPLE_PDF=/pfad/zum.pdf xcodebuild test …
        guard let path = ProcessInfo.processInfo.environment["ALBUM_SAMPLE_PDF"],
              let text = PDFDocument(url: URL(fileURLWithPath: path))?.string else { throw XCTSkip("Kein echtes PDF angegeben") }
        let trip = TripDocumentParser.parse(text)
        XCTAssertEqual(trip.flights.count, 2)
        XCTAssertTrue(trip.flights.allSatisfy { !$0.departure.isEmpty && !$0.arrival.isEmpty && $0.bookingCode != nil })
        XCTAssertNotNil(trip.hotel.address); XCTAssertNotNil(trip.hotel.checkIn); XCTAssertNotNil(trip.bookingNumber)
    }

    func testOnlyWebLinksAccepted() {
        XCTAssertNil(LinkValidation.url("javascript:alert(1)"))
        XCTAssertNil(LinkValidation.url("file:///private/test"))
        XCTAssertNil(LinkValidation.url("https://"))
        XCTAssertNotNil(LinkValidation.url("https://www.instagram.com/reel/example/"))
        XCTAssertEqual(LinkValidation.firstURL(in: "Schau mal https://www.tiktok.com/@user/video/123")?.host, "www.tiktok.com")
    }
    func testCoordinatesMustBeValid() {
        var place = Place(title: "Prag")
        XCTAssertNil(place.coordinate)
        place.lat = 50.087; place.lng = 14.423
        XCTAssertNotNil(place.coordinate)
        place.lat = 100
        XCTAssertNil(place.coordinate)
    }
    func testSourceHostCannotSpoofTikTok() {
        let place = Place(title: "Test", sourceURL: "https://tiktok.com.evil.example/video")
        XCTAssertNotEqual(place.sourceLabel, "TikTok")
    }
    func testRealPlacePhotoBeatsLinkPreviewOnceConfirmed() {
        var place = Place(title: "Letná", image: .linkPreview(
            pageURL: "https://example.com/letna",
            thumbnailURL: "https://example.com/letna.jpg",
            credit: "example.com"
        ))
        XCTAssertFalse(PlaceImageService.shouldSearch(for: place, force: false), "Ohne bestätigten Ort bleibt die Vorschau")
        place.lat = 50.0966; place.lng = 14.4165
        XCTAssertTrue(PlaceImageService.shouldSearch(for: place, force: false), "Bestätigter Ort bekommt ein echtes Foto")
        let own = Place(title: "Letná", image: .uploaded(.init(id: "x", storagePath: nil, pixelWidth: 1, pixelHeight: 1)), lat: 50.0966, lng: 14.4165)
        XCTAssertFalse(PlaceImageService.shouldSearch(for: own, force: false), "Eigene Fotos werden nie ersetzt")
        XCTAssertTrue(PlaceImageService.shouldSearch(for: place, force: true))
        XCTAssertTrue(PlaceImageService.shouldSearch(for: Place(title: "Letná"), force: false))
    }

    func testLegacyImageFieldsMigrateToTypedAsset() throws {
        let json = #"{"id":"legacy","title":"Letná","remoteImage":"https://example.com/letna.jpg","imageSourceURL":"https://example.com/source","imageCredit":"Archiv"}"#.data(using: .utf8)!
        let place = try JSONDecoder().decode(Place.self, from: json)

        guard case .external(let image) = place.image else {
            return XCTFail("Legacy remoteImage was not migrated")
        }
        XCTAssertEqual(image.provider, .legacy)
        XCTAssertEqual(image.credit, "Archiv")

        let encoded = try JSONEncoder().encode(place)
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: encoded) as? [String: Any])
        XCTAssertNotNil(object["image"])
        XCTAssertNil(object["remoteImage"])
    }

    func testChangedResolvedPlaceRequestsAFreshImage() {
        let resolved = ResolvedPlaceIdentity(title: "Letná", latitude: 50.0957, longitude: 14.4165)
        let asset = PlaceImageAsset.external(.init(
            imageURL: "https://example.com/letna.jpg",
            sourceURL: "https://example.com/source",
            credit: "Archiv",
            provider: .wikimedia,
            resolvedFor: resolved,
            ranking: PlaceImageService.ranking
        ))
        let samePlace = Place(title: "Letná", image: asset, lat: 50.0957, lng: 14.4165)
        let movedPlace = Place(title: "Letná", image: asset, lat: 50.0755, lng: 14.4378)
        XCTAssertFalse(PlaceImageService.shouldSearch(for: samePlace, force: false))
        XCTAssertTrue(PlaceImageService.shouldSearch(for: movedPlace, force: false))
    }

    func testMovingLocationDiscardsOnlyLocationBoundImages() {
        let old = CLLocationCoordinate2D(latitude: 50.0819, longitude: 14.4185)
        let new = CLLocationCoordinate2D(latitude: 50.0875, longitude: 14.4213)
        XCTAssertTrue(PlaceImageService.locationMoved(from: old, to: new))
        XCTAssertFalse(PlaceImageService.locationMoved(from: old, to: .init(latitude: 50.08195, longitude: 14.41855)))

        let selected = PlaceImageAsset.external(.init(
            imageURL: "https://example.com/photo.jpg", sourceURL: "https://example.com/source", credit: "A",
            provider: .wikimedia, resolvedFor: .init(title: "Café Louvre", latitude: old.latitude, longitude: old.longitude),
            userSelected: true
        ))
        XCTAssertTrue(PlaceImageService.shouldDiscardImageAfterLocationMove(selected))
        XCTAssertTrue(PlaceImageService.shouldDiscardImageAfterLocationMove(.uploaded(.init(
            id: "lookaround", storagePath: nil, pixelWidth: 1200, pixelHeight: 900,
            resolvedFor: .init(title: "Café Louvre", latitude: old.latitude, longitude: old.longitude)
        ))))
        XCTAssertFalse(PlaceImageService.shouldDiscardImageAfterLocationMove(.uploaded(.init(
            id: "own-photo", storagePath: nil, pixelWidth: 1200, pixelHeight: 900
        ))))
        XCTAssertFalse(PlaceImageService.shouldDiscardImageAfterLocationMove(.linkPreview(
            pageURL: "https://example.com/post", thumbnailURL: "https://example.com/preview.jpg", credit: "example.com"
        )))
    }

    func testOwnPhotoIsNormalizedAndBounded() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 3200, height: 1600))
        let source = renderer.jpegData(withCompressionQuality: 1) { context in
            UIColor.systemRed.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 3200, height: 1600))
        }

        let uploaded = try PlaceImageStorage.save(source, root: directory, id: "bounded")
        let storedURL = PlaceImageStorage.localURL(for: uploaded, root: directory)
        let storedData = try Data(contentsOf: storedURL)
        let image = try XCTUnwrap(UIImage(data: storedData))
        XCTAssertLessThanOrEqual(max(image.size.width, image.size.height), 2048)
        XCTAssertLessThanOrEqual(storedData.count, 5 * 1024 * 1024)
        XCTAssertEqual(uploaded.pixelWidth, 2048)
        XCTAssertEqual(uploaded.pixelHeight, 1024)
    }
    @MainActor func testVotesArePerPersonAndBothAgree() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = AlbumStore(root: directory)
        store.data.places = [
            Place(id: "vote-one", title: "First idea"),
            Place(id: "vote-two", title: "Second idea")
        ]
        XCTAssertTrue(store.persist())
        store.myName = "Luke"
        var place = try XCTUnwrap(store.inbox.first); place.lat = 50.087; place.lng = 14.423
        store.upsert(store.decided(place, approve: true))
        XCTAssertFalse(store.franked.contains { $0.id == place.id }, "Eine Stimme plant den Ort nicht automatisch")
        XCTAssertFalse(store.inbox.contains { $0.id == place.id }, "Eigene Stimme ist abgegeben")

        store.myName = "Mia" // dasselbe Album auf dem zweiten iPhone
        let open = try XCTUnwrap(store.inbox.first { $0.id == place.id }, "Lukes Vorschlag wartet auf Mias Stimme")
        XCTAssertFalse(store.isShared(open))
        let both = store.decided(open, approve: true)
        XCTAssertTrue(store.isShared(both))
        store.upsert(both)
        XCTAssertFalse(store.franked.contains { $0.id == place.id }, "Auch zwei Stimmen planen nicht automatisch")
        XCTAssertFalse(store.inbox.contains { $0.id == place.id })

        // „Nein“ auf einen Vorschlag der anderen Person nimmt ihn nicht von der Karte.
        store.myName = "Luke"
        var other = try XCTUnwrap(store.inbox.first { $0.id != place.id }); other.lat = 50.08; other.lng = 14.42
        store.myName = "Mia"; store.upsert(store.decided(other, approve: true))
        store.myName = "Luke"
        let passed = store.decided(try XCTUnwrap(store.places.first { $0.id == other.id }), approve: false)
        store.upsert(passed)
        XCTAssertFalse(store.franked.contains { $0.id == other.id })
        XCTAssertFalse(store.inbox.contains { $0.id == other.id })
        XCTAssertTrue(store.deferred.contains { $0.id == other.id })
    }

    @MainActor func testExplicitPlanAssignmentPlansWithoutChangingVotes() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = AlbumStore(root: directory)
        store.myName = "Luke"
        store.data.trip = TripInfo.legacyPrague()
        store.data.trip.planningSchemaVersion = 2
        XCTAssertTrue(store.persist())
        let day = try XCTUnwrap(store.tripCalendar.days.first)
        var place = Place(id: "plan-vote", title: "Museum", approvals: ["Mia"], passedBy: ["Luke"])
        XCTAssertTrue(store.upsert(place))
        place = try XCTUnwrap(store.places.first { $0.id == place.id })
        store.assign(place, toDate: day)
        let planned = try XCTUnwrap(store.places.first { $0.id == place.id })
        XCTAssertTrue(planned.franked)
        XCTAssertEqual(planned.plannedDate, day)
        XCTAssertEqual(planned.approvals, ["Mia"])
        XCTAssertEqual(planned.passedBy, ["Luke"])
        XCTAssertNotNil(planned.planningUpdatedAt)
    }

    func testLegacyPlanFieldsDecodeAndRemainMergeable() throws {
        let json = Data(#"{"id":"legacy-plan","title":"Museum","franked":true,"day":6,"dayOrder":2,"updatedAt":10}"#.utf8)
        let legacy = try JSONDecoder().decode(Place.self, from: json)
        XCTAssertNil(legacy.planningUpdatedAt)
        XCTAssertEqual(legacy.day, 6)
        let remote = Place(id: "legacy-plan", title: "Museum neu", franked: false, day: nil, dayOrder: nil, updatedAt: Date(timeIntervalSinceReferenceDate: 20))
        let merged = AlbumMerge.place(local: legacy, remote: remote)
        XCTAssertFalse(merged.franked)
        XCTAssertNil(merged.day)
    }

    func testPlanStampWinsIndependentlyFromNewerVote() {
        let old = Date(timeIntervalSince1970: 10)
        let planTime = Date(timeIntervalSince1970: 20)
        let voteTime = Date(timeIntervalSince1970: 30)
        let local = Place(id: "separate-fields", title: "Museum", franked: true, plannedDate: TripDay(rawValue: "2026-10-05"), planningUpdatedAt: planTime, approvals: ["Luke"], updatedAt: old)
        let remote = Place(id: "separate-fields", title: "Museum", franked: false, approvals: ["Mia"], updatedAt: voteTime)
        let merged = AlbumMerge.place(local: local, remote: remote)
        XCTAssertTrue(merged.franked)
        XCTAssertEqual(merged.plannedDate, TripDay(rawValue: "2026-10-05"))
        XCTAssertEqual(Set(merged.approvals), ["Luke", "Mia"])
        XCTAssertEqual(merged.planningUpdatedAt, planTime)
    }

    @MainActor func testNoVoteLeavesIdeaOpenForOtherPerson() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = AlbumStore(root: directory)
        store.myName = "Luke"
        store.data.places = [Place(id: "no-vote", title: "Idea")]
        XCTAssertTrue(store.persist())
        let place = try XCTUnwrap(store.inbox.first)
        store.upsert(store.decided(place, approve: false))
        XCTAssertFalse(store.inbox.contains { $0.id == place.id })
        XCTAssertTrue(store.deferred.contains { $0.id == place.id })
        store.myName = "Mia"
        XCTAssertTrue(store.inbox.contains { $0.id == place.id })
        let saved = try XCTUnwrap(store.places.first { $0.id == place.id })
        XCTAssertEqual(saved.passedBy, ["Luke"])
        XCTAssertFalse(saved.deferred)
    }

    func testMergeKeepsVotesFromBothPhones() {
        var local = Place(id: "p", title: "Letná", approvals: ["Luke"], updatedAt: Date(timeIntervalSince1970: 10))
        local.franked = true
        let remote = Place(id: "p", title: "Letná", franked: true, approvals: ["Mia"], updatedAt: Date(timeIntervalSince1970: 20))
        let merged = AlbumMerge.place(local: local, remote: remote)
        XCTAssertEqual(Set(merged.approvals), ["Luke", "Mia"])
        XCTAssertTrue(merged.franked)
    }

    @MainActor func testDayPlanOrder() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = AlbumStore(root: directory)
        for var place in store.places { place.franked = true; store.upsert(place) }
        let ids = store.franked.map(\.id)
        let day = try XCTUnwrap(TripDay(rawValue: "2026-10-05"))
        for id in ids { store.assign(try XCTUnwrap(store.places.first { $0.id == id }), toDate: day) }
        XCTAssertEqual(store.plan(for: day).map(\.id), ids)
        store.reorder(date: day, ids: ids.reversed())
        XCTAssertEqual(AlbumStore(root: directory).plan(for: day).map(\.id), ids.reversed(), "Reihenfolge bleibt gespeichert")
        XCTAssertTrue(store.franked.allSatisfy { $0.day == nil }, "Neue Zuordnungen schreiben keine Tageszahl")
    }

    @MainActor func testPersistenceAndInboxDecisions() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = AlbumStore(root: directory)
        store.data.places = [Place(id: "persistence-example", title: "Idea")]
        XCTAssertTrue(store.persist())
        let initialInboxCount = store.inbox.count
        let example = try XCTUnwrap(store.inbox.first)
        store.deferPlace(example)
        XCTAssertFalse(store.inbox.contains { $0.id == example.id })
        XCTAssertEqual(store.deferred.count, 1)
        store.restoreDeferred()
        XCTAssertEqual(store.inbox.count, initialInboxCount)
        XCTAssertTrue(store.inbox.contains { $0.id == example.id })
        var place = example; place.franked = true; place.lat = 50.087; place.lng = 14.423
        store.upsert(place)
        let reopened = AlbumStore(root: directory)
        XCTAssertEqual(reopened.franked.count, 1)
        XCTAssertEqual(reopened.inbox.count, initialInboxCount - 1)
        XCTAssertTrue(reopened.data.dirty.contains(example.id))
        var deleted = place; deleted.deleted = true; reopened.upsert(deleted)
        XCTAssertFalse(reopened.places.contains { $0.id == place.id })
        XCTAssertTrue(reopened.data.places.contains { $0.id == place.id && $0.deleted })
    }
    @MainActor func testPDFImportPersistsOriginalAndText() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = AlbumStore(root: directory)
        let source = directory.appendingPathComponent("booking.pdf")
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 300, height: 400))
        try renderer.writePDF(to: source) { ctx in
            ctx.beginPage()
            ("Prague 4 October 2026" as NSString).draw(at: CGPoint(x: 20, y: 20), withAttributes: [.font: UIFont.systemFont(ofSize: 18)])
        }
        try store.importPDF(source, id: "test-document")
        XCTAssertEqual(store.data.documents.count, 1)
        XCTAssertTrue(store.data.documents[0].extractedText.contains("Prague"))
        XCTAssertTrue(FileManager.default.fileExists(atPath: directory.appendingPathComponent("test-document.pdf").path))
        try store.importPDF(source, id: "test-document")
        XCTAssertEqual(store.data.documents.count, 1)
        XCTAssertEqual(AlbumStore(root: directory).data.documents.count, 1)
    }
    @MainActor func testCorruptStoreIsNotOverwritten() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("album.json")
        let corrupt = Data("broken-data".utf8)
        try corrupt.write(to: file)
        let store = AlbumStore(root: directory)
        XCTAssertNotNil(store.error)
        XCTAssertFalse(store.persist())
        XCTAssertEqual(try Data(contentsOf: file), corrupt)
    }
    @MainActor func testTripChangesPersist() {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = AlbumStore(root: directory)
        var trip = store.data.trip; trip.outbound = "14:45"; trip.route = "CGN → PRG"
        store.updateTrip(trip)
        XCTAssertEqual(AlbumStore(root: directory).data.trip.outbound, "14:45")
        XCTAssertTrue(store.data.dirty.contains("trip"))
    }

    func testInvitationLinksRejectWrongSchemeAndShortTokens() throws {
        let token = String(repeating: "a", count: 43)
        let url = try XCTUnwrap(InvitationLink.make(token: token))
        XCTAssertEqual(InvitationLink.token(from: url), token)
        XCTAssertNil(InvitationLink.token(from: URL(string: "https://join/\(token)")!))
        XCTAssertNil(InvitationLink.token(from: URL(string: "album://join/short")!))
    }

    func testNewestRecordWinsConflict() {
        let older = Place(id: "same", title: "Alt", updatedAt: Date(timeIntervalSince1970: 10))
        let newer = Place(id: "same", title: "Neu", updatedAt: Date(timeIntervalSince1970: 20))
        XCTAssertEqual(AlbumMerge.place(local: older, remote: newer).title, "Neu")
        XCTAssertEqual(AlbumMerge.place(local: newer, remote: older).title, "Neu")
    }

    @MainActor func testLocalAlbumBecomesSharedIdempotently() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = AlbumStore(root: directory)
        let service = MockSyncService()
        store.syncService = service

        let link = try await store.createSharedTrip()

        XCTAssertEqual(store.data.collaboration?.tripID, service.tripID)
        XCTAssertEqual(InvitationLink.token(from: link), service.token)
        XCTAssertEqual(service.syncCount, 1)
        XCTAssertTrue(service.lastDirty.contains("trip"))
        XCTAssertEqual(AlbumStore(root: directory).data.collaboration?.tripID, service.tripID)
    }

    @MainActor func testOfflineSyncFailureKeepsChangesForRetryAfterRestart() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = AlbumStore(root: directory)
        let service = MockSyncService()
        service.syncError = NSError(domain: "Album.Offline", code: -1009,
                                    userInfo: [NSLocalizedDescriptionKey: "Keine Verbindung"])
        store.syncService = service
        store.data.collaboration = CollaborationState(tripID: service.tripID, inviteToken: service.token)

        let place = Place(id: "offline-place", title: "Letná", author: "Luke")
        store.data.places.append(place)
        store.data.dirty.insert(place.id)
        XCTAssertTrue(store.persist())

        await store.sync()

        XCTAssertEqual(store.syncStatus, "Lokal gespeichert · Synchronisierung nicht erreichbar")
        XCTAssertFalse(store.syncing)
        XCTAssertTrue(store.data.dirty.contains(place.id), "Der Änderungsauftrag bleibt für den nächsten Versuch erhalten")

        let reopened = AlbumStore(root: directory)
        XCTAssertTrue(reopened.data.places.contains { $0.id == place.id })
        XCTAssertTrue(reopened.data.dirty.contains(place.id))
    }

    func testExistingAlbumWithoutCollaborationStillDecodes() throws {
        let oldJSON = #"{"places":[],"trip":{"hotel":"Urban Crème","outbound":"","arrival":"","route":"","flightNumber":"","notes":"","updatedAt":0},"documents":[],"dirty":[]}"#.data(using: .utf8)!
        let decoded = try JSONDecoder().decode(AlbumData.self, from: oldJSON)
        XCTAssertNil(decoded.collaboration)
    }
}

@MainActor private final class MockSyncService: AlbumSyncService {
    let tripID = UUID()
    let token = String(repeating: "t", count: 43)
    var syncCount = 0
    var lastDirty: Set<String> = []
    var syncError: Error?

    func createTrip(store: AlbumStore) async throws -> CollaborationState {
        try await sync(store: store)
        return CollaborationState(tripID: tripID, inviteToken: token)
    }
    func joinTrip(token: String) async throws -> CollaborationState {
        CollaborationState(tripID: tripID, inviteToken: nil)
    }
    func sync(store: AlbumStore) async throws {
        syncCount += 1
        if let syncError { throw syncError }
        lastDirty = store.data.dirty
    }
    func startRealtime(onChange: @escaping @MainActor @Sendable () async -> Void) {}
}

extension AlbumTests {
    func testGooglePlaceNameFromObservedSearchRedirects() throws {
        let direct = try XCTUnwrap(URL(string: "https://www.google.com/search?sca_esv=123&kgmid=/g/11b8t6x_p4&q=Cafe+No.+3&shndl=30&source=sh/x/loc/act/m1/3"))
        XCTAssertEqual(PlaceLinkMetadata.placeName(from: direct), "Cafe No. 3")

        let nativeConsent = try XCTUnwrap(URL(string: "https://consent.google.com/ml?continue=https://www.google.com/search%3Fsca_esv%3D123%26kgmid%3D/g/11b8t6x_p4%26q%3DCafe%2BNo.%2B3%26shndl%3D30%26source%3Dsh/x/loc/act/m1/3&gl=DE&m=0&pc=srp&cm=2&hl=de&src=1"))
        XCTAssertEqual(PlaceLinkMetadata.placeName(from: nativeConsent), "Cafe No. 3")
    }

    func testMapPlaceNamesDecodeFromProviderURLs() throws {
        XCTAssertEqual(
            PlaceLinkMetadata.placeName(from: try XCTUnwrap(URL(string: "https://www.google.cz/maps/place/Caf%C3%A9+Savoy/@50.0755,14.4072,17z"))),
            "Café Savoy"
        )
        XCTAssertEqual(
            PlaceLinkMetadata.placeName(from: try XCTUnwrap(URL(string: "https://maps.apple.com/?q=Caf%C3%A9+Savoy"))),
            "Café Savoy"
        )
    }

    func testEncodedPlusInPlaceNamesAndGoogleDocumentsArePreserved() throws {
        let name = try XCTUnwrap(URL(string: "https://maps.apple.com/?q=Caf%C3%A9+C%2B%2B"))
        XCTAssertEqual(PlaceLinkMetadata.placeName(from: name), "Café C++")
        let document = try XCTUnwrap(URL(string: "https://docs.google.com/document/d/example/edit"))
        XCTAssertFalse(PlaceLinkMetadata.isMapProviderURL(document))
    }

    func testPlaceLinkMetadataRejectsDeceptiveGoogleHosts() throws {
        let deceptive = try XCTUnwrap(URL(string: "https://google.com.evil.example/search?kgmid=/g/11b8t6x_p4&q=Falscher+Ort"))
        XCTAssertNil(PlaceLinkMetadata.placeName(from: deceptive))

        let spoofedConsent = try XCTUnwrap(URL(string: "https://consent.google.com/ml?continue=https%3A%2F%2Fwww.google.com.evil.example%2Fsearch%3Fkgmid%3D%2Fg%2F11b8t6x_p4%26q%3DFalscher%2BOrt"))
        XCTAssertNil(PlaceLinkMetadata.placeName(from: spoofedConsent))
    }

    func testGoogleSearchMetadataRequiresPlaceIdentityAndText() throws {
        let generic = try XCTUnwrap(URL(string: "https://www.google.com/search?q=Cafe+No.+3"))
        XCTAssertNil(PlaceLinkMetadata.placeName(from: generic))

        let coordinates = try XCTUnwrap(URL(string: "https://www.google.com/search?kgmid=/g/11b8t6x_p4&q=50.087%2C14.423"))
        XCTAssertNil(PlaceLinkMetadata.placeName(from: coordinates))
    }

    func testSourceMetadataPrefillsSearchWithoutAssigningALocation() {
        var place = Place(title: "", sourceURL: "https://www.tiktok.com/@user/video/123")
        var query = ""
        let shouldSearch = SourceMetadataPolicy.apply(
            .init(title: "Café Savoy", thumbnail_url: "https://example.com/preview.jpg", author_name: "Prag Tipps"),
            pageURL: URL(string: place.sourceURL)!,
            to: &place,
            query: &query,
            queryWasUnchanged: true
        )

        XCTAssertEqual(place.title, "Café Savoy")
        XCTAssertEqual(query, "Café Savoy")
        XCTAssertTrue(shouldSearch)
        XCTAssertNil(place.coordinate, "Metadaten dürfen keinen Ort automatisch zuweisen")
        guard case .linkPreview(let pageURL, _, _) = place.image else { return XCTFail("Linkvorschau fehlt") }
        XCTAssertEqual(pageURL, place.sourceURL)
    }

    func testSourceMetadataPreservesUserValuesAndChosenImage() {
        let ownImage = PlaceImageAsset.uploaded(.init(id: "own", storagePath: nil, pixelWidth: 800, pixelHeight: 600))
        var place = Place(
            title: "Mein Café",
            sourceURL: "https://example.com/post",
            image: ownImage
        )
        var query = "Prag 1"
        let shouldSearch = SourceMetadataPolicy.apply(
            .init(title: "Langer fremder Caption-Text", thumbnail_url: "https://example.com/other.jpg", author_name: nil),
            pageURL: URL(string: place.sourceURL)!,
            to: &place,
            query: &query,
            queryWasUnchanged: false
        )

        XCTAssertEqual(place.title, "Mein Café")
        XCTAssertEqual(place.image, ownImage)
        XCTAssertEqual(query, "Prag 1")
        XCTAssertFalse(shouldSearch)
    }

    func testSourceMetadataSearchesWithUntouchedManualTitle() {
        var place = Place(title: "Kaffeehaus Savoy", sourceURL: "https://example.com/post")
        var query = place.title

        XCTAssertTrue(SourceMetadataPolicy.apply(
            .init(title: "Langer Caption-Text", thumbnail_url: nil, author_name: nil),
            pageURL: URL(string: place.sourceURL)!,
            to: &place,
            query: &query,
            queryWasUnchanged: true
        ))
        XCTAssertEqual(place.title, "Kaffeehaus Savoy")
        XCTAssertEqual(query, "Kaffeehaus Savoy")
    }

    func testSourceMetadataDoesNotSearchAgainAfterLocationSelection() {
        var place = Place(title: "Café Savoy", sourceURL: "https://example.com/post", lat: 50.0755, lng: 14.4072)
        var query = "Café Savoy"

        XCTAssertFalse(SourceMetadataPolicy.apply(
            .init(title: "Café Savoy", thumbnail_url: nil, author_name: nil),
            pageURL: URL(string: place.sourceURL)!,
            to: &place,
            query: &query,
            queryWasUnchanged: true
        ))
        XCTAssertNotNil(place.coordinate)
    }

    func testImageSuggestionsNeverBecomeAutomaticByArrayPosition() throws {
        let json = #"{"selection_version":4,"image":null,"candidates":[{"image_url":"https://example.com/nearby.jpg","source_url":"https://example.com/source","credit":"A","provider":"wikimedia","confidence":"suggested"}]}"#.data(using: .utf8)!
        let result = try JSONDecoder().decode(PlaceImageSearchResult.self, from: json)
        XCTAssertEqual(result.choices.count, 1)
        XCTAssertTrue(result.automaticImages.isEmpty)
    }

    func testLegacyServerResultsRequireManualSelection() throws {
        let json = #"{"image":{"image_url":"https://example.com/old.jpg","source_url":"https://example.com/source","credit":"A","provider":"wikimedia"}}"#.data(using: .utf8)!
        let result = try JSONDecoder().decode(PlaceImageSearchResult.self, from: json)
        XCTAssertFalse(result.isCurrent)
        XCTAssertEqual(result.choices.count, 1)
        XCTAssertTrue(result.automaticImages.isEmpty)
    }

    func testVersionThreeVerifiedResponseIsStaleAndNeverAutomatic() throws {
        let json = #"{"selection_version":3,"image":{"image_url":"https://example.com/old-verified.jpg","source_url":"https://example.com/source","credit":"A","provider":"wikimedia","confidence":"verified"},"candidates":[{"image_url":"https://example.com/old-verified.jpg","source_url":"https://example.com/source","credit":"A","provider":"wikimedia","confidence":"verified"}]}"#.data(using: .utf8)!
        let result = try JSONDecoder().decode(PlaceImageSearchResult.self, from: json)
        XCTAssertFalse(result.isCurrent)
        XCTAssertTrue(result.automaticImages.isEmpty)
    }

    func testAutomaticGalleryExcludesSuggestionsAndDuplicates() throws {
        let json = #"{"selection_version":4,"image":{"image_url":"https://example.com/verified.jpg","source_url":"https://example.com/source","credit":"A","provider":"wikimedia","confidence":"verified"},"candidates":[{"image_url":"https://example.com/verified.jpg","source_url":"https://example.com/source","credit":"A","provider":"wikimedia","confidence":"verified"},{"image_url":"https://example.com/nearby.jpg","source_url":"https://example.com/source","credit":"B","provider":"wikimedia","confidence":"suggested"}]}"#.data(using: .utf8)!
        let result = try JSONDecoder().decode(PlaceImageSearchResult.self, from: json)
        XCTAssertEqual(result.choices.count, 2)
        XCTAssertEqual(result.automaticImages.count, 1)
        XCTAssertTrue(PlaceImageService.gallery(from: result.automaticImages, for: Place(title: "Ort")).isEmpty)
    }

    func testManualImageSelectionSurvivesRoundTripAndRankingUpdates() throws {
        let json = #"{"image_url":"https://example.com/manual.jpg","source_url":"https://example.com/source","credit":"A","provider":"wikimedia","confidence":"suggested"}"#.data(using: .utf8)!
        let image = try JSONDecoder().decode(PlaceImage.self, from: json)
        var place = Place(title: "Café Louvre", category: "Essen & Trinken", lat: 50.0819, lng: 14.4185)
        place.image = image.asset(for: place, userSelected: true)
        if case .external(var chosen) = place.image {
            chosen.ranking = 1
            place.image = .external(chosen)
        }
        let decoded = try JSONDecoder().decode(Place.self, from: JSONEncoder().encode(place))
        XCTAssertFalse(PlaceImageService.shouldSearch(for: decoded, force: false))
        XCTAssertFalse(PlaceImageService.needsGallery(decoded))
        var changed = decoded
        changed.category = "Sehenswert"
        XCTAssertTrue(PlaceImageService.shouldSearch(for: changed, force: false))
    }

    func testImageRequestRejectsStaleAddressAndCategory() {
        let place = Place(title: "Café Louvre", category: "Essen & Trinken", address: "Národní 22", lat: 50.0819, lng: 14.4185)
        var changed = place
        changed.address = "Národní 24"
        XCTAssertFalse(PlaceImageService.matchesRequest(place, changed))
        changed = place
        changed.category = "Unterkunft"
        XCTAssertFalse(PlaceImageService.matchesRequest(place, changed))
    }

    func testStreetViewIsResolvedForItsCoordinate() {
        var photo = UploadedPlaceImage(id: "street", storagePath: nil, pixelWidth: 1200, pixelHeight: 900)
        photo.resolvedFor = ResolvedPlaceIdentity(title: "Café Louvre", latitude: 50.0819, longitude: 14.4185)
        var place = Place(title: "Café Louvre", image: .uploaded(photo), lat: 50.0819, lng: 14.4185)
        XCTAssertFalse(PlaceImageService.shouldSearch(for: place, force: false))
        place.lat = 50.092
        XCTAssertTrue(PlaceImageService.shouldSearch(for: place, force: false))
    }

    func testGeneratedMapPreviewKeepsItsSourceAndCanLaterBeUpgraded() throws {
        var photo = UploadedPlaceImage(id: "map", storagePath: nil, pixelWidth: 1200, pixelHeight: 900)
        photo.resolvedFor = ResolvedPlaceIdentity(title: "Café Louvre", latitude: 50.0819, longitude: 14.4185)
        photo.generatedSource = .mapSnapshot
        let place = Place(title: "Café Louvre", image: .uploaded(photo), lat: 50.0819, lng: 14.4185)

        let decoded = try JSONDecoder().decode(Place.self, from: JSONEncoder().encode(place))
        guard case .uploaded(let decodedPhoto) = decoded.image else { return XCTFail("Kartenansicht fehlt") }
        XCTAssertEqual(decodedPhoto.generatedSource, .mapSnapshot)
        XCTAssertEqual(decoded.image?.credit, "Apple Karten · Kartenansicht")
        XCTAssertTrue(PlaceImageService.shouldSearch(for: decoded, force: false))
    }

    func testFailedLookupRetainsOnlyImagesThatStillBelongToThePlace() {
        let place = Place(title: "Café Louvre", category: "Essen & Trinken", lat: 50.0819, lng: 14.4185)
        let sourcePreview = PlaceImageAsset.linkPreview(
            pageURL: "https://example.com/post",
            thumbnailURL: "https://example.com/preview.jpg",
            credit: "example.com"
        )
        XCTAssertTrue(PlaceImageService.canRetain(sourcePreview, for: place))

        var generated = UploadedPlaceImage(id: "map", storagePath: nil, pixelWidth: 1200, pixelHeight: 900)
        generated.resolvedFor = ResolvedPlaceIdentity(title: place.title, latitude: 50.0819, longitude: 14.4185)
        generated.generatedSource = .mapSnapshot
        XCTAssertTrue(PlaceImageService.canRetain(.uploaded(generated), for: place))
        XCTAssertFalse(PlaceImageService.isUserChosen(.uploaded(generated)))

        var moved = place
        moved.lat = 50.092
        XCTAssertFalse(PlaceImageService.canRetain(.uploaded(generated), for: moved))
        let own = PlaceImageAsset.uploaded(.init(
            id: "own", storagePath: nil, pixelWidth: 1200, pixelHeight: 900
        ))
        XCTAssertTrue(PlaceImageService.canRetain(own, for: moved))
        XCTAssertTrue(PlaceImageService.isUserChosen(own))
    }
}
