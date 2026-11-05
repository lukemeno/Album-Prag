import Foundation
import UIKit
import XCTest
@testable import Album

/// Einträge von Mitreisenden sind fremde Eingaben: Sie dürfen keine lokalen Dateien erreichen und
/// keine Adressen im Gerät oder Heimnetz aufrufen. Nur temporäre Ordner, kein Netz.
@MainActor
final class ImagePathSafetyTests: XCTestCase {
    private var sandbox: URL!
    private var root: URL!

    override func setUpWithError() throws {
        try super.setUpWithError()
        sandbox = FileManager.default.temporaryDirectory.appendingPathComponent("image-path-safety-\(UUID().uuidString)")
        root = sandbox.appendingPathComponent("trip", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: sandbox)
        try super.tearDownWithError()
    }

    // MARK: - Hochgeladene Ortsbilder

    func testUploadedImageIDCannotWriteOutsideImagesFolder() async throws {
        let tripID = UUID()
        let outside = sandbox.appendingPathComponent("outside.jpg")
        for id in ["x/../../../outside", "..\\..\\..\\outside", "x/\u{0}/../../../outside"] {
            let image = UploadedPlaceImage(id: id, storagePath: "\(tripID.uuidString)/p/x.jpg", pixelWidth: 10, pixelHeight: 10)
            let place = Place(id: "p", title: "QA", image: .uploaded(image), updatedAt: Date(timeIntervalSince1970: 1_000))
            let sync = SupabaseSync(storageDownloadTransport: Probe(bytes: jpeg()))
            _ = try await sync.reconcilePlaceForTesting(local: nil, remote: place, tripID: tripID, root: root)
            XCTAssertFalse(FileManager.default.fileExists(atPath: outside.path), id)
            XCTAssertEqual(PlaceImageStorage.localURL(for: image, root: root).standardizedFileURL.deletingLastPathComponent().path,
                           root.appendingPathComponent("images").standardizedFileURL.path, id)
        }
    }

    func testUploadedImageIDCannotReadOrDeleteOutsideImagesFolder() throws {
        let outside = sandbox.appendingPathComponent("outside.jpg")
        try jpeg().write(to: outside)
        try FileManager.default.createDirectory(at: root.appendingPathComponent("images/place-image-x"), withIntermediateDirectories: true)
        let image = UploadedPlaceImage(id: "x/../../../outside", storagePath: nil, pixelWidth: 10, pixelHeight: 10)
        XCTAssertNil(try? Data(contentsOf: PlaceImageStorage.localURL(for: image, root: root)))
        PlaceImageStorage.remove(image, root: root)
        XCTAssertTrue(FileManager.default.fileExists(atPath: outside.path))
    }

    func testOrdinaryImageIDsKeepTheirFilenameSoExistingPhotosStayFindable() {
        for id in [UUID().uuidString, "image-1", "map-letna.1", "müller_foto"] {
            XCTAssertEqual(UploadedPlaceImage(id: id, storagePath: nil, pixelWidth: 1, pixelHeight: 1).filename, "place-image-\(id).jpg")
        }
    }

    // MARK: - Dokumente

    func testUnsafeDocumentFilenamesAreIgnoredWithoutTouchingFiles() async throws {
        let store = AlbumStore(root: root)
        let album = root.appendingPathComponent("album.json")
        let original = try Data(contentsOf: album)
        for filename in ["album.json", "../outside.pdf", "sub/x.pdf", "..\\x.pdf", ".pdf", ".hidden.pdf", "x\u{0}.pdf", "..", ""] {
            let probe = Probe(bytes: pdf())
            let sync = SupabaseSync(storageDownloadTransport: probe)
            let remote = TravelDocument(id: "d", name: "QA", filename: filename, extractedText: "", updatedAt: Date(timeIntervalSince1970: 1_000))
            try await sync.reconcileDocumentForTesting(store: store, remote: remote, storagePath: "trip-files/d.pdf")
            XCTAssertEqual(probe.downloads, 0, filename)
            XCTAssertTrue(store.data.documents.isEmpty, filename)
            XCTAssertEqual(try Data(contentsOf: album), original, filename)
        }
        XCTAssertFalse(FileManager.default.fileExists(atPath: sandbox.appendingPathComponent("outside.pdf").path))
    }

    func testOrdinaryDocumentFilenameStillSyncs() async throws {
        let store = AlbumStore(root: root)
        let id = UUID().uuidString
        let remote = TravelDocument(id: id, name: "Ticket", filename: "\(id).pdf", extractedText: "", updatedAt: Date(timeIntervalSince1970: 1_000))
        let sync = SupabaseSync(storageDownloadTransport: Probe(bytes: pdf()))
        try await sync.reconcileDocumentForTesting(store: store, remote: remote, storagePath: "trip-files/d.pdf")
        XCTAssertEqual(store.data.documents.first?.filename, "\(id).pdf")
        XCTAssertTrue(FileManager.default.fileExists(atPath: root.appendingPathComponent("\(id).pdf").path))
    }

