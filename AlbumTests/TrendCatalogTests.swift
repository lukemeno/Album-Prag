import XCTest
@testable import Album

@MainActor final class TrendCatalogTests: XCTestCase {
    private var roots: [URL] = []

    override func tearDown() async throws {
        for root in roots { try? FileManager.default.removeItem(at: root) }
        roots = []
    }

    private func loadCatalog() throws -> TrendCatalog { try XCTUnwrap(TrendCatalog.bundled) }

    private func loadPrague() throws -> TrendCity { try XCTUnwrap(try loadCatalog().city(for: "Prag")) }

    private func makeStore(days: Int? = 3) throws -> AlbumStore {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("Trend-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        roots.append(root)
        let store = AlbumStore(root: root)
        store.data.places = []
        var trip = TripInfo()
        trip.destination = "Prag"
        if let days {
            trip.timeZoneIdentifier = "Europe/Prague"
            trip.startDate = TripDay(year: 2027, month: 5, day: 1)
            trip.endDate = TripDay(year: 2027, month: 5, day: days)
        }
        XCTAssertTrue(store.updateTrip(trip))
        return store
    }

    // MARK: Katalog

    func testCatalogIsCompleteAndConsistent() throws {
        let catalog = try loadCatalog()
        XCTAssertEqual(catalog.cities.count, 10)
        XCTAssertEqual(Set(catalog.cities.map(\.id)).count, catalog.cities.count)
        var allIDs = Set<String>()
        for city in catalog.cities {
            XCTAssertNotNil(TimeZone(identifier: city.timeZoneIdentifier), city.id)
            XCTAssertGreaterThanOrEqual(city.places.count, 20, city.id)
            XCTAssertTrue(city.themes.contains(.nightlife), city.id)
            let sources = Set(city.sources.map(\.id))
            XCTAssertTrue(city.sources.allSatisfy { $0.url.scheme == "https" }, city.id)
            for place in city.places {
                XCTAssertTrue(allIDs.insert(place.id).inserted, place.id)
                XCTAssertFalse(place.note.isEmpty, place.id)
                XCTAssertFalse((place.name + place.note).contains { "\u{2013}\u{2014}".contains($0) }, place.id)
                XCTAssertLessThan(abs(place.latitude - city.latitude), 0.2, place.id)
                XCTAssertLessThan(abs(place.longitude - city.longitude), 0.25, place.id)
                if let source = place.sourceID {
                    XCTAssertTrue(sources.contains(source), place.id)
                    XCTAssertNotNil(city.reason(for: place), place.id)
                } else {
                    XCTAssertNil(city.reason(for: place), place.id)
                }
                if let count = place.videoCount {
                    XCTAssertLessThanOrEqual(count, try XCTUnwrap(city.videoTotal), place.id)
                }
            }
            XCTAssertFalse(city.trips.isEmpty, city.id)
            for trip in city.trips {
                let ids = trip.days.flatMap(\.placeIDs)
                XCTAssertEqual(Set(ids).count, ids.count, trip.id)
                XCTAssertEqual(city.stops(in: trip).count, ids.count, trip.id)
                for day in trip.days {
                    // Bars und Clubs stehen immer am Ende des Tages.
                    let nightlife = city.stops(on: day).map { $0.theme == .nightlife }
                    XCTAssertEqual(nightlife, nightlife.sorted { !$0 && $1 }, "\(trip.id): \(day.title)")
                }
            }
        }
    }

    func testCityIsFoundByCommonSpellings() throws {
        let catalog = try loadCatalog()
        XCTAssertEqual(catalog.city(for: "Paris, Frankreich")?.id, "paris")
        XCTAssertEqual(catalog.city(for: " lisboa ")?.id, "lissabon")
        XCTAssertEqual(catalog.city(for: "KØBENHAVN")?.id, "kopenhagen")
        XCTAssertEqual(catalog.city(for: "Tokyo")?.id, "tokio")
        XCTAssertNil(catalog.city(for: "Porto"))
        XCTAssertNil(catalog.city(for: ""))
    }

    func testRankingPutsMostShownPlacesFirst() throws {
        let paris = try XCTUnwrap(try loadCatalog().city(for: "Paris"))
        let counts = paris.ranked().map { $0.videoCount ?? 0 }
        XCTAssertEqual(counts, counts.sorted(by: >))
        XCTAssertTrue(paris.ranked(.nightlife).allSatisfy { $0.theme == .nightlife })
        XCTAssertEqual(paris.reason(for: try XCTUnwrap(paris.ranked().first)), "In 21 von 288 Reisevideos")
    }

    func testStaySearchCarriesOnlyCityDatesAndHeadcount() throws {
        let city = try loadPrague()
        let url = try XCTUnwrap(city.staySearchURL(from: TripDay(year: 2027, month: 5, day: 1), to: TripDay(year: 2027, month: 5, day: 4), adults: 2))
        let items = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems)
        XCTAssertEqual(url.host, "www.booking.com")
        XCTAssertEqual(items.map(\.name), ["ss", "checkin", "checkout", "group_adults"])
        XCTAssertEqual(items.map(\.value), ["Prag, Tschechien", "2027-05-01", "2027-05-04", "2"])
        let open = try XCTUnwrap(city.staySearchURL(from: nil, to: nil, adults: nil))
        XCTAssertEqual(URLComponents(url: open, resolvingAgainstBaseURL: false)?.queryItems?.map(\.name), ["ss"])
    }

