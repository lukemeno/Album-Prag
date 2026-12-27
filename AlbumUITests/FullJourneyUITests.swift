import XCTest
import UIKit

/// Die Karten- und Unterlagentests erwarten eine vorbereitete Reise.
/// Der Rückblick verwendet jeweils einen eigenen isolierten Demo-Store.
final class FullJourneyUITests: XCTestCase {
    private let wait: TimeInterval = 12

    private func launchFixture(today: String = "2026-10-06", startTab: String = "Heute",
                               demoMemories: Bool = false, largeType: Bool = false) throws -> XCUIApplication {
        let environment = ProcessInfo.processInfo.environment
        let store: String
        if demoMemories {
            store = "slot-journey-memories-\(UUID().uuidString)"
        } else if let configured = environment["ALBUM_JOURNEY_STORE"], configured.hasPrefix("slot-") {
            store = configured
        } else {
            throw XCTSkip("ALBUM_JOURNEY_STORE muss auf einen vorbereiteten slot-Store zeigen")
        }

        let app = XCUIApplication()
        app.launchArguments += ["-AppleLanguages", "(de)", "-AppleLocale", "de_DE"]
        if largeType {
            app.launchArguments += ["-UIPreferredContentSizeCategoryName", UIContentSizeCategory.accessibilityExtraExtraExtraLarge.rawValue]
        }
        app.launchEnvironment["ALBUM_TEST_STORE"] = store
        app.launchEnvironment["ALBUM_MY_NAME"] = "Luke"
        app.launchEnvironment["ALBUM_TODAY"] = today
        app.launchEnvironment["ALBUM_START_TAB"] = startTab
        if let reduceMotion = environment["ALBUM_QA_REDUCE_MOTION"] {
            app.launchEnvironment["ALBUM_QA_REDUCE_MOTION"] = reduceMotion
        }
        if demoMemories {
            app.launchEnvironment["ALBUM_DEMO_MEMORIES"] = "1"
        }
        app.launch()
        // Die Karte füllt den Bildschirm und hat keine Tab-Leiste.
        let ready = startTab == "Karte" ? app.mapScreen : app.buttons["native-tab-plan"]
        XCTAssertTrue(ready.waitForExistence(timeout: wait))
        return app
    }

    private func rotate(_ app: XCUIApplication, _ orientation: UIDeviceOrientation) {
        XCUIDevice.shared.orientation = orientation
        let window = app.windows.firstMatch
        XCTAssertTrue(window.waitForExistence(timeout: 5))
        // Die App ist auf Hochformat festgelegt und dreht sich nicht mit.
        sleep(1)
        XCTAssertLessThan(window.frame.width, window.frame.height)
    }

    private func restorePortrait() {
        XCUIDevice.shared.orientation = .portrait
    }

