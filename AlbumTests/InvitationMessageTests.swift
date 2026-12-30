import XCTest
@testable import Album

final class InvitationMessageTests: XCTestCase {
    private let token = String(repeating: "aB3-_", count: 9)
    private let web = URL(string: "https://album.example")
    private let greeting = InvitationLink.Greeting(sender: "Luke & Mia", destination: "Köln + Bonn")

    // MARK: Link

    func testAppLinkCarriesGreetingAndStaysReadableForOlderVersions() throws {
        let link = try XCTUnwrap(InvitationLink.share(token: token, greeting: greeting, base: nil))
        XCTAssertEqual(link.scheme, "album")
        XCTAssertEqual(link.pathComponents.dropFirst().first, token)
        XCTAssertEqual(InvitationLink.token(from: link, base: nil), token)
        XCTAssertEqual(InvitationLink.greeting(from: link, base: nil), greeting)
    }

    func testWebLinkKeepsTokenAndNamesOutOfTheRequest() throws {
        let link = try XCTUnwrap(InvitationLink.share(token: token, greeting: greeting, base: web))
        XCTAssertEqual(link.host, "album.example")
        XCTAssertEqual(link.path, "/join")
        // Nur der Anker enthält Geheimes, und den schickt kein Browser an den Server.
        XCTAssertNil(link.query)
        XCTAssertEqual(link.absoluteString.components(separatedBy: "#").first, "https://album.example/join")
        XCTAssertEqual(InvitationLink.token(from: link, base: web), token)
        XCTAssertEqual(InvitationLink.greeting(from: link, base: web), greeting)
    }

    /// GitHub Pages legt die Seiten in einen Ordner mit dem Namen des Repos.
    func testWebAddressMayContainAFolder() throws {
        let folder = try XCTUnwrap(AlbumWeb.base(from: "https://konto.example/Album-Prag"))
        let link = try XCTUnwrap(InvitationLink.share(token: token, greeting: greeting, base: folder))
        XCTAssertEqual(link.absoluteString.components(separatedBy: "#").first, "https://konto.example/Album-Prag/join")
        XCTAssertEqual(InvitationLink.token(from: link, base: folder), token)
        XCTAssertEqual(AlbumWeb.page("hilfe", fragment: "melden", base: folder)?.absoluteString, "https://konto.example/Album-Prag/hilfe#melden")
        let outside = try XCTUnwrap(URL(string: "https://konto.example/join#\(token)"))
        XCTAssertNil(InvitationLink.token(from: outside, base: folder))
    }

    func testForeignOrBrokenWebLinksAreNoInvitation() throws {
        for text in ["https://boese.example/join#\(token)", "http://album.example/join#\(token)",
                     "https://album.example/orte#\(token)", "https://album.example/join?x=1#\(token)",
                     "https://album.example/join", "https://album.example/join#kurz",
                     "https://album.example/join#\(token)%20", "https://u:p@album.example/join#\(token)"] {
            XCTAssertNil(InvitationLink.token(from: try XCTUnwrap(URL(string: text)), base: web), text)
        }
        let link = try XCTUnwrap(URL(string: "https://album.example/join#\(token)"))
        XCTAssertNil(InvitationLink.token(from: link, base: nil), "Ohne eigene Adresse gilt kein Web-Link")
    }

    func testGreetingFromOutsideIsCleaned() throws {
        let link = try XCTUnwrap(URL(string: "album://join/\(token)?von=https://boese.example&ziel=\(String(repeating: "x", count: 200))"))
        let found = InvitationLink.greeting(from: link, base: nil)
        XCTAssertNil(found.sender)
        XCTAssertEqual(found.destination?.count, InvitationLink.Greeting.maxLength)
        XCTAssertEqual(InvitationLink.greeting(from: try XCTUnwrap(InvitationLink.make(token: token)), base: nil),
                       InvitationLink.Greeting(sender: nil, destination: nil))
    }

    // MARK: Nachricht

    func testWholeMessageCanBePasted() throws {
        for base in [nil, web] {
            let message = try XCTUnwrap(InvitationLink.message(token: token, greeting: greeting, dates: "3. bis 7. Mai", base: base, appStore: nil))
            XCTAssertTrue(message.contains("Luke & Mia"), message)
            XCTAssertTrue(message.contains("Köln + Bonn, 3. bis 7. Mai"), message)
            let found = try XCTUnwrap(InvitationLink.find(in: "[26.12., 10:14] Luke:\n" + message + "\n\nBis bald!", base: base))
            XCTAssertEqual(InvitationLink.token(from: found, base: base), token)
            XCTAssertEqual(InvitationLink.greeting(from: found, base: base), greeting)
        }
    }

    func testStepsOnlyAppearWhereTheLinkCannotBeTapped() throws {
        let store = URL(string: "https://apps.apple.com/app/id1")
        let plain = try XCTUnwrap(InvitationLink.message(token: token, greeting: greeting, dates: nil, base: nil, appStore: store))
        XCTAssertTrue(plain.contains("1. Lade Album: https://apps.apple.com/app/id1"), plain)
        XCTAssertTrue(plain.contains("„Einladungslink einsetzen“"), plain)
        let linked = try XCTUnwrap(InvitationLink.message(token: token, greeting: greeting, dates: nil, base: web, appStore: store))
        XCTAssertFalse(linked.contains("Einladungslink einsetzen"), linked)
    }

    func testMessageWithoutNameOrDestination() throws {
        let message = try XCTUnwrap(InvitationLink.message(token: token, greeting: .init(sender: " ", destination: nil), dates: nil, base: nil, appStore: nil))
        XCTAssertTrue(message.hasPrefix("Du bist zu einer Reise eingeladen.\n"), message)
        XCTAssertNil(InvitationLink.find(in: "Treffen wir uns am Bahnhof?", base: nil))
    }

    // MARK: Web-Adresse

    func testWebAddressMustBePlainHTTPS() {
        XCTAssertNotNil(AlbumWeb.base(from: "https://album.example"))
        for value in [nil, "", " ", "$(ALBUM_WEB_URL)", "http://album.example", "https://localhost", "https://a:b@album.example", "https://album.example?x=1"] {
            XCTAssertNil(AlbumWeb.base(from: value), value ?? "nil")
        }
    }

    func testSharedPlacesBecomeATappableWebLink() throws {
        let place = try XCTUnwrap(SharedPlace(name: "Karlsbrücke", latitude: 50.0865, longitude: 14.4114, category: "Sehenswert"))
        let link = try XCTUnwrap(TripShareLink.make(places: [place]))
        let shared = TripShareLink.forSharing(link, base: web)
        XCTAssertEqual(shared.host, "album.example")
        XCTAssertEqual(shared.path, "/orte")
        XCTAssertEqual(shared.fragment, String(link.path.dropFirst()))
        XCTAssertEqual(TripShareLink.forSharing(link, base: nil), link)
        XCTAssertEqual(TripShareLink.find(in: "Unser Plan\n\(link.absoluteString)\n"), link)
    }
}