    // MARK: Übernehmen

    func testSinglePlaceBecomesAnOpenIdeaOnce() throws {
        let store = try makeStore(), city = try loadPrague()
        let item = try XCTUnwrap(city.places.first { $0.theme == .nightlife })
        XCTAssertNil(store.trendStatus(item))
        XCTAssertTrue(store.adoptTrendPlace(item, in: city))
        XCTAssertTrue(store.adoptTrendPlace(item, in: city))
        XCTAssertEqual(store.places.count, 1)
        let place = try XCTUnwrap(store.places.first)
        XCTAssertEqual(place.category, "Nachtleben")
        XCTAssertFalse(place.franked)
        XCTAssertNil(place.plannedDate)
        XCTAssertEqual(place.approvals, [])
        XCTAssertEqual(store.trendStatus(item), .idea)
    }

    func testExistingPlaceWithSameNameNearbyIsNotDuplicated() throws {
        let store = try makeStore(), city = try loadPrague()
        let bridge = try XCTUnwrap(city.places.first { $0.name == "Karlsbrücke" })
        store.data.places = [Place(id: "own", title: "karlsbrücke", lat: bridge.latitude + 0.001, lng: bridge.longitude)]
        XCTAssertEqual(store.trendStatus(bridge), .idea)
        XCTAssertTrue(store.adoptTrendPlace(bridge, in: city))
        XCTAssertEqual(store.data.places.map(\.id), ["own"])
    }

    func testRemovedPlaceComesBackAsFreshIdea() throws {
        let store = try makeStore(), city = try loadPrague()
        let item = city.places[0]
        XCTAssertTrue(store.adoptTrendPlace(item, in: city))
        var place = try XCTUnwrap(store.places.first)
        place.deleted = true
        XCTAssertTrue(store.upsert(place))
        XCTAssertEqual(store.trendStatus(item), .removed)
        XCTAssertTrue(store.adoptTrendPlace(item, in: city))
        XCTAssertEqual(store.trendStatus(item), .idea)
        XCTAssertEqual(store.data.places.count, 1)
    }

    func testTripFillsTheDaysInOrder() throws {
        let store = try makeStore(), city = try loadPrague()
        let trip = try XCTUnwrap(city.trips.first { $0.days.count == 3 })
        let result = try XCTUnwrap(store.adoptTrendTrip(trip, in: city, withPlan: true))
        XCTAssertEqual(result.planned, city.stops(in: trip).count)
        XCTAssertEqual(result.ideas, 0)
        for (day, template) in zip(store.tripCalendar.days, trip.days) {
            XCTAssertEqual(store.plan(for: day).map(\.id), template.placeIDs.map { "trend-\($0)" })
        }
        let second = try XCTUnwrap(store.adoptTrendTrip(trip, in: city, withPlan: true))
        XCTAssertEqual(second.unchanged, result.planned)
        XCTAssertEqual(store.places.count, result.planned)
    }

    func testShortTripTurnsRemainingDaysIntoIdeas() throws {
        let store = try makeStore(days: 1), city = try loadPrague()
        let trip = try XCTUnwrap(city.trips.first { $0.days.count == 3 })
        let result = try XCTUnwrap(store.adoptTrendTrip(trip, in: city, withPlan: true))
        XCTAssertEqual(result.planned, trip.days[0].placeIDs.count)
        XCTAssertEqual(result.ideas, trip.days[1].placeIDs.count + trip.days[2].placeIDs.count)
        XCTAssertEqual(store.inbox.count, result.ideas)
    }

