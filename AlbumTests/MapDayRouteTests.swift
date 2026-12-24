import CoreLocation
import XCTest
@testable import Album

final class MapDayRouteTests: XCTestCase {
    let day = TripInfo.legacyPragueStart

    private func place(_ id: String, _ longitude: Double?) -> Place {
        Place(id: id, title: id, lat: 50, lng: longitude, franked: true, plannedDate: day)
    }

    func testMissingCoordinatesKeepCardAndBreakRoute() throws {
        let stops = [place("a", 14), place("b", 14.01), place("c", nil), place("d", 14.5), place("e", 14.51)]
        let route = MapDayRoute(day: day, ordered: stops)
        XCTAssertEqual(route.places.map(\.id), ["a", "b", "c", "d", "e"])
        XCTAssertEqual(route.lines.map { $0.coordinates.map(\.longitude) }, [[14, 14.01], [14.5, 14.51]])
        let meters = try XCTUnwrap(route.distance)
        XCTAssertTrue((1300...1500).contains(meters))
        XCTAssertEqual(route.estimatedMinutes, DayPlanGenerator.walkingMinutes(meters))
        let frames = route.frames()
        XCTAssertEqual(frames.count, 12)
        XCTAssertEqual(frames[5].count, 1)
        XCTAssertEqual(frames[11].count, 2)
        XCTAssertEqual(frames[11].last?.coordinates.last?.longitude, 14.51)
    }

    func testFilterDoesNotInventConnectionOrEstimate() {
        let stops = [place("a", 14), place("b", 14.01), place("c", 14.02)]
        let route = MapDayRoute(day: day, ordered: stops) { $0.id != "b" }
        XCTAssertEqual(route.places.map(\.id), ["a", "c"])
        XCTAssertNil(route.distance)
        XCTAssertNil(route.estimatedMinutes)
        XCTAssertTrue(route.lines.isEmpty)
        XCTAssertTrue(route.frames().isEmpty)
    }

    func testIntermediatePointsTakeShortPathAcrossDateLine() throws {
        let route = MapDayRoute(day: day, ordered: [place("a", 179.85), place("b", -179.9)])
        let frames = route.frames()
        XCTAssertEqual(frames.count, 12)
        for frame in frames {
            let last = try XCTUnwrap(frame.first?.coordinates.last)
            XCTAssertTrue(CLLocationCoordinate2DIsValid(last))
            XCTAssertGreaterThan(abs(last.longitude), 179)
        }
    }

    func testLongRouteKeepsBoundedProgressAndOriginalOrder() {
        let stops = (0..<75).map { place(String($0), 14 + Double($0) / 100) }
        let frames = MapDayRoute(day: day, ordered: stops).frames()
        XCTAssertEqual(frames.count, 12)
        XCTAssertEqual(frames.last?.first?.coordinates.map(\.longitude), stops.compactMap(\.lng))
        let counts = frames.compactMap { $0.first?.coordinates.count }
        XCTAssertEqual(counts, counts.sorted())
    }
}
