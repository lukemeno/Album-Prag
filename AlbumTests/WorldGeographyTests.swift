import XCTest
@testable import Album

/// Layout only. Rendering, named models and the existing world snapshots stay in TripWorldTests.
final class WorldGeographyTests: XCTestCase {
    func testEmptyMissingAndInvalidCoordinatesStayEmpty() {
        XCTAssertEqual(WorldGeography.layout([]), .empty)
        let places = [
            place("blank", nil, nil),
            place("nan", .nan, 12),
            place("infinite", 48, .infinity),
            place("lat", 95, 14),
            place("lng", 48, 181),
            place("gone", 50, 14, deleted: true),
        ]
        XCTAssertEqual(WorldGeography.layout(places), .empty)
    }

    func testSinglePointSitsAtTheCenter() {
        let ground = WorldGeography.layout([
            place("only", -33.87, 151.21, planned: "2026-11-02"),
        ])
        XCTAssertEqual(ground.plots.count, 1)
        XCTAssertEqual(ground.route, ["only"])
        XCTAssertEqual(ground.plots[0].x, 0, accuracy: 0.001)
        XCTAssertEqual(ground.plots[0].z, 0, accuracy: 0.001)
    }

    func testDuplicatesSeparateAndTheFirstCopyWins() {
        let stacked = WorldGeography.layout([
            place("a", 48.2, 11.5),
            place("b", 48.2, 11.5),
        ])
        XCTAssertEqual(stacked.plots.map(\.id).sorted(), ["a", "b"])
        let left = stacked.plots[0]
        let right = stacked.plots[1]
        let distance = hypot(left.x - right.x, left.z - right.z)
        XCTAssertGreaterThan(distance, 0.45)
        XCTAssertLessThan(distance, 1.3)

        let sameMeridian = WorldGeography.layout([
            place("westward", 10, 180),
            place("eastward", 10, -180),
        ])
        let ends = sameMeridian.plots
        let seam = hypot(ends[0].x - ends[1].x, ends[0].z - ends[1].z)
        XCTAssertGreaterThan(seam, 0.45)
        XCTAssertLessThan(seam, 1.3)

        let first = WorldGeography.layout([
            place("a", 48, 11, category: "Park"),
            place("a", 49, 12, category: "Shopping"),
        ])
        XCTAssertEqual(first.plots.count, 1)
        XCTAssertEqual(first.plots[0].kind, .garden)
        XCTAssertEqual(first.plots[0].x, 0, accuracy: 0.001)
    }

    func testNorthEastAndAShiftedCopyMatch() {
        func plan(_ longitude: Double) -> WorldGeography {
            WorldGeography.layout([
                place("s", 48.0, longitude),
                place("n", 48.4, longitude),
                place("e", 48.2, longitude + 0.3),
            ])
        }
        let berlin = plan(13.4)
        let shifted = plan(139.7)
        let north = plot(berlin, "n")
        let south = plot(berlin, "s")
        let east = plot(berlin, "e")
        XCTAssertLessThan(north.z, east.z)
        XCTAssertLessThan(east.z, south.z)
        XCTAssertGreaterThan(east.x, north.x)
        XCTAssertEqual(north.x, south.x, accuracy: 0.02)
        for id in ["n", "s", "e"] {
            XCTAssertEqual(plot(berlin, id).x, plot(shifted, id).x, accuracy: 0.001)
            XCTAssertEqual(plot(berlin, id).z, plot(shifted, id).z, accuracy: 0.001)
            XCTAssertTrue(plot(berlin, id).x.isFinite && plot(berlin, id).z.isFinite)
        }
    }

    func testDateLineKeepsNeighborsOnTheShortArc() {
        let ground = WorldGeography.layout([
            place("zero", 0, 0),
            place("west", 0, 179.2),
            place("east", 0, -179.4),
        ])
        let zero = plot(ground, "zero").x
        let west = plot(ground, "west").x
        let east = plot(ground, "east").x
        XCTAssertLessThan(zero, west)
        XCTAssertLessThan(west, east)
        XCTAssertGreaterThan(west - zero, (east - west) * 2)
    }

