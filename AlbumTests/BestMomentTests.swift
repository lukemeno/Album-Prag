import XCTest
@testable import Album

final class BestMomentTests: XCTestCase {
    private func city(_ name: String) throws -> TrendCity {
        try XCTUnwrap(try XCTUnwrap(TrendCatalog.bundled).city(for: name))
    }

    private func place(_ id: String, in city: TrendCity) throws -> TrendPlace {
        try XCTUnwrap(city.places.first { $0.id == id }, id)
    }

    // MARK: Ableitung

    func testViewWithoutTimeInNoteNamesTheSunset() {
        let moment = BestMoment.derive(theme: .view, note: "Blick über die Dächer.", sunset: 16 * 60 + 5)
        XCTAssertEqual(moment, BestMoment(text: "Zum Sonnenuntergang gegen 16:05", symbol: "sunset", isEvening: false))
    }

    func testNothingIsInventedWithoutABasis() {
        XCTAssertNil(BestMoment.derive(theme: .view, note: "Blick über die Dächer.", sunset: nil))
        XCTAssertNil(BestMoment.derive(theme: .view, note: "Rundumblick. Schließt am Abend.", sunset: 965))
        XCTAssertNil(BestMoment.derive(theme: .nightlife, note: "Kleiner Technoclub.", sunset: 965, sunrise: 450))
        XCTAssertNil(BestMoment.derive(theme: .cafes, note: "Frühstück und Kuchen.", sunset: 965, sunrise: 450))
    }

    func testNoteWinsOverTheme() {
        let early = BestMoment.derive(theme: .view, note: "Früh am Morgen ist am wenigsten los.", sunset: 965)
        XCTAssertEqual(early?.text, "Am leersten früh am Morgen")
        XCTAssertEqual(early?.isEvening, false)
        let sunrise = BestMoment.derive(theme: .view, note: "Zum Sonnenaufgang fast leer.", sunset: 965, sunrise: 7 * 60 + 8)
        XCTAssertEqual(sunrise?.text, "Fast leer zum Sonnenaufgang gegen 07:08")
        let bar = BestMoment.derive(theme: .nightlife, note: "Zum Sonnenuntergang früh da sein.", sunset: nil)
        XCTAssertEqual(bar?.text, "Früh da sein zum Sonnenuntergang")
        XCTAssertEqual(bar?.isEvening, true)
    }

    func testSunsetFollowsDateAndCity() throws {
        let paris = try city("Paris")
        let sacreCoeur = try place("paris-sacre-coeur", in: paris)
        let winter = try XCTUnwrap(paris.bestMoment(for: sacreCoeur, on: try XCTUnwrap(TripDay(rawValue: "2026-12-25"))))
        let summer = try XCTUnwrap(paris.bestMoment(for: sacreCoeur, on: try XCTUnwrap(TripDay(rawValue: "2027-06-21"))))
        XCTAssertTrue(winter.text.hasPrefix("Zum Sonnenuntergang gegen 16:") || winter.text.hasPrefix("Zum Sonnenuntergang gegen 17:"), winter.text)
        XCTAssertTrue(summer.text.hasPrefix("Zum Sonnenuntergang gegen 21:") || summer.text.hasPrefix("Zum Sonnenuntergang gegen 22:"), summer.text)
    }

    func testCatalogHintsMatchTheirNotes() throws {
        let day = try XCTUnwrap(TripDay(rawValue: "2027-05-01"))
        for city in try XCTUnwrap(TrendCatalog.bundled).cities {
            for place in city.places {
                let moment = city.bestMoment(for: place, on: day)
                if place.note.contains("Sonnenuntergang") {
                    XCTAssertTrue(moment?.text.contains("Sonnenuntergang gegen ") == true, place.id)
                }
                if place.note.contains("Schließt am Abend") { XCTAssertNil(moment, place.id) }
                if let moment {
                    XCTAssertFalse(moment.text.contains { "\u{2013}\u{2014}".contains($0) }, place.id)
                }
            }
        }
        let paris = try city("Paris")
        XCTAssertEqual(paris.bestMoment(for: try place("paris-trocadero", in: paris), on: day)?.text,
                       "Am leersten früh am Morgen")
    }

    func testSunTimesUseTheFirstTripDayUntilTheTripStarts() throws {
        let today = try XCTUnwrap(TripDay(rawValue: "2026-12-25"))
        let later = try XCTUnwrap(TripDay(rawValue: "2027-05-01"))
        let earlier = try XCTUnwrap(TripDay(rawValue: "2026-12-20"))
        XCTAssertEqual(BestMoment.referenceDay(today: today, tripStart: later), later)
        XCTAssertEqual(BestMoment.referenceDay(today: today, tripStart: earlier), today)
        XCTAssertEqual(BestMoment.referenceDay(today: today, tripStart: nil), today)
    }

    // MARK: Heute Abend

    func testEveningStartsAtFivePM() {
        XCTAssertFalse(TrendCity.isEvening(minute: 16 * 60 + 59))
        XCTAssertTrue(TrendCity.isEvening(minute: 17 * 60))
        XCTAssertTrue(TrendCity.isEvening(minute: 23 * 60 + 59))
    }

    func testEveningPlacesStartWithBarsAndClubs() throws {
        for city in try XCTUnwrap(TrendCatalog.bundled).cities {
            let places = city.eveningPlaces
            let clubs = city.ranked(.nightlife)
            XCTAssertFalse(clubs.isEmpty, city.id)
            XCTAssertEqual(Array(places.prefix(clubs.count)), clubs, city.id)
            XCTAssertEqual(Set(places.map(\.id)).count, places.count, city.id)
        }
        let paris = try city("Paris")
        XCTAssertTrue(paris.eveningPlaces.contains { $0.id == "paris-pont-alexandre" })
        XCTAssertFalse(paris.eveningPlaces.contains { $0.id == "paris-louvre" })
        let barcelona = try city("Barcelona")
        XCTAssertFalse(barcelona.eveningPlaces.contains { $0.id == "barcelona-bunkers" })
    }

    // MARK: Links

    func testTourSearchHasNameAndCityAndNoPartnerID() throws {
        let paris = try city("Paris")
        let url = try XCTUnwrap(paris.toursURL(for: try place("paris-louvre", in: paris)))
        XCTAssertEqual(url.scheme, "https")
        XCTAssertEqual(url.host, "www.getyourguide.de")
        let components = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false))
        XCTAssertEqual(components.path, "/s/")
        XCTAssertEqual(components.queryItems, [URLQueryItem(name: "q", value: "Louvre Paris")])
    }

    func testMapAndSourceLinksComeFromTheCatalog() throws {
        let paris = try city("Paris")
        let club = try place("paris-rex-club", in: paris)
        let url = try XCTUnwrap(club.mapsURL)
        XCTAssertEqual(url.host, "maps.apple.com")
        XCTAssertEqual(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.last?.value, "Rex Club")
        XCTAssertEqual(paris.source(for: club)?.id, "clubs")
        let rome = try city("Rom")
        XCTAssertNil(rome.source(for: try place("rom-petersdom", in: rome)))
    }
}
