import XCTest

/// Zielwahl bei „Überraschung“ und mehrere Orte aus einem geteilten Beitrag übernehmen.
final class SurpriseImportUITests: XCTestCase {
    private let slot = "surprise-import-ui-\(UUID().uuidString)"

    override func setUp() {
        continueAfterFailure = false
    }

    private func launch(_ extra: [String: String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["ALBUM_TEST_STORE"] = slot
        app.launchEnvironment["ALBUM_EMPTY_TEST_STORE"] = "1"
        app.launchEnvironment["ALBUM_MY_NAME"] = "QA"
        for (key, value) in extra { app.launchEnvironment[key] = value }
        app.launchArguments += ["-AppleLanguages", "(de)", "-AppleLocale", "de_DE"]
        app.launch()
        return app
    }

    private func tap(_ id: String, in app: XCUIApplication, timeout: TimeInterval = 8) {
        let element = app.buttons[id]
        XCTAssertTrue(element.waitForExistence(timeout: timeout), "Fehlt: \(id)\n\(app.debugDescription)")
        for _ in 0..<4 where !element.isHittable { app.swipeUp() }
        element.tap()
    }

    private func capture(_ name: String, from app: XCUIApplication) {
        let screenshot = app.screenshot()
        if let directory = ProcessInfo.processInfo.environment["ALBUM_SHOT_DIR"] {
            try? screenshot.pngRepresentation.write(to: URL(fileURLWithPath: directory).appendingPathComponent("neu-\(name).png"))
        }
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = "neu-\(name)"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// Zieht die Karte weit genug zur Seite: rechts heißt Ja, links heißt Nein.
    private func swipe(_ card: XCUIElement, yes: Bool) {
        let start = card.coordinate(withNormalizedOffset: CGVector(dx: yes ? 0.15 : 0.85, dy: 0.45))
        let end = card.coordinate(withNormalizedOffset: CGVector(dx: yes ? 0.95 : 0.05, dy: 0.45))
        start.press(forDuration: 0.05, thenDragTo: end)
    }

    func testSurpriseLetsYouChooseBetweenLikedCities() {
        let app = launch(["ALBUM_LIBRARY_QA": "1"])
        tap("library-surprise", in: app)
        tap("surprise-mood-food", in: app)
        XCTAssertTrue(app.buttons["surprise-mood-food"].isSelected)
        capture("surprise-stimmung", from: app)
        tap("surprise-show", in: app)

        let cards = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH 'surprise-card-'"))
        XCTAssertTrue(cards.firstMatch.waitForExistence(timeout: 5), app.debugDescription)
        let counter = cards.firstMatch.value as? String ?? ""
        let total = counter.split(separator: " ").last.flatMap { Int($0) } ?? 0
        XCTAssertGreaterThanOrEqual(total, 2, "Zähler der Karte: \(counter)")
        capture("surprise-karte", from: app)

        // Die ersten beiden Städte bekommen ein Ja, alle weiteren ein Nein.
        var liked: [(id: String, name: String)] = []
        for index in 0..<total {
            let card = cards.matching(NSPredicate(format: "value == %@", "\(index + 1) von \(total)")).firstMatch
            XCTAssertTrue(card.waitForExistence(timeout: 5), "Karte \(index + 1) fehlt\n\(app.debugDescription)")
            if index < 2 {
                let id = String(card.identifier.dropFirst("surprise-card-".count))
                let name = String(card.label.prefix { $0 != "," })
                liked.append((id: id, name: name))
            }
            swipe(card, yes: index < 2)
        }

        let first = app.buttons["surprise-pick-\(liked[0].id)"]
        let second = app.buttons["surprise-pick-\(liked[1].id)"]
        let go = app.buttons["surprise-go"]
        XCTAssertTrue(second.waitForExistence(timeout: 8), app.debugDescription)
        XCTAssertTrue(first.exists)
        // Ohne eigene Wahl gilt das letzte Ja.
        XCTAssertTrue(second.isSelected)
        XCTAssertFalse(first.isSelected)
        XCTAssertEqual(go.label, "Los nach \(liked[1].name)")

        first.tap()
        XCTAssertTrue(first.isSelected)
        XCTAssertFalse(second.isSelected)
        XCTAssertEqual(go.label, "Los nach \(liked[0].name)")
        capture("surprise-auswahl", from: app)
        tap("surprise-go", in: app)

        // Die neue Reise öffnet gleich die fertigen Reisen der gewählten Stadt.
        let trip = app.buttons["trend-trip-\(liked[0].id)-drei-tage"]
        XCTAssertTrue(trip.waitForExistence(timeout: 10), app.debugDescription)
        capture("surprise-reisen", from: app)
        tap("discovery-close", in: app)
        tap("trip-back-library", in: app)
        let entry = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'library-trip-' AND label CONTAINS %@", liked[0].name)).firstMatch
        XCTAssertTrue(entry.waitForExistence(timeout: 8), app.debugDescription)
    }

    func testImportsSeveralPlacesFromSharedPost() {
        // Die Testreise führt nach Prag. Alle drei Namen stehen in der mitgelieferten Liste, so braucht es kein Netz.
        let app = launch([
            "ALBUM_LINK_PREVIEW_TITLE": "Mein Prag Wochenende",
            "ALBUM_LINK_PREVIEW_DESCRIPTION": "📍 Café Savoy\n📍 Karlsbrücke\n📍 Lennon-Mauer"
        ])
        tap("native-tab-ideas", in: app, timeout: 15)
        tap("native-ideas-collection", in: app)
        // Die leere Sammlung zeigt „In Sammlung“ unten statt „Sammeln“ oben.
        tap(app.buttons["In Sammlung"].waitForExistence(timeout: 3) ? "In Sammlung" : "Sammeln", in: app)
        let url = app.textFields["Collection-URL"]
        XCTAssertTrue(url.waitForExistence(timeout: 5), app.debugDescription)
        url.tap()
        url.typeText("https://www.tiktok.com/@creator/video/456")
        tap("Collection-Save", in: app)

        XCTAssertTrue(app.staticTexts["Mein Prag Wochenende"].waitForExistence(timeout: 10), app.debugDescription)
        let post = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'Collection-Post-'")).firstMatch
        XCTAssertTrue(post.waitForExistence(timeout: 5))
        post.tap()
        tap("Orte erkennen", in: app)

        let savoy = app.buttons["place-import-row-Café Savoy"]
        let bridge = app.buttons["place-import-row-Karlsbrücke"]
        let wall = app.buttons["place-import-row-Lennon-Mauer"]
        XCTAssertTrue(wall.waitForExistence(timeout: 10), app.debugDescription)
        for row in [savoy, bridge, wall] {
            XCTAssertTrue(row.exists)
            XCTAssertEqual(row.value as? String, "Ausgewählt")
        }
        XCTAssertTrue(app.staticTexts["3 ausgewählt"].exists)

        // Ein Ort wird abgewählt, die anderen beiden werden zusammen übernommen.
        wall.tap()
        XCTAssertEqual(wall.value as? String, "Nicht ausgewählt")
        XCTAssertTrue(app.staticTexts["2 ausgewählt"].waitForExistence(timeout: 3))
        capture("import-liste", from: app)
        tap("place-import-save", in: app)

        let summary = app.staticTexts["place-import-summary"]
        XCTAssertTrue(summary.waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertEqual(summary.label, "2 Orte sind jetzt in den Ideen.")
        capture("import-ergebnis", from: app)
        tap("place-import-done", in: app)

        // Der Beitrag zeigt jetzt die verknüpften Orte.
        XCTAssertTrue(app.buttons["Café Savoy"].waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertTrue(app.buttons["Karlsbrücke"].exists)
        XCTAssertFalse(app.buttons["Lennon-Mauer"].exists)
        capture("import-beitrag", from: app)
    }
}
