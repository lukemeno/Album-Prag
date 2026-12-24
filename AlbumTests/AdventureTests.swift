import CoreLocation
import XCTest
@testable import Album

@MainActor
final class AdventureTests: XCTestCase {
    private let day = TripDay(rawValue: "2027-05-03")!

    private func calendar(start: String = "2027-05-03", end: String = "2027-05-03", now: String = "2027-05-03") -> TripCalendar {
        var trip = TripInfo()
        trip.startDate = TripDay(rawValue: start)
        trip.endDate = TripDay(rawValue: end)
        trip.timeZoneIdentifier = "Europe/Berlin"
        return TripCalendar(trip: trip, now: { Self.utcDate(now) })
    }

    private static func utcDate(_ raw: String) -> Date {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.date(from: raw) ?? .distantPast
    }

    private func place(_ id: String, _ title: String, _ lat: Double, _ lng: Double, category: String, hours: String = "24/7", order: Int, visited: Bool = false, franked: Bool = true) -> Place {
        var place = Place(id: id, title: title, category: category, lat: lat, lng: lng, franked: franked, visited: visited,
                          plannedDate: day, planningSchemaVersion: 2, dayOrder: order)
        place.openingHours = hours
        return place
    }

    private func rain(summary: String = "Schauer", falling: Bool = true, expected: Bool = true) -> AdventureConditions {
        AdventureConditions(isRaining: falling, temperature: 11, symbol: "cloud.rain.fill", summary: summary, rainExpected: expected)
    }

    private func evaluate(
        _ places: [Place],
        now: Int = 11 * 60,
        origin: CLLocationCoordinate2D? = nil,
        anchor: AdventureAnchor? = nil,
        flights: [FlightLeg] = [],
        conditions: AdventureConditions? = nil,
        live: Bool = true,
        lodgingName: String = ""
    ) -> AdventureEvaluation {
        AdventurePlanner.evaluate(
            places: places, day: day, calendar: calendar(), anchor: anchor, flights: flights, origin: origin,
            nowMinutes: now, conditions: conditions, lodgingName: lodgingName, live: live
        )
    }

    func testNextStopSkipsVisitedLodgingAndUnfrankedIdeas() {
        let anchor = AdventureAnchor(latitude: 50.0800, longitude: 14.4200, title: "Hotel")
        let hotel = place("hotel", "Hotel", 50.0800, 14.4200, category: "Unterkunft", order: 0)
        let bridge = place("bridge", "Karlsbrücke", 50.0865, 14.4114, category: "Sehenswert", order: 1, visited: true)
        let museum = place("museum", "Museum", 50.0879, 14.4200, category: "Sehenswert", order: 2)
        let idea = place("idea", "Früh", 50.0801, 14.4201, category: "Idee", order: 0, franked: false)
        let board = evaluate([idea, hotel, bridge, museum], anchor: anchor)
        XCTAssertEqual(board.next?.id, "museum")
        XCTAssertEqual(board.later.map(\.id), [])
        XCTAssertEqual(board.progress, "1 von 2 Halten abgehakt")
        XCTAssertFalse(board.finished)
        let meters = DayPlanGenerator.distance(anchor.coordinate, museum.coordinate!)
        XCTAssertEqual(board.next?.walkingDetail, AdventurePlanner.walkingSentence(minutes: DayPlanGenerator.walkingMinutes(meters), source: "ab Hotel"))
    }

    func testWalkingUsesTheCurrentPositionForTheNextStopOnly() {
        let museum = place("museum", "Museum", 50.0880, 14.4200, category: "Sehenswert", order: 0)
        let cafe = place("cafe", "Café", 50.0900, 14.4200, category: "Essen & Trinken", order: 1)
        let origin = CLLocationCoordinate2D(latitude: 50.0880, longitude: 14.4200)
        let board = evaluate([museum, cafe], origin: origin)
        XCTAssertEqual(board.next?.walkingDetail, "unter 1 Min. zu Fuß · von hier · Schätzung")
        let meters = DayPlanGenerator.distance(origin, cafe.coordinate!)
        XCTAssertEqual(board.later.first?.walkingDetail, AdventurePlanner.walkingSentence(minutes: DayPlanGenerator.walkingMinutes(meters), source: "ab Museum"))
    }

