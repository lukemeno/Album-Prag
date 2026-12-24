import XCTest

final class TripRecapStoryUITests: XCTestCase {
    private func launch(withMemories: Bool, largeText: Bool = false) -> XCUIApplication {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication()
        app.launchEnvironment["ALBUM_TEST_STORE"] = "slot-story-\(UUID().uuidString)"
        app.launchEnvironment["ALBUM_MY_NAME"] = "Luke"
        app.launchEnvironment["ALBUM_TODAY"] = "2026-10-10"
        app.launchEnvironment["ALBUM_START_TAB"] = "Album"
        if largeText { app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL"] }
        if withMemories { app.launchEnvironment["ALBUM_DEMO_MEMORIES"] = "1" }
        app.launch()
        XCTAssertTrue(app.buttons["native-tab-album"].waitForExistence(timeout: 12))
        XCTAssertTrue(app.buttons["native-tab-album"].isSelected)
        return app
    }

    private func tap(_ id: String, in app: XCUIApplication) {
        let button = app.buttons[id]
        XCTAssertTrue(button.waitForExistence(timeout: 5), id)
        XCTAssertTrue(button.isHittable, id)
        button.tap()
    }

    private func check(_ position: Int, in app: XCUIApplication, audit: Bool = false) throws {
        let progress = app.staticTexts["recap-progress"]
        let predicate = NSPredicate(format: "label == %@", "Rückblick · \(position) von 5")
        let reached = XCTNSPredicateExpectation(predicate: predicate, object: progress)
        XCTAssertEqual(XCTWaiter.wait(for: [reached], timeout: 4), .completed, progress.debugDescription)
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "Rückblick Seite \(position)"
        shot.lifetime = .keepAlways
        add(shot)
        if audit, ProcessInfo.processInfo.environment["ALBUM_RUN_ACCESSIBILITY_AUDITS"] == "1" {
            // Auch nach einem Auditbefund die Navigation auf allen fünf Seiten prüfen.
            continueAfterFailure = true
            defer { continueAfterFailure = false }
            try app.performAccessibilityAudit()
        }
    }

    func testPauseNavigateAndReturnToAlbumAndMap() throws {
        let app = launch(withMemories: true)
        tap("recap-open", in: app)
        tap("recap-pause", in: app)
        XCTAssertEqual(app.buttons["recap-pause"].label, "Fortsetzen")
        try check(1, in: app, audit: true)
        tap("recap-next", in: app)
        try check(2, in: app, audit: true)
        tap("recap-previous", in: app)
        try check(1, in: app)
        tap("recap-next", in: app)
        tap("recap-next", in: app)
        try check(3, in: app)
        tap("recap-next", in: app)
        try check(4, in: app)
        XCTAssertTrue(app.staticTexts["Geschätzte Strecke zwischen besuchten Orten"].exists)
        tap("recap-next", in: app)
        try check(5, in: app, audit: true)
        XCTAssertFalse(app.buttons["recap-next"].isEnabled)
        tap("recap-gallery", in: app)
        tap("recap-open", in: app)
        tap("recap-close", in: app)
        tap("recap-open", in: app)
        for _ in 0..<4 { tap("recap-next", in: app) }
        tap("recap-map", in: app)
        XCTAssertTrue(app.mapScreen.waitForExistence(timeout: 8))
        let map = app.buttons["native-tab-day"]
        let selected = XCTNSPredicateExpectation(predicate: NSPredicate(format: "selected == true"), object: map)
        XCTAssertEqual(XCTWaiter.wait(for: [selected], timeout: 5), .completed)
    }

    private func captureAlbum(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testPhotosStayAboveTabsWhileScrollingToLastPhoto() {
        let app = launch(withMemories: true)
        let photos = app.buttons["album-add-photos"]
        let story = app.buttons["recap-open"]
        XCTAssertTrue(photos.waitForExistence(timeout: 5))
        XCTAssertTrue(story.isHittable)
        let storyFrame = story.frame
        let initial = photos.frame
        XCTAssertLessThanOrEqual(storyFrame.maxY, initial.minY)
        captureAlbum("proof-album")
        XCTAssertTrue(photos.isHittable)
        XCTAssertGreaterThan(initial.midY, app.frame.height * 0.7)
        XCTAssertLessThanOrEqual(initial.maxY, app.buttons["native-tab-album"].frame.minY)

        let last = app.buttons["album-photo-memory-photo-home"]
        for _ in 0..<8 {
            if last.isHittable && last.frame.maxY <= storyFrame.minY { break }
            app.swipeUp()
        }
        XCTAssertTrue(last.isHittable)
        XCTAssertLessThanOrEqual(last.frame.maxY, story.frame.minY)
        XCTAssertEqual(story.frame.midY, storyFrame.midY, accuracy: 1)
        XCTAssertEqual(photos.frame.midY, initial.midY, accuracy: 1)
        captureAlbum("proof-ende")
        tap("recap-open", in: app)
        tap("recap-close", in: app)
        tap("album-add-photos", in: app)
        XCTAssertTrue(app.buttons["Fotos schließen"].waitForExistence(timeout: 5))
    }

    func testAlbumActionsWithLargeTextAndInLandscape() {
        let app = launch(withMemories: true, largeText: true)
        addTeardownBlock { XCUIDevice.shared.orientation = .portrait }
        let story = app.buttons["recap-open"]
        let photos = app.buttons["album-add-photos"]
        for orientation in [UIDeviceOrientation.portrait, .landscapeLeft] {
            XCUIDevice.shared.orientation = orientation
            let aligned = NSPredicate { _, _ in
                let first = story.frame
                let second = photos.frame
                return orientation.isPortrait
                    ? first.maxY <= second.minY && abs(first.midX - second.midX) < 1
                    : first.maxX <= second.minX && abs(first.midY - second.midY) < 1
            }
            let layout = XCTNSPredicateExpectation(predicate: aligned, object: app)
            XCTAssertEqual(XCTWaiter.wait(for: [layout], timeout: 5), .completed)
            XCTAssertTrue(story.isHittable && photos.isHittable)
            let tabs = app.buttons["native-tab-album"].frame
            XCTAssertLessThanOrEqual(max(story.frame.maxY, photos.frame.maxY), tabs.minY)
            XCTAssertFalse(story.frame.intersects(photos.frame))
            captureAlbum(orientation.isPortrait ? "proof-gross" : "proof-quer")
        }
    }

    func testEmptyAlbumOffersPhotosAndMapWithoutStory() {
        let app = launch(withMemories: false)
        XCTAssertTrue(app.staticTexts["Platz für Erinnerungen"].waitForExistence(timeout: 5))
        let photos = app.buttons["album-add-photos"]
        XCTAssertTrue(photos.isHittable)
        XCTAssertGreaterThan(photos.frame.midY, app.frame.height * 0.7)
        XCTAssertLessThanOrEqual(photos.frame.maxY, app.buttons["native-tab-album"].frame.minY)
        XCTAssertFalse(app.buttons["recap-open"].exists)
        tap("Karte öffnen", in: app)
        XCTAssertTrue(app.mapScreen.waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["native-tab-album"].isSelected)
        XCTAssertEqual(app.buttons["trip-back-library"].label, "Zurück zu Album")
    }
}