    func testTripKeepsExistingPlanAndCanBeUndone() throws {
        let store = try makeStore(), city = try loadPrague()
        let trip = try XCTUnwrap(city.trips.first { $0.days.count == 3 })
        let days = store.tripCalendar.days
        let own = Place(id: "own", title: "Frühstück", franked: true, plannedDate: days[0], planningSchemaVersion: 2, dayOrder: 0)
        let first = city.stops(on: trip.days[0])[0]
        let planned = Place(id: "planned", title: first.name, lat: first.latitude, lng: first.longitude,
                            franked: true, plannedDate: days[2], planningSchemaVersion: 2, dayOrder: 0)
        let second = city.stops(on: trip.days[0])[1]
        let idea = Place(id: "idea", title: second.name, lat: second.latitude, lng: second.longitude, approvals: ["Mia"])
        store.data.places = [own, planned, idea]

        let result = try XCTUnwrap(store.adoptTrendTrip(trip, in: city, withPlan: true))
        XCTAssertEqual(result.unchanged, 1)
        XCTAssertEqual(store.plan(for: days[0]).first?.id, "own")
        XCTAssertEqual(store.plan(for: days[0]).dropFirst().first?.id, "idea")
        XCTAssertEqual(store.places.first { $0.id == "planned" }?.plannedDate, days[2])

        XCTAssertTrue(store.undoTrendTrip(result))
        XCTAssertEqual(Set(store.places.map(\.id)), ["own", "planned", "idea"])
        let restored = try XCTUnwrap(store.places.first { $0.id == "idea" })
        XCTAssertFalse(restored.franked)
        XCTAssertNil(restored.plannedDate)
        XCTAssertEqual(restored.approvals, ["Mia"])

        XCTAssertNotNil(store.adoptTrendTrip(trip, in: city, withPlan: true))
        XCTAssertEqual(store.plan(for: days[1]).count, trip.days[1].placeIDs.count)
    }

    func testTripWithoutDatesGetsMatchingRange() throws {
        let store = try makeStore(days: nil), city = try loadPrague()
        // Über die Sommerzeit-Umstellung hinweg.
        let start = try XCTUnwrap(TripDay(year: 2027, month: 3, day: 27))
        XCTAssertTrue(store.setTrendTripDates(start: start, dayCount: 3, in: city))
        XCTAssertEqual(store.tripCalendar.days.map(\.rawValue), ["2027-03-27", "2027-03-28", "2027-03-29"])
        XCTAssertEqual(store.data.trip.timeZoneIdentifier, "Europe/Prague")
        XCTAssertFalse(store.setTrendTripDates(start: start, dayCount: 2, in: city))
    }

    func testAdoptedTripSurvivesReload() throws {
        let store = try makeStore(), city = try loadPrague()
        let trip = city.trips[0]
        XCTAssertNotNil(store.adoptTrendTrip(trip, in: city, withPlan: true))
        let reopened = AlbumStore(root: roots[0])
        XCTAssertEqual(reopened.plan(for: reopened.tripCalendar.days[0]).map(\.title), city.stops(on: trip.days[0]).map(\.name))
    }

    func testSuggestedStartIsTheNextFriday() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Europe/Berlin"))
        func day(_ value: Int) throws -> Date { try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: value, hour: 15))) }
        for (today, friday) in [(24, 25), (25, 1), (26, 1)] {
            let start = TrendTripDetailView.nextFriday(after: try day(today), calendar: calendar)
            XCTAssertEqual(calendar.component(.day, from: start), friday)
            XCTAssertEqual(calendar.component(.weekday, from: start), 6)
        }
    }

    // MARK: Tagesplan

    func testNightlifeIsLastAndStartsInTheEvening() throws {
        let store = try makeStore(days: 1)
        let day = store.tripCalendar.days[0]
        let club = Place(id: "club", title: "Club", category: "Nachtleben", lat: 50.0870, lng: 14.4207)
        let castle = Place(id: "castle", title: "Burg", category: "Sehenswert", lat: 50.0910, lng: 14.4016)
        let cafe = Place(id: "cafe", title: "Café", category: "Essen & Trinken", lat: 50.0875, lng: 14.4213)
        let stops = try XCTUnwrap(DayPlanGenerator.plan(places: [club, castle, cafe], hotel: nil, calendar: store.tripCalendar).days[day])
        XCTAssertEqual(stops.last?.id, "club")
        XCTAssertGreaterThanOrEqual(try XCTUnwrap(stops.last?.arrivalMinute), 21 * 60)
        XCTAssertEqual(stops.last?.slot, "abends")
        XCTAssertTrue(stops.dropLast().allSatisfy { ($0.arrivalMinute ?? 0) < 21 * 60 })
    }
}