    func testRainShiftWaitsForConfirmationAndKeepsTheLodgingInPlace() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("adventure-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = AlbumStore(root: root, shareInbox: ShareInbox(root: root.appendingPathComponent("Share")))
        var trip = TripInfo()
        trip.startDate = day
        trip.endDate = day
        trip.timeZoneIdentifier = "Europe/Berlin"
        store.data.trip = trip
        let hotel = place("hotel", "Hotel", 50.0800, 14.4200, category: "Unterkunft", order: 0)
        let bridge = place("bridge", "Karlsbrücke", 50.0865, 14.4114, category: "Sehenswert", order: 1)
        let museum = place("museum", "Museum", 50.0810, 14.4210, category: "Sehenswert", order: 2)
        store.data.places = [hotel, bridge, museum]
        let before = store.plan(for: day).map(\.id)
        let board = evaluate(store.franked, conditions: rain())
        XCTAssertEqual(store.plan(for: day).map(\.id), before)
        let suggestion = try XCTUnwrap(board.suggestions.first)
        XCTAssertEqual(suggestion.title, "Regen")
        XCTAssertTrue(suggestion.detail.contains("Schauer"))
        XCTAssertTrue(suggestion.detail.contains("Karlsbrücke"))
        let shift = try XCTUnwrap(suggestion.shift)
        XCTAssertEqual(shift.confirmation, "Neue Reihenfolge: Museum, Karlsbrücke.")
        XCTAssertEqual(shift.orderedIDs, ["hotel", "museum", "bridge"])
        XCTAssertEqual(AdventurePlanner.shiftWarning, "Der Plan ändert sich erst, wenn du die Reihenfolge übernimmst.")
        let ids = try XCTUnwrap(AdventurePlanner.applying(shift, to: board.orderedIDs))
        store.reorder(date: day, ids: ids)
        XCTAssertEqual(store.plan(for: day).map(\.id), ["hotel", "museum", "bridge"])
        XCTAssertTrue(evaluate(store.franked, conditions: rain()).suggestions.isEmpty)
    }

    func testStaleOrUnchangedShiftIsNotApplied() {
        let changed = AdventurePlanShift(confirmation: "Neu", orderedIDs: ["b", "a"])
        XCTAssertEqual(AdventurePlanner.applying(changed, to: ["a", "b"]), ["b", "a"])
        XCTAssertNil(AdventurePlanner.applying(changed, to: ["a", "c"]))
        XCTAssertNil(AdventurePlanner.applying(AdventurePlanShift(confirmation: "Gleich", orderedIDs: ["a", "b"]), to: ["a", "b"]))
    }

    func testRainDoesNotReorderAnIndoorNextStopOrADayYouAreNotOn() {
        let museum = place("museum", "Museum", 50.0880, 14.4200, category: "Sehenswert", order: 0)
        let bridge = place("bridge", "Karlsbrücke", 50.0865, 14.4114, category: "Sehenswert", order: 1)
        XCTAssertTrue(evaluate([museum, bridge], conditions: rain()).suggestions.isEmpty)
        var first = bridge
        first.dayOrder = 0
        var second = museum
        second.dayOrder = 1
        let outdoorFirst = evaluate([first, second], conditions: rain(), live: false)
        XCTAssertEqual(outdoorFirst.next?.id, "bridge")
        XCTAssertTrue(outdoorFirst.suggestions.isEmpty)
    }

    func testRainSkipsAClosedIndoorPlace() throws {
        let bridge = place("bridge", "Karlsbrücke", 50.0865, 14.4114, category: "Sehenswert", order: 0)
        let museum = place("museum", "Museum", 50.0880, 14.4200, category: "Sehenswert", hours: "Tu-Su 10:00-18:00; Mo off", order: 1)
        let cafe = place("cafe", "Café", 50.0890, 14.4200, category: "Essen & Trinken", hours: "Mo-Su 08:00-22:00", order: 2)
        let suggestion = try XCTUnwrap(evaluate([bridge, museum, cafe], conditions: rain()).suggestions.first)
        XCTAssertEqual(suggestion.title, "Regen")
        XCTAssertEqual(suggestion.shift?.orderedIDs, ["cafe", "bridge", "museum"])
        XCTAssertEqual(suggestion.shift?.confirmation, "Neue Reihenfolge: Café, Karlsbrücke, Museum.")
    }

    func testRainWithoutAnOpenIndoorPlaceDoesNotInventAShift() throws {
        let bridge = place("bridge", "Karlsbrücke", 50.0865, 14.4114, category: "Aussicht", order: 0)
        let suggestion = try XCTUnwrap(evaluate([bridge], conditions: rain(summary: "", falling: false, expected: true)).suggestions.first)
        XCTAssertEqual(suggestion.title, "Regen")
        XCTAssertNil(suggestion.shift)
        XCTAssertTrue(suggestion.detail.contains("Regen ist angekündigt."))
        XCTAssertTrue(suggestion.detail.contains("kein offener Innen-Ort"))
    }

