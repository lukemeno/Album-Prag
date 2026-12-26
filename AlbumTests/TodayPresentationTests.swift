import XCTest
@testable import Album

final class TodayPresentationTests: XCTestCase {
    private func plan(at date: String = "2026-10-04T08:30:00Z", empty: Bool = false) throws -> TodayPresentation {
        let instant = try XCTUnwrap(ISO8601DateFormatter().date(from: date))
        let clock = TripClock(trip: .legacyPrague(), destination: nil, zone: nil, instant: instant)
        let stops = [
            PlanStop(place: Place(id: "first", title: "Altstadt", visited: true), slot: "vormittags",
                     arrivalMinute: 600, durationMinutes: 45),
            PlanStop(place: Place(id: "second", title: "Park"), slot: "mittags",
                     arrivalMinute: 720, durationMinutes: 30)
        ]
        return TodayPresentation(day: TripInfo.legacyPragueStart, clock: clock, solar: .unavailable,
                                 stops: empty ? [] : stops)
    }

    func testLiveSkipsVisitedButPreviewIncludesThemUntilEnd() throws {
        let plan = try plan()
        XCTAssertEqual(plan.defaultMinute, 630)
        XCTAssertEqual(plan.focus(previewMinute: nil)?.id, "second")
        XCTAssertEqual(plan.focus(previewMinute: 644)?.id, "first")
        XCTAssertEqual(plan.focus(previewMinute: 645)?.id, "second")
        XCTAssertNil(plan.focus(previewMinute: 750))
        XCTAssertNil(try self.plan(empty: true).focus(previewMinute: 600))
        XCTAssertTrue(plan.stops[0].place.visited)
        XCTAssertFalse(plan.stops[1].place.visited)
    }

    func testNextStopMovesOnWhenNobodyMarksVisits() {
        let minutes: [Int] = [600, 720, 900]
        let stops: [PlanStop] = minutes.map {
            PlanStop(place: Place(id: "\($0)", title: "Halt"), slot: "", arrivalMinute: $0, durationMinutes: 45)
        }
        XCTAssertEqual(stops.nextOpen(at: 540)?.id, "600")
        XCTAssertEqual(stops.nextOpen(at: 610)?.id, "600")
        XCTAssertEqual(stops.nextOpen(at: 700)?.id, "720")
        XCTAssertEqual(stops.nextOpen(at: 730)?.id, "720")
        XCTAssertEqual(stops.nextOpen(at: 1200)?.id, "900", "Der letzte Halt bleibt erreichbar, bis er abgehakt ist")
        XCTAssertEqual(stops.nextOpen(at: nil)?.id, "600")
    }

    func testOtherDayStartsWithFirstStopEvenWithoutAnArrivalTime() throws {
        let before = try plan(at: "2026-10-03T08:00:00Z")
        let first = PlanStop(place: Place(id: "untimed", title: "Frühstück"), slot: "morgens")
        let day = TodayPresentation(day: before.day, clock: before.clock, solar: before.solar,
                                    stops: [first] + before.stops)
        XCTAssertEqual(day.focus(previewMinute: nil)?.id, first.id)
        XCTAssertEqual(day.focus(previewMinute: 600)?.id, "first")
    }

    func testPreviewCannotChangeTripTimeOrVisitState() throws {
        let plan = try plan()
        let selection = TodaySelection()
        let calendar = plan.clock.calendar
        selection.preview(500, dragging: true)
        XCTAssertNil(selection.settledMinute)
        selection.preview(700, dragging: false)
        XCTAssertEqual(selection.settledMinute, 700)
        selection.select(TripInfo.legacyPragueEnd)
        XCTAssertNil(selection.previewMinute)
        XCTAssertEqual(selection.day(in: calendar), TripInfo.legacyPragueEnd)
        selection.now(in: calendar)
        XCTAssertEqual(selection.day(in: calendar), calendar.todayInTrip)
        XCTAssertEqual(calendar.minute(of: calendar.currentDate), 630)
    }

    func testStopPickerUsesActualTimeBeyondBothEndsOfArc() throws {
        let before = try plan(at: "2026-10-03T08:00:00Z")
        let stops = [
            PlanStop(place: Place(id: "early", title: "Frühstück"), slot: "morgens",
                     arrivalMinute: 270, durationMinutes: 45),
            PlanStop(place: Place(id: "evening", title: "Abendessen"), slot: "abends",
                     arrivalMinute: 1350, durationMinutes: 75),
            PlanStop(place: Place(id: "late", title: "Aussicht"), slot: "abends",
                     arrivalMinute: 1425, durationMinutes: 15)
        ]
        let preview = TodayPresentation(day: before.day, clock: before.clock, solar: .unavailable, stops: stops)
        XCTAssertEqual(preview.defaultMinute, 270)
        XCTAssertEqual(preview.focus(previewMinute: nil)?.id, "early")
        let selection = TodaySelection()
        for stop in [stops[0], stops[2]] {
            let arrival = try XCTUnwrap(stop.arrivalMinute)
            selection.preview(arrival, dragging: false)
            XCTAssertEqual(selection.previewMinute, arrival)
            XCTAssertEqual(selection.settledMinute, arrival)
            XCTAssertEqual(preview.focus(previewMinute: selection.previewMinute)?.id, stop.id)
        }
        selection.preview(1440, dragging: false)
        XCTAssertEqual(selection.previewMinute, 1425)
        XCTAssertEqual(selection.settledMinute, 1425)
    }

    func testBeforeAndAfterStayInPreviewAndResetInvalidSelection() throws {
        let selection = TodaySelection()
        let before = try plan(at: "2026-10-03T08:00:00Z")
        let after = try plan(at: "2026-10-10T08:00:00Z")
        XCTAssertFalse(before.isToday)
        XCTAssertEqual(before.defaultMinute, 600)
        XCTAssertEqual(selection.day(in: before.clock.calendar), TripInfo.legacyPragueStart)
        XCTAssertEqual(selection.day(in: after.clock.calendar), TripInfo.legacyPragueEnd)
        selection.select(TripInfo.legacyPragueStart)
        selection.preview(1200, dragging: false)
        selection.now(in: after.clock.calendar)
        XCTAssertEqual(selection.day(in: after.clock.calendar), TripInfo.legacyPragueStart)
        XCTAssertNil(selection.previewMinute)
        XCTAssertNil(selection.day(in: TripCalendar(trip: TripInfo())))
    }
}
