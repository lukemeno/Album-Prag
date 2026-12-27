import XCTest

/// Reiseplan als Text teilen, Rückblick als Video und „Heute Abend“ mit dem besten Zeitpunkt.
final class ShareRecapTonightUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    private func launch(_ environment: [String: String]) -> XCUIApplication {
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication()
        app.launchEnvironment["ALBUM_TEST_STORE"] = "share-recap-tonight-ui-\(UUID().uuidString)"
        app.launchEnvironment["ALBUM_MY_NAME"] = "QA"
        for (key, value) in environment { app.launchEnvironment[key] = value }
        app.launchArguments += ["-AppleLanguages", "(de)", "-AppleLocale", "de_DE"]
        app.launch()
        return app
    }

    private func tap(_ id: String, in app: XCUIApplication, timeout: TimeInterval = 10) {
        let element = app.buttons[id]
        XCTAssertTrue(element.waitForExistence(timeout: timeout), "Fehlt: \(id)\n\(app.debugDescription)")
        element.tap()
    }

    /// Ganzer Bildschirm, damit auch das Teilen-Blatt des Systems zu sehen ist.
    private func capture(_ name: String) {
        let screenshot = XCUIScreen.main.screenshot()
        if let directory = ProcessInfo.processInfo.environment["ALBUM_SHOT_DIR"] {
            try? screenshot.pngRepresentation.write(to: URL(fileURLWithPath: directory).appendingPathComponent("\(name).png"))
        }
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// Das Teilen-Blatt gehört dem System. Je nach iOS-Version hängt es an der App oder an SpringBoard,
    /// und seine Sprache folgt nicht immer der App.
    private func waitForShareSheet(in app: XCUIApplication) -> Bool {
        let hosts = [app, XCUIApplication(bundleIdentifier: "com.apple.springboard")]
        let sheet = NSPredicate(format: "identifier IN %@ OR label IN %@",
                                ["ActivityListView", "header.closeButton"], ["Kopieren", "Copy"])
        let deadline = Date().addingTimeInterval(20)
        while Date() < deadline {
            if hosts.contains(where: { $0.descendants(matching: .any).matching(sheet).firstMatch.exists }) { return true }
            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        }
        return false
    }

    /// Der ganze Plan lässt sich vom Tag aus verschicken.
    func testDayPlanOpensShareSheet() {
        let app = launch(["ALBUM_TAGESLICHT_QA": "1", "ALBUM_TODAY": "2026-10-05"])
        tap("native-tab-day", in: app, timeout: 20)
        let share = app.buttons["trip-share"]
        XCTAssertTrue(share.waitForExistence(timeout: 8), app.debugDescription)
        for _ in 0..<4 where !share.isHittable { app.swipeUp() }
        XCTAssertTrue(share.isHittable)
        capture("neu-teilen-tagesplan")
        share.tap()

        XCTAssertTrue(waitForShareSheet(in: app), app.debugDescription)
        sleep(1)
        capture("neu-teilen-blatt")
    }

    func testRecapVideoIsCreatedAndCanBeShared() {
        // Die drei Testfotos sind genau das Mindestmaß für ein Video.
        let app = launch(["ALBUM_DEMO_MEMORIES": "1", "ALBUM_TODAY": "2026-10-10", "ALBUM_START_TAB": "Album"])
        tap("recap-open", in: app, timeout: 15)
        tap("recap-pause", in: app)

        let video = app.buttons["recap-video"]
        for _ in 0..<6 {
            if video.waitForExistence(timeout: 1) { break }
            // Ohne Bedienhilfen blättert ein Tippen rechts weiter.
            app.coordinate(withNormalizedOffset: .init(dx: 0.85, dy: 0.4)).tap()
        }
        XCTAssertTrue(video.waitForExistence(timeout: 5), app.debugDescription)
        for _ in 0..<3 where !video.isHittable { app.swipeUp() }
        capture("neu-video-einstieg")
        video.tap()

        let create = app.buttons["recap-video-create"]
        XCTAssertTrue(create.waitForExistence(timeout: 8), app.debugDescription)
        XCTAssertTrue(create.isEnabled)
        capture("neu-video-start")
        create.tap()
        if app.buttons["recap-video-cancel"].waitForExistence(timeout: 2) { capture("neu-video-laeuft") }

        let share = app.buttons["recap-video-share"]
        let retry = app.buttons["Noch einmal versuchen"]
        // Der Simulator rechnet das Video ohne Grafikchip, das kann dauern.
        let deadline = Date().addingTimeInterval(300)
        while !share.exists && !retry.exists && Date() < deadline {
            RunLoop.current.run(until: Date().addingTimeInterval(0.5))
        }
        capture("neu-video-fertig")
        XCTAssertFalse(retry.exists, "Das Video konnte nicht erstellt werden")
        XCTAssertTrue(share.exists, app.debugDescription)
        XCTAssertTrue(app.staticTexts["Dein Video ist fertig. Schau es dir vor dem Teilen an."].exists)

        share.tap()
        XCTAssertTrue(waitForShareSheet(in: app), app.debugDescription)
        sleep(1)
        capture("neu-video-teilen")
        // Sichern in Fotos bräuchte eine Berechtigung, die die App nicht hat.
        let save = NSPredicate(format: "label IN %@", ["Video sichern", "Save Video"])
        XCTAssertFalse(app.descendants(matching: .any).matching(save).firstMatch.exists)
    }

    func testTonightShowsEveningPlacesWithBestMoment() {
        // Fester Sommerabend: 20 Uhr in Paris, die Sonne geht erst danach unter.
        let app = launch([
            "ALBUM_EMPTY_TEST_STORE": "1", "ALBUM_LIBRARY_QA": "1",
            "ALBUM_TODAY": "2027-06-15", "ALBUM_TAGESLICHT_TIME": "20:00"
        ])
        tap("library-create-trip-empty", in: app, timeout: 15)
        tap("trip-create-city-paris", in: app)
        tap("trip-create-save", in: app)
        XCTAssertTrue(app.buttons["trend-trip-paris-drei-tage"].waitForExistence(timeout: 10), app.debugDescription)
        tap("discovery-mode-trends", in: app)

        let header = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS 'In Paris ist jetzt Abend'")).firstMatch
        XCTAssertTrue(header.waitForExistence(timeout: 8), app.debugDescription)
        // Ab 17 Uhr ist der Abschnitt von selbst offen.
        let hint = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Programm und Öffnungszeiten'")).firstMatch
        XCTAssertTrue(hint.waitForExistence(timeout: 5), app.debugDescription)
        capture("neu-abend-heute")

        let tonight = app.descendants(matching: .any).matching(identifier: "trend-tonight").firstMatch
        XCTAssertTrue(tonight.exists, app.debugDescription)
        let moment = NSPredicate(format: "label MATCHES %@", "Nach Sonnenuntergang gegen 2[12]:[0-9]{2}")
        XCTAssertTrue(tonight.descendants(matching: .any).matching(moment).firstMatch.exists, app.debugDescription)
        let map = app.descendants(matching: .any).matching(identifier: "trend-tonight-map-paris-machine").firstMatch
        XCTAssertTrue(map.exists, app.debugDescription)
        for _ in 0..<4 where !map.isHittable { app.swipeUp() }
        XCTAssertTrue(map.isHittable)
        XCTAssertGreaterThanOrEqual(map.frame.height, 44)
        capture("neu-abend-orte")
    }
}
