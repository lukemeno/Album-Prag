import XCTest

extension AlbumUITests {
    private func launchAccessibilityStore(startTab: String, extra: [String: String] = [:]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["ALBUM_TEST_STORE"] = "slot-accessibility-\(startTab)-\(UUID().uuidString)"
        app.launchEnvironment["ALBUM_MY_NAME"] = "Luke"
        app.launchEnvironment["ALBUM_START_TAB"] = startTab
        app.launchEnvironment["ALBUM_EMPTY_TEST_STORE"] = "1"
        for (key, value) in extra { app.launchEnvironment[key] = value }
        app.launch()
        return app
    }

    private func attachAccessibilityScreen(_ app: XCUIApplication, name: String) {
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = "Accessibility screen — \(name)"
        screenshot.lifetime = .keepAlways
        add(screenshot)
        let ax = XCTAttachment(string: app.debugDescription)
        ax.name = "Accessibility AX — \(name)"
        ax.lifetime = .keepAlways
        add(ax)
    }

    func testAccessibilityAuditReiseScreen() throws {
        let app = launchAccessibilityStore(startTab: "Reise")
        XCTAssertTrue(app.buttons["native-tab-plan"].waitForExistence(timeout: 15))
        attachAccessibilityScreen(app, name: "Reise")
        try auditAccessibility(app, screen: "Reise")
    }

    func testAccessibilityAuditPlaceEditorScreen() throws {
        let app = launchAccessibilityStore(startTab: "Ideen")
        let addIdea = app.buttons["Neue Idee"]
        XCTAssertTrue(addIdea.waitForExistence(timeout: 15))
        addIdea.tap()
        XCTAssertTrue(app.textFields["PlaceEditor-Title"].waitForExistence(timeout: 5))
        attachAccessibilityScreen(app, name: "Idee bearbeiten")
        try auditAccessibility(app, screen: "Idee bearbeiten")
    }

    func testAccessibilityAuditIdeasScreen() throws {
        let app = launchAccessibilityStore(startTab: "Ideen", extra: ["ALBUM_DEMO_INBOX": "1"])
        app.openIdeasArea("Entscheiden")
        XCTAssertTrue(app.stackCard.waitForExistence(timeout: 15))
        attachAccessibilityScreen(app, name: "Ideen")
        try auditAccessibility(app, screen: "Ideen")
    }

    func testAccessibilityAuditMapScreen() throws {
        let app = launchAccessibilityStore(startTab: "Karte", extra: ["ALBUM_DEMO_MOTION": "1"])
        XCTAssertTrue(app.mapScreen.waitForExistence(timeout: 15))
        attachAccessibilityScreen(app, name: "Karte")
        try auditAccessibility(app, screen: "Karte")
    }

    /// In der Dämmerung wechselt der Himmel stufenlos, Flächen und Schrift aber nur zwischen Hell und Dunkel.
    /// Beides gemischt machte das Kartenblatt morgens und abends grau und unlesbar.
    func testMapStaysReadableAtDawnAndDusk() throws {
        for time in ["07:05", "18:40"] {
            let app = launchAccessibilityStore(startTab: "Karte", extra: [
                "ALBUM_DEMO_MOTION": "1", "ALBUM_TODAY": "2026-10-05", "ALBUM_TAGESLICHT_TIME": time
            ])
            XCTAssertTrue(app.mapScreen.waitForExistence(timeout: 15))
            XCTAssertTrue(app.buttons["Liste ausklappen"].waitForExistence(timeout: 5))
            attachAccessibilityScreen(app, name: "Karte um \(time)")
            try auditAccessibility(app, screen: "Karte um \(time)")
            app.terminate()
        }
    }

    func testAccessibilityAuditSelectedMapScreen() throws {
        let environment = ProcessInfo.processInfo.environment
        guard let store = environment["ALBUM_PLAN_STORE"], store.hasPrefix("slot-") else {
            throw XCTSkip("Keine vorbereitete Karten-Accessibility-Fixture")
        }
        let app = XCUIApplication()
        app.launchEnvironment["ALBUM_TEST_STORE"] = store
        app.launchEnvironment["ALBUM_MY_NAME"] = "Luke"
        app.launchEnvironment["ALBUM_START_TAB"] = "Karte"
        app.launch()
        XCTAssertTrue(app.mapScreen.waitForExistence(timeout: 15))
        app.showAllMapDays()
        let clusterQuery = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'map-cluster-'"))
        XCTAssertTrue(clusterQuery.firstMatch.waitForExistence(timeout: 10))
        let firstCluster = clusterQuery.firstMatch
        let memberIDs = String(firstCluster.identifier.dropFirst("map-cluster-".count)).split(separator: "|").map(String.init)
        let expectedPlaceID = try XCTUnwrap(memberIDs.first, "Der Cluster braucht mindestens ein Mitglied")
        firstCluster.tap()
        let containingPlace = clusterQuery.matching(NSPredicate(format: "identifier CONTAINS %@", expectedPlaceID)).firstMatch
        let memberChoice = app.buttons["map-cluster-choice-\(expectedPlaceID)"]
        let pin = app.buttons["map-pin-\(expectedPlaceID)"]
        for _ in 0..<8 {
            if pin.waitForExistence(timeout: 1) { break }
            if memberChoice.waitForExistence(timeout: 1) {
                memberChoice.tap()
                break
            }
            XCTAssertTrue(containingPlace.waitForExistence(timeout: 4), "Der Cluster muss beim Hineinzoomen erreichbar bleiben")
            containingPlace.tap()
        }
        XCTAssertTrue(pin.waitForExistence(timeout: 5), "Ein Cluster-Mitglied muss als einzelner Pin erreichbar sein")
        pin.tap()
        let drawerHandle = app.buttons.matching(NSPredicate(format: "label IN %@", ["Liste ausklappen", "Liste einklappen"])).firstMatch
        XCTAssertTrue(drawerHandle.waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["place-row-\(expectedPlaceID)"].waitForExistence(timeout: 8), "Pin und Kartenzeile müssen dieselbe Place-ID verwenden")
        for cluster in clusterQuery.allElementsBoundByIndex where cluster.exists {
            XCTAssertFalse(cluster.frame.insetBy(dx: 4, dy: 4).intersects(pin.frame.insetBy(dx: 4, dy: 4)),
                           "Eine Gruppe darf nicht hinter der gewählten Marke hervorschauen")
        }
        attachAccessibilityScreen(app, name: "Karte mit ausgewähltem Ort")
        try auditAccessibility(app, screen: "Karte mit ausgewähltem Ort")
    }