    func testClosedStopMovesBehindAnOpenOneOnlyAsAShift() throws {
        let museum = place("museum", "Museum", 50.0880, 14.4200, category: "Sehenswert", hours: "Tu-Su 10:00-18:00; Mo off", order: 0)
        let cafe = place("cafe", "Café", 50.0890, 14.4200, category: "Essen & Trinken", hours: "Mo-Su 08:00-22:00", order: 1)
        let suggestion = try XCTUnwrap(evaluate([museum, cafe]).suggestions.first)
        XCTAssertEqual(suggestion.title, "Heute geschlossen")
        XCTAssertEqual(suggestion.shift?.orderedIDs, ["cafe", "museum"])
        XCTAssertEqual(suggestion.shift?.confirmation, "Neue Reihenfolge: Café, Museum.")
        let alone = try XCTUnwrap(evaluate([museum]).suggestions.first)
        XCTAssertEqual(alone.title, "Heute geschlossen")
        XCTAssertNil(alone.shift)
    }

    func testClosingSoonPullsThePlaceForwardBeforeTheCurrentNextStop() throws {
        let cafe = place("cafe", "Café", 50.0880, 14.4200, category: "Essen & Trinken", hours: "Mo-Su 08:00-22:00", order: 0)
        let museum = place("museum", "Museum", 50.0905, 14.4200, category: "Sehenswert", hours: "Mo-Su 10:00-15:00", order: 1)
        let anchor = AdventureAnchor(latitude: 50.0880, longitude: 14.4200, title: "Café")
        let suggestion = try XCTUnwrap(evaluate([cafe, museum], now: 14 * 60, anchor: anchor).suggestions.first)
        XCTAssertEqual(suggestion.title, "Schließt bald")
        XCTAssertTrue(suggestion.detail.contains("15:00"))
        XCTAssertEqual(suggestion.shift?.orderedIDs, ["museum", "cafe"])
    }

    func testNextStopThatClosesTooSoonOffersAnotherPlaceFirst() throws {
        let museum = place("museum", "Museum", 50.0880, 14.4200, category: "Sehenswert", hours: "Mo-Su 10:00-15:00", order: 0)
        let cafe = place("cafe", "Café", 50.0905, 14.4200, category: "Essen & Trinken", hours: "Mo-Su 08:00-22:00", order: 1)
        let anchor = AdventureAnchor(latitude: 50.0880, longitude: 14.4200, title: "Museum")
        let suggestion = try XCTUnwrap(evaluate([museum, cafe], now: 14 * 60 + 50, anchor: anchor).suggestions.first)
        XCTAssertEqual(suggestion.title, "Zu spät")
        XCTAssertEqual(suggestion.shift?.orderedIDs, ["cafe", "museum"])
    }

    func testReturnFlightPullsAShorterStopForward() throws {
        let museum = place("museum", "Museum", 50.0880, 14.4200, category: "Sehenswert", order: 0)
        let lookout = place("lookout", "Petřín", 50.0880, 14.4200, category: "Aussicht", order: 1)
        let flight = FlightLeg(direction: .inbound, number: "LH9", airline: nil, from: "PRG", to: "CGN", date: "03.05.2027", departure: "18:00", arrival: "19:30", arriveBy: nil, bookingCode: nil)
        let tight = try XCTUnwrap(evaluate([museum, lookout], now: 14 * 60 + 40, flights: [flight]).suggestions.first)
        XCTAssertEqual(tight.title, "Zeit wird knapp")
        XCTAssertTrue(tight.detail.contains("Rückflug"))
        XCTAssertTrue(tight.detail.contains("15:15"))
        XCTAssertEqual(tight.shift?.orderedIDs, ["lookout", "museum"])
        XCTAssertTrue(evaluate([museum, lookout], now: 12 * 60, flights: [flight]).suggestions.isEmpty)
    }

