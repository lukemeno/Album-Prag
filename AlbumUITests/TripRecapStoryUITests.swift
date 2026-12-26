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
        // Auf einem langsamen Rechner blättert der Rückblick schon vor dem Anhalten weiter.
        let first = app.staticTexts.matching(NSPredicate(format: "identifier == 'recap-progress' AND label == 'Rückblick · 1 von 5'")).firstMatch
        for _ in 0..<4 where !first.waitForExistence(timeout: 1) {
            app.coordinate(withNormalizedOffset: .init(dx: 0.12, dy: 0.4)).tap()
        }
        try check(1, in: app, audit: true)
        forward(app)
        try check(2, in: app, audit: true)
        app.coordinate(withNormalizedOffset: .init(dx: 0.12, dy: 0.4)).tap()
        try check(1, in: app)
        forward(app)
        forward(app)
        try check(3, in: app)
        forward(app)
        try check(4, in: app)
        XCTAssertTrue(app.staticTexts["Geschätzte Strecke zwischen besuchten Orten"].exists)
        forward(app)
        try check(5, in: app, audit: true)
        tap("recap-gallery", in: app)
        tap("recap-open", in: app)
        tap("recap-close", in: app)
        tap("recap-open", in: app)
        for _ in 0..<4 { forward(app) }
        tap("recap-map", in: app)
        XCTAssertTrue(app.mapScreen.waitForExistence(timeout: 8))
    }

    /// Ohne Bedienhilfen blättert ein Tippen rechts weiter.
    private func forward(_ app: XCUIApplication) {
        app.coordinate(withNormalizedOffset: .init(dx: 0.85, dy: 0.4)).tap()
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
        captureAlbum("proof-album")
        XCTAssertTrue(photos.isHittable)
        XCTAssertLessThanOrEqual(storyFrame.maxY, app.buttons["native-tab-album"].frame.minY, "Die Hauptaktion steht über der Leiste")
        XCTAssertFalse(storyFrame.intersects(initial))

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
            XCTAssertTrue(story.waitForExistence(timeout: 5))
            XCTAssertTrue(story.isHittable && photos.isHittable)
            XCTAssertLessThanOrEqual(story.frame.maxY, app.buttons["native-tab-album"].frame.minY)
            XCTAssertFalse(story.frame.intersects(photos.frame))
            captureAlbum(orientation.isPortrait ? "proof-gross" : "proof-quer")
        }
    }

    func testEmptyAlbumOffersPhotosAndMapWithoutStory() {
        let app = launch(withMemories: false)
        XCTAssertTrue(app.staticTexts["Platz für Erinnerungen"].waitForExistence(timeout: 5))
        let photos = app.buttons["album-empty-add-photos"]
        XCTAssertTrue(photos.isHittable)
        XCTAssertGreaterThan(photos.frame.midY, app.frame.height * 0.7)
        XCTAssertLessThanOrEqual(photos.frame.maxY, app.buttons["native-tab-album"].frame.minY)
        XCTAssertFalse(app.buttons["recap-open"].exists)
        tap("Karte öffnen", in: app)
        XCTAssertTrue(app.mapScreen.waitForExistence(timeout: 8))
        XCTAssertEqual(app.buttons["trip-back-library"].label, "Zurück zu Album")
    }
}
