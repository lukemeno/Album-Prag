import AVFoundation
import UIKit
import XCTest
@testable import Album

@MainActor final class RecapVideoTests: XCTestCase {
    private var roots: [URL] = []

    override func tearDown() async throws {
        for root in roots { try? FileManager.default.removeItem(at: root) }
        roots = []
    }

    @MainActor private final class Recorder {
        var values: [Double] = []
    }

    private let day = TripDay(rawValue: "2026-10-04")!

    private var calendar: TripCalendar {
        var trip = TripInfo()
        trip.startDate = day
        trip.endDate = TripDay(rawValue: "2026-10-05")!
        trip.timeZoneIdentifier = "Europe/Prague"
        return TripCalendar(trip: trip)
    }

    private var taken: Date { ISO8601DateFormatter().date(from: "2026-10-04T12:00:00Z")! }

    private func makeRoot() throws -> URL {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("RecapVideo-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        roots.append(root)
        return root
    }

    /// Künstliches Foto, abwechselnd hoch und quer, mit dem echten Speicherweg der App.
    private func savePhoto(_ index: Int, root: URL, placeID: String? = nil) throws -> TripMemoryPhoto {
        let size = index.isMultiple(of: 2) ? CGSize(width: 600, height: 900) : CGSize(width: 900, height: 600)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let data = UIGraphicsImageRenderer(size: size, format: format).jpegData(withCompressionQuality: 0.8) { context in
            [UIColor.systemRed, .systemGreen, .systemBlue][index % 3].setFill()
            context.fill(CGRect(origin: .zero, size: size))
        }
        var photo = try TripMemoryStorage.save(data, root: root, id: "photo-\(index)", placeID: placeID, authorName: "Anna")
        photo.takenAt = taken.addingTimeInterval(Double(index) * 60)
        return photo
    }

    private func plan(count: Int, root: URL, places: [Place] = []) throws -> RecapVideoPlan? {
        let photos = try (0..<count).map { try savePhoto($0, root: root, placeID: $0 == 0 ? places.first?.id : nil) }
        let sources = RecapVideoPlan.usable(photos, calendar: calendar, root: root)
        return RecapVideoPlan(destination: "Prag, Tschechien", sources: sources, places: places, calendar: calendar)
    }

    func testFewerThanThreePhotosGiveNoPlan() throws {
        let root = try makeRoot()
        XCTAssertNil(try plan(count: 2, root: root))
        XCTAssertNotNil(try plan(count: 3, root: root))
    }

    func testDeletedAndMissingPhotosDoNotCount() throws {
        let root = try makeRoot()
        var photos = try (0..<4).map { try savePhoto($0, root: root) }
        photos[0].deleted = true
        TripMemoryStorage.remove(photos[1], root: root)
        XCTAssertEqual(RecapVideoPlan.usable(photos, calendar: calendar, root: root).map(\.photo.id), ["photo-2", "photo-3"])
    }

    func testManyPhotosAreSpreadAcrossTheTrip() throws {
        let root = try makeRoot()
        let result = try XCTUnwrap(plan(count: 20, root: root))
        XCTAssertEqual(result.shots.count, RecapVideoPlan.maximumPhotos)
        XCTAssertEqual(result.shots.first?.imageURL.lastPathComponent, "photo-0.jpg")
        XCTAssertEqual(result.shots.last?.imageURL.lastPathComponent, "photo-19.jpg")
        XCTAssertEqual(result.city, "Prag")
    }

    func testOnlyPlaceNamesAndNeverAccommodation() throws {
        let cafe = Place(id: "cafe", title: "Café Savoy", category: "Essen & Trinken", lat: 50.08, lng: 14.41,
                         franked: true, plannedDate: day)
        let hotel = Place(id: "hotel", title: "Hotel Josef", category: "Unterkunft", lat: 50.09, lng: 14.42,
                          franked: true, plannedDate: day)
        func photo(_ placeID: String?, latitude: Double? = nil, longitude: Double? = nil) -> TripMemoryPhoto {
            TripMemoryPhoto(placeID: placeID, authorName: "Anna", takenAt: taken, latitude: latitude, longitude: longitude,
                            width: 10, height: 10, sha256: "a", thumbnailSHA256: "a")
        }
        func name(_ photo: TripMemoryPhoto) -> String? {
            RecapVideoPlan.placeName(for: photo, places: [cafe, hotel], calendar: calendar)
        }
        XCTAssertEqual(name(photo("cafe")), "Café Savoy")
        XCTAssertEqual(name(photo(nil, latitude: 50.0801, longitude: 14.41)), "Café Savoy")
        XCTAssertNil(name(photo("hotel")))
        XCTAssertNil(name(photo(nil, latitude: 50.09, longitude: 14.42)))
        XCTAssertNil(name(photo(nil)))
    }

    func testZoomStandsStillWithReducedMotion() {
        XCTAssertEqual(RecapVideoRenderer.zoomScale(0, zoom: true), 1)
        XCTAssertGreaterThan(RecapVideoRenderer.zoomScale(1, zoom: true), 1)
        XCTAssertEqual(RecapVideoRenderer.zoomScale(1, zoom: false), 1)
    }

    func testRendersPortraitVideoOfFifteenSeconds() async throws {
        let root = try makeRoot()
        let cafe = Place(id: "cafe", title: "Café Savoy", franked: true)
        let video = try XCTUnwrap(plan(count: 3, root: root, places: [cafe]))
        let url = root.appendingPathComponent("video.mp4")
        let progress = Recorder()

        try await RecapVideoRenderer.render(video, to: url, zoom: true) { progress.values.append($0) }

        XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))
        let asset = AVURLAsset(url: url)
        let duration = try await asset.load(.duration)
        XCTAssertEqual(duration.seconds, 15, accuracy: 0.1)
        let tracks = try await asset.loadTracks(withMediaType: .video)
        let track = try XCTUnwrap(tracks.first)
        let size = try await track.load(.naturalSize)
        XCTAssertEqual(size, CGSize(width: 1080, height: 1920))
        let audio = try await asset.loadTracks(withMediaType: .audio)
        XCTAssertTrue(audio.isEmpty)
        XCTAssertEqual(progress.values.last, 1)
        XCTAssertEqual(progress.values, progress.values.sorted())
    }

    func testCancellingLeavesNoFile() async throws {
        let root = try makeRoot()
        let video = try XCTUnwrap(plan(count: 3, root: root))
        let url = root.appendingPathComponent("cancelled.mp4")
        // Bricht mitten im Schreiben ab, so wie der Knopf „Abbrechen“.
        let work = Task {
            try await RecapVideoRenderer.render(video, to: url, zoom: false) { value in
                if value > 0.2 { withUnsafeCurrentTask { $0?.cancel() } }
            }
        }
        do {
            try await work.value
            XCTFail("Abbruch erwartet")
        } catch is CancellationError {}
        XCTAssertFalse(FileManager.default.fileExists(atPath: url.path))
    }
}
