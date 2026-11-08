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
            "https://HOTEL.Example/Hero.JPG",
            // Heißen nur ähnlich wie Heimnetz-Namen.
            "https://foo.box/x.jpg", "https://home.de/x.jpg", "https://local.de/x.jpg", "https://lan.de/x.jpg", "https://fritz.boxen.de/x.jpg", "https://nofritz.box/x.jpg", "https://fritz.box.de/x.jpg",
            "https://münchen.de/x.jpg", "https://xn--e1afmkfd.xn--p1ai/x.jpg"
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
        "https://[::1]/x", "https://[::ffff:127.0.0.1]/x", "https://%6Cocalhost/x", "https://１２７.０.０.１/x", "https://ｌｏｃａｌｈｏｓｔ/x",
        "https://nas/x", "https://nas./x", "https://NAS/x",
        "https://router.lan/x", "https://x.home/x", "https://x.internal/x", "https://x.intranet/x", "https://x.corp/x",
        "https://x.localdomain/x", "https://x.home.arpa/x", "https://fritz.box/x", "https://FRITZ.BOX./x", "https://speedport.ip/x",
        "https://nas.fritz.box/x", "https://www.fritz.box/x", "https://x.ip/x", "https://a.b.FRITZ.box./x", "https://fritz.nas/x", "https://x.fritz.nas/x", "https://router.speedport.ip/x", "https://ⓕritz.nas/x",
        "https://router。lan/x", "https://127.0.0.①/x", "https://router.ⓛan/x", "https://ⓕritz.box/x"
    ]

    // MARK: - Abgerufene Seiten

    func testLinksFromSyncedEntriesCannotReachTheHomeNetwork() {
        for raw in ["http://nas/", "http://192.168.1.1/admin", "http://router.lan/", "https://fritz.box", "http://localhost:8080/",
                    "router.lan/admin", "fritz.box", "Schau mal http://nas/", "album://join/abc", "file:///etc/hosts"] {
            XCTAssertNil(LinkValidation.url(raw), raw)
            XCTAssertNil(CollectionURL.canonicalize(raw), raw)
        }
        for raw in ["http://alchemiae.cz/cs", "https://www.google.com/maps/search/?api=1&query=Cafe", "prague.eu/x", "https://foo.box/"] {
            XCTAssertNotNil(LinkValidation.url(raw), raw)
        }
    }

    func testPlaceWebsitePreviewSkipsHomeNetworkHosts() {
        for raw in ["https://nas/", "https://router.lan/", "https://fritz.box/", "https://2130706433/", "https://0x7f.1/", "https://192.168.1.1/"] {
            XCTAssertNil(PlaceImageService.normalizedSourcePreviewURL(raw), raw)
        }
        XCTAssertNotNil(PlaceImageService.normalizedSourcePreviewURL("https://pastafresca.ambi.cz/"))
    }

    func testCollectionRefreshDoesNotFetchForeignHomeNetworkAddress() async throws {
        let store = AlbumStore(root: root)
        for (id, url, canonical) in [("post-a", "http://nas/", "http://nas/"), ("post-b", "http://192.168.1.1/", nil), ("post-c", nil, "https://router.lan/")] as [(String, String?, String?)] {
            store.data.collectionEntries.append(.post(id: id, authorID: "fremd", authorName: "Fremd", text: nil, url: url, canonicalURL: canonical, displayTitle: nil, caption: nil))
            store.data.collectionSync[id] = CollectionSyncMetadata(serverVersion: 1, mutationToken: "t")
            var fetched = false
            await store.refreshCollectionMetadata(for: id, force: true) { _ in
                fetched = true
                return OEmbedService.Preview(title: "Router-Titel")
            }
            XCTAssertFalse(fetched, id)
            XCTAssertNil(store.data.collectionEntries.first { $0.id == id }?.displayTitle, id)
        }
    }

    func testPreviewDoesNotFollowRedirectIntoTheHomeNetwork() async throws {
        RedirectStub.reset(routes: ["https://start.redirect-stub.example/": "http://router.lan/admin"])
        URLProtocol.registerClass(RedirectStub.self)
        defer { URLProtocol.unregisterClass(RedirectStub.self) }

        do {
            let preview = try await OEmbedService.preview(URL(string: "https://start.redirect-stub.example/")!)
            XCTFail("Vorschau aus dem Heimnetz: \(preview.title)")
        } catch {}
        XCTAssertEqual(RedirectStub.requestedHosts, ["start.redirect-stub.example"])
    }

    func testPreviewStillFollowsPublicRedirects() async throws {
        RedirectStub.reset(routes: ["https://start.redirect-stub.example/": "https://ziel.redirect-stub.example/"])
        URLProtocol.registerClass(RedirectStub.self)
        defer { URLProtocol.unregisterClass(RedirectStub.self) }

        let preview = try await OEmbedService.preview(URL(string: "https://start.redirect-stub.example/")!)
        XCTAssertEqual(preview.title, "Stub-Titel")
        XCTAssertEqual(RedirectStub.requestedHosts, ["start.redirect-stub.example", "ziel.redirect-stub.example"])
    }

    // Die Bildanzeige lädt fremde Bildadressen. Sie darf keiner Weiterleitung ins Heimnetz folgen,
    // muss harmlose Weiterleitungen aber weiter befolgen und Fehlerantworten nicht als Bild zeigen.
    func testRemoteImageDoesNotFollowRedirectIntoHomeNetwork() async {
        RedirectStub.reset(routes: ["https://bild.redirect-stub.example/a.jpg": "https://router.lan/a.jpg"])
        URLProtocol.registerClass(RedirectStub.self)
        defer { URLProtocol.unregisterClass(RedirectStub.self) }

        let image = try? await RemoteImageLoader.load(URL(string: "https://bild.redirect-stub.example/a.jpg")!)
        XCTAssertNil(image, "Die Antwort der gestoppten Weiterleitung ist kein Bild")
        XCTAssertEqual(RedirectStub.requestedHosts, ["bild.redirect-stub.example"])
    }

    func testRemoteImageFollowsPublicRedirect() async throws {
        RedirectStub.reset(routes: ["https://bild.redirect-stub.example/a.jpg": "https://ziel.redirect-stub.example/a.jpg"])
        URLProtocol.registerClass(RedirectStub.self)
        defer { URLProtocol.unregisterClass(RedirectStub.self) }

        let image = try await RemoteImageLoader.load(URL(string: "https://bild.redirect-stub.example/a.jpg")!)
        XCTAssertNotNil(image.cgImage)
        XCTAssertEqual(RedirectStub.requestedHosts, ["bild.redirect-stub.example", "ziel.redirect-stub.example"])
    }

    func testRemoteImageRejectsErrorsAndNonImages() async {
        RedirectStub.reset(routes: [:])
        URLProtocol.registerClass(RedirectStub.self)
        defer { URLProtocol.unregisterClass(RedirectStub.self) }

        for raw in ["https://bild.redirect-stub.example/fehlt.jpg", "https://bild.redirect-stub.example/seite"] {
            let image = try? await RemoteImageLoader.load(URL(string: raw)!)
            XCTAssertNil(image, raw)
        }
    }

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

