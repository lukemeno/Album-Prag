import XCTest
@testable import Album

@MainActor
final class LibraryCoverTests: XCTestCase {
    func testPosterRecognizesDestinationsAndKeepsOtherCitiesDistinct() {
        for name in ["Prag", "Praha, Česko", "PRAGUE", "Wochenende in Prag"] {
            XCTAssertEqual(AtlasPrint.forDestination(name), .prague, name)
        }
        for name in ["Amalfiküste", "Amalfi Coast", "Costiera Amalfitana", "Amalfi, Italien"] {
            XCTAssertEqual(AtlasPrint.forDestination(name), .coast, name)
        }
        for name in ["", "Lissabon", "Pragelato", "New Pragueville"] {
            XCTAssertNil(AtlasPrint.forDestination(name), name)
        }
    }

    func testScannedCoverUsesFrankedLocalPhotoAndIsRemovedWithTrip() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("LibraryCover-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let id = UUID()
        let trip = root.appendingPathComponent("Trips", isDirectory: true)
            .appendingPathComponent(id.uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: trip.appendingPathComponent("images", isDirectory: true), withIntermediateDirectories: true)
        let image = UploadedPlaceImage(id: "cover", storagePath: nil, pixelWidth: 1, pixelHeight: 1)
        var data = AlbumData()
        data.places = [Place(id: "cover-place", title: "Museum", image: .uploaded(image), franked: true)]
        try JSONEncoder().encode(data).write(to: trip.appendingPathComponent("album.json"), options: .atomic)
        try Data([0xFF, 0xD8, 0xFF, 0xD9]).write(to: PlaceImageStorage.localURL(for: image, root: trip))

        let library = TripLibrary(root: root, legacyRoot: root.appendingPathComponent("Legacy"),
                                  shareInbox: ShareInbox(root: root.appendingPathComponent("Share")),
                                  storeFactory: { _, _, _ in fatalError("overview must not construct AlbumStore") })
        let entry = try XCTUnwrap(library.entries.first(where: { $0.id == id }))
        let cover = try XCTUnwrap(library.cover(for: entry))
        XCTAssertEqual(cover.asset, .uploaded(image))
        XCTAssertEqual(cover.root.standardizedFileURL, trip.standardizedFileURL)

        XCTAssertTrue(library.removeTripFromDevice(id))
        XCTAssertNil(library.cover(for: entry))
    }
}
