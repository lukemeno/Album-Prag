import XCTest
@testable import Album

final class TripRecapStoryTests: XCTestCase {
    private let first = TripDay(rawValue: "2026-10-04")!
    private let second = TripDay(rawValue: "2026-10-05")!

    private var calendar: TripCalendar {
        var trip = TripInfo()
        trip.startDate = first
        trip.endDate = second
        trip.timeZoneIdentifier = "Europe/Prague"
        return TripCalendar(trip: trip)
    }

    private func place(_ id: String, order: Int, longitude: Double? = nil, day: TripDay? = nil) -> Place {
        Place(id: id, title: id, lat: 50, lng: longitude, franked: true, visited: true,
              plannedDate: day ?? first, dayOrder: order)
    }

    private func photo(_ id: String, at place: String? = nil) -> TripMemoryPhoto {
        TripMemoryPhoto(id: id, placeID: place, authorName: "Anna",
                        createdAt: ISO8601DateFormatter().date(from: "2026-10-04T14:00:00Z")!,
                        width: 10, height: 10, sha256: id, thumbnailSHA256: id)
    }

    private func snapshot(_ places: [Place], _ photos: [TripMemoryPhoto] = []) -> TripRecapSnapshot {
        let recap = AlbumRecap(places: places, photos: photos, calendar: calendar)
        return TripRecapSnapshot(recap: recap, title: "Reise", calendar: calendar)
    }

    func testEmptyAndDeletedItemsProduceNoStory() {
        var deleted = place("Alt", order: 0)
        deleted.deleted = true
        var gone = photo("gone")
        gone.deleted = true
        let result = snapshot([deleted], [gone])
        XCTAssertTrue(result.slides.isEmpty)
        XCTAssertNil(result.highlight)
        XCTAssertNil(result.estimatedMeters)
    }

    func testHighlightsPrioritizeOwnPhotosInStableDayOrder() {
        var a = place("A", order: 0)
        a.image = .bundled(name: "asset")
        let b = place("B", order: 1)
        let c = place("C", order: 0, day: second)
        let photos = [photo("4", at: c.id), photo("3", at: b.id), photo("2", at: b.id)]
        let result = snapshot([c, b, a], photos)
        XCTAssertEqual(result.highlight?.title, b.title)
        XCTAssertEqual(result.highlight?.photo, .memory(photos[2]))
        XCTAssertEqual(result.photos, snapshot([a, b, c], photos.reversed()).photos)
        XCTAssertEqual(result.slides, [.title, .numbers, .highlight, .card])
        XCTAssertEqual(result.photoCount, 3)
        XCTAssertEqual(result.placeCount, 3)
    }

    func testNearbyPhotoUsesSameVisitEvidenceAsGallery() {
        var stop = place("Letná", order: 0, longitude: 14.41)
        stop.visited = false
        var nearby = photo("local")
        nearby.latitude = 50.0001
        nearby.longitude = 14.41
        XCTAssertEqual(snapshot([stop], [nearby]).highlight?.photo, .memory(nearby))
    }

    func testMissingMediaOmitsHighlightWithoutChangingCounts() {
        var stop = place("A", order: 0)
        stop.image = .bundled(name: "asset")
        let recap = AlbumRecap(places: [stop], photos: [photo("p", at: "A")], calendar: calendar)
        let result = TripRecapSnapshot(recap: recap, title: "Reise", calendar: calendar, available: { _ in false })
        XCTAssertEqual(result.slides, [.title, .numbers, .card])
        XCTAssertTrue(result.photos.isEmpty)
        XCTAssertEqual(result.photoCount, 1)
        XCTAssertEqual(snapshot([stop]).highlight?.title, "A")
    }

    func testNoConnectionOverMissingCoordinateOrAcrossDays() {
        let result = snapshot([place("A", order: 0, longitude: 14.4), place("Lücke", order: 1),
                               place("B", order: 2, longitude: 14.43), place("C", order: 0, longitude: 15, day: second)])
        XCTAssertNil(result.estimatedMeters)
        XCTAssertTrue(result.routes.isEmpty)
        XCTAssertEqual(result.slides, [.title, .numbers, .card])
    }

    func testNormalizedDistancesAndConnectionsUseConsecutiveVisits() throws {
        let result = snapshot([place("B", order: 1, longitude: 14.41), place("A", order: 0, longitude: 14.4),
                               place("C", order: 0, longitude: 14.45, day: second),
                               place("D", order: 1, longitude: 14.46, day: second)])
        XCTAssertEqual(result.routes.map(\.id), [first, second])
        XCTAssertEqual(result.routes.map { $0.segments.count }, [1, 1])
        XCTAssertEqual(try XCTUnwrap(result.estimatedMeters), 1434, accuracy: 10)
        XCTAssertEqual(result.slides, [.title, .numbers, .connections, .card])
        let firstPair = try XCTUnwrap(result.routes.first?.segments.first)
        XCTAssertEqual(firstPair.from.x, 0, accuracy: 0.0001)
        XCTAssertEqual(firstPair.from.y, 0.5, accuracy: 0.0001)
        XCTAssertEqual(firstPair.to.x, 1.0 / 6, accuracy: 0.0001)
    }
}
