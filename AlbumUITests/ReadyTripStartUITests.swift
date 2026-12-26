import XCTest

/// „Reise beginnt fertig“: Stadt antippen, Reise anlegen, fertige Reisen sehen.
final class ReadyTripStartUITests: XCTestCase {
    private let slot = "ready-start-ui-\(UUID().uuidString)"

    override func setUp() {
        continueAfterFailure = false
    }

    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["ALBUM_TEST_STORE"] = slot
        app.launchEnvironment["ALBUM_EMPTY_TEST_STORE"] = "1"
        app.launchEnvironment["ALBUM_LIBRARY_QA"] = "1"
        app.launchEnvironment["ALBUM_MY_NAME"] = "QA"
        app.launchArguments += ["-AppleLanguages", "(de)", "-AppleLocale", "de_DE"]
        app.launch()
        return app
    }

    private func tap(_ id: String, in app: XCUIApplication, timeout: TimeInterval = 8) {
        let element = app.buttons[id]
        XCTAssertTrue(element.waitForExistence(timeout: timeout), "Fehlt: \(id)\n\(app.debugDescription)")
        element.tap()
    }

    private func capture(_ name: String, from app: XCUIApplication) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "ready-trip-start-\(name)"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func testCityChipFillsDestinationAndShowsReadyTrips() {
        let app = launch()
        tap("library-create-trip-empty", in: app)
        let chip = app.buttons["trip-create-city-paris"]
        XCTAssertTrue(chip.waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertGreaterThanOrEqual(chip.frame.height, 43.99, "Mindestens 44 pt, bis auf Rundung")
        chip.tap()
        let field = app.textFields["trip-create-destination"]
        XCTAssertEqual(field.value as? String, "Paris")
        XCTAssertTrue(chip.isSelected)
        XCTAssertFalse(app.textFields["trip-create-title"].exists, "Beim Anlegen gibt es nur ein Feld")
        capture("chip", from: app)
        tap("trip-create-save", in: app)

        XCTAssertTrue(app.buttons["trend-trip-paris-drei-tage"].waitForExistence(timeout: 10), app.debugDescription)
        capture("trips", from: app)
        tap("discovery-close", in: app)
        XCTAssertTrue(app.buttons["trip-back-library"].waitForExistence(timeout: 5))

        // Nur direkt nach dem Anlegen: Beim erneuten Öffnen der Reise bleibt das Blatt zu.
        tap("trip-back-library", in: app)
        let card = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'library-trip-' AND label CONTAINS 'Paris'")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 8))
        card.tap()
        XCTAssertTrue(app.buttons["trip-back-library"].waitForExistence(timeout: 8))
        XCTAssertFalse(app.buttons["trend-trip-paris-drei-tage"].waitForExistence(timeout: 3))
    }

    func testTypedDestinationDoesNotOpenReadyTrips() {
        let app = launch()
        tap("library-create-trip-empty", in: app)
        let field = app.textFields["trip-create-destination"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("Paris")
        app.chooseTripDates("Weiß ich noch nicht")
        tap("trip-create-save", in: app)
        XCTAssertTrue(app.buttons["trip-ready-trips"].waitForExistence(timeout: 8))
        XCTAssertFalse(app.buttons["trend-trip-paris-drei-tage"].waitForExistence(timeout: 3))
    }
}
