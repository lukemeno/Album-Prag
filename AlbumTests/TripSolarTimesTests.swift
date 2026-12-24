import CoreLocation
import XCTest
@testable import Album

final class TripSolarTimesTests: XCTestCase {
    private let prague = CLLocationCoordinate2D(latitude: 50.0755, longitude: 14.4378)

    func testPragueOctoberSunriseAndSunsetStretchOnlyTheLight() throws {
        let day = try XCTUnwrap(TripDay(rawValue: "2026-10-04"))
        let times = TripSolarTimes.resolve(day: day, timeZone: TimeZone(identifier: "Europe/Prague"), coordinate: prague)
        guard case let .normal(rise, set) = times else { return XCTFail("Sonnenzeiten fehlen") }
        XCTAssertTrue((410...440).contains(rise))
        XCTAssertTrue((1100...1135).contains(set))
        XCTAssertFalse(times.isDaylight(at: rise - 1))
        XCTAssertTrue(times.isDaylight(at: rise))
        XCTAssertTrue(times.isDaylight(at: set - 1))
        XCTAssertFalse(times.isDaylight(at: set))
        XCTAssertEqual(times.referenceMinute(for: 0), 0)
        XCTAssertEqual(times.referenceMinute(for: rise), 456)
        XCTAssertEqual(times.referenceMinute(for: set), 1152)
        XCTAssertEqual(times.referenceMinute(for: 1440), 1440)
        let minutes = (0...1440).map { times.referenceMinute(for: $0) }
        XCTAssertEqual(minutes, minutes.sorted())
    }

    func testEventsUseLocalDayAcrossDateLineAndNewYear() throws {
        let day = try XCTUnwrap(TripDay(rawValue: "2027-01-01"))
        let island = CLLocationCoordinate2D(latitude: 1.87, longitude: -157.4)
        let times = TripSolarTimes.resolve(day: day, timeZone: TimeZone(identifier: "Pacific/Kiritimati"), coordinate: island)
        guard case let .normal(rise, set) = times else { return XCTFail("Vorheriger UTC-Tag fehlt") }
        XCTAssertTrue((350...410).contains(rise))
        XCTAssertTrue((1070...1130).contains(set))
    }

    func testSpringClockChangeMovesBothEventsIntoSummerTime() throws {
        let zone = try XCTUnwrap(TimeZone(identifier: "Europe/Prague"))
        let before = try XCTUnwrap(TripDay(rawValue: "2026-03-28"))
        let after = try XCTUnwrap(TripDay(rawValue: "2026-03-29"))
        guard case let .normal(firstRise, firstSet) = TripSolarTimes.resolve(day: before, timeZone: zone, coordinate: prague),
              case let .normal(secondRise, secondSet) = TripSolarTimes.resolve(day: after, timeZone: zone, coordinate: prague)
        else { return XCTFail("Sonnenzeiten fehlen") }
        XCTAssertTrue((55...60).contains(secondRise - firstRise))
        XCTAssertTrue((60...65).contains(secondSet - firstSet))
    }

    func testPolesAndMissingContext() throws {
        let date = try XCTUnwrap(TripDay(rawValue: "2026-06-21"))
        let north = CLLocationCoordinate2D(latitude: 78, longitude: 15)
        let south = CLLocationCoordinate2D(latitude: -78, longitude: 15)
        XCTAssertEqual(TripSolarTimes.resolve(day: date, timeZone: .gmt, coordinate: north), .polarDay)
        XCTAssertEqual(TripSolarTimes.resolve(day: date, timeZone: .gmt, coordinate: south), .polarNight)
        XCTAssertEqual(TripSolarTimes.resolve(day: date, timeZone: nil, coordinate: north), .unavailable)
        XCTAssertEqual(TripSolarTimes.resolve(day: date, timeZone: .gmt, coordinate: nil), .unavailable)
        XCTAssertEqual(TripSolarTimes.resolve(day: date, timeZone: .gmt, coordinate: kCLLocationCoordinate2DInvalid), .unavailable)
        XCTAssertEqual(TripSolarTimes.unavailable.referenceMinute(for: 1200), 1200)
        XCTAssertFalse(TripSolarTimes.polarNight.isDaylight(at: 720))
        XCTAssertTrue(TripSolarTimes.polarDay.isDaylight(at: 0))
    }