    // MARK: - Geteilte Reisefotos

    func testTripPhotoRowWithForeignFilenameCannotDeleteOrWriteFiles() async throws {
        let store = AlbumStore(root: root)
        let album = root.appendingPathComponent("album.json")
        XCTAssertTrue(FileManager.default.fileExists(atPath: album.path))
        let tripID = UUID()
        let owner = UUID(), id = UUID()
        let probe = Probe(bytes: jpeg())
        let sync = SupabaseSync(storageDownloadTransport: probe)

        let deleted = try photoRow(id: id, tripID: tripID, owner: owner, filename: "../album.json", deleted: true, storagePath: nil)
        try await sync.reconcileTripPhotoForTesting(rowJSON: deleted, store: store, tripID: tripID)
        XCTAssertTrue(FileManager.default.fileExists(atPath: album.path))
        XCTAssertTrue(store.data.tripMemories.isEmpty)

        let path = "\(tripID.uuidString.lowercased())/\(owner.uuidString.lowercased())/../../outside.jpg"
        let written = try photoRow(id: id, tripID: tripID, owner: owner, filename: "../../outside.jpg", deleted: false, storagePath: path)
        try await sync.reconcileTripPhotoForTesting(rowJSON: written, store: store, tripID: tripID)
        XCTAssertEqual(probe.downloads, 0)
        XCTAssertFalse(FileManager.default.fileExists(atPath: sandbox.appendingPathComponent("outside.jpg").path))
    }

    func testOrdinaryTripPhotoRowStillSyncs() async throws {
        let store = AlbumStore(root: root)
        let tripID = UUID(), owner = UUID(), id = UUID()
        let filename = "\(id.uuidString.lowercased()).jpg"
        let path = "\(tripID.uuidString.lowercased())/\(owner.uuidString.lowercased())/\(filename)"
        let row = try photoRow(id: id, tripID: tripID, owner: owner, filename: filename, deleted: false, storagePath: path)
        let sync = SupabaseSync(storageDownloadTransport: Probe(bytes: jpeg()))
        try await sync.reconcileTripPhotoForTesting(rowJSON: row, store: store, tripID: tripID)
        XCTAssertEqual(store.data.tripMemories.first?.filename, filename)
    }

    // MARK: - Bildadressen

    func testImageAddressesThatMustKeepLoading() throws {
        for raw in [
            "https://upload.wikimedia.org/wikipedia/commons/thumb/a/ab/Letna.jpg/1600px-Letna.jpg",
            "https://media-cdn.tripadvisor.com/media/photo-o/1a/2b/hotel.jpg",
            "https://dynamic-media-cdn.tripadvisor.com/media/photo-o/1a/2b/hotel.jpg?w=1200",
            "https://hotel.example/hero.jpg",
            "https://hotel.example:8443/hero.jpg",
            "https://cdn.sanity.io/images/abc/production/x.jpg?w=1600",
            "https://scontent.cdninstagram.com/v/x.jpg",
            "https://www.instagram.com/p/abc/media/?size=l",
            "https://p16-sign.tiktokcdn.com/x.jpeg",
            "https://lh3.googleusercontent.com/x",
            "https://HOTEL.Example/Hero.JPG"
        ] {
            XCTAssertNotNil(SyncedImageAddress.imageURL(raw), raw)
        }
    }

    func testImageAddressesThatMustNotLoad() {
        for raw in Self.localOrForeignAddresses + ["http://hotel.example/x.jpg"] {
            XCTAssertNil(SyncedImageAddress.imageURL(raw), raw)
        }
        XCTAssertNil(SyncedImageAddress.imageURL(nil))
    }

    func testPreviewPagesAllowOrdinarySitesOnly() {
        for raw in ["https://hotel.example/", "http://hotel.example/", "https://www.instagram.com/p/abc", "https://www.tiktok.com/@trip/video/1"] {
            XCTAssertNotNil(SyncedImageAddress.pageURL(raw), raw)
        }
        for raw in Self.localOrForeignAddresses + ["http://192.168.1.1/admin", "http://localhost:8080/"] {
            XCTAssertNil(SyncedImageAddress.pageURL(raw), raw)
        }
    }

    func testLocalFilesLoadOnlyForTheIsolatedTestStore() {
        let fixture = root.appendingPathComponent("qa-photo.png").absoluteString
        XCTAssertNil(SyncedImageAddress.imageURL(fixture))
        XCTAssertNil(SyncedImageAddress.imageURL(fixture, allowsLocalFiles: false))
        XCTAssertEqual(SyncedImageAddress.imageURL(fixture, allowsLocalFiles: true)?.isFileURL, true)
        // Auch dann bleiben andere fremde Adressen gesperrt.
        XCTAssertNil(SyncedImageAddress.imageURL("https://localhost/x.jpg", allowsLocalFiles: true))
    }