    func testRouteFollowsThePlanAndCategoriesStayAbstract() {
        let ground = WorldGeography.layout([
            place("late", 41.15, 16.87, category: "Sehenswert", title: "Eiffelturm", planned: "2026-08-03", order: 0),
            place("first", 41.12, 16.85, category: "Essen & Trinken", planned: "2026-08-02", order: 2),
            place("second", 41.13, 16.86, category: "Unterkunft", planned: "2026-08-02", order: 0),
            place("loose", 41.18, 16.90, category: "Café", planned: "2026-08-02"),
            place("idea", 41.14, 16.88, category: "Idee", title: "Sagrada Familia"),
            place("view", 41.16, 16.84, category: "Aussicht"),
            place("shop", 41.11, 16.89, category: "Shopping"),
            place("park", 41.125, 16.855, category: "Park"),
        ])
        XCTAssertEqual(ground.route, ["second", "first", "loose", "late"])
        XCTAssertEqual(plot(ground, "second").kind, .stay)
        XCTAssertEqual(plot(ground, "first").kind, .table)
        XCTAssertEqual(plot(ground, "loose").kind, .table)
        XCTAssertEqual(plot(ground, "late").kind, .mark)
        XCTAssertEqual(plot(ground, "idea").kind, .house)
        XCTAssertEqual(plot(ground, "view").kind, .lookout)
        XCTAssertEqual(plot(ground, "shop").kind, .shop)
        XCTAssertEqual(plot(ground, "park").kind, .garden)
        XCTAssertFalse(ground.route.contains("idea"))
    }

    func testPlanKeepsTheEarliestStopsWhenTheIslandIsFull() {
        let places = (0..<15).map { index in
            place(String(format: "p%02d", index), 35 + Double(index) * 0.01, 139,
                  planned: "2026-09-01", order: index)
        } + [place("seen", 35.2, 139.2, visited: true)]
        let ground = WorldGeography.layout(places)
        XCTAssertEqual(ground.plots.count, 12)
        XCTAssertEqual(ground.route, (0..<12).map { String(format: "p%02d", $0) })
        XCTAssertFalse(ground.plots.contains { $0.id == "seen" || $0.id == "p12" || $0.id == "p14" })
    }

    func testStoredCityPlanLeavesNamedWorldsUntouched() {
        var data = AlbumData()
        data.trip.destination = "Hamburg"
        data.places = [
            place("h", 53.55, 9.99, category: "Unterkunft", planned: "2026-06-02", order: 0),
            place("m", 53.541, 9.984, category: "Sehenswert", title: "Elbphilharmonie", planned: "2026-06-02", order: 1),
        ]
        let city = TripWorld(data: data, keepsake: true)
        XCTAssertEqual(city.landscape, .city)
        XCTAssertNil(city.landscape.model)
        XCTAssertEqual(city.geography.route, ["h", "m"])
        XCTAssertEqual(plot(city.geography, "h").kind, .stay)
        XCTAssertLessThan(plot(city.geography, "h").z, plot(city.geography, "m").z)
        for (name, landscape) in [("Prag", TripWorld.Landscape.prague), ("Lissabon", .lisbon),
                                  ("Paris", .paris), ("Japan", .japan), ("Tirol", .mountain)] {
            data.trip.destination = name
            XCTAssertEqual(TripWorld(data: data, keepsake: true).landscape, landscape)
        }
    }

    private func plot(_ ground: WorldGeography, _ id: String) -> WorldGeography.Plot {
        guard let plot = ground.plots.first(where: { $0.id == id }) else {
            XCTFail("Missing plot \(id)")
            return WorldGeography.Plot(id: id, x: 0, z: 0, kind: .house, planned: false)
        }
        return plot
    }

    private func place(
        _ id: String,
        _ lat: Double?,
        _ lng: Double?,
        category: String = "Idee",
        title: String = "Ort",
        planned: String? = nil,
        order: Int? = nil,
        visited: Bool = false,
        deleted: Bool = false
    ) -> Place {
        Place(
            id: id,
            title: title,
            category: category,
            lat: lat,
            lng: lng,
            deleted: deleted,
            visited: visited,
            plannedDate: planned.flatMap(TripDay.init(rawValue:)),
            dayOrder: order
        )
    }
}
