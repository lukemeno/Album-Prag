import XCTest
@testable import Album

@MainActor final class TripSharingTests: XCTestCase {
    private var roots: [URL] = []

    override func tearDown() async throws {
        for root in roots { try? FileManager.default.removeItem(at: root) }
        roots = []
    }

    private func temporaryRoot() throws -> URL {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("Share-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        roots.append(root)
        return root
    }

    private func makeStore() throws -> AlbumStore {
        let store = AlbumStore(root: try temporaryRoot())
        store.data.places = []
        var trip = TripInfo()
        trip.destination = "Prag"
        trip.timeZoneIdentifier = "Europe/Prague"
        trip.startDate = TripDay(year: 2027, month: 5, day: 1)
        trip.endDate = TripDay(year: 2027, month: 5, day: 3)
        XCTAssertTrue(store.updateTrip(trip))
        return store
    }

    private func shared(_ name: String, _ latitude: Double? = 50.0865, _ longitude: Double? = 14.4114,
                        _ category: String = "Sehenswert") throws -> SharedPlace {
        try XCTUnwrap(SharedPlace(name: name, latitude: latitude, longitude: longitude, category: category))
    }

    /// Link mit beliebigem Inhalt, so wie ihn ein Fremder bauen könnte.
    private func link(_ json: String) throws -> URL {
        let payload = try XCTUnwrap(TripShareLink.pack(Data(json.utf8)))
        return try XCTUnwrap(TripShareLink.url(payload: payload))
    }

    private func entry(_ name: String = "\"Ort\"", _ latitude: String = "50.1", _ longitude: String = "14.4",
                       _ category: String = "\"Idee\"") -> String {
        "[\(name),\(latitude),\(longitude),\(category)]"
    }

    private func list(_ entries: [String], version: String = "1") -> String {
        "{\"v\":\(version),\"p\":[\(entries.joined(separator: ","))]}"
    }

    // MARK: Hin und zurück

    func testLinkRoundTripKeepsNameCoordinateAndCategory() throws {
        let places = [
            try shared("Karlsbrücke"),
            try shared("Café „Zum Löwen“ / Bar + Küche & Co \"1\"", -33.865143, 151.2099, "Essen & Trinken"),
            try shared("Ohne Standort", nil, nil, "Idee"),
            try shared("Club 🎉", 0, 0, DayPlanGenerator.nightlife)
        ]
        let url = try XCTUnwrap(TripShareLink.make(places: places))
        XCTAssertEqual(url.scheme, "album")
        XCTAssertEqual(url.host, "orte")
        XCTAssertEqual(TripShareLink.places(from: url), places)
        // Der Link übersteht den Weg als Text.
        let pasted = try XCTUnwrap(URL(string: url.absoluteString))
        XCTAssertEqual(TripShareLink.places(from: pasted), places)
    }

    func testHandWrittenLinkInTheExpectedFormIsAccepted() throws {
        let places = TripShareLink.places(from: try link(list([entry(), entry("\"Zwei\"", "null", "null")])))
        XCTAssertEqual(places?.map(\.name), ["Ort", "Zwei"])
        XCTAssertNil(places?.last?.latitude)
    }

    func testEncodingCleansNamesAndCategories() throws {
        let place = try shared("  Zwei\n Zeilen\t hier ", 200, 14, "Unterkunft")
        XCTAssertEqual(place.name, "Zwei Zeilen hier")
        XCTAssertNil(place.latitude)
        XCTAssertNil(place.longitude)
        XCTAssertEqual(place.category, "Idee")
        XCTAssertEqual(try shared(String(repeating: "a", count: 200)).name.count, SharedPlace.maxNameLength)
        XCTAssertLessThanOrEqual(try shared(String(repeating: "e\u{301}\u{302}\u{303}", count: 100)).name.utf8.count,
                                 SharedPlace.maxNameBytes)
        for bad in ["", "   ", "Schau https://boese.example/x", "www.boese.example", "beispiel.de/pfad",
                    "post@beispiel.de", "tel:+4930123456", "javascript:alert(1)", "album://join/abc", "a\u{202E}b", "a\u{0}b"] {
            XCTAssertNil(SharedPlace(name: bad, latitude: nil, longitude: nil, category: "Idee"), bad)
        }
        for good in ["Hotel: Zur Post", "St.-Stephans-Basilika", "U Fleků", "Nr. 1"] {
            XCTAssertNotNil(SharedPlace(name: good, latitude: nil, longitude: nil, category: "Idee"), good)
        }
    }

    func testLinkIsLimitedToSixtyPlacesAndItsMaximumLength() throws {
        let many = try (1...80).map { try shared("Ort \($0)") }
        let url = try XCTUnwrap(TripShareLink.make(places: many + many))
        XCTAssertEqual(TripShareLink.places(from: url), Array(many.prefix(TripShareLink.maxPlaces)))

        // Lange Namen, die sich schlecht packen lassen: Der Link bleibt trotzdem lesbar.
        let long = try (0..<60).map { _ in
            try shared(String((0..<80).map { _ in Character(UnicodeScalar(UInt32.random(in: 0x4E00...0x9FFF)) ?? "a") }))
        }
        let longURL = try XCTUnwrap(TripShareLink.make(places: long))
        XCTAssertLessThanOrEqual(longURL.absoluteString.count, TripShareLink.maxPayloadLength + 32)
        let decoded = try XCTUnwrap(TripShareLink.places(from: longURL))
        XCTAssertEqual(decoded, Array(long.prefix(decoded.count)))
        XCTAssertFalse(decoded.isEmpty)

        XCTAssertNil(TripShareLink.make(places: []))
    }

    // MARK: Böse Eingaben

    func testRejectsContentOutsideTheExactForm() throws {
        let tooLong = "\"" + String(repeating: "a", count: 81) + "\""
        let cases: [(String, String)] = [
            ("kein JSON", "Ort"),
            ("Liste statt Objekt", "[1]"),
            ("zusätzliches Feld", "{\"v\":1,\"p\":[\(entry())],\"token\":\"x\"}"),
            ("Feld fehlt", "{\"p\":[\(entry())]}"),
            ("andere Version", list([entry()], version: "2")),
            ("Version als Text", list([entry()], version: "\"1\"")),
            ("Version als Wahrheitswert", list([entry()], version: "true")),
            ("keine Orte", list([])),
            ("61 Orte", list(Array(repeating: entry(), count: 61))),
            ("Objekt statt Eintrag", list(["{\"n\":\"Ort\"}"])),
            ("fünftes Feld", list(["[\"Ort\",50.1,14.4,\"Idee\",\"Notiz\"]"])),
            ("drei Felder", list(["[\"Ort\",50.1,14.4]"])),
            ("leerer Name", list([entry("\"\"")])),
            ("Name zu lang", list([entry(tooLong)])),
            ("Name als Zahl", list([entry("7")])),
            ("Name mit Link", list([entry("\"https://boese.example\"")])),
            ("Name mit Adresse", list([entry("\"www.boese.example\"")])),
            ("Name mit Zeilenumbruch", list([entry("\"a\\nb\"")])),
            ("Name mit Steuerzeichen", list([entry("\"a\\u0000b\"")])),
            ("Name mit Richtungsumschalter", list([entry("\"a\\u202Eb\"")])),
            ("Breite als Text", list([entry("\"Ort\"", "\"50.1\"")])),
            ("Breite als Wahrheitswert", list([entry("\"Ort\"", "true")])),
            ("nur eine Koordinate", list([entry("\"Ort\"", "null")])),
            ("Breite außerhalb", list([entry("\"Ort\"", "91")])),
            ("Länge außerhalb", list([entry("\"Ort\"", "50", "181")])),
            ("unbekannte Kategorie", list([entry("\"Ort\"", "50", "14", "\"Geheim\"")])),
            ("Unterkunft", list([entry("\"Ort\"", "50", "14", "\"Unterkunft\"")])),
            ("ein schlechter unter guten", list([entry(), entry("\"\"")]))
        ]
        for (label, json) in cases {
            XCTAssertNil(TripShareLink.places(from: try link(json)), label)
        }
    }

    func testRejectsBrokenOrOversizedLinks() throws {
        let good = try XCTUnwrap(TripShareLink.make(places: [try shared("Ort")])).absoluteString
        for text in ["album://orte", "album://orte/", "album://orte/!!!", "album://orte/AAAA", good + "/mehr",
                     good + "?x=1", good + "#x", "album://orte/%41%41",
                     "album://orte/" + String(repeating: "A", count: TripShareLink.maxPayloadLength + 1)] {
            let url = try XCTUnwrap(URL(string: text))
            XCTAssertNil(TripShareLink.places(from: url), String(text.prefix(60)))
        }
        XCTAssertNil(TripShareLink.places(from: try XCTUnwrap(URL(string: String(good.dropLast(8))))))
        // Winziger Link, riesiger Inhalt: Beim Entpacken ist bei der Grenze Schluss.
        let bomb = list([entry()]) + String(repeating: " ", count: 500_000)
        let url = try link(bomb)
        XCTAssertLessThan(url.absoluteString.count, TripShareLink.maxPayloadLength)
        XCTAssertNil(TripShareLink.places(from: url))
    }

    func testPlaceLinksAndInvitationsStayApart() throws {
        let invite = try XCTUnwrap(InvitationLink.make(token: String(repeating: "a", count: 32)))
        XCTAssertFalse(TripShareLink.isShareLink(invite))
        XCTAssertNil(TripShareLink.places(from: invite))
        let places = try XCTUnwrap(TripShareLink.make(places: [try shared("Ort")]))
        XCTAssertNil(InvitationLink.token(from: places))
        XCTAssertFalse(TripShareLink.isShareLink(try XCTUnwrap(URL(string: "https://orte/abc"))))
    }

    // MARK: Teilen

    func testSharedPlanLeavesPrivateDataBehind() throws {
        let store = try makeStore()
        let day = TripDay(year: 2027, month: 5, day: 2)
        var trip = store.data.trip
        trip.title = "Geheimtitel von Alex"
        trip.hotel = "Hotel Moldaublick"
        trip.flightNumber = "EW 4241"
        trip.bookingNumber = "XK99ZZ"
        trip.notes = "Geheimnotiz"
        trip.travelers = ["Alexandra"]
        XCTAssertTrue(store.updateTrip(trip))
        store.data.places = [
            Place(id: "a", title: "Karlsbrücke", note: "Geheimnotiz", sourceURL: "https://geheim.example", category: "Sehenswert",
                  author: "Alexandra", address: "Geheimgasse 1", lat: 50.0865, lng: 14.4114, franked: true, plannedDate: day, dayOrder: 0),
            Place(id: "b", title: "Bett", category: "Unterkunft", franked: true, plannedDate: day, dayOrder: 1),
            Place(id: "c", title: "Check-in Hotel Moldaublick", franked: true, plannedDate: day, dayOrder: 2),
            Place(id: "d", title: "Flug EW4241", franked: true, plannedDate: day, dayOrder: 3),
            Place(id: "e", title: "Buchung XK99ZZ", franked: true, plannedDate: day, dayOrder: 4),
            Place(id: "f", title: "Gelöscht", franked: true, deleted: true, plannedDate: day, dayOrder: 5),
            Place(id: "g", title: "Nur Idee")
        ]
        let share = try XCTUnwrap(store.sharedPlan)
        XCTAssertEqual(share.title, "Reiseplan Prag")
        XCTAssertEqual(share.days.map(\.title), ["Tag 2"])
        XCTAssertEqual(share.places.map(\.name), ["Karlsbrücke"])
        let full = share.text
        XCTAssertTrue(full.contains("https://maps.apple.com/?ll=50.08650,14.41140&q=Karlsbr%C3%BCcke"), full)
        XCTAssertTrue(full.contains("album://orte/"), full)
        // Die gepackten Daten im Link sind zufällige Zeichen; ihr Inhalt wird unten gesondert geprüft.
        let text = full.split(separator: "\n").filter { !$0.hasPrefix("album://") }.joined(separator: "\n")
        for secret in ["Geheim", "geheim", "Alex", "Moldaublick", "4241", "XK99ZZ", "2027", "Bett", "Gelöscht", "Nur Idee"] {
            XCTAssertFalse(text.contains(secret), secret)
        }
        XCTAssertEqual(TripShareLink.places(from: try XCTUnwrap(share.link)), share.places)
    }

    func testEmptyPlanHasNothingToShare() throws {
        XCTAssertNil(try makeStore().sharedPlan)
    }

    func testMapsLinkWithoutCoordinateSearchesByNameAndDestination() throws {
        let place = try shared("Fish + Chips", nil, nil)
        XCTAssertEqual(place.mapsURL(near: "Prag")?.absoluteString, "https://maps.apple.com/?q=Fish%20%2B%20Chips,%20Prag")
        XCTAssertNil(place.mapsURL(near: nil))
    }

    func testEveryFinishedTripSharesAllStops() throws {
        let catalog = try XCTUnwrap(TrendCatalog.bundled)
        for city in catalog.cities {
            for trip in city.trips {
                let share = try XCTUnwrap(TripShare(city: city, trip: trip), trip.id)
                XCTAssertEqual(share.places.count, city.stops(in: trip).count, trip.id)
                let decoded = TripShareLink.places(from: try XCTUnwrap(share.link, trip.id))
                XCTAssertEqual(decoded?.count, Set(share.places).count, trip.id)
            }
        }
    }

    // MARK: Übernehmen

    func testImportAddsOpenIdeasAndSkipsKnownPlaces() throws {
        let store = try makeStore()
        store.data.places = [Place(id: "bridge", title: "Karlsbrücke", note: "bleibt", lat: 50.0865, lng: 14.4114)]
        let result = try XCTUnwrap(store.adoptSharedPlaces([
            try shared("karlsbrucke", 50.0866, 14.4115),
            try shared("Letná", 50.0966, 14.4165, "Aussicht"),
            try shared("Letná", 50.0966, 14.4165, "Aussicht"),
            try shared("Ohne Standort", nil, nil, "Idee")
        ]))
        XCTAssertEqual(result, SharedImportResult(added: 2, unchanged: 2))
        XCTAssertEqual(store.places.count, 3)
        XCTAssertEqual(store.places.first { $0.id == "bridge" }?.note, "bleibt")
        let added = try XCTUnwrap(store.places.first { $0.title == "Letná" })
        XCTAssertEqual(added.category, "Aussicht")
        XCTAssertEqual(added.author, store.me)
        XCTAssertFalse(added.franked)
        XCTAssertNil(added.plannedDate)
        XCTAssertTrue(added.sourceURL.isEmpty)
        XCTAssertTrue(added.note.isEmpty)
    }

    func testImportWithoutAnyTripCreatesOne() throws {
        let root = try temporaryRoot()
        let library = TripLibrary(root: root.appendingPathComponent("Library", isDirectory: true),
                                  legacyRoot: root.appendingPathComponent("Legacy", isDirectory: true),
                                  shareInbox: ShareInbox(root: root.appendingPathComponent("Share", isDirectory: true)))
        XCTAssertTrue(library.entries.isEmpty)
        XCTAssertEqual(library.adoptSharedPlaces([try shared("Letná")]), SharedImportResult(added: 1, unchanged: 0))
        XCTAssertEqual(library.entries.count, 1)
        XCTAssertEqual(library.activeStore?.places.map(\.title), ["Letná"])
    }
}