    func testFocusDayMeetingLinkTicketsAndNearbyQuery() throws {
        XCTAssertEqual(AdventurePlanner.focusDay(calendar: calendar(start: "2027-05-01", end: "2027-05-03", now: "2027-05-02"))?.rawValue, "2027-05-02")
        XCTAssertEqual(AdventurePlanner.focusDay(calendar: calendar(start: "2027-05-01", end: "2027-05-03", now: "2027-04-01"))?.rawValue, "2027-05-01")
        XCTAssertEqual(AdventurePlanner.focusDay(calendar: calendar(start: "2027-05-01", end: "2027-05-03", now: "2027-06-01"))?.rawValue, "2027-05-03")

        var zone = Calendar(identifier: .gregorian)
        zone.timeZone = try XCTUnwrap(TimeZone(identifier: "Europe/Berlin"))
        let afternoon = try XCTUnwrap(zone.date(from: DateComponents(year: 2027, month: 5, day: 3, hour: 15, minute: 45)))
        XCTAssertEqual(AdventurePlanner.minutes(on: afternoon, timeZone: zone.timeZone), 15 * 60 + 45)

        let url = try XCTUnwrap(AdventurePlanner.mapsURL(latitude: 50.0875, longitude: 14.4213, name: "Altstadt"))
        XCTAssertEqual(url.host, "maps.apple.com")
        XCTAssertTrue(url.absoluteString.contains("50.08750"))
        XCTAssertTrue(url.absoluteString.contains("14.42130"))
        XCTAssertNil(AdventurePlanner.mapsURL(latitude: 120, longitude: 14, name: "Weg"))
        let message = AdventurePlanner.meetingMessage(title: "Altstadt", address: "Praha 1", url: url)
        XCTAssertTrue(message.contains("Treffpunkt: Altstadt"))
        XCTAssertTrue(message.contains("Praha 1"))
        XCTAssertTrue(message.contains(url.absoluteString))

        let today = FlightLeg(direction: .outbound, number: "LH1", airline: nil, from: "CGN", to: "PRG", date: "03.05.2027", departure: "08:00", arrival: "09:20", arriveBy: nil, bookingCode: nil)
        let other = FlightLeg(direction: .inbound, number: "LH2", airline: nil, from: "PRG", to: "CGN", date: "04.05.2027", departure: "18:00", arrival: "19:20", arriveBy: nil, bookingCode: nil)
        XCTAssertEqual(AdventurePlanner.tickets(on: day, flights: [other, today]).map(\.number), ["LH1"])

        XCTAssertEqual(AdventurePlanner.nearbyQuery(conditions: rain(), nowMinutes: 12 * 60), "Museum")
        XCTAssertEqual(AdventurePlanner.nearbyQuery(conditions: nil, nowMinutes: 12 * 60), "Restaurant")
        XCTAssertEqual(AdventurePlanner.nearbyQuery(conditions: nil, nowMinutes: 16 * 60), "Sehenswürdigkeit")
    }

    func testNearbySuggestionsStayOutOfThePlanAndPreferTheCloserPlace() {
        let center = (50.0800, 14.4200)
        let hits = [
            AdventureMapHit(name: "Fern", latitude: 50.1200, longitude: 14.4200),
            AdventureMapHit(name: "café savoy", latitude: 50.0810, longitude: 14.4200),
            AdventureMapHit(name: "Nah", latitude: 50.0830, longitude: 14.4200),
            AdventureMapHit(name: "Mitte", latitude: 50.0900, longitude: 14.4200),
            AdventureMapHit(name: "Weit", latitude: 50.1000, longitude: 14.4200),
            AdventureMapHit(name: "Weiter", latitude: 50.1100, longitude: 14.4200),
            AdventureMapHit(name: "Am weitesten", latitude: 50.1150, longitude: 14.4200)
        ]
        let places = AdventureNearbySearch.places(from: hits, centerLatitude: center.0, centerLongitude: center.1, excluding: ["Café Savoy"])
        XCTAssertEqual(places.map(\.name), ["Nah", "Mitte", "Weit", "Weiter", "Am weitesten"])
        XCTAssertLessThan(places[0].walkingMinutes, places[1].walkingMinutes)
        XCTAssertTrue(places[0].walkingDetail.contains("von hier"))
    }

    func testFinishedDayHasNoNextStop() {
        let museum = place("museum", "Museum", 50.0880, 14.4200, category: "Sehenswert", order: 0, visited: true)
        let board = evaluate([museum])
        XCTAssertNil(board.next)
        XCTAssertTrue(board.finished)
        XCTAssertEqual(board.progress, "Alles erledigt.")
        XCTAssertEqual(evaluate([], lodgingName: "Hotel Urban").meetingChoices.map(\.title), ["Hotel Urban"])
    }
}