/// Beantwortet Abrufe ohne Netz und merkt sich, welche Hosts angefragt wurden.
private final class RedirectStub: URLProtocol {
    private static let lock = NSLock()
    private static var routes: [String: String] = [:]
    private static var hosts: [String] = []

    static func reset(routes newRoutes: [String: String]) {
        lock.withLock { routes = newRoutes; hosts = [] }
    }

    static var requestedHosts: [String] { lock.withLock { hosts } }

    override class func canInit(with request: URLRequest) -> Bool {
        request.url?.host?.contains("redirect-stub") == true || request.url?.host == "router.lan"
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        let url = request.url!
        let target = Self.lock.withLock { () -> String? in
            Self.hosts.append(url.host ?? "")
            return Self.routes[url.absoluteString]
        }
        if let target {
            let response = HTTPURLResponse(url: url, statusCode: 302, httpVersion: nil, headerFields: ["Location": target])!
            client?.urlProtocol(self, wasRedirectedTo: URLRequest(url: URL(string: target)!), redirectResponse: response)
            client?.urlProtocolDidFinishLoading(self)
            return
        }
        let isImage = url.path.hasSuffix(".jpg")
        let status = url.path.contains("fehlt") ? 404 : 200
        let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: nil,
                                       headerFields: ["Content-Type": isImage ? "image/jpeg" : "text/html"])!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: isImage ? Self.jpeg : Data("<html><title>Stub-Titel</title></html>".utf8))
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}

    private static let jpeg = UIGraphicsImageRenderer(size: CGSize(width: 10, height: 10)).image { _ in
        UIColor.systemRed.setFill()
        UIBezierPath(rect: CGRect(x: 0, y: 0, width: 10, height: 10)).fill()
    }.jpegData(compressionQuality: 0.9)!
}
