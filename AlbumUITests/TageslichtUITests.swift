import XCTest

final class TageslichtUITests: XCTestCase {
    private let app = XCUIApplication()
    private let slot = "slot-tageslicht-" + UUID().uuidString
    private var arc: XCUIElement { app.descendants(matching: .any)["tageslicht-arc"] }

    override func setUp() {
        continueAfterFailure = false
        app.launchArguments = ["-AppleLanguages", "(de)", "-AppleLocale", "de_DE"]
        app.launchEnvironment = [
            "ALBUM_TEST_STORE": slot, "ALBUM_TAGESLICHT_QA": "1", "ALBUM_MY_NAME": "Luke",
            "ALBUM_TODAY": "2026-10-05", "ALBUM_TAGESLICHT_TIME": "09:40"
        ]
    }

    private func start() {
        app.launch()
        XCTAssertTrue(app.buttons["trip-time-preview"].waitForExistence(timeout: 20))
        tap("trip-time-preview")
        XCTAssertTrue(arc.waitForExistence(timeout: 5))
        XCTAssertTrue((arc.value as? String)?.contains("09:40") == true)
    }

    private func capture(_ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    private func tap(_ id: String) {
        let button = app.buttons[id].firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 8), id)
        button.tap()
    }

    func testIdeasCountSurvivesTabChanges() {
        app.launchEnvironment.removeValue(forKey: "ALBUM_TAGESLICHT_QA")
        app.launchEnvironment["ALBUM_DEMO_INBOX"] = "1"
        app.launch()
        let ideas = app.buttons["native-tab-ideas"]
        XCTAssertTrue(ideas.waitForExistence(timeout: 15))
        for id in ["native-tab-plan", "native-tab-ideas", "native-tab-day", "native-tab-album"] {
            if !app.buttons[id].isSelected { tap(id) }
            XCTAssertTrue(app.buttons[id].isSelected)
            XCTAssertEqual(ideas.value as? String, "3 offen")
            XCTAssertTrue(ideas.isHittable)
            XCTAssertGreaterThanOrEqual(ideas.frame.width, 44)
            XCTAssertLessThanOrEqual(ideas.frame.maxX, app.buttons["native-tab-day"].frame.minX + 1)
            capture("proof-" + id)
        }
    }

    func testStoredWalletPDFOpensOriginalAndText() throws {
        guard let store = ProcessInfo.processInfo.environment["ALBUM_WALLET_STORE"], store.hasPrefix("slot-") else {
            throw XCTSkip("Eine isolierte Reise mit lokalem PDF ist erforderlich")
        }
        app.launchEnvironment["ALBUM_TEST_STORE"] = store
        app.launchEnvironment.removeValue(forKey: "ALBUM_TAGESLICHT_QA")
        app.launchEnvironment["ALBUM_TODAY"] = "2026-10-09"
        app.launchEnvironment["ALBUM_START_TAB"] = "Heute"
        app.launch()
        app.openTripRow("today.wallet.toggle")
        app.openTripRow("today.wallet.pdf.qa-wallet")
        XCTAssertTrue(app.navigationBars["Buchung Prag"].waitForExistence(timeout: 8))
        let original = app.descendants(matching: .any)["today.wallet.original"].firstMatch
        XCTAssertTrue(original.waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["PDF teilen"].exists)
        capture("Lokales Original in der Wallet")
        tap("Als Text")
        XCTAssertTrue(app.staticTexts["QA100 Berlin Prag 04.10.2026"].waitForExistence(timeout: 5))
        tap("Original")
        XCTAssertTrue(original.waitForExistence(timeout: 8))
        tap("Schließen")
        XCTAssertTrue(app.buttons["today.wallet.toggle"].waitForExistence(timeout: 8))
    }

    func testInvitationExplainsSharedDataBeforeUpload() {
        start()
        app.openTripRow("native-group-sharing")
        XCTAssertTrue(app.staticTexts["sharing-access-info"].waitForExistence(timeout: 6))
        XCTAssertTrue(app.staticTexts["sharing-access-info"].label.contains("Supabase"))
        XCTAssertTrue(app.staticTexts["sharing-data-info"].label.contains("Buchungscodes"))
        XCTAssertTrue(app.staticTexts["sharing-device-info"].label.contains("neuen iPhone"))
        XCTAssertTrue(app.buttons["Einladung erstellen"].exists)
        capture("Hinweise vor der Einladung")
        app.buttons["Schließen"].tap()
        XCTAssertTrue(arc.waitForExistence(timeout: 5))
    }

    func testNextStopPrecedesDayPickerAndRouteIsVisibleWithoutScrolling() {
        app.launch()
        let stop = app.buttons["native-next-stop"]
        let route = app.buttons["native-next-route"]
        let day = app.buttons["today-day-2026-10-05"]
        XCTAssertTrue(stop.waitForExistence(timeout: 20))
        XCTAssertTrue(stop.label.contains("Karlsbrücke"))
        XCTAssertTrue(route.isHittable)
        XCTAssertLessThan(stop.frame.midY, app.frame.midY)
        XCTAssertLessThanOrEqual(route.frame.maxY, day.frame.minY)
        XCTAssertLessThanOrEqual(route.frame.maxY, app.buttons["native-tab-plan"].frame.minY)
        capture("Nächster Halt")
        tap("today-day-2026-10-06")
        XCTAssertTrue(app.staticTexts["Noch nichts geplant"].waitForExistence(timeout: 5))
        XCTAssertFalse(stop.exists)
        tap("today-day-2026-10-05")
        XCTAssertTrue(stop.waitForExistence(timeout: 5))
    }

    func testScrubChooseResetAndRelaunch() {
        start()
        XCTAssertLessThanOrEqual(arc.frame.maxY, app.buttons["native-tab-plan"].frame.minY)
        let original = arc.value as? String
        XCTAssertTrue(original?.contains("Karlsbrücke") == true)
        capture("Morgen")
        let begin = arc.coordinate(withNormalizedOffset: .init(dx: 0.13, dy: 0.50))
        begin.press(forDuration: 0.12, thenDragTo: arc.coordinate(withNormalizedOffset: .init(dx: 0.86, dy: 0.5)))
        XCTAssertTrue(app.buttons["tageslicht-now"].waitForExistence(timeout: 4))
        XCTAssertNotEqual(arc.value as? String, original)
        XCTAssertFalse(app.buttons["Besucht-Spur"].exists)
        capture("Vorschau")
        tap("tageslicht-choose-time")
        XCTAssertTrue(app.navigationBars["Zeit wählen"].waitForExistence(timeout: 5))
        tap("Übernehmen")
        tap("tageslicht-now")
        XCTAssertEqual(arc.value as? String, original)
        tap("today-day-2026-10-06")
        XCTAssertFalse(app.buttons["Besucht-Spur"].exists)
        capture("Leerer Tag")
        tap("tageslicht-now")
        XCTAssertEqual(arc.value as? String, original)
        tap("today-day-2026-10-06")
        XCTAssertTrue(app.buttons["today-day-2026-10-06"].isSelected)
        tap("native-tab-ideas")
        tap("native-tab-plan")
        XCTAssertTrue(app.buttons["Besucht-Spur"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["today-day-2026-10-05"].isSelected)
        XCTAssertEqual(arc.value as? String, original)
        app.terminate()
        start()
        XCTAssertEqual(arc.value as? String, original)
    }

    func testBothDayPlanButtonsOpenThePreviewedDay() {
        app.launchEnvironment["ALBUM_TODAY"] = "2026-10-06"
        start()
        tap("today-day-2026-10-05")
        for id in ["native-open-dayplan", "native-open-dayplan-list"] {
            app.openTripRow(id)
            XCTAssertTrue(app.navigationBars["Tagesplan"].waitForExistence(timeout: 5))
            XCTAssertEqual(app.buttons["dayplan-date"].label, "Montag, 5. Oktober")
            tap("Schließen")
            XCTAssertTrue(app.navigationBars["Tagesplan"].waitForNonExistence(timeout: 5))
        }
    }

    func testAppearancePersistsInLibraryAndAcrossLaunch() {
        start()
        tap("trip-back-library")
        tap("library-profile")
        tap("tageslicht-appearance")
        tap("Dunkel")
        XCTAssertEqual(app.buttons["tageslicht-appearance"].value as? String, "Dunkel")
        capture("Dunkel")
        tap("Fertig")
        let card = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'library-trip-' AND identifier != 'library-trip-delete'")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 8))
        card.tap()
        tap("trip-time-preview")
        XCTAssertTrue(app.staticTexts["Darstellung fest: Dunkel"].waitForExistence(timeout: 5))
        app.terminate()
        start()
        XCTAssertTrue(app.staticTexts["Darstellung fest: Dunkel"].exists)
        tap("trip-back-library")
        tap("library-profile")
        tap("tageslicht-appearance")
        tap("Automatisch")
        XCTAssertEqual(app.buttons["tageslicht-appearance"].value as? String, "Automatisch")
    }

    func testShortDragCancelsAndSuccessfulVisitSurvivesRestart() {
        start()
        let track = app.buttons["Besucht-Spur"].firstMatch
        XCTAssertTrue(track.waitForExistence(timeout: 8))
        if !track.isHittable { app.swipeUp() }
        let startPoint = track.coordinate(withNormalizedOffset: .init(dx: 0.09, dy: 0.5))
        startPoint.press(forDuration: 0.1, thenDragTo: track.coordinate(withNormalizedOffset: .init(dx: 0.4, dy: 0.5)))
        XCTAssertTrue((arc.value as? String)?.contains("Karlsbrücke") == true)
        startPoint.press(forDuration: 0.1, thenDragTo: track.coordinate(withNormalizedOffset: .init(dx: 0.97, dy: 0.5)))
        XCTAssertTrue(app.buttons["tageslicht-confirmation"].waitForExistence(timeout: 5))
        capture("Besucht")
        app.terminate()
        start()
        XCTAssertTrue((arc.value as? String)?.contains("Altstädter Ring") == true)
    }
}