    func testAssetsExposeOnlySafeAddresses() {
        let wiki = PlaceImageAsset.external(ExternalPlaceImage(
            imageURL: "https://upload.wikimedia.org/wikipedia/commons/thumb/a/ab/Letna.jpg/1600px-Letna.jpg",
            sourceURL: "https://commons.wikimedia.org/", credit: "x", provider: .wikimedia))
        XCTAssertTrue(wiki.displayImageURL(width: 500)?.absoluteString.contains("/500px-") == true)

        let file = PlaceImageAsset.external(ExternalPlaceImage(imageURL: "file:///etc/hosts", sourceURL: "file:///etc/hosts", credit: "x", provider: .wikimedia))
        XCTAssertNil(file.displayImageURL())
        XCTAssertNil(file.displayImageURL(width: 500))

        XCTAssertNil(PlaceImageAsset.linkPreview(pageURL: "file:///etc/hosts", thumbnailURL: nil, credit: nil).previewPageURL)
        XCTAssertNil(PlaceImageAsset.linkPreview(pageURL: "http://192.168.1.1/", thumbnailURL: nil, credit: nil).previewPageURL)
        let page = PlaceImageAsset.linkPreview(pageURL: "https://www.instagram.com/p/abc", thumbnailURL: "file:///etc/hosts", credit: nil)
        XCTAssertNil(page.displayImageURL())
        XCTAssertNotNil(page.previewPageURL)
    }

    func testDecodingKeepsForeignValuesButTheyStayUnusable() throws {
        let encoded = Data(#"{"external":{"_0":{"imageURL":"file:///etc/hosts","sourceURL":"https://x.example","credit":"x","provider":"wikimedia"}}}"#.utf8)
        let asset = try JSONDecoder().decode(PlaceImageAsset.self, from: encoded)
        XCTAssertEqual(asset.remoteURL, "file:///etc/hosts", "Der Abgleich ändert fremde Daten nicht")
        XCTAssertNil(asset.displayImageURL())
    }

    private static let localOrForeignAddresses = [
        "file:///etc/hosts", "FILE:///etc/hosts", "file:/etc/hosts", "fIlE://localhost/etc/hosts",
        "data:image/png;base64,AAAA", "ftp://hotel.example/x.jpg", "album://x", "javascript:alert(1)",
        "", " ", "keine adresse", "https://", "https:///x", "//hotel.example/x.jpg",
        "https://user:pw@hotel.example/x.jpg", "https://user@hotel.example/x.jpg",
        "https://localhost/x", "https://LOCALHOST./x", "https://foo.local/x", "https://foo.localhost/x",
        "https://127.0.0.1/x", "https://127.1/x", "https://2130706433/x", "https://0x7f000001/x", "https://0x7f.0.0.1/x",
        "https://192.168.1.1/x", "https://10.0.0.1/x", "https://172.16.0.1/x", "https://169.254.169.254/x", "https://8.8.8.8/x",
        "https://[::1]/x", "https://[::ffff:127.0.0.1]/x", "https://%6Cocalhost/x", "https://１２７.０.０.１/x", "https://ｌｏｃａｌｈｏｓｔ/x"
    ]

    private func photoRow(id: UUID, tripID: UUID, owner: UUID, filename: String, deleted: Bool, storagePath: String?) throws -> Data {
        let digest = TripMemoryStorage.digest(jpeg())
        let row: [String: Any] = [
            "id": id.uuidString.lowercased(), "trip_id": tripID.uuidString.lowercased(), "kind": "photo",
            "owner_id": owner.uuidString.lowercased(), "version": 1, "mutation_token": UUID().uuidString.lowercased(),
            "deleted": deleted, "storage_path": storagePath ?? NSNull(),
            "payload": [
                "id": id.uuidString.lowercased(), "caption": "", "authorID": owner.uuidString.lowercased(), "authorName": "QA",
                "createdAt": 1_000.0, "width": 10, "height": 10, "filename": filename,
                "thumbnailFilename": "\(id.uuidString.lowercased())-thumb.jpg", "sha256": digest, "thumbnailSHA256": digest
            ] as [String: Any]
        ]
        return try JSONSerialization.data(withJSONObject: row)
    }

    private func jpeg() -> Data {
        // Fest kodiert, damit jeder Aufruf dieselben Bytes und damit denselben Hash liefert.
        Self.fixedJPEG
    }

    private static let fixedJPEG: Data = UIGraphicsImageRenderer(size: CGSize(width: 10, height: 10)).image { _ in
        UIColor.systemBlue.setFill()
        UIBezierPath(rect: CGRect(x: 0, y: 0, width: 10, height: 10)).fill()
    }.jpegData(compressionQuality: 0.9)!

    private func pdf() -> Data {
        UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 100, height: 100)).pdfData { context in
            context.beginPage()
            NSString(string: "QA").draw(at: CGPoint(x: 10, y: 10), withAttributes: [.font: UIFont.systemFont(ofSize: 12)])
        }
    }
}

@MainActor
private final class Probe: SupabaseStorageDownloadTransport {
    let bytes: Data
    var downloads = 0
    init(bytes: Data) { self.bytes = bytes }
    func download(bucket: String, path: String) async throws -> Data { downloads += 1; return bytes }
}
