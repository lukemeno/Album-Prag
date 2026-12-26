import UIKit
import XCTest

/// Einladen und Teilen: was Eingeladene sehen und wo die App das Einladen anbietet.
final class EinladenUITests: XCTestCase {
    private let slot = "einladen-\(UUID().uuidString)"

    override func setUp() {
        continueAfterFailure = false
    }

    private func launch(_ environment: [String: String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment = ["ALBUM_TEST_STORE": slot, "ALBUM_MY_NAME": "QA"].merging(environment) { $1 }
        app.launchArguments += ["-AppleLanguages", "(de)", "-AppleLocale", "de_DE"]
        app.launch()
        return app
    }

    private func capture(_ name: String, from app: XCUIApplication) {
        let screenshot = app.screenshot()
        if let directory = ProcessInfo.processInfo.environment["ALBUM_SHOT_DIR"] {
            try? screenshot.pngRepresentation.write(to: URL(fileURLWithPath: directory).appendingPathComponent("einladen-\(name).png"))
        }
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = "einladen-\(name)"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// Die ganze kopierte Nachricht genügt. Die Karte nennt, wer einlädt und wohin.
    func testPastedMessageGreetsWithSenderAndDestination() {
        let app = launch(["ALBUM_EMPTY_TEST_STORE": "1", "ALBUM_LIBRARY_QA": "1"])
        UIPasteboard.general.string = """
        Luke plant eine Reise und möchte dich dabeihaben: Lissabon, 3. bis 7. Mai.

        1. Kopiere diese Nachricht.
        2. Öffne Album und tippe auf „Einladungslink einsetzen“.

        album://join/\(String(repeating: "a", count: 43))?von=Luke&ziel=Lissabon
        """
        let paste = app.buttons["library-paste-invitation"]
        XCTAssertTrue(paste.waitForExistence(timeout: 8), app.debugDescription)
        paste.tap()
        app.allowPaste()
        let card = app.otherElements["Einladungs-Karte"]
        XCTAssertTrue(card.waitForExistence(timeout: 10), app.debugDescription)
        XCTAssertEqual(card.label, "Einladung nach Lissabon, von Luke")
        capture("karte", from: app)
    }

    /// Die Einladungskarte zeigt Stadt und Absender, ohne Angaben im Link ein neutrales Motiv.
    func testInvitationCardShowsCityAndSender() {
        for (name, label, extra) in [
            ("karte-stadt", "Einladung nach Lissabon, von Mia", ["ALBUM_DEMO_SENDER": "Mia", "ALBUM_DEMO_DESTINATION": "Lissabon"]),
            ("karte-ohne-angaben", "Einladung für deine Reise", [:]),
        ] as [(String, String, [String: String])] {
            let app = launch(["ALBUM_DEMO_INVITE": "ok", "ALBUM_EMPTY_TEST_STORE": "1"].merging(extra) { $1 })
            let card = app.otherElements["Einladungs-Karte"]
            XCTAssertTrue(card.waitForExistence(timeout: 15), app.debugDescription)
            XCTAssertEqual(card.label, label)
            XCTAssertLessThan(card.frame.maxY, app.buttons["Einladung einlösen"].frame.minY)
            capture(name, from: app)
            app.terminate()
        }
    }

    /// Der ganze Plan lässt sich vom Tag aus verschicken.
    func testDayOffersPlanToShare() {
        let app = launch(["ALBUM_TAGESLICHT_QA": "1", "ALBUM_TODAY": "2026-10-05"])
        let day = app.buttons["native-tab-day"]
        XCTAssertTrue(day.waitForExistence(timeout: 20), app.debugDescription)
        day.tap()
        let share = app.buttons["trip-share"]
        XCTAssertTrue(share.waitForExistence(timeout: 8), app.debugDescription)
        for _ in 0..<4 where !share.isHittable { app.swipeUp() }
        XCTAssertTrue(share.isHittable)
        capture("plan-teilen", from: app)
    }

    /// Nach dem Abstimmen allein bietet der Abschluss an, die anderen einzuladen.
    func testFinishedVotingOffersInvitation() {
        let app = launch(["ALBUM_DEMO_INBOX": "1", "ALBUM_START_TAB": "Ideen"])
        let vote = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'native-idea-'")).firstMatch
        XCTAssertTrue(vote.waitForExistence(timeout: 20), app.debugDescription)
        let invite = app.buttons["native-ideas-invite"]
        for _ in 0..<12 where !invite.exists {
            let start = app.coordinate(withNormalizedOffset: .init(dx: 0.3, dy: 0.45))
            start.press(forDuration: 0.08, thenDragTo: start.withOffset(.init(dx: 230, dy: 0)))
            _ = invite.waitForExistence(timeout: 2)
        }
        XCTAssertTrue(invite.exists, app.debugDescription)
        for _ in 0..<3 where !invite.isHittable { app.swipeUp() }
        capture("nach-abstimmung", from: app)
        invite.tap()
        XCTAssertTrue(app.buttons["Einladung erstellen"].waitForExistence(timeout: 8), app.debugDescription)
        capture("einladung-erstellen", from: app)
    }
}