    private func reveal(_ element: XCUIElement, in app: XCUIApplication,
                        file: StaticString = #filePath, line: UInt = #line) {
        // Am Seitenrand bleiben die Wischgesten von Fotostapel und Karte unberührt.
        for _ in 0..<8 where !(element.exists && element.isHittable) {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.985, dy: 0.75))
                .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.985, dy: 0.35)))
        }
        XCTAssertTrue(element.exists && element.isHittable, "Nicht erreichbar: \(element)", file: file, line: line)
    }

    /// Die Notizen stehen am Ende der Reisedaten. Die Liste legt ihre Zeilen erst beim Scrollen an.
    private func revealTripNotes(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        let notes = app.descendants(matching: .any).matching(identifier: "TripEditor-Notes").firstMatch
        let save = app.buttons["Speichern"]
        func isClear() -> Bool { notes.exists && notes.isHittable && notes.frame.maxY < save.frame.minY }
        for _ in 0..<8 where !isClear() { app.swipeUp() }
        XCTAssertTrue(isClear(), "Reisedaten-Notizfeld ist erreichbar", file: file, line: line)
        return notes
    }

    private func openPlaceEditor(_ app: XCUIApplication) {
        // Der Stift oben ist immer frei. Der Knopf im Text kann unter der festen Leiste mit „Besucht“ liegen.
        let edit = app.buttons["place-detail-edit"]
        XCTAssertTrue(edit.waitForExistence(timeout: 5))
        XCTAssertTrue(edit.isHittable, "Die Bearbeiten-Aktion muss im Ortsblatt erreichbar sein")
        edit.tap()
    }

    private func attachAX(_ app: XCUIApplication, name: String) {
        let attachment = XCTAttachment(string: app.debugDescription)
        attachment.name = "\(name)-AX"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func revealVisitedToggle(_ app: XCUIApplication, _ toggle: XCUIElement, name: String) -> XCUIElement {
        let form = app.descendants(matching: .any).matching(identifier: "PlaceEditor-Form").firstMatch
        XCTAssertTrue(form.waitForExistence(timeout: 5), "Der benannte Ortseditor-Formularcontainer muss erreichbar sein")
        for _ in 0..<8 where !toggle.isHittable { form.swipeUp() }
        XCTAssertTrue(toggle.isHittable, "\(name) muss nach dem Scrollen sichtbar und hittable sein")
        let nested = toggle.descendants(matching: .switch)
        XCTAssertEqual(nested.count, 1, "\(name) muss genau einen verschachtelten echten Switch enthalten")
        let control = nested.firstMatch
        XCTAssertTrue(control.waitForExistence(timeout: 3), "\(name) muss als echter verschachtelter Switch exponiert sein")
        XCTAssertTrue(control.isHittable, "\(name) muss als echter Switch hittable sein")
        // Der native Schalter hat unter iOS 27 außen zwei Punkte Überstand plus Pixelrundung.
        let line = toggle.frame
        let bounds = control.frame
        XCTAssertTrue(line.insetBy(dx: -2.5, dy: -0.5).contains(bounds),
                      "Schalter \(bounds) liegt außerhalb seiner Zeile \(line)")
        XCTAssertTrue(form.frame.contains(control.frame))
        XCTAssertLessThan(control.frame.maxY, app.buttons["PlaceEditor-Save"].frame.minY)
        attachAX(app, name: "\(name)-vor-Tap")
        let before = XCTAttachment(screenshot: app.screenshot())
        before.name = "\(name)-vor-Tap"
        before.lifetime = .keepAlways
        add(before)
        return control
    }

    /// Tippt neben den Knopf des Schalters. Ein gehaltener Druck auf den Knopf selbst gilt auf langsamen Rechnern
    /// als angefasst und losgelassen, dann schaltet er nicht um.
    private func tapTrack(_ control: XCUIElement) {
        let on = control.value as? String == "1"
        control.coordinate(withNormalizedOffset: CGVector(dx: on ? 0.25 : 0.75, dy: 0.5)).tap()
    }

    private func waitForSwitchValue(_ toggle: XCUIElement, _ value: String, name: String) {
        let changed = expectation(for: NSPredicate(format: "value == %@", value), evaluatedWith: toggle)
        wait(for: [changed], timeout: 5)
        XCTAssertEqual(toggle.value as? String, value, name)
    }

    func testTravelDocumentsEditCancelSaveAndNestedDismissalAcrossOrientations() throws {
        defer { restorePortrait() }
        let app = try launchFixture()

        app.openTripRow("today.wallet.documents")
        XCTAssertTrue(app.navigationBars["Unterlagen"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["QA Hotel"].waitForExistence(timeout: 5), "Fixture-Reiseinformationen sind sichtbar")
        XCTAssertTrue(app.staticTexts["Luke"].exists)
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Buchung QA-2026'")).firstMatch.exists)

        for orientation in [UIDeviceOrientation.landscapeLeft, .landscapeRight, .portrait] {
            rotate(app, orientation)
            XCTAssertTrue(app.navigationBars["Unterlagen"].exists)
            XCTAssertTrue(app.buttons["Schließen"].isHittable)
        }

        // Open the nested trip editor, exercise the keyboard, then cancel.
        app.buttons["Bearbeiten"].tap()
        XCTAssertTrue(app.navigationBars["Reisedaten"].waitForExistence(timeout: 5))
        let notes = revealTripNotes(app)
        let originalNotes = notes.value as? String ?? ""
        notes.tap()
        notes.typeText(" Journey")
        app.buttons["Abbrechen"].tap()
        let discard = app.buttons["Verwerfen"]
        if discard.waitForExistence(timeout: 3) { discard.tap() }
        XCTAssertTrue(app.navigationBars["Unterlagen"].waitForExistence(timeout: 5))
        app.buttons["Bearbeiten"].tap()
        XCTAssertTrue(app.navigationBars["Reisedaten"].waitForExistence(timeout: 5))
        XCTAssertEqual(revealTripNotes(app).value as? String, originalNotes, "Abbrechen verwirft die Notizänderung")
        app.buttons["Abbrechen"].tap()

        // Save a second edit, then dismiss the outer sheet.
        app.buttons["Bearbeiten"].tap()
        XCTAssertTrue(app.navigationBars["Reisedaten"].waitForExistence(timeout: 5))
        let editorNotes = revealTripNotes(app)
        editorNotes.tap()
        editorNotes.typeText(" Saved")
        app.buttons["Speichern"].tap()
        XCTAssertTrue(app.navigationBars["Unterlagen"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Saved'")).firstMatch.exists, "Speichern aktualisiert die Unterlagenansicht")
        app.buttons["Schließen"].tap()
        XCTAssertTrue(app.buttons["native-tab-plan"].waitForExistence(timeout: 5))
        app.terminate()
        app.launch()
        app.openTripRow("today.wallet.documents")
        XCTAssertTrue(app.navigationBars["Unterlagen"].waitForExistence(timeout: 5))
        app.buttons["Bearbeiten"].tap()
        XCTAssertTrue(app.navigationBars["Reisedaten"].waitForExistence(timeout: 5))
        XCTAssertTrue((revealTripNotes(app).value as? String)?.contains("Saved") == true, "Gespeicherte Notiz bleibt nach Relaunch erhalten")
        app.buttons["Abbrechen"].tap()
        app.buttons["Schließen"].tap()
    }

    func testPlaceEditorCancelSaveAndExplicitVisitedUndoThroughNestedSheets() throws {
        defer { restorePortrait() }
        let journeyRevision = XCTAttachment(string: "Journey revision: inner-switch-20261002-v1")
        journeyRevision.name = "Journey revision: inner-switch-20261002-v1"
        journeyRevision.lifetime = .keepAlways
        add(journeyRevision)
        print("Journey revision: inner-switch-20261002-v1")
        let app = try launchFixture(startTab: "Karte")
        XCTAssertTrue(app.mapScreen.waitForExistence(timeout: wait))
        app.showAllMapDays()

        let qaPlaceRow = app.buttons["place-row-qa-oldtown"]
        let placesList = app.descendants(matching: .any).matching(identifier: "map-places-list").firstMatch
        XCTAssertTrue(placesList.waitForExistence(timeout: 5), "Die benannte Ortsliste muss erreichbar sein")
        let qaPlaceDetails = app.buttons["place-details-qa-oldtown"]
        for _ in 0..<8 where !qaPlaceDetails.isHittable { placesList.swipeDown() }
        XCTAssertTrue(qaPlaceRow.waitForExistence(timeout: 8), "Die vorbereitete QA-Ortszeile muss nach dem Rückscrollen erreichbar sein")
        XCTAssertTrue(qaPlaceDetails.waitForExistence(timeout: 5), "Die Detailaktion der QA-Ortszeile muss erreichbar sein")
        XCTAssertEqual(qaPlaceDetails.label, "Details zu Altstädter Ring")
        XCTAssertTrue(qaPlaceDetails.isHittable, "Die Detailaktion muss nach dem Rückscrollen sichtbar sein")
        qaPlaceDetails.tap()

        // Detail -> editor -> cancel must leave the detail sheet open.
        openPlaceEditor(app)
        let title = app.textFields["PlaceEditor-Title"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        let originalTitle = title.value as? String ?? ""
        title.tap()
        title.typeText(" cancelled")
        app.buttons["PlaceEditor-Cancel"].tap()
        XCTAssertTrue(app.buttons["Weiter bearbeiten"].waitForExistence(timeout: 5))
        app.buttons["Verwerfen"].tap()

        // Re-open the editor and use the visible toggle to mark visited.
        openPlaceEditor(app)
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        XCTAssertEqual(app.textFields["PlaceEditor-Title"].value as? String, originalTitle, "Abbrechen verwirft die Titeländerung")
        let visited = app.switches["Schon besucht"]
        XCTAssertTrue(visited.waitForExistence(timeout: 5))
        let visitedControl = revealVisitedToggle(app, visited, name: "Besucht aktivieren")
        XCTAssertEqual(visited.value as? String, "0", "Die Fixture startet mit einem unbesuchten Ort")
        XCTAssertEqual(visitedControl.value as? String, "0")
        tapTrack(visitedControl)
        waitForSwitchValue(visitedControl, "1", name: "Besucht wird über den echten Toggle aktiviert")
        XCTAssertEqual(visited.value as? String, "1", "Das äußere AX-Label übernimmt den neuen Zustand")
        let afterActivate = XCTAttachment(screenshot: app.screenshot())
        afterActivate.name = "Besucht aktivieren-nach-Tap"
        afterActivate.lifetime = .keepAlways
        add(afterActivate)
        attachAX(app, name: "Besucht aktivieren-nach-Tap")
        app.buttons["PlaceEditor-Save"].tap()
        XCTAssertTrue(app.buttons["Bearbeiten"].waitForExistence(timeout: 5))
        let visitedUndo = app.buttons["besucht-rueckgaengig"]
        XCTAssertTrue(visitedUndo.waitForExistence(timeout: 5))
        let visitedText = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[cd] 'besucht'")).firstMatch
        XCTAssertTrue(visitedText.waitForExistence(timeout: 5))

        // Persisted visited state must survive a relaunch before undo is attempted.
        app.buttons["Schließen"].tap()
        XCTAssertTrue(app.mapScreen.waitForExistence(timeout: 5))
        app.terminate()
        app.launch()
        XCTAssertTrue(app.mapScreen.waitForExistence(timeout: 8))
        app.showAllMapDays()
        let relaunchedQAPlaceRow = app.buttons["place-row-qa-oldtown"]
        let relaunchedPlacesList = app.descendants(matching: .any).matching(identifier: "map-places-list").firstMatch
        XCTAssertTrue(relaunchedPlacesList.waitForExistence(timeout: 5), "Die benannte Ortsliste muss nach Relaunch erreichbar sein")
        let relaunchedQAPlaceDetails = app.buttons["place-details-qa-oldtown"]
        for _ in 0..<8 where !relaunchedQAPlaceDetails.isHittable { relaunchedPlacesList.swipeDown() }
        XCTAssertTrue(relaunchedQAPlaceRow.waitForExistence(timeout: 8), "Nach Relaunch muss dieselbe QA-Ortszeile nach dem Rückscrollen erreichbar sein")
        XCTAssertTrue(relaunchedQAPlaceDetails.waitForExistence(timeout: 5), "Die Detailaktion derselben QA-Ortszeile muss nach Relaunch erreichbar sein")
        XCTAssertEqual(relaunchedQAPlaceDetails.label, "Details zu Altstädter Ring")
        XCTAssertTrue(relaunchedQAPlaceDetails.isHittable, "Dieselbe Detailaktion muss nach dem Rückscrollen sichtbar sein")
        relaunchedQAPlaceDetails.tap()
        XCTAssertTrue(app.buttons["Bearbeiten"].waitForExistence(timeout: 5))
        let persistedUndo = app.buttons["besucht-rueckgaengig"]
        XCTAssertTrue(persistedUndo.waitForExistence(timeout: 5), "Besucht bleibt nach Relaunch erhalten")
        let persistedText = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[cd] 'besucht'")).firstMatch
        XCTAssertTrue(persistedText.waitForExistence(timeout: 5), "Besucht-Text bleibt nach Relaunch erhalten")

        // Explicit undo: inspect the current detail, open editor again, turn it off, save.
        openPlaceEditor(app)
        let undoVisited = app.switches["Schon besucht"]
        XCTAssertTrue(undoVisited.waitForExistence(timeout: 5))
        let undoControl = revealVisitedToggle(app, undoVisited, name: "Besucht zurücknehmen")
        XCTAssertEqual(undoVisited.value as? String, "1")
        XCTAssertEqual(undoControl.value as? String, "1")
        tapTrack(undoControl)
        waitForSwitchValue(undoControl, "0", name: "Rückgängigmachen erfolgt über den aktuellen UI-Zustand")
        XCTAssertEqual(undoVisited.value as? String, "0", "Das äußere AX-Label übernimmt den Undo-Zustand")
        let afterUndo = XCTAttachment(screenshot: app.screenshot())
        afterUndo.name = "Besucht zurücknehmen-nach-Tap"
        afterUndo.lifetime = .keepAlways
        add(afterUndo)
        attachAX(app, name: "Besucht zurücknehmen-nach-Tap")
        app.buttons["PlaceEditor-Save"].tap()
        XCTAssertTrue(app.buttons["Bearbeiten"].waitForExistence(timeout: 5))
        let undoneTrack = app.descendants(matching: .any).matching(identifier: "Besucht-Spur").firstMatch
        XCTAssertTrue(undoneTrack.waitForExistence(timeout: 5))
        XCTAssertEqual(undoneTrack.label, "Als besucht markieren", "Der Besuch ist über den aktuellen Toggle zurückgenommen")

        // Keep the nested sheet path usable after the round trip with the device turned both ways.
        for orientation in [UIDeviceOrientation.landscapeLeft, .landscapeRight, .portrait] {
            rotate(app, orientation)
            XCTAssertTrue(app.buttons["Schließen"].isHittable)
        }
        app.buttons["Schließen"].tap()
        XCTAssertTrue(app.mapScreen.waitForExistence(timeout: 5))
    }

    func testMemoriesJourneyRotatesAndDismisses() throws {
        defer { restorePortrait() }
        let app = try launchFixture(today: "2026-10-10", demoMemories: true)
        let album = app.buttons["native-tab-album"]
        XCTAssertTrue(album.waitForExistence(timeout: wait))
        album.tap()
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "Reiseerinnerungen").firstMatch.waitForExistence(timeout: 5))
        for orientation in [UIDeviceOrientation.landscapeLeft, .landscapeRight, .portrait] {
            rotate(app, orientation)
            XCTAssertTrue(app.buttons["native-tab-album"].isHittable)
        }
        app.buttons["native-tab-plan"].tap()
        XCTAssertTrue(app.buttons["native-tab-plan"].isSelected)
    }

    func testMemoriesPhotoPullAndNestedReturn() throws {
        defer { restorePortrait() }
        let app = try launchFixture(today: "2026-10-10", demoMemories: true)
        let album = app.buttons["native-tab-album"]
        XCTAssertTrue(album.waitForExistence(timeout: wait))
        album.tap()
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "Reiseerinnerungen").firstMatch.waitForExistence(timeout: 5))

        let stackedPhoto = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Foto von Letná'" )).firstMatch
        XCTAssertTrue(stackedPhoto.waitForExistence(timeout: 5), "Das Demo-Stapelfoto muss im Erinnerungsrückblick erreichbar sein")
        reveal(stackedPhoto, in: app)
        stackedPhoto.tap()
        let viewerPhoto = app.images["Foto von Letná"].firstMatch
        XCTAssertTrue(viewerPhoto.waitForExistence(timeout: 5))
        let close = app.buttons["Foto schließen"]
        XCTAssertTrue(close.waitForExistence(timeout: 5))

        let reduceMotion = ProcessInfo.processInfo.environment["ALBUM_QA_REDUCE_MOTION"] == "1"
        if reduceMotion {
            // PhotoViewer disables its pull gesture for Reduce Motion; X is the supported close path.
            attachAX(app, name: "Memories-Viewer-ReduceMotion-vor-X")
            close.tap()
            XCTAssertTrue(stackedPhoto.waitForExistence(timeout: 5), "X muss im Reduce-Motion-Zweig zum Erinnerungsstapel zurückkehren")
        } else {
            let beforeShortPull = XCTAttachment(screenshot: app.screenshot())
            beforeShortPull.name = "Memories-Viewer-vor-kurzem-Pull"
            beforeShortPull.lifetime = .keepAlways
            add(beforeShortPull)
            attachAX(app, name: "Memories-Viewer-vor-kurzem-Pull")

            let shortStart = viewerPhoto.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            shortStart.press(forDuration: 0.1,
                             thenDragTo: shortStart.withOffset(CGVector(dx: 0, dy: 60)),
                             withVelocity: .slow,
                             thenHoldForDuration: 0)
            sleep(1)
            XCTAssertTrue(close.exists, "Ein kurzer Pull darf den Memories-Viewer nicht schließen")
            XCTAssertTrue(viewerPhoto.exists, "Das Foto muss nach dem abgebrochenen Pull sichtbar bleiben")
            let afterShortPull = XCTAttachment(screenshot: app.screenshot())
            afterShortPull.name = "Memories-Viewer-nach-kurzem-Pull"
            afterShortPull.lifetime = .keepAlways
            add(afterShortPull)
            attachAX(app, name: "Memories-Viewer-nach-kurzem-Pull")

            let fullStart = viewerPhoto.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            fullStart.press(forDuration: 0.1,
                            thenDragTo: fullStart.withOffset(CGVector(dx: 0, dy: 220)),
                            withVelocity: .slow,
                            thenHoldForDuration: 0)
            let viewerClosed = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: close)
            wait(for: [viewerClosed], timeout: 5)
            XCTAssertFalse(close.exists, "Der vollständige Pull muss den Vollbildviewer schließen")
            XCTAssertTrue(stackedPhoto.waitForExistence(timeout: 5), "Ein vollständiger Pull muss zum Erinnerungsstapel zurückkehren")
        }

        // Re-open and verify the explicit X path independently from the pull path.
        stackedPhoto.tap()
        XCTAssertTrue(app.buttons["Foto schließen"].waitForExistence(timeout: 5))
        app.buttons["Foto schließen"].tap()
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "Reiseerinnerungen").firstMatch.exists)

        // Erinnerungsort öffnen und das verschachtelte Ortsdetail wieder schließen.
        let place = app.buttons["Ort ansehen: Letná"]
        reveal(place, in: app)
        XCTAssertTrue(place.waitForExistence(timeout: 5))
        place.tap()
        XCTAssertTrue(app.buttons["Bearbeiten"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Schließen"].isHittable)
        app.buttons["Schließen"].tap()
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "Reiseerinnerungen").firstMatch.exists)

        app.buttons["native-tab-plan"].tap()
        XCTAssertTrue(app.buttons["native-tab-plan"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["native-tab-plan"].isSelected)
    }

    func testLargeTypeMapAndEditorJourney() throws {
        defer { restorePortrait() }
        let app = try launchFixture(startTab: "Karte", largeType: true)
        XCTAssertTrue(app.mapScreen.waitForExistence(timeout: wait))
        app.showAllMapDays()

        let placesList = app.descendants(matching: .any).matching(identifier: "map-places-list").firstMatch
        XCTAssertTrue(placesList.waitForExistence(timeout: 5), "Ortsliste in der halben Ansicht")
        XCTAssertGreaterThanOrEqual(placesList.frame.height, 100, "Der Kopf muss Platz für die Orte lassen")
        let listToggle = app.buttons["Liste ausklappen"]
        XCTAssertTrue(listToggle.waitForExistence(timeout: 5))
        listToggle.tap()
        XCTAssertTrue(placesList.waitForExistence(timeout: 5), "Ortsliste nach dem Ausklappen")

        let qaPlaceDetails = app.buttons["place-details-qa-oldtown"]
        /// Der Teil der Liste über dem festen Knopf „Karte wieder anzeigen“. Der Rahmen der Liste reicht bis darunter.
        func freeList() -> CGRect {
            let frame = placesList.frame
            let button = app.buttons["map-show-map"]
            guard button.exists else { return frame }
            return CGRect(x: frame.minX, y: frame.minY, width: frame.width, height: max(0, button.frame.minY - frame.minY))
        }
        func revealQADetails(_ phase: String) {
            var trace: [String] = []
            func dragPlaces(by deltaY: CGFloat, viewport: CGRect) {
                let window = app.windows.firstMatch.frame
                var safeViewport = viewport.intersection(window)
                let overlay = app.descendants(matching: .any).matching(identifier: "AdditionalDimmingOverlay").firstMatch
                if overlay.exists {
                    let overlayFrame = overlay.frame
                    let overlapsHorizontally = overlayFrame.maxX > safeViewport.minX && overlayFrame.minX < safeViewport.maxX
                    let coversBottom = overlayFrame.minY > safeViewport.minY &&
                        overlayFrame.minY < safeViewport.maxY &&
                        overlayFrame.maxY >= safeViewport.maxY
                    if overlapsHorizontally && coversBottom {
                        safeViewport = CGRect(x: safeViewport.minX,
                                              y: safeViewport.minY,
                                              width: safeViewport.width,
                                              height: overlayFrame.minY - safeViewport.minY - 12)
                    }
                }
                guard viewport.width.isFinite, viewport.height.isFinite, viewport.width > 0, viewport.height > 0,
                      safeViewport.width.isFinite, safeViewport.height.isFinite,
                      safeViewport.width > 0, safeViewport.height > 0 else {
                    trace.append("drag skipped originalViewport=\(viewport) safeViewport=\(safeViewport)")
                    return
                }
                let maxDistance = safeViewport.height * 0.6
                guard maxDistance >= 36 else {
                    trace.append("drag skipped safeViewportTooSmall originalViewport=\(viewport) safeViewport=\(safeViewport)")
                    return
                }
                let startY: CGFloat = deltaY < 0 ? 0.8 : 0.2
                let startAbsoluteY = safeViewport.minY + safeViewport.height * startY
                let listFrame = placesList.frame
                let startNormalizedY = (startAbsoluteY - listFrame.minY) / listFrame.height
                let start = placesList.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: startNormalizedY))
                let bounded = min(max(abs(deltaY), 36), maxDistance)
                let signed = deltaY < 0 ? -bounded : bounded
                start.press(forDuration: 0.05,
                            thenDragTo: start.withOffset(CGVector(dx: 0, dy: signed)),
                            withVelocity: .slow,
                            thenHoldForDuration: 0)
                trace.append("drag dy=\(signed) startY=\(startY) startAbsoluteY=\(startAbsoluteY) originalViewport=\(viewport) safeViewport=\(safeViewport)")
            }
            func addScreenshot(_ suffix: String) {
                let screenshot = XCTAttachment(screenshot: app.screenshot())
                screenshot.name = "Large-Type-\(phase)-\(suffix)"
                screenshot.lifetime = .keepAlways
                add(screenshot)
            }
            addScreenshot("start")
            for attempt in 0..<14 {
                // Noch nicht geladene Lazy-Zeilen haben weder Rahmen noch Tippfläche.
                let exists = qaPlaceDetails.exists
                let hittable = exists && qaPlaceDetails.isHittable
                if hittable { break }
                let viewport = freeList()
                let target = exists ? qaPlaceDetails.frame : .null
                let overlay = app.descendants(matching: .any).matching(identifier: "AdditionalDimmingOverlay").firstMatch
                let overlayFrame = overlay.exists ? String(describing: overlay.frame) : "absent"
                trace.append("attempt \(attempt): viewport=\(viewport) target=\(target) exists=\(exists) hittable=\(hittable) overlay=\(overlayFrame)")
                if exists {
                    if target.minY < viewport.minY {
                        dragPlaces(by: viewport.minY - target.minY + 12, viewport: viewport)
                        continue
                    }
                    if target.maxY > viewport.maxY {
                        dragPlaces(by: -(target.maxY - viewport.maxY + 12), viewport: viewport)
                        continue
                    }
                }
                // Altstädter Ring steht am ersten Tag. Fehlt die Lazy-Zeile, liegt sie weiter oben.
                placesList.swipeDown()
            }
            let finalViewport = placesList.frame
            let finalTarget = qaPlaceDetails.exists ? qaPlaceDetails.frame : .null
            trace.append("final: viewport=\(finalViewport) target=\(finalTarget) exists=\(qaPlaceDetails.exists) hittable=\(qaPlaceDetails.isHittable)")
            let traceAttachment = XCTAttachment(string: trace.joined(separator: "\n"))
            traceAttachment.name = "Large-Type-\(phase)-Reveal-Trace"
            traceAttachment.lifetime = .keepAlways
            add(traceAttachment)
            if !qaPlaceDetails.isHittable {
                addScreenshot("failed")
            }
        }
        for (orientation, name) in [
            (UIDeviceOrientation.portrait, "Portrait")
        ] {
            rotate(app, orientation)
            let collapseButton = app.buttons["Liste einklappen"]
            XCTAssertTrue(collapseButton.waitForExistence(timeout: 5), "Liste einklappen muss in \(name) erreichbar sein")
            XCTAssertTrue(collapseButton.isHittable, "Liste einklappen muss in \(name) hittable sein")
            XCTAssertGreaterThanOrEqual(collapseButton.frame.width, 44, "Liste einklappen muss in \(name) mindestens 44pt breit sein")
            XCTAssertGreaterThanOrEqual(collapseButton.frame.height, 44, "Liste einklappen muss in \(name) mindestens 44pt hoch sein")
            let organize = app.buttons["Ordnen"]
            XCTAssertTrue(organize.waitForExistence(timeout: 5), "Ordnen muss in \(name) erreichbar sein")
            XCTAssertTrue(organize.isHittable, "Ordnen muss in \(name) hittable sein")
            XCTAssertGreaterThanOrEqual(organize.frame.width, 44, "Ordnen muss in \(name) mindestens 44pt breit sein")
            XCTAssertGreaterThanOrEqual(organize.frame.height, 44, "Ordnen muss in \(name) mindestens 44pt hoch sein")
            XCTAssertGreaterThanOrEqual(placesList.frame.height, 100, "Die Large-Type-Liste muss in \(name) sichtbar nutzbare Höhe haben")
            revealQADetails(name + "-vor-Menue")
            XCTAssertTrue(qaPlaceDetails.waitForExistence(timeout: 8), "Die QA-Detailaktion muss in \(name) im gemeinsamen Listen-ScrollView existieren")
            XCTAssertTrue(qaPlaceDetails.isHittable, "Die QA-Detailaktion muss in \(name) vor dem Menü sichtbar sein")
            // Den Bearbeitungsmodus im selben Blatt öffnen und wieder schließen.
            organize.tap()
            XCTAssertTrue(app.buttons["Fertig"].waitForExistence(timeout: 5))
            app.buttons["Fertig"].tap()
            XCTAssertGreaterThanOrEqual(placesList.frame.height, 100, "Die Large-Type-Liste muss in \(name) sichtbar nutzbare Höhe haben")
            let planDays = app.buttons["Tage planen"]
            // Ein Wisch über die ganze Liste kann auf dem festen Knopf beginnen und bewegt dann nichts.
            func dragUp() {
                let free = freeList()
                let origin = app.coordinate(withNormalizedOffset: .zero)
                origin.withOffset(CGVector(dx: free.midX, dy: free.minY + free.height * 0.85))
                    .press(forDuration: 0.05,
                           thenDragTo: origin.withOffset(CGVector(dx: free.midX, dy: free.minY + free.height * 0.1)),
                           withVelocity: .fast, thenHoldForDuration: 0)
            }
            // Die erste Zeile ist geladen. Nach dem Ziehen liegt sie höher oder ist schon entladen.
            XCTAssertTrue(qaPlaceDetails.waitForExistence(timeout: 5), "Nach dem Ordnen beginnt die Liste wieder oben")
            let before = qaPlaceDetails.frame
            dragUp()
            let after = qaPlaceDetails.exists ? qaPlaceDetails.frame : .null
            XCTAssertTrue(after.isNull || after.minY < before.minY - 20,
                          "Die Liste muss nach dem Ordnen scrollen: vorher \(before), nachher \(after), frei \(freeList()), Liste \(placesList.frame)")
            for _ in 0..<20 where !(planDays.exists && planDays.isHittable) { dragUp() }
            XCTAssertTrue(planDays.waitForExistence(timeout: 5), "Tage planen muss in \(name) erreichbar sein")
            XCTAssertTrue(planDays.isHittable, "Tage planen muss in \(name) hittable sein: \(planDays.frame), frei \(freeList())")
            revealQADetails(name + "-nach-Menue")
            XCTAssertTrue(qaPlaceDetails.waitForExistence(timeout: 8), "Die QA-Detailaktion muss in \(name) im gemeinsamen Listen-ScrollView existieren")
            XCTAssertTrue(qaPlaceDetails.isHittable, "Die QA-Detailaktion muss in \(name) nach begrenztem Rückscrollen sichtbar sein")
            attachAX(app, name: "Large-Type-\(name)")
            let screenshot = XCTAttachment(screenshot: app.screenshot())
            screenshot.name = "Large-Type-\(name)"
            screenshot.lifetime = .keepAlways
            add(screenshot)
        }

        revealQADetails("Portrait-Editor")
        XCTAssertTrue(qaPlaceDetails.waitForExistence(timeout: 8), "Die konkrete QA-Detailaktion muss nach dem Listen-Rückscrollen erreichbar sein")
        XCTAssertEqual(qaPlaceDetails.label, "Details zu Altstädter Ring")
        XCTAssertTrue(qaPlaceDetails.isHittable, "Die konkrete QA-Detailaktion muss sichtbar sein")
        let qaPlaceRow = app.buttons["place-row-qa-oldtown"]
        XCTAssertTrue(qaPlaceRow.waitForExistence(timeout: 8), "Die QA-Zeile muss nach dem gezielten Scrollen exponiert sein")
        XCTAssertTrue(qaPlaceRow.label.contains("Altstädter Ring"), "Der Titel der QA-Zeile muss im AX-Label erreichbar bleiben")
        XCTAssertTrue(qaPlaceRow.label.contains("Sehenswert"), "Die Metadaten der QA-Zeile müssen im AX-Label erreichbar bleiben")
        qaPlaceDetails.tap()
        openPlaceEditor(app)
        let title = app.textFields["PlaceEditor-Title"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        XCTAssertTrue(title.isHittable, "Der Editor-Titel muss in Large Type erreichbar bleiben")
        let cancel = app.buttons["PlaceEditor-Cancel"].exists ? app.buttons["PlaceEditor-Cancel"] : app.buttons["Abbrechen"]
        XCTAssertTrue(cancel.waitForExistence(timeout: 5), "Der Editor muss einen eindeutigen Abbrechen-Button exponieren")
        XCTAssertTrue(cancel.isHittable, "Abbrechen muss in Large Type hittable sein")
        cancel.tap()
        XCTAssertTrue(app.buttons["Bearbeiten"].waitForExistence(timeout: 5), "Abbrechen muss zum Ortsdetail zurückkehren")
    }
}
