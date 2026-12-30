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

    /// Solange Ideen offen sind, führt die Hauptaktion der Reise direkt zum Abstimmen.
    func testOpenIdeasAreTheNextStepOnTheTrip() {
        app.launchEnvironment.removeValue(forKey: "ALBUM_TAGESLICHT_QA")
        app.launchEnvironment["ALBUM_DEMO_INBOX"] = "1"
        app.launchEnvironment["ALBUM_TODAY"] = "2026-09-20"
        app.launch()
        let vote = app.buttons["trip-vote-ideas"]
        XCTAssertTrue(vote.waitForExistence(timeout: 20))
        XCTAssertTrue(vote.label.contains("3 Ideen"))
        XCTAssertFalse(app.buttons["trip-add-idea"].exists)
        capture("Reise mit offenen Ideen")
        vote.tap()
        XCTAssertTrue(app.buttons["native-tab-ideas"].isSelected)
        XCTAssertTrue(app.buttons["native-ideas-list"].waitForExistence(timeout: 8))
    }

    /// Kurz nach Sonnenuntergang wechseln Fläche und Schrift gemeinsam, nichts bleibt dazwischen grau.
    func testTripStaysReadableAtDusk() {
        app.launchEnvironment["ALBUM_TAGESLICHT_TIME"] = "18:40"
        app.launch()
        XCTAssertTrue(app.buttons["trip-time-preview"].waitForExistence(timeout: 20))
        tap("trip-time-preview")
        XCTAssertTrue(arc.waitForExistence(timeout: 5))
        capture("Reise in der Dämmerung")
    }

    /// Die Hauptaktion sitzt auf jedem Tab auf derselben Höhe.
    func testMainActionKeepsItsHeightAcrossTabs() {
        app.launch()
        let route = app.buttons["native-next-route"]
        XCTAssertTrue(route.waitForExistence(timeout: 20))
        let bottom = route.frame.maxY
        tap("native-tab-day")
        let day = app.buttons["studio-day-route"]
        XCTAssertTrue(day.waitForExistence(timeout: 8))
        XCTAssertEqual(day.frame.maxY, bottom, accuracy: 1)
        tap("native-tab-album")
        let album = app.buttons.matching(NSPredicate(format: "identifier IN %@", ["recap-open", "album-primary-add-photos", "album-empty-add-photos"])).firstMatch
        XCTAssertTrue(album.waitForExistence(timeout: 8))
        XCTAssertEqual(album.frame.maxY, bottom, accuracy: 1)
    }

    /// Seitlich wischen blättert durch die Tage, die Leiste oben geht mit.
    func testSwipingTheTimelineChangesTheDay() {
        app.launch()
        XCTAssertTrue(app.buttons["native-tab-day"].waitForExistence(timeout: 20))
        tap("native-tab-day")
        let stop = app.buttons["studio-stop-sun-1"]
        XCTAssertTrue(stop.waitForExistence(timeout: 8))
        stop.swipeLeft()
        XCTAssertTrue(stop.waitForNonExistence(timeout: 5), "Der nächste Tag ist noch leer")
        capture("Nächster Tag nach dem Wischen")
        app.buttons["native-tab-plan"].tap()
        XCTAssertTrue(app.buttons["native-next-stop"].waitForExistence(timeout: 5), "Der Reise-Tab zeigt wieder heute")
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
        tap("document-more")
        tap("Als Text ansehen")
        XCTAssertTrue(app.staticTexts["QA100 Berlin Prag 04.10.2026"].waitForExistence(timeout: 5))
        tap("document-more")
        tap("Original ansehen")
        XCTAssertTrue(original.waitForExistence(timeout: 8))
        tap("Schließen")
        XCTAssertTrue(app.buttons["today.wallet.toggle"].waitForExistence(timeout: 8))
    }

    func testInvitationExplainsSharedDataBeforeUpload() {
        start()
        tap("trip-people")
        tap("sharing-more")
        XCTAssertTrue(app.staticTexts["sharing-access-info"].waitForExistence(timeout: 6))
        XCTAssertTrue(app.staticTexts["sharing-access-info"].label.contains("Supabase"))
        XCTAssertTrue(app.staticTexts["sharing-data-info"].label.contains("Buchungscodes"))
        XCTAssertTrue(app.staticTexts["sharing-device-info"].label.contains("neuen iPhone"))
        capture("Hinweise vor der Einladung")
        app.buttons["Schließen"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Einladung erstellen"].waitForExistence(timeout: 5))
        app.buttons["Schließen"].firstMatch.tap()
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
        XCTAssertLessThanOrEqual(day.frame.maxY, stop.frame.minY)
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
        XCTAssertTrue(app.buttons["native-next-stop"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["today-day-2026-10-05"].isSelected)
        XCTAssertEqual(arc.value as? String, original)
        app.terminate()
        start()
        XCTAssertEqual(arc.value as? String, original)
    }

    func testFullDayButtonOpensThePreviewedDay() {
        app.launchEnvironment["ALBUM_TODAY"] = "2026-10-06"
        start()
        tap("today-day-2026-10-05")
        app.openTripRow("native-open-dayplan")
        XCTAssertTrue(app.buttons["native-tab-day"].isSelected)
        XCTAssertTrue(app.buttons["studio-day-2026-10-05"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["studio-day-2026-10-05"].isSelected)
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

    func testVisitFromPlaceDetailSurvivesRestart() {
        start()
        tap("native-next-stop")
        let visited = app.buttons["Besucht-Spur"].firstMatch
        XCTAssertTrue(visited.waitForExistence(timeout: 8))
        visited.tap()
        XCTAssertTrue(app.buttons["besucht-rueckgaengig"].waitForExistence(timeout: 5))
        capture("Besucht")
        tap("Schließen")
        app.terminate()
        start()
        XCTAssertTrue((arc.value as? String)?.contains("Altstädter Ring") == true)
    }
}