    /// Snapshot-Gate für große Schrift: belegt sichtbare Reise-/Ideen-Texte und
    /// die erreichbare primäre Aktion, ohne den Accessibility-Audit-Throw als
    /// Screen-Navigation zu verwenden.
    func testAccessibilityLargeTypeTravelAndIdeasLayoutSnapshots() throws {
        let travel = launchAccessibilityStore(startTab: "Reise")
        XCTAssertTrue(travel.buttons["native-tab-plan"].waitForExistence(timeout: 15))
        XCTAssertTrue(travel.staticTexts["QA-Reise"].waitForExistence(timeout: 8))
        XCTAssertTrue(travel.staticTexts["Reisedaten noch offen"].waitForExistence(timeout: 8), "Der Reisezeitraum muss bei großer Schrift sichtbar bleiben")
        attachAccessibilityScreen(travel, name: "Reise Large Type")

        let ideas = launchAccessibilityStore(startTab: "Ideen", extra: ["ALBUM_DEMO_INBOX": "1"])
        XCTAssertTrue(ideas.stackCard.waitForExistence(timeout: 15))
        let addIdea = ideas.buttons["Neue Idee"]
        XCTAssertTrue(addIdea.waitForExistence(timeout: 8))
        XCTAssertTrue(addIdea.isHittable, "Die primäre Idee-Aktion muss erreichbar bleiben")
        XCTAssertTrue(ideas.stackCard.label.contains("Sehenswert"), "Die Kartenkategorie muss sichtbar bleiben")
        attachAccessibilityScreen(ideas, name: "Ideen Large Type")

        // Prüfe die tatsächliche 44-Punkt-Touchfläche an allen vier Randpunkten.
        // Die Probe darf deshalb außerhalb des nativen AX-Frames liegen.
        let edgeOffsets: [CGVector] = [
            CGVector(dx: -21, dy: 0), CGVector(dx: 21, dy: 0),
            CGVector(dx: 0, dy: -21), CGVector(dx: 0, dy: 21)
        ]
        for (index, offset) in edgeOffsets.enumerated() {
            let freshButton = ideas.buttons["Neue Idee"]
            XCTAssertTrue(freshButton.waitForExistence(timeout: 8), "Idee-Aktion muss vor Touchprobe \(index + 1) sichtbar sein")
            XCTAssertTrue(freshButton.isHittable, "Idee-Aktion muss vor Touchprobe \(index + 1) hittable sein")
            let edgePoint = freshButton.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
                .withOffset(offset)
            edgePoint.tap()

            let editorTitle = ideas.textFields["PlaceEditor-Title"]
            XCTAssertTrue(editorTitle.waitForExistence(timeout: 8), "Touchprobe \(index + 1) muss den Editor öffnen")
            let cancel = ideas.buttons["Abbrechen"]
            XCTAssertTrue(cancel.waitForExistence(timeout: 8), "Editor muss nach Touchprobe \(index + 1) abbrechbar sein")
            XCTAssertTrue(cancel.isHittable, "Editor-Abbrechen muss nach Touchprobe \(index + 1) hittable sein")
            cancel.tap()
        }

        let card = ideas.stackCard
        let first = card.label
        let scroll = ideas.scrollViews.firstMatch
        let edge = scroll.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.75))
        edge.press(forDuration: 0.05, thenDragTo: edge.withOffset(CGVector(dx: 0, dy: -160)))
        XCTAssertEqual(card.label, first, "Scrollen am Rand darf keine Stimme abgeben")
        XCTAssertFalse(ideas.buttons["native-decide-undo"].exists)
        XCTAssertTrue(card.isHittable, "Die Karte muss bei maximaler Schrift erreichbar sein")
        attachAccessibilityScreen(ideas, name: "Ideen Large Type nach Scrollen")
    }
}