    func testDestinationFallbackZoneDeterminesDateAndOpeningWeekday() throws {
        let now = try XCTUnwrap(ISO8601DateFormatter().date(from: "2026-10-04T11:30:00Z"))
        let zone = try XCTUnwrap(TimeZone(identifier: "Pacific/Kiritimati"))
        var trip = TripInfo.legacyPrague()
        let original = TripCalendar(trip: trip, fallbackTimeZone: zone, now: { now })
        XCTAssertEqual(original.timeZone.identifier, "Europe/Prague")
        XCTAssertEqual(original.today.rawValue, "2026-10-04")
        XCTAssertEqual(original.minute(of: original.currentDate), 13 * 60 + 30)
        trip.timeZoneIdentifier = nil
        let fallback = TripCalendar(trip: trip, fallbackTimeZone: zone, now: { now })
        XCTAssertEqual(fallback.today.rawValue, "2026-10-05")
        XCTAssertEqual(fallback.minute(of: now), 90)
        XCTAssertEqual(DayPlanGenerator.weekday(fallback.today, calendar: fallback), 0)
        XCTAssertNil(TripCalendar(trip: trip).resolvedTimeZone)
    }

    #if DEBUG
    func testIsolatedClockUsesFirstRepeatedMinuteAndSkipsMissingHour() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Europe/Prague"))
        var env = ["ALBUM_TODAY": "2026-10-25", "ALBUM_TAGESLICHT_TIME": "02:30"]
        func fixture() throws -> String {
            let time = try XCTUnwrap(TripCalendar.debugDate(calendar: calendar, environment: env))
            return ISO8601DateFormatter().string(from: time)
        }
        XCTAssertEqual(try fixture(), "2026-10-25T11:00:00Z")
        env["ALBUM_TEST_STORE"] = "slot-clock"
        XCTAssertEqual(try fixture(), "2026-10-25T00:30:00Z")
        env["ALBUM_TODAY"] = "2026-03-29"
        XCTAssertEqual(try fixture(), "2026-03-29T01:00:00Z")
        env["ALBUM_TAGESLICHT_TIME"] = "24:01"
        XCTAssertEqual(try fixture(), "2026-03-29T10:00:00Z")
    }
    #endif

    @MainActor
    func testDayAccommodationAndStopTimesIgnoreGaps() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = AlbumStore(root: root, publishesShareContext: false)
        let day = try XCTUnwrap(TripDay(rawValue: "2026-10-05"))
        let trip = TripInfo.legacyPrague()
        store.data.trip = trip
        store.data.places = [
            Place(title: "Erste", category: "Unterkunft", lat: 50, lng: 14, franked: true, plannedDate: trip.startDate),
            Place(title: "Zweite", category: "Unterkunft", lat: 52, lng: 16, franked: true, plannedDate: day)
        ]
        XCTAssertEqual(store.solarCoordinate(for: day)?.latitude, 52)
        var museum = Place(title: "Museum", category: "Sehenswert", lat: 50, lng: 14)
        museum.openingHours = "Mo 10:30-18:00"
        let view = Place(title: "Blick", category: "Aussicht", lat: 50.01, lng: 14)
        let stops = DayPlanGenerator.timeline([museum, view, Place(title: "Unbekannt"), museum], day: day,
                                              window: .init(start: 600, end: 1320), start: nil,
                                              calendar: TripCalendar(trip: trip))
        XCTAssertEqual(stops[0].arrivalMinute, 630)
        XCTAssertEqual(stops[0].durationMinutes, 60)
        XCTAssertNil(stops[0].walkingMinutes)
        let walk = try XCTUnwrap(stops[1].walkingMinutes)
        XCTAssertGreaterThan(walk, 0)
        XCTAssertEqual(stops[1].arrivalMinute, 690 + walk)
        XCTAssertEqual(stops[1].durationMinutes, 30)
        XCTAssertNil(stops[2].walkingMinutes)
        XCTAssertNil(stops[3].walkingMinutes)
        XCTAssertEqual(stops[3].arrivalMinute, 690 + walk + 30 + 45)
    }
}
