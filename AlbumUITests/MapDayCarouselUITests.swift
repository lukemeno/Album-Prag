import XCTest

final class MapDayCarouselUITests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() {
        continueAfterFailure = false
        app.launchArguments = ["-AppleLanguages", "(de)", "-AppleLocale", "de_DE"]
        app.launchEnvironment = [
            "ALBUM_TEST_STORE": "slot-map-day-" + UUID().uuidString,
            "ALBUM_TAGESLICHT_QA": "1", "ALBUM_MY_NAME": "Luke", "ALBUM_TODAY": "2026-10-05",
            "ALBUM_TAGESLICHT_TIME": "09:40", "ALBUM_START_TAB": "Karte"
        ]
    }

    private func tap(_ id: String) {
        let button = app.buttons[id].firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 10), "\(id)\n\(app.debugDescription)")
        button.tap()
    }

    private func capture(_ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    /// Zeile, Stecknadel und Details meinen denselben Ort.
    func testRowPinAndDetailStayOnTheSamePlace() {
        app.launch()
        XCTAssertTrue(app.staticTexts["map-day-estimate"].waitForExistence(timeout: 10))
        let row = app.buttons["place-row-sun-0"]
        XCTAssertTrue(row.waitForExistence(timeout: 8))
        capture("10-Karte")
        row.press(forDuration: 1)
        tap("Auf der Karte zeigen")
        let pin = app.buttons["map-pin-sun-0"]
        XCTAssertTrue(pin.waitForExistence(timeout: 8))
        XCTAssertTrue(pin.isSelected)
        XCTAssertTrue(row.waitForExistence(timeout: 8))
        XCTAssertTrue(row.isSelected)
        row.tap()
        XCTAssertTrue(app.buttons["place-detail-plan"].waitForExistence(timeout: 8))
        capture("11-Ortsdetails")
        tap("Schließen")
        XCTAssertTrue(row.waitForExistence(timeout: 8))
    }

    func testUnlocatedStopRemainsReachableInList() {
        app.launch()
        let grabber = app.buttons["Liste ausklappen"]
        XCTAssertTrue(grabber.waitForExistence(timeout: 10))
        grabber.tap()
        let row = app.buttons["place-row-sun-4"]
        XCTAssertTrue(row.waitForExistence(timeout: 8))
        for _ in 0..<4 where !row.isHittable { app.swipeUp() }
        row.tap()
        XCTAssertTrue(app.buttons["Bearbeiten"].waitForExistence(timeout: 8))
        XCTAssertFalse(app.buttons["map-pin-sun-4"].exists)
    }
}
