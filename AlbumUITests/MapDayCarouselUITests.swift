import XCTest

final class MapDayCarouselUITests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() {
        continueAfterFailure = false
        app.launchArguments = ["-AppleLanguages", "(de)", "-AppleLocale", "de_DE"]
        app.launchEnvironment = [
            "ALBUM_TEST_STORE": "slot-map-day-" + UUID().uuidString,
            "ALBUM_TAGESLICHT_QA": "1", "ALBUM_TODAY": "2026-10-05",
            "ALBUM_TAGESLICHT_TIME": "09:40", "ALBUM_START_TAB": "Karte"
        ]
    }

    private func tap(_ id: String) {
        let button = app.buttons[id].firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 10), id)
        button.tap()
    }

    private func capture(_ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testCardPinAndListStayOnTheSamePlace() {
        app.launch()
        tap("map-day-overview")
        XCTAssertTrue(app.staticTexts["map-day-estimate"].waitForExistence(timeout: 8))
        tap("map-card-sun-0")
        let pin = app.buttons["map-pin-sun-0"]
        XCTAssertTrue(pin.waitForExistence(timeout: 8))
        XCTAssertTrue(pin.isSelected)
        capture("10-Karte")
        pin.tap()
        XCTAssertTrue(app.buttons["map-card-sun-0"].isSelected)
        tap("map-day-list")
        let row = app.buttons["place-row-sun-0"]
        XCTAssertTrue(row.waitForExistence(timeout: 8))
        capture("11-Ortsblatt")
        tap("place-details-sun-0")
        tap("Schließen")
        tap("map-day-overview")
        XCTAssertTrue(app.buttons["map-card-sun-0"].isSelected)
    }

    func testUnlocatedStopRemainsReachableInCarousel() {
        app.launchEnvironment["ALBUM_QA_REDUCE_MOTION"] = "1"
        app.launch()
        tap("map-day-overview")
        let strip = app.scrollViews["map-day-carousel"].firstMatch
        XCTAssertTrue(strip.waitForExistence(timeout: 8))
        let card = app.buttons["map-card-sun-4"].firstMatch
        for _ in 0..<5 {
            if card.exists && card.isHittable { break }
            strip.swipeLeft()
        }
        XCTAssertTrue(card.isHittable)
        card.tap()
        XCTAssertTrue(app.buttons["Bearbeiten"].waitForExistence(timeout: 6))
        XCTAssertFalse(app.buttons["map-pin-sun-4"].exists)
    }
}
