import XCTest
@testable import Album

final class ItineraryTests: XCTestCase {
    let calendar = TripCalendar(trip: TripInfo.legacyPrague())
    var first: TripDay { calendar.days[0] }
    var second: TripDay { calendar.days[1] }

    private func draft() -> DayPlanProposal {
        DayPlanGenerator.plan(places: [
            Place(id: "a", title: "Altstadt", lat: 50.0875, lng: 14.4213, franked: true, plannedDate: first),
            Place(id: "b", title: "Brücke", lat: 50.0865, lng: 14.4114, franked: true, plannedDate: first)
        ], hotel: nil, calendar: calendar)
    }

    func testMoveRebuildsBothDaysAndPreservesOriginal() throws {
        let plan = draft()
        let stops = try XCTUnwrap(plan.days[first])
        let last = try XCTUnwrap(stops.last)
        let changed = try XCTUnwrap(plan.moving(last.id, from: first, to: second, calendar: calendar, flights: [], hotel: nil))
        XCTAssertEqual(stops.count, 2)
        XCTAssertEqual(plan.days[first], stops)
        XCTAssertEqual(changed.days[first]?.count, 1)
        XCTAssertEqual(changed.days[second]?.map(\.id), [last.id])
        XCTAssertEqual(changed.days[second]?.first?.slot, stops.first?.slot)
        XCTAssertNotNil(last.arrivalMinute)
        XCTAssertNotEqual(changed.days[second]?.first?.arrivalMinute, last.arrivalMinute)
        XCTAssertEqual(changed.days[second]?.first?.arrivalMinute, stops.first?.arrivalMinute)
        XCTAssertEqual(changed.leftOver, plan.leftOver)
        XCTAssertEqual(changed.calendarSnapshot, plan.calendarSnapshot)
        XCTAssertNil(changed.moving(last.id, from: first, to: second, calendar: calendar, flights: [], hotel: nil))
    }

    func testReorderClampsToEndsAndRejectsChangedCalendar() throws {
        let plan = draft()
        let stops = try XCTUnwrap(plan.days[first])
        let start = try XCTUnwrap(stops.first)
        let moved = try XCTUnwrap(plan.moving(start.id, from: first, to: first, index: 99, calendar: calendar, flights: [], hotel: nil))
        XCTAssertEqual(moved.days[first]?.map(\.id), Array(stops.reversed().map(\.id)))
        XCTAssertEqual(moved.days[first]?.first?.slot, start.slot)
        var trip = TripInfo.legacyPrague()
        trip.endDate = second
        XCTAssertNil(plan.moving(start.id, from: first, to: second, calendar: TripCalendar(trip: trip), flights: [], hotel: nil))
    }

    func testArrivingHoursKeepTheEditedRoute() throws {
        let plan = draft()
        var latest = plan
        let stop = try XCTUnwrap(plan.days[first]?.first)
        latest.days[first]?[0].place.openingHours = "Tu 09:00-17:00"
        let edited = try XCTUnwrap(plan.moving(stop.id, from: first, to: second, calendar: calendar, flights: [], hotel: nil))
        let refreshed = edited.refreshingHours(from: latest, calendar: calendar, flights: [], hotel: nil)
        XCTAssertEqual(refreshed.days[second]?.first?.id, stop.id)
        XCTAssertEqual(refreshed.days[second]?.first?.note, "an diesem Tag geschlossen")
        XCTAssertEqual(refreshed.days[first], edited.days[first])
        latest.sourceAlbumID = "elsewhere"
        XCTAssertEqual(edited.refreshingHours(from: latest, calendar: calendar, flights: [], hotel: nil), edited)
    }

    func testMissingPinDoesNotInventWalkingTime() throws {
        let stops = try XCTUnwrap(draft().days[first])
        let day = GuideDay(date: first, stops: stops)
        XCTAssertGreaterThan(try XCTUnwrap(day.walkingMinutes), 0)
        XCTAssertNil(day.walk(to: 0))
        var partial = stops
        partial[0].place.lat = nil
        let missing = GuideDay(date: first, stops: partial)
        XCTAssertNil(missing.walk(to: 1))
        XCTAssertNil(missing.walkingMinutes)
    }
}
