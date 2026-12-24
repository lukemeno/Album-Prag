import XCTest
import CoreLocation
@testable import Album

@MainActor
final class TodayPresentationTests: XCTestCase {
    private func stop(_ id: String, minute: Int?, duration: Int? = 60) -> PlanStop {
        PlanStop(place: Place(id: id, title: id), slot: "vormittags", arrivalMinute: minute, visitDurationMinutes: duration)
    }

    func testPreviewFocusHandlesEmptyAndLastStopWithoutChangingTripData() {
        let day = TripDay(rawValue: "2026-10-05")!
        let presentation = TodayPresentation()
        let stops = [stop("a", minute: 600, duration: 60), stop("b", minute: 720, duration: 45)]
        presentation.select(day: day, stops: stops, liveDay: day, liveMinute: 580)
        XCTAssertEqual(presentation.focusStopID, "a")
        presentation.preview(minute: 800, stops: stops, liveDay: day)
        XCTAssertEqual(presentation.focusStopID, "b")
        presentation.preview(minute: 900, stops: stops, liveDay: day)
        XCTAssertEqual(presentation.focusStopID, "b", "After the last stop, retain its photo")
        presentation.select(day: day, stops: [], liveDay: day, liveMinute: 580)
        XCTAssertNil(presentation.focusStopID)
        XCTAssertNil(presentation.previewMinute)
    }

    func testStopSnapUsesTenMinuteEntryFourteenMinuteExitAndStableTieOrder() {
        let presentation = TodayPresentation()
        let stops = [stop("first", minute: 600), stop("second", minute: 620)]
        XCTAssertEqual(presentation.snap(minute: 610, stops: stops, previousStopID: nil), "first")
        XCTAssertEqual(presentation.snap(minute: 613, stops: stops, previousStopID: "first"), "first")
        XCTAssertEqual(presentation.snap(minute: 615, stops: stops, previousStopID: "first"), "second")
    }

    func testSolarTimesUseTripLocalCalendarAndClassifyPolarDays() {
        let prague = TimeZone(identifier: "Europe/Prague")!
        let summer = TripSolarTimes.calculate(day: TripDay(rawValue: "2026-06-21")!, coordinate: CLLocationCoordinate2D(latitude: 50.0755, longitude: 14.4378), timeZone: prague)
        XCTAssertFalse(summer.isPolarDay)
        XCTAssertFalse(summer.isPolarNight)
        XCTAssertEqual(summer.sunriseMinute ?? 0, 4 * 60 + 50, accuracy: 20)
        XCTAssertEqual(summer.sunsetMinute ?? 0, 21 * 60 + 15, accuracy: 25)

        let arcticDay = TripSolarTimes.calculate(day: TripDay(rawValue: "2026-06-21")!, coordinate: CLLocationCoordinate2D(latitude: 78.2232, longitude: 15.6469), timeZone: TimeZone(identifier: "Arctic/Longyearbyen")!)
        XCTAssertTrue(arcticDay.isPolarDay)
        let arcticNight = TripSolarTimes.calculate(day: TripDay(rawValue: "2026-12-21")!, coordinate: CLLocationCoordinate2D(latitude: 78.2232, longitude: 15.6469), timeZone: TimeZone(identifier: "Arctic/Longyearbyen")!)
        XCTAssertTrue(arcticNight.isPolarNight)
    }

    func testFallbackTripCalendarUsesProvidedZoneForDayAndWeekday() {
        var trip = TripInfo()
        trip.startDate = TripDay(rawValue: "2027-03-28")
        trip.endDate = trip.startDate
        let calendar = TripCalendar(trip: trip, timeZoneFallback: TimeZone(identifier: "Europe/Prague"), now: { Date(timeIntervalSince1970: 0) })
        XCTAssertEqual(calendar.timeZone.identifier, "Europe/Prague")
        XCTAssertEqual(DayPlanGenerator.weekday(trip.startDate!, calendar: calendar), 6)
    }
}
