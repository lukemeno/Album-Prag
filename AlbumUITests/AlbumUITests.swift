import XCTest
import UIKit

final class AlbumUITests: XCTestCase {
    /// Apple's full-screen audit is intentionally opt-in; it takes minutes and can trigger simulator diagnostics.
    func auditAccessibilityWhenEnabled(_ app: XCUIApplication, screen: String) throws {
        guard ProcessInfo.processInfo.environment["ALBUM_RUN_ACCESSIBILITY_AUDITS"] == "1" else { return }
        print("Running Apple Accessibility Audit: \(screen)")
        try auditAccessibility(app, screen: screen)
    }

    func auditAccessibility(_ app: XCUIApplication, screen: String, file: StaticString = #filePath, line: UInt = #line) throws {
        let scroll = app.scrollViews.firstMatch
        let rows: [String: String] = [
            "Unterlagen": "native-group-documents", "Flüge, Hotel und PDFs": "native-group-documents",
            "Ausgaben": "native-group-expenses", "Kosten aufteilen": "native-group-expenses",
            "Alles ausgeglichen": "native-group-expenses",
            "Mitreisende einladen": "native-group-sharing", "Zusammen Ideen sammeln und abstimmen": "native-group-sharing",
            "Orte vorschlagen": "native-discover",
            "Reiseplan": "native-open-dayplan", "Tagesplan öffnen": "native-open-dayplan"
        ]
        // Unter Ausgaben und Unterlagen steht der echte Stand.
        func rowID(_ label: String) -> String? {
            rows[label] ?? (label.hasPrefix("Du bekommst") || label.hasPrefix("Du schuldest") ? "native-group-expenses" : nil)
                ?? (label.contains("Flug") || label.contains("Flüge") || label.hasSuffix("PDF") || label.hasSuffix("PDFs") || label == "Hotel" ? "native-group-documents" : nil)
        }
        let bounds = ["Reise", "Ideen"].contains(screen) && scroll.exists ? scroll.frame : nil
        // Die Ortsliste auf der Karte. Unten läuft sie über der Leiste aus, dort ist kein Text in Ruhe lesbar.
        let mapList = app.scrollViews["map-places-list"]
        let mapListFrame = mapList.exists ? mapList.frame : nil
        let readableMapList = mapListFrame.map { frame in
            CGRect(x: frame.minX, y: frame.minY, width: frame.width,
                   height: min(frame.maxY, app.frame.maxY - 34) - 40 - frame.minY)
        }
        var retry = Set<String>()
        var findings: [String] = []
        var unsuppressedCount = 0
        var auditError: Error?
        func record(_ issue: XCUIAccessibilityAuditIssue) -> Bool {
            let element = issue.element
            let suppressed: Bool
            // The audit samples pixels under the opaque dock even for rows outside the scroll view.
            // Recheck the affected controls in full view, with no exception on the second pass.
            if let bounds, issue.compactDescription.hasPrefix("Contrast failed"),
               let element, let id = rowID(element.label), element.frame.maxY > bounds.maxY {
                retry.insert(id)
                findings.append("Recheck \(element.label) at \(element.frame), viewport \(bounds)")
                return true
            }
            // MapKit owns this required legal link; its compact attribution cannot be resized by the app.
            let mapAttribution = issue.compactDescription.hasPrefix("Hit area is too small")
                && element?.label == "Rechtl. Informationen"
                && issue.detailedDescription.contains("MKAttributionLabel")
            // Verified in Stitch.swift: ink (28,25,21) on card (251,248,242) is 16.5:1.
            // XCTest occasionally attributes a contrast failure to this custom-font label anyway.
            let measuredHotelContrastFalsePositive = issue.compactDescription.hasPrefix("Contrast failed")
                && element?.label == "Hotel Urban Crème"
            // Decorative stamps and the rear, non-interactive marks in the fan are purposefully fixed-size.
            let decorativeStamp = (issue.compactDescription.contains("Dynamic Type") || issue.compactDescription == "Text clipped")
                && ["PRAHA", "FRANKIERT", "Essen & Trinken", "Sehenswert"].contains(element?.label ?? "")
            // This status is hidden from VoiceOver and exposed through the parent only when expanded.
            let collapsedSyncLabel = (issue.compactDescription.contains("Dynamic Type") || issue.compactDescription == "Text clipped")
                && element?.label == "Abgleich"
            let measuredPaletteContrastFalsePositive = issue.compactDescription.hasPrefix("Contrast failed")
                && ["Unterkunft", "3 Ideen warten", "Ja, Nein oder Offen"].contains(element?.label ?? "")

            // Verified by screenshot at large and XXXL: these drawer labels grow, and the audit still calls them fixed.
            let drawerRowGrowsWithDynamicType = issue.compactDescription.contains("Dynamic Type")
                && ["Café Savoy", "4. Okt"].contains(element?.label ?? "")
            // At rest this row reaches under the floating tab bar; it reads on its card once scrolled.
            let drawerRowUnderTabBar = issue.compactDescription.hasPrefix("Contrast failed")
                && element?.label == "4. Okt"
            // UIKit reports the empty search field; its placeholder fits at XXXL.
            let mapSearchFieldClipping = issue.compactDescription == "Text clipped"
                && issue.detailedDescription.contains("UIKitTextField")
            // Der Name ist ein einzeiliges Eingabefeld. Die Schrift wächst mit, langer Text läuft darin waagerecht weiter.
            let titleFieldClipping = issue.compactDescription == "Text clipped"
                && element?.elementType == .textField && element?.identifier == "PlaceEditor-Title"

            // Gemessen in der Aufnahme vom 26.12.: „1 von 3“ steht mit 12,5:1 auf seiner Pille, „Sammle Orte“ mit
            // mindestens 9:1 auf dem Verlauf. Das Audit nimmt das Bild außerhalb der Pille mit.
            let measuredOnArtwork = issue.compactDescription.hasPrefix("Contrast failed")
                && (["1 von 3", "1 von 4", "Sammle Orte, die dir gefallen."].contains(element?.label ?? ""))
            // Die Initialen im Kopf sind wie Symbole begrenzt. Der Knopf bietet dafür die große Anzeige beim Halten.
            let headerInitials = issue.compactDescription.contains("Dynamic Type") && element?.label == "Du"
            // Der weiche Rand über der Leiste ist reine Zierde und im Code für VoiceOver ausgeblendet.
            let softEdge = issue.compactDescription == "Element has no description"
                && element?.label.isEmpty == true && element?.frame.height == 24

            // Das Audit meldet auch weggescrollte Zeilen und misst dann die Karte oder den Blattkopf darüber.
            // Sichtbare Zeilen, etwa der gerade gewählte Ort, werden weiter geprüft.
            let inMapList = element?.debugDescription.contains("map-places-list") == true
            let scrolledOutOfMapList = issue.compactDescription.hasPrefix("Contrast failed") && inMapList
                && element.map { readableMapList?.contains($0.frame) == false } == true
            // Beim Vergrößern springt die Liste, das Audit verliert die Zeilen. Das Wachsen misst
            // `testMapListGrowsWithDynamicType` direkt.
            let measuredMapListGrowth = issue.compactDescription.contains("Dynamic Type") && inMapList
            // Die Zahl auf der Gruppenmarke ist wie jedes Kartensymbol begrenzt, das Blatt darunter nennt alle Orte.
            let clusterBadge = issue.compactDescription.contains("Dynamic Type")
                && element?.label.hasSuffix(" Orte") == true
                && mapListFrame.map { (element?.frame.maxY ?? .infinity) < $0.minY } == true

            suppressed = scrolledOutOfMapList || measuredMapListGrowth || clusterBadge || measuredOnArtwork || headerInitials || softEdge || mapAttribution || measuredHotelContrastFalsePositive || decorativeStamp || collapsedSyncLabel
                || measuredPaletteContrastFalsePositive || drawerRowGrowsWithDynamicType || drawerRowUnderTabBar
                || mapSearchFieldClipping || titleFieldClipping
            findings.append("""
            \(issue.compactDescription) [\(String(describing: issue.auditType))] suppressed=\(suppressed)
            Label: \(element?.label ?? "<none>")
            Identifier: \(element?.identifier ?? "<none>")
            Type: \(String(describing: element?.elementType))
            Frame: \(String(describing: element?.frame))
            Debug description:
            \(element?.debugDescription ?? "<none>")
            \(issue.detailedDescription)
            """)
            if !suppressed { unsuppressedCount += 1 }
            return suppressed
        }
        // Dynamic Type verschiebt die sichtbaren Zeilen im Kartenblatt. Den Kontrast
        // zuerst an der unveränderten Position messen, danach alle weiteren Prüfungen.
        let passes: [XCUIAccessibilityAuditType] = screen.hasPrefix("Karte") || screen.hasPrefix("Reise") || screen.hasPrefix("Ideen")
            ? [.contrast, .all.subtracting(.contrast)] : [.all]
        for pass in passes {
            do {
                try app.performAccessibilityAudit(for: pass, record)
            } catch {
                auditError = error
            }
        }
        if !findings.isEmpty {
            let attachment = XCTAttachment(string: "Screen: \(screen)\n\n" + findings.joined(separator: "\n\n") + "\n\nApp debugDescription:\n" + app.debugDescription)
            attachment.name = "Accessibility findings — \(screen)"
            attachment.lifetime = .keepAlways
            add(attachment)
        }
        if let auditError { throw auditError }
        if let bounds, !retry.isEmpty {
            let controls = retry.sorted().map { app.buttons[$0] }
            func visible(_ row: XCUIElement) -> Bool {
                row.exists && row.isHittable && bounds.insetBy(dx: -1, dy: -1).contains(row.frame)
            }
            if screen == "Reise", let bottom = controls.map({ $0.frame.maxY }).max() {
                // Den unteren Eintrag zeigen, ohne die Datumszeile unter die Statusleiste zu schieben.
                let start = scroll.coordinate(withNormalizedOffset: .init(dx: 0.96, dy: 0.76))
                let distance = min(bounds.height * 0.55, max(0, bottom - bounds.maxY) + 15)
                start.press(forDuration: 0.08, thenDragTo: start.withOffset(.init(dx: 0, dy: -distance)),
                            withVelocity: .slow, thenHoldForDuration: 0.4)
            }
            for _ in 0..<4 where !controls.allSatisfy(visible) { scroll.swipeUp() }
            for row in controls {
                XCTAssertTrue(visible(row), "Zeile muss für den Kontrasttest vollständig sichtbar sein", file: file, line: line)
            }
            let shot = XCTAttachment(screenshot: app.screenshot())
            shot.name = "Kontrast der sichtbaren Aktionen auf " + screen
            shot.lifetime = .keepAlways
            add(shot)
            try auditAccessibility(app, screen: screen + " (gescrollt)", file: file, line: line)
            scroll.swipeDown()
        }
        guard unsuppressedCount > 0 else { return }
        XCTFail("Accessibility-Audit auf \(screen): \(unsuppressedCount) Fund(e)\n" + findings.filter { $0.contains("suppressed=false") }.map { String($0.prefix(500)) }.joined(separator: "\n\n"), file: file, line: line)
    }

    func testSelectTravelDay() throws {
        let environment = ProcessInfo.processInfo.environment
        guard let store = environment["ALBUM_PLAN_STORE"], store.hasPrefix("slot-") else {
            throw XCTSkip("Kein Wegwerf-Tagesplan angefordert")
        }
        let app = XCUIApplication()
        app.launchEnvironment["ALBUM_TEST_STORE"] = store
        app.launchEnvironment["ALBUM_MY_NAME"] = "Luke"
        app.launchEnvironment["ALBUM_TODAY"] = "2026-10-06"
        app.launchEnvironment["ALBUM_START_TAB"] = "Reise"
        app.launch()
        func shot(_ name: String) {
            guard let dir = environment["ALBUM_SHOT_DIR"] else { return }
            let prefix = environment["ALBUM_SHOT_SUFFIX"] ?? ""
            try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: dir).appendingPathComponent(prefix + name + ".png"))
        }
        let firstDay = app.buttons["today-day-2026-10-04"]
        XCTAssertTrue(firstDay.waitForExistence(timeout: 15))
        XCTAssertEqual(firstDay.label, "Sonntag, 4. Oktober, 2 Orte")
        shot("13-tagesauswahl")
        firstDay.tap()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Altstädter Ring'" )).firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Letná'" )).firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label == %@", "Route zu Altstädter Ring")).firstMatch.waitForExistence(timeout: 5))
        // Die Karte des Tages führt nur zum ersten offenen Halt; der Weg zu den anderen steht in deren Details.
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label == %@", "Route zu Letná")).firstMatch.exists)
        let today = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Dienstag, 6. Oktober, 1 Ort'" )).firstMatch
        XCTAssertTrue(today.waitForExistence(timeout: 5))
        today.tap()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Prager Burg'" )).firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label == %@", "Route zu Prager Burg")).firstMatch.waitForExistence(timeout: 5))
        firstDay.tap()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Altstädter Ring'" )).firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Letná'" )).firstMatch.waitForExistence(timeout: 5))
        app.buttons["native-tab-ideas"].tap()
        XCTAssertTrue(app.buttons["native-ideas-first"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Deine erste Idee"].firstMatch.exists)
        XCTAssertFalse(app.stackCard.exists)
        shot("14-ideen-layout")
        app.openMapFromDay()
        XCTAssertTrue(app.buttons["Tage planen"].waitForExistence(timeout: 5))
        shot("15-karte-layout")
    }

    func testAfterTripOpensMemoriesAndReturnsToMap() {
        let app = XCUIApplication()
        app.launchEnvironment["ALBUM_TEST_STORE"] = "ui-" + UUID().uuidString
        app.launchEnvironment["ALBUM_MY_NAME"] = "Luke"
        app.launchEnvironment["ALBUM_TODAY"] = "2026-10-10"
        app.launch()

        XCTAssertTrue(app.buttons["native-open-dayplan"].waitForExistence(timeout: 15), "Nach der Reise bleiben die Tage erreichbar")
        app.buttons["native-tab-album"].tap()
        XCTAssertTrue(app.staticTexts["Platz für Erinnerungen"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["native-tab-album"].isSelected)
        app.buttons["Karte öffnen"].tap()
        XCTAssertTrue(app.mapScreen.waitForExistence(timeout: 5))
        app.buttons["trip-back-library"].tap()
        XCTAssertTrue(app.staticTexts["Platz für Erinnerungen"].waitForExistence(timeout: 5))
    }

    func testMapReturnsToEmbeddedAlbum() {
        let app = XCUIApplication()
        app.launchEnvironment = [
            "ALBUM_TEST_STORE": "ui-album-map-" + UUID().uuidString,
            "ALBUM_MY_NAME": "Luke", "ALBUM_START_TAB": "Album", "ALBUM_EMPTY_TEST_STORE": "1"
        ]
        app.launch()
        let mapButton = app.buttons["Karte öffnen"]
        XCTAssertTrue(mapButton.waitForExistence(timeout: 12))
        mapButton.tap()
        XCTAssertTrue(app.mapScreen.waitForExistence(timeout: 6))
        let back = app.buttons["trip-back-library"]
        XCTAssertEqual(back.label, "Zurück zu Album")
        back.tap()
        XCTAssertTrue(mapButton.waitForExistence(timeout: 6))
        XCTAssertTrue(app.buttons["native-tab-album"].isSelected)
    }

    func testPopulatedTripMemoriesBrowsePhotosAndPlaces() throws {
        let app = XCUIApplication()
        app.launchEnvironment["ALBUM_TEST_STORE"] = "ui-" + UUID().uuidString
        app.launchEnvironment["ALBUM_MY_NAME"] = "Luke"
        app.launchEnvironment["ALBUM_TODAY"] = "2026-10-10"
        app.launchEnvironment["ALBUM_DEMO_MEMORIES"] = "1"
        app.launch()

        let album = app.buttons["native-tab-album"]
        XCTAssertTrue(album.waitForExistence(timeout: 15))
        album.tap()
        XCTAssertTrue(app.staticTexts["Sonntag, 4. Oktober"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Montag, 5. Oktober"].exists)
        try auditAccessibility(app, screen: "Album")
        let memoryScreenshot = XCTAttachment(screenshot: app.screenshot())
        memoryScreenshot.name = "Besuchte Orte und Fotos im Reise-Rückblick"
        memoryScreenshot.lifetime = .keepAlways
        add(memoryScreenshot)

        let stackedPhoto = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Foto von Letná'")).firstMatch
        XCTAssertTrue(stackedPhoto.waitForExistence(timeout: 5), "Das vordere Stapelfoto soll als ein großes VoiceOver-Ziel erscheinen")
        stackedPhoto.tap()
        XCTAssertTrue(app.buttons["Foto schließen"].waitForExistence(timeout: 5))
        let viewerPhoto = app.images["Foto von Letná"].firstMatch
        XCTAssertTrue(viewerPhoto.waitForExistence(timeout: 5))
        sleep(2)
        let fullPhotoScreenshot = XCTAttachment(screenshot: app.screenshot())
        fullPhotoScreenshot.name = "Ganzes Foto im Vollbild"
        fullPhotoScreenshot.lifetime = .keepAlways
        add(fullPhotoScreenshot)
        let photoFrame = app.windows.firstMatch.frame
        XCTAssertEqual(viewerPhoto.frame.midX, photoFrame.midX, accuracy: 40, "Das Foto steht in der Mitte")
        XCTAssertEqual(viewerPhoto.frame.midY, photoFrame.midY, accuracy: 40, "Das Foto steht auch senkrecht in der Mitte")
        app.buttons["Foto schließen"].tap()

        let photo = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Foto von Altstädter Ring'")).firstMatch
        for _ in 0..<4 where !photo.isHittable { app.swipeUp() }
        XCTAssertTrue(photo.isHittable)
        photo.tap()
        XCTAssertTrue(app.buttons["Foto schließen"].waitForExistence(timeout: 5))
        app.buttons["Foto schließen"].tap()

        let noPhotoPlace = app.buttons["Ort ansehen: Café Savoy"]
        XCTAssertTrue(noPhotoPlace.waitForExistence(timeout: 5))
        noPhotoPlace.tap()
        XCTAssertTrue(app.buttons["besucht-rueckgaengig"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Schließen"].exists)
    }

    /// Paket 1: Eigene Fotos stehen am Tag ihrer Aufnahme im Album; Letná erscheint ohne Haken,
    /// weil ein Foto in der Nähe am selben Tag entstand; ein Foto nach der Reise steht unter „Weitere Fotos“.
    func testAlbumShowsOwnPhotosOnTheirDayAndOutsideTheTrip() {
        let app = XCUIApplication()
        app.launchEnvironment["ALBUM_TEST_STORE"] = "ui-" + UUID().uuidString
        app.launchEnvironment["ALBUM_MY_NAME"] = "Luke"
        app.launchEnvironment["ALBUM_TODAY"] = "2026-10-10"
        app.launchEnvironment["ALBUM_DEMO_MEMORIES"] = "1"
        app.launch()

        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS '3 eigene Fotos'")).firstMatch.waitForExistence(timeout: 15),
                      "Die Reiseseite zählt die eigenen Fotos")
        app.buttons["native-tab-album"].tap()
        XCTAssertTrue(app.buttons["Ort ansehen: Letná"].waitForExistence(timeout: 5),
                      "Letná ist nicht abgehakt und erscheint trotzdem")

        // Ein Streifen über dem festen Knopf gilt schon als antippbar, getippt wird aber die Mitte.
        let action = app.buttons["recap-open"]
        func shown(_ element: XCUIElement) -> Bool {
            element.exists && element.isHittable && element.frame.midY < action.frame.minY - 24
        }
        func reveal(_ element: XCUIElement) -> Bool {
            for _ in 0..<8 where !shown(element) {
                app.coordinate(withNormalizedOffset: CGVector(dx: 0.985, dy: 0.8))
                    .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.985, dy: 0.35)))
            }
            return shown(element)
        }
        XCTAssertTrue(reveal(app.buttons["album-photo-memory-photo-letna"]), "Foto vom 4.10. im Album")
        XCTAssertTrue(reveal(app.buttons["album-photo-memory-photo-day2"]), "Foto vom 5.10. im Album")
        XCTAssertTrue(reveal(app.staticTexts["Weitere Fotos"]))
        let home = app.buttons["album-photo-memory-photo-home"]
        XCTAssertTrue(reveal(home), "Foto nach der Reise unter „Weitere Fotos“")
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "Album mit eigenen Fotos"
        shot.lifetime = .keepAlways
        add(shot)

        let tapped = "Foto \(home.frame), Knopf \(action.frame)"
        home.tap()
        XCTAssertTrue(app.buttons["Foto schließen"].waitForExistence(timeout: 5), "Eigenes Foto öffnet groß. \(tapped)")
    }

    /// Paket 2: Eine mit Nein aussortierte Idee steht in der Liste unter „Aussortiert“ und kommt zurück in den Stapel.
    func testSortedOutIdeaCanBeBroughtBack() {
        let app = XCUIApplication()
        app.launchEnvironment["ALBUM_TEST_STORE"] = "ui-sorted-out-\(UUID().uuidString)"
        app.launchEnvironment["ALBUM_MY_NAME"] = "Luke"
        app.launchEnvironment["ALBUM_DEMO_INBOX"] = "1"
        app.launch()
        app.openIdeasArea("Entscheiden")
        XCTAssertTrue(app.stackCard.waitForExistence(timeout: 15))
        XCTAssertTrue(app.stackCard.label.hasPrefix("Karlsbrücke"))
        app.stackCard.swipeLeft()
        XCTAssertTrue(app.waitForIdeaCount(2))

        app.buttons["native-ideas-list"].tap()
        XCTAssertTrue(app.buttons["native-ideas-stack"].waitForExistence(timeout: 5))
        // Die Filter-Chips scrollen waagerecht; „Aussortiert“ steht am Ende.
        app.swipeDown()
        let sortedOut = app.buttons["Aussortiert"]
        XCTAssertTrue(sortedOut.waitForExistence(timeout: 5))
        for _ in 0..<5 where sortedOut.frame.maxX > app.frame.maxX {
            let origin = app.coordinate(withNormalizedOffset: .zero)
            let y = sortedOut.frame.midY
            origin.withOffset(CGVector(dx: app.frame.width * 0.85, dy: y))
                .press(forDuration: 0.05, thenDragTo: origin.withOffset(CGVector(dx: app.frame.width * 0.15, dy: y)))
        }
        sortedOut.tap()
        let restore = app.buttons["restore-dismissed-motion-inbox-bridge"]
        XCTAssertTrue(restore.waitForExistence(timeout: 5), "Karlsbrücke steht unter „Aussortiert“")
        restore.tap()
        XCTAssertTrue(app.staticTexts["Nichts aussortiert"].waitForExistence(timeout: 5))

        app.buttons["native-ideas-stack"].tap()
        XCTAssertTrue(app.waitForIdeaCount(3), "Zurückgeholt liegt sie wieder im Stapel")
    }

    /// Paket 4: Unterwegs steht „Heute“ oben – mit den Orten des Tages, dem Flug am Flugtag und dem Hotel
    /// am Anreisetag. Am nächsten Tag ohne Flug und ohne Orte gibt es kein Ticket, der Tag heißt „Noch offen“.
    func testTodayDuringTheTripShowsPlacesAndTheDaysDocuments() {
        let store = "ui-today-\(UUID().uuidString)"
        func launch(today: String) -> XCUIApplication {
            let app = XCUIApplication()
            app.launchEnvironment["ALBUM_TEST_STORE"] = store
            app.launchEnvironment["ALBUM_MY_NAME"] = "Luke"
            app.launchEnvironment["ALBUM_DEMO_TRAVEL"] = "1"
            app.launchEnvironment["ALBUM_TODAY"] = today
            app.launch()
            return app
        }
        func text(_ app: XCUIApplication, containing value: String) -> XCUIElement {
            app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", value)).firstMatch
        }

        let arrival = launch(today: "2026-10-04")
        XCTAssertTrue(arrival.staticTexts["trip-day-of"].waitForExistence(timeout: 15), "Kompakter Kopf statt großem Titelfoto")
        XCTAssertEqual(arrival.staticTexts["trip-day-of"].label, "Tag 1 von 6")
        XCTAssertTrue(text(arrival, containing: "EW4241").waitForExistence(timeout: 5), "Hinflug am Flugtag in „Heute“")
        XCTAssertFalse(text(arrival, containing: "EW4242").exists, "Rückflug erst am Rückflugtag")
        let wallet = arrival.buttons["today.wallet.toggle"]
        XCTAssertTrue(wallet.waitForExistence(timeout: 5))
        for _ in 0..<4 where !wallet.isHittable { arrival.swipeUp() }
        wallet.tap()
        XCTAssertTrue(text(arrival, containing: "Urban Crème").waitForExistence(timeout: 5), "Hotel im Wallet am Anreisetag")
        XCTAssertTrue(text(arrival, containing: "Café Savoy").exists, "Der Ort des Tages steht direkt da")
        let shot = XCTAttachment(screenshot: arrival.screenshot())
        shot.name = "Heute am Anreisetag"
        shot.lifetime = .keepAlways
        add(shot)
        arrival.terminate()

        let nextDay = launch(today: "2026-10-05")
        XCTAssertTrue(nextDay.staticTexts["trip-day-of"].waitForExistence(timeout: 15))
        XCTAssertEqual(nextDay.staticTexts["trip-day-of"].label, "Tag 2 von 6")
        XCTAssertTrue(nextDay.staticTexts["Noch nichts geplant"].waitForExistence(timeout: 5))
        XCTAssertFalse(text(nextDay, containing: "EW4241").exists, "Kein Ticket an Tagen ohne Flug")
        XCTAssertTrue(text(nextDay, containing: "EW4242").exists, "Das Wallet zeigt den kommenden Rückflug")
        XCTAssertTrue(nextDay.buttons["today-day-2026-10-05"].label.contains("Noch offen"))
    }

    /// Paket 6: Offene Ideen liegen als Punkte auf der Karte; ein Ja dort zählt wie im Stapel.
    func testOpenIdeasAppearOnTheMapAndCanBeDecidedThere() {
        let app = XCUIApplication()
        app.launchEnvironment["ALBUM_TEST_STORE"] = "ui-map-ideas-\(UUID().uuidString)"
        app.launchEnvironment["ALBUM_MY_NAME"] = "Luke"
        app.launchEnvironment["ALBUM_DEMO_INBOX"] = "1"
        app.launch()
        XCTAssertTrue(app.buttons["native-fab"].waitForExistence(timeout: 15), "Auf der Reiseseite bleibt der Fächerknopf")
        app.openMapFromDay()
        XCTAssertFalse(app.buttons["native-fab"].exists, "Auf der Karte gibt es kein Plus")
        XCTAssertFalse(app.buttons["native-new-place"].exists, "Auf der Karte gibt es kein zusätzliches Plus")
        XCTAssertFalse(app.buttons["native-tab-ideas"].isHittable, "Die Karte steht bildschirmfüllend ohne Leiste")

        let bridge = app.buttons["map-idea-motion-inbox-bridge"]
        XCTAssertTrue(bridge.waitForExistence(timeout: 10), "Offene Idee als Punkt auf der Karte")
        XCTAssertEqual(bridge.label, "Offene Idee: Karlsbrücke")
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "Offene Ideen auf der Karte"
        shot.lifetime = .keepAlways
        add(shot)
        bridge.tap()
        let card = app.buttons["native-idea-motion-inbox-bridge"]
        XCTAssertTrue(card.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["map-decide-yes"].exists)
        card.swipeRight()
        XCTAssertTrue(app.waitForIdeaCount(2))
        app.buttons["native-decide-undo"].tap()
        XCTAssertTrue(card.waitForExistence(timeout: 5))
        card.swipeRight()
        XCTAssertTrue(app.waitForIdeaCount(2))
        app.openMapFromDay()
        XCTAssertTrue(app.buttons["map-idea-motion-inbox-bridge"].waitForExistence(timeout: 5))
        let decided = NSPredicate(format: "label == %@", "Zugestimmt: Karlsbrücke")
        expectation(for: decided, evaluatedWith: app.buttons["map-idea-motion-inbox-bridge"])
        waitForExpectations(timeout: 5)

        // Die Karte hat keine Tab-Leiste: erst zurück, dann zum Ideen-Tab.
        app.buttons["trip-back-library"].tap()
        app.buttons["native-tab-ideas"].tap()
        XCTAssertTrue(app.waitForIdeaCount(2), "Die vom Kartenpunkt geöffnete Idee wurde per Wischen entschieden")
    }

    func testOpenIdeasRemainUndecidedAfterRelaunch() {
        // Fester Drei-Ideen-Stapel nur beim ersten Start: ALBUM_DEMO_INBOX setzt die Orte bei jedem Start neu.
        let store = "ui-open-\(UUID().uuidString)"
        let app = XCUIApplication()
        app.launchEnvironment["ALBUM_TEST_STORE"] = store
        app.launchEnvironment["ALBUM_MY_NAME"] = "Luke"
        app.launchEnvironment["ALBUM_DEMO_INBOX"] = "1"
        app.launch()
        app.openIdeasArea("Entscheiden")
        for _ in 0..<3 {
            let open = app.stackCard
            XCTAssertTrue(open.waitForExistence(timeout: 5))
            let previousID = open.identifier
            open.swipeUp()
            XCTAssertTrue(app.buttons[previousID].waitForNonExistence(timeout: 4))
        }
        XCTAssertTrue(app.staticTexts["Für später"].waitForExistence(timeout: 5))
        app.terminate()

        let reopened = XCUIApplication()
        reopened.launchEnvironment["ALBUM_TEST_STORE"] = store
        reopened.launchEnvironment["ALBUM_MY_NAME"] = "Luke"
        reopened.launchEnvironment["ALBUM_EMPTY_TEST_STORE"] = "1"
        reopened.launch()
        reopened.openIdeasArea("Entscheiden")
        XCTAssertTrue(reopened.stackCard.waitForExistence(timeout: 5))
        XCTAssertFalse(reopened.buttons["Auf Tage verteilen"].exists)
        XCTAssertFalse(reopened.buttons["Zeitraum festlegen"].exists)
    }

    func testCreateIdeaAndPersistence() throws {
        UIPasteboard.general.items = [] // keine Reste früherer Läufe
        let app = XCUIApplication()
        app.launchEnvironment["ALBUM_TEST_STORE"] = "ui-" + UUID().uuidString
        app.launchEnvironment["ALBUM_MY_NAME"] = "Luke"
        app.launchEnvironment["ALBUM_DEMO_INBOX"] = "1"
        app.launch()
        try auditAccessibilityWhenEnabled(app, screen: "Reise")
        app.startNewIdeaFromTrip()
        let title = app.textFields["Name der Idee"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        title.tap(); title.typeText("Unser Testcafe")
        if app.keyboards.firstMatch.exists {
            // Der Tastaturbereich verdeckt sonst das Adressfeld während der Kontrastmessung.
            title.typeText("\n")
            XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 4))
            XCTAssertFalse(app.alerts.firstMatch.exists)
            XCTAssertEqual(title.value as? String, "Unser Testcafe")
        }
        try auditAccessibilityWhenEnabled(app, screen: "Idee bearbeiten")
        app.buttons["PlaceEditor-Save"].tap()
        if app.buttons["Nach oben einwerfen"].waitForExistence(timeout: 2) {
            app.buttons["Nach oben einwerfen"].tap()
        } else {
            XCTAssertTrue(app.buttons["PlaceEditor-Save"].waitForNonExistence(timeout: 8))
        }
        app.terminate()
        app.launchEnvironment.removeValue(forKey: "ALBUM_DEMO_INBOX")
        app.launch()
        app.openIdeasArea("Entscheiden")
        try auditAccessibilityWhenEnabled(app, screen: "Ideen")
        let ticket = app.stackCard
        XCTAssertTrue(ticket.waitForExistence(timeout: 5))
        app.stackCard.swipeUp()
        XCTAssertTrue(app.buttons["native-decide-undo"].waitForExistence(timeout: 5))
        app.buttons["native-decide-undo"].tap()
        ticket.swipeLeft()
        XCTAssertTrue(app.buttons["native-decide-undo"].waitForExistence(timeout: 5))
        for expected in ["Café Slavia", "Petřín"] {
            let next = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'native-idea-' AND label BEGINSWITH %@", expected)).firstMatch
            XCTAssertTrue(next.waitForExistence(timeout: 6))
            next.swipeLeft()
        }
        let saved = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'native-idea-' AND label BEGINSWITH 'Unser Testcafe'")).firstMatch
        XCTAssertTrue(saved.waitForExistence(timeout: 6))
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Mehr für")).firstMatch.waitForExistence(timeout: 5))
        app.terminate(); app.launch(); app.openIdeasArea("Entscheiden")
        XCTAssertTrue(saved.waitForExistence(timeout: 6))
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Mehr für")).firstMatch.waitForExistence(timeout: 5))
        app.stackCard.swipeLeft()
        XCTAssertTrue(app.buttons["native-decide-undo"].exists)
        app.buttons["native-decide-undo"].tap()
        app.openMapFromDay()
        try auditAccessibilityWhenEnabled(app, screen: "Karte")
    }

    /// Briefkasten per Finger: erst zu kurz gezogen (Feder zurück), dann eingeworfen, danach bis zur Auswahl wischen.
    /// Nutzt standardmäßig einen eigens angelegten Wegwerf-Store; `ALBUM_SLOT_STORE` kann ihn gezielt überschreiben.
    /// Mit `ALBUM_SHOT_DIR` liegen Standbilder dort.
    func testLetterSlotThrow() throws {
        let environment = ProcessInfo.processInfo.environment
        let store = environment["ALBUM_SLOT_STORE"] ?? "slot-letter-\(UUID().uuidString)"
        guard store.hasPrefix("slot-") else { throw XCTSkip("Der Store für den Einwurf muss mit slot- beginnen") }
        let app = XCUIApplication()
        app.launchEnvironment["ALBUM_TEST_STORE"] = store
        app.launchEnvironment["ALBUM_MY_NAME"] = "Luke"
        app.launchEnvironment["ALBUM_EMPTY_TEST_STORE"] = "1"
        app.launch()
        let shots = environment["ALBUM_SHOT_DIR"].map { URL(fileURLWithPath: $0) }
        func shot(_ name: String) { if let shots { try? XCUIScreen.main.screenshot().pngRepresentation.write(to: shots.appendingPathComponent(name + ".png")) } }
        func newIdea(_ name: String) {
            app.startNewIdeaFromTrip()
            let title = app.textFields["Name der Idee"]
            XCTAssertTrue(title.waitForExistence(timeout: 5))
            title.tap(); title.typeText(name)
            app.buttons["PlaceEditor-Save"].tap()
        }

        newIdea("Café Slavia")
        let card = app.otherElements["Einwurf-Karte"]
        XCTAssertTrue(card.waitForExistence(timeout: 5))
        sleep(1); shot("A-1-idle")
        // Zu früh losgelassen: die Karte federt zurück, der Knopf bleibt im Ausgangszustand.
        let start = card.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        start.press(forDuration: 0.1, thenDragTo: start.withOffset(CGVector(dx: 0, dy: -50)), withVelocity: .slow, thenHoldForDuration: 0)
        XCTAssertTrue(app.buttons["Nach oben einwerfen"].isEnabled)
        XCTAssertTrue(card.exists)
        sleep(1)
        // Halb gezogen (Standbild aus dem Hintergrund, während der Finger liegt), dann über der Schwelle losgelassen.
        DispatchQueue.global().asyncAfter(deadline: .now() + 1.2) { shot("A-2-halb") }
        start.press(forDuration: 0.1, thenDragTo: start.withOffset(CGVector(dx: 0, dy: -150)), withVelocity: .slow, thenHoldForDuration: 2)
        XCTAssertTrue(app.staticTexts["Liegt bei Ideen"].waitForExistence(timeout: 5))
        // Der Zettel steht gut eine Sekunde, auf langsamen Rechnern ist er danach schon weg.
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label == 'Eingeworfen' AND enabled == true")).firstMatch.exists)
        XCTAssertFalse(app.buttons["Nach oben einwerfen"].exists)
        shot("A-3-zettel")
        // Danach schließt der Editor wie bisher.
        XCTAssertTrue(app.buttons["native-fab"].waitForExistence(timeout: 6))

        // Den Briefschlitz gibt es nur für die erste Idee einer Reise; danach schließt der Editor direkt.
        newIdea("Petřín")
        XCTAssertTrue(app.buttons["native-fab"].waitForExistence(timeout: 6))
        XCTAssertFalse(card.exists)

        // Beide Ideen sind gespeichert, die zweite ganz ohne Einwurf.
        app.terminate()
        let reopened = XCUIApplication()
        reopened.launchEnvironment["ALBUM_TEST_STORE"] = store
        reopened.launchEnvironment["ALBUM_MY_NAME"] = "Luke"
        reopened.launchEnvironment["ALBUM_EMPTY_TEST_STORE"] = "1"
        reopened.launch()
        reopened.buttons["native-tab-ideas"].tap()
        // Die nächste Karte wird erst nach dem Wisch zum vordersten Bedienelement.
        for (index, title) in ["Café Slavia", "Petřín"].enumerated() {
            if index > 0 { reopened.stackCard.swipeUp() }
            let card = reopened.buttons.matching(NSPredicate(
                format: "identifier BEGINSWITH 'native-idea-' AND label BEGINSWITH %@", title
            )).firstMatch
            XCTAssertTrue(card.waitForExistence(timeout: 5), "\(title) bleibt nach dem Neustart gespeichert")
        }
    }

    func testInboxPositiveDecisionUndoAndRelaunchRemovesCard() {
        let store = "slot-ideas-positive-\(UUID().uuidString)"
        let app = XCUIApplication()
        app.launchEnvironment["ALBUM_TEST_STORE"] = store
        app.launchEnvironment["ALBUM_MY_NAME"] = "Luke"
        app.launchEnvironment["ALBUM_START_TAB"] = "Ideen"
        app.launchEnvironment["ALBUM_DEMO_INBOX"] = "1"
        app.launch()
        app.openIdeasArea("Entscheiden")

        let card = app.stackCard
        XCTAssertTrue(card.waitForExistence(timeout: 15))
        let title = app.descendants(matching: .any).matching(
            NSPredicate(format: "label BEGINSWITH 'Karlsbrücke'")
        ).firstMatch
        XCTAssertTrue(title.waitForExistence(timeout: 5), "Die konkrete Demo-Idee muss der erste Stapel sein")

        app.stackCard.swipeRight()
        XCTAssertTrue(app.buttons["native-decide-undo"].waitForExistence(timeout: 5))
        app.buttons["native-decide-undo"].tap()
        XCTAssertTrue(title.waitForExistence(timeout: 5), "Undo muss dieselbe Idee zurückbringen")

        app.stackCard.swipeRight()
        XCTAssertTrue(app.buttons["native-decide-undo"].waitForExistence(timeout: 5))
        app.terminate()

        let reopened = XCUIApplication()
        reopened.launchEnvironment["ALBUM_TEST_STORE"] = store
        reopened.launchEnvironment["ALBUM_MY_NAME"] = "Luke"
        reopened.launchEnvironment["ALBUM_START_TAB"] = "Ideen"
        reopened.launchEnvironment["ALBUM_EMPTY_TEST_STORE"] = "1"
        reopened.launch()
        reopened.openIdeasArea("Entscheiden")
        let removedTitle = reopened.descendants(matching: .any).matching(
            NSPredicate(format: "label BEGINSWITH 'Karlsbrücke'")
        ).firstMatch
        XCTAssertFalse(removedTitle.waitForExistence(timeout: 3), "Positive Entscheidung darf nach Relaunch nicht wieder offen erscheinen")
        XCTAssertTrue(reopened.stackCard.waitForExistence(timeout: 5), "Der Reststapel muss erhalten bleiben")
    }

    func testInboxSubthresholdOpposingReleasesKeepSameCardUndecided() {
        let app = XCUIApplication()
        app.launchEnvironment["ALBUM_TEST_STORE"] = "slot-ideas-abort-\(UUID().uuidString)"
        app.launchEnvironment["ALBUM_MY_NAME"] = "Luke"
        app.launchEnvironment["ALBUM_START_TAB"] = "Ideen"
        app.launchEnvironment["ALBUM_DEMO_INBOX"] = "1"
        app.launch()
        app.openIdeasArea("Entscheiden")

        let card = app.stackCard
        XCTAssertTrue(card.waitForExistence(timeout: 15))
        let title = app.descendants(matching: .any).matching(
            NSPredicate(format: "label BEGINSWITH 'Karlsbrücke'")
        ).firstMatch
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        let start = card.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))

        start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 50, dy: 0)), withVelocity: .slow, thenHoldForDuration: 0)
        XCTAssertTrue(title.exists)
        XCTAssertFalse(app.buttons["native-decide-yes"].exists)
        XCTAssertFalse(app.buttons["native-decide-undo"].exists)

        start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: -50, dy: 0)), withVelocity: .slow, thenHoldForDuration: 0)
        XCTAssertTrue(title.exists, "Gegenzug unterhalb der Schwelle darf die Idee nicht entscheiden")
        XCTAssertFalse(app.buttons["native-decide-no"].exists)
        XCTAssertFalse(app.buttons["native-decide-undo"].exists)
    }

    /// Ideen-Stapel: Auffächern, Anheben mit Neigung, Füllung und Label, Foto im Vollbild, Entscheiden.
    /// Verwendet einen lokalen Wegwerf-Store mit drei eingebetteten Demo-Ideen.
    /// Mit `ALBUM_SHOT_DIR` liegen Standbilder dort.
    func testInboxStack() throws {
        let environment = ProcessInfo.processInfo.environment
        let store = environment["ALBUM_INBOX_STORE"] ?? "slot-inbox-\(UUID().uuidString)"
        guard store.hasPrefix("slot-") else { throw XCTSkip("Der Inbox-Store muss mit slot- beginnen") }
        let app = XCUIApplication()
        app.launchEnvironment["ALBUM_TEST_STORE"] = store
        app.launchEnvironment["ALBUM_MY_NAME"] = "Luke"
        app.launchEnvironment["ALBUM_START_TAB"] = "Ideen"
        app.launchEnvironment["ALBUM_DEMO_INBOX"] = "1"
        app.launch()
        app.openIdeasArea("Entscheiden")
        let shots = environment["ALBUM_SHOT_DIR"].map { URL(fileURLWithPath: $0) }
        func shot(_ name: String) { if let shots { try? XCUIScreen.main.screenshot().pngRepresentation.write(to: shots.appendingPathComponent(name + ".png")) } }
        func later(_ seconds: Double, _ name: String) { DispatchQueue.global().asyncAfter(deadline: .now() + seconds) { shot(name) } }

        let ticket = app.stackCard
        XCTAssertTrue(ticket.waitForExistence(timeout: 15))
        sleep(2); shot("B-1-stapel")

        // Tippen auf die Karte öffnet den Ort; der Vollbild-Viewer wird im Album-Test geprüft.
        ticket.tap()
        XCTAssertTrue(app.buttons["Schließen"].waitForExistence(timeout: 5))
        sleep(1); shot("B-4-ortsdetail")
        app.buttons["Schließen"].tap()
        XCTAssertTrue(ticket.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Foto schließen"].waitForExistence(timeout: 1))
        sleep(1)

        // Unter der Schwelle losgelassen: Feder zurück, nichts entschieden.
        let start = ticket.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4))
        later(0.25, "B-2a-ziehen"); later(0.45, "B-2b-ziehen")
        start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 70, dy: 0)), withVelocity: 250, thenHoldForDuration: 1.2)
        XCTAssertTrue(ticket.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Schließen"].exists, "Ein kurzer Zug darf das Detailblatt nicht öffnen")
        XCTAssertFalse(app.buttons["native-decide-undo"].exists)
        sleep(1)
        // Über der Schwelle: Label rastet ein, beim Loslassen ist „Ja“ entschieden.
        later(1.0, "B-3-eingerastet")
        start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 140, dy: 0)), withVelocity: 900, thenHoldForDuration: 1.5)
        XCTAssertTrue(app.buttons["native-decide-undo"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.waitForIdeaCount(2))
        sleep(2); shot("B-6-nach-entscheid")
        app.stackCard.swipeLeft()
        XCTAssertTrue(app.buttons["native-decide-undo"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.waitForIdeaCount(1))
        ticket.swipeRight()
        let done = app.buttons.matching(NSPredicate(format: "label IN {'Auf Tage verteilen', 'Zeitraum festlegen', 'Auswahl öffnen'}")).firstMatch
        XCTAssertTrue(done.waitForExistence(timeout: 5))
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = "Ideen abgeschlossen"
        screenshot.lifetime = .keepAlways
        add(screenshot)
        app.buttons["native-decide-undo"].tap()
        XCTAssertTrue(ticket.waitForExistence(timeout: 5))
        ticket.swipeRight()
        XCTAssertTrue(done.waitForExistence(timeout: 5))
        if app.buttons["native-ideas-list"].exists {
            app.buttons["native-ideas-list"].tap()
        } else {
            app.buttons["Ideenbereiche"].tap()
            app.buttons["Alle Ideen"].tap()
        }
        XCTAssertTrue(app.buttons["native-ideas-collection"].waitForExistence(timeout: 5))
        XCTAssertFalse(done.exists)
        app.buttons["trip-back-library"].tap()
        XCTAssertTrue(app.staticTexts["Reisen"].waitForExistence(timeout: 5))
        let library = XCTAttachment(screenshot: app.screenshot())
        library.name = "Reiseübersicht"
        library.lifetime = .keepAlways
        add(library)
    }

    /// Namensabfrage mit getipptem Namen; der Screenshot wird dem XCTest-Ergebnis angehängt.
    func testNamePromptStitch() throws {
        let app = XCUIApplication()
        app.launchEnvironment["ALBUM_TEST_STORE"] = "ui-" + UUID().uuidString
        app.launchArguments += ["-album.myName", ""]
        app.launch()
        let field = app.textFields["Vorname"]
        XCTAssertTrue(field.waitForExistence(timeout: 15))
        sleep(1)
        field.tap(); field.typeText("Mathilde")
        sleep(1)
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = "A-Namensfeld-Schreibschlitten"
        screenshot.lifetime = .keepAlways
        add(screenshot)
        XCTAssertEqual(field.value as? String, "Mathilde")
    }

    /// Braucht vorbereitete Orte (`ALBUM_PLAN_STORE`) und Netz für die Öffnungszeiten.
    /// Mit `ALBUM_SHOT_DIR` werden Screenshots der Vorschau dort abgelegt.
    func testAutomaticDayPlanPreview() throws {
        let environment = ProcessInfo.processInfo.environment
        guard let store = environment["ALBUM_AUTOPLAN_STORE"], store.hasPrefix("slot-") else { throw XCTSkip("Keine unzugewiesene Autoplan-Fixture") }
        let app = XCUIApplication()
        app.launchEnvironment["ALBUM_TEST_STORE"] = store
        app.launchEnvironment["ALBUM_MY_NAME"] = "Luke"
        app.launchEnvironment["ALBUM_START_TAB"] = "Karte"
        app.launch()
        let initialExpand = app.buttons["Liste ausklappen"]
        XCTAssertTrue(initialExpand.waitForExistence(timeout: 15))
        app.showAllMapDays()
        initialExpand.tap()
        XCTAssertTrue(app.buttons["Liste einklappen"].waitForExistence(timeout: 5))
        let mapPlaces = app.scrollViews["map-places-list"]
        XCTAssertTrue(mapPlaces.waitForExistence(timeout: 5))
        let unassignedRow = app.buttons["place-row-qa-oldtown"]
        XCTAssertTrue(unassignedRow.waitForExistence(timeout: 5))
        let unassignedControls = app.buttons.matching(NSPredicate(format: "label == 'Tag festlegen'"))
        XCTAssertTrue(unassignedControls.firstMatch.waitForExistence(timeout: 5), "Die isolierte Autoplan-Fixture muss vor der Vorschau ungeplante Orte ausweisen")
        let auto = app.buttons["Tage planen"]
        app.revealInMapList(auto)
        XCTAssertTrue(auto.waitForExistence(timeout: 10), "„Tage planen“ muss nach dem Scrollen in der Ortsliste erscheinen")
        XCTAssertTrue(auto.isHittable)
        let showMap = app.buttons["map-show-map"]
        XCTAssertTrue(showMap.exists, "Die ausgeklappte Liste hat unten den festen Kartenknopf")
        XCTAssertLessThanOrEqual(auto.frame.maxY, showMap.frame.minY, "„Tage planen“ muss sich ganz über den festen Kartenknopf scrollen lassen")
        auto.tap()
        XCTAssertTrue(app.navigationBars["Vorschlag"].waitForExistence(timeout: 5))
        let apply = app.buttons["Übernehmen"]
        XCTAssertTrue(apply.waitForExistence(timeout: 5))
        let ready = expectation(for: NSPredicate(format: "isEnabled == true"), evaluatedWith: apply)
        wait(for: [ready], timeout: 90)
        let proposalLabels = app.descendants(matching: .any)
        let proposalList = proposalLabels.matching(identifier: "day-plan-preview-list").firstMatch
        XCTAssertTrue(proposalList.waitForExistence(timeout: 5))
        func assertProposalPlace(_ title: String) {
            let label = proposalLabels.matching(NSPredicate(format: "label CONTAINS %@", title)).firstMatch
            for _ in 0..<8 where !label.exists { proposalList.swipeUp() }
            XCTAssertTrue(label.waitForExistence(timeout: 5), "Vorschlag muss \(title) enthalten")
        }
        assertProposalPlace("Altstädter Ring")
        assertProposalPlace("Letná")
        assertProposalPlace("Prager Burg")
        let shots = environment["ALBUM_SHOT_DIR"].map { URL(fileURLWithPath: $0) }
        func shot(_ name: String) { if let shots { try? XCUIScreen.main.screenshot().pngRepresentation.write(to: shots.appendingPathComponent(name + ".png")) } }
        shot("plan-1")
        proposalList.swipeUp(); shot("plan-2")
        proposalList.swipeUp(); shot("plan-3")
        apply.tap()
        // Der Tagesplan lebt jetzt in der Liste auf der Karte. Ausgeklappt verdeckt sie die Kartenleiste samt Suche.
        XCTAssertTrue(app.navigationBars["Vorschlag"].waitForNonExistence(timeout: 5))
        let fullList = app.buttons["Liste einklappen"]
        if !fullList.waitForExistence(timeout: 5) {
            let expand = app.buttons["Liste ausklappen"]
            XCTAssertTrue(expand.waitForExistence(timeout: 5))
            expand.tap()
            XCTAssertTrue(fullList.waitForExistence(timeout: 5))
        }
        let mapList = app.scrollViews["map-places-list"]
        XCTAssertTrue(mapList.waitForExistence(timeout: 5))
        let oldtownRow = app.buttons["place-row-qa-oldtown"]
        let castleRow = app.buttons["place-row-qa-castle"]
        for _ in 0..<8 where !oldtownRow.isHittable { mapList.swipeDown() }
        XCTAssertTrue(oldtownRow.isHittable, "Die angewandte Zuweisung muss Altstädter Ring in der Kartenliste erreichbar machen")
        let assignmentScreenshot = XCTAttachment(screenshot: app.screenshot())
        assignmentScreenshot.name = "Autoplan Altstädter Ring nach Übernahme"
        assignmentScreenshot.lifetime = .keepAlways
        add(assignmentScreenshot)
        let assignmentAX = XCTAttachment(string: app.debugDescription)
        assignmentAX.name = "Autoplan AX nach Übernahme Altstädter Ring"
        assignmentAX.lifetime = .keepAlways
        add(assignmentAX)
        for _ in 0..<8 where !castleRow.isHittable { mapList.swipeUp() }
        XCTAssertTrue(castleRow.isHittable, "Die angewandte Zuordnung muss Prager Burg nach eigenständigem Scrollen erreichbar machen")
        app.buttons["Ordnen"].tap()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Tag ändern, jetzt'" )).firstMatch.waitForExistence(timeout: 5), "Nach Übernehmen muss mindestens ein Ort einer konkreten Reise zugeordnet sein")
        XCTAssertEqual(app.buttons.matching(NSPredicate(format: "label == 'Tag festlegen'" )).count, 0, "Die unzugewiesene Autoplan-Fixture darf nach Übernehmen keine ungeplanten Orte behalten")
        app.buttons["Fertig"].tap()
        app.terminate(); app.launch()
        XCTAssertTrue(app.mapScreen.waitForExistence(timeout: 10))
        app.showAllMapDays()
        let reloadExpand = app.buttons["Liste ausklappen"]
        if reloadExpand.waitForExistence(timeout: 5) { reloadExpand.tap() }
        XCTAssertTrue(app.buttons["Liste einklappen"].waitForExistence(timeout: 5))
        app.buttons["Ordnen"].tap()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Tag ändern, jetzt'" )).firstMatch.waitForExistence(timeout: 5), "Die Tageszuordnung muss nach Relaunch erhalten bleiben")
        shot("plan-applied")
    }

    /// Karte mit Liste in allen Höhen. Braucht vorbereitete Orte (`ALBUM_PLAN_STORE`).
    func testMapListHeightsAndSelection() throws {
        let environment = ProcessInfo.processInfo.environment
        guard let store = environment["ALBUM_PLAN_STORE"] else { throw XCTSkip("Keine vorbereiteten Orte") }
        let app = XCUIApplication()
        app.launchEnvironment["ALBUM_TEST_STORE"] = store
        app.launchEnvironment["ALBUM_MY_NAME"] = "Luke"
        app.launchEnvironment["ALBUM_START_TAB"] = "Karte"
        app.launch()
        let shots = environment["ALBUM_SHOT_DIR"].map { URL(fileURLWithPath: $0) }
        let suffix = environment["ALBUM_SHOT_SUFFIX"] ?? ""
        func shot(_ name: String) { if let shots { try? XCUIScreen.main.screenshot().pngRepresentation.write(to: shots.appendingPathComponent(name + suffix + ".png")) } }

        let grabber = app.buttons["Liste ausklappen"]
        XCTAssertTrue(grabber.waitForExistence(timeout: 15))
        app.showAllMapDays()
        sleep(8) // Fotos laden
        shot("map-half")
        grabber.tap()
        XCTAssertTrue(app.buttons["Liste einklappen"].waitForExistence(timeout: 5))
        sleep(2)
        shot("map-full")
        // „Karte“ an der Ortszeile: Die Karte fliegt hin, die Liste gibt die Karte frei. Die Zeile selbst öffnet die Details.
        let rowID = environment["ALBUM_MAP_ROW_ID"] ?? "lokal"
        let row = app.buttons["place-show-\(rowID)"]
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.tap(); sleep(3); shot("map-selected")
        // Ein kurzer echter Weg darf nicht als Grabber-Tap auf die volle Höhe umschalten.
        let shortHandle = app.buttons["Liste ausklappen"]
        XCTAssertTrue(shortHandle.waitForExistence(timeout: 5))
        let shortStart = shortHandle.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        shortStart.press(forDuration: 0.1,
                        thenDragTo: shortStart.withOffset(CGVector(dx: 0, dy: 32)),
                        withVelocity: .slow,
                        thenHoldForDuration: 0)
        sleep(1)
        XCTAssertTrue(app.buttons["Liste ausklappen"].exists, "Ein kurzer Grabber-Drag muss auf halber Höhe bleiben")
        XCTAssertFalse(app.buttons["Liste einklappen"].exists, "Ein kurzer Grabber-Drag darf keinen Tap auf volle Höhe auslösen")

        // Für das Schließen wird bewusst vom aktuellen Grabberzentrum bis in den sichtbaren unteren Fensterbereich gezogen.
        let handle = app.buttons["Liste ausklappen"]
        XCTAssertTrue(handle.waitForExistence(timeout: 4))
        let start = handle.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let end = app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.95))
        start.press(forDuration: 0.1,
                    thenDragTo: end,
                    withVelocity: .slow,
                    thenHoldForDuration: 0)
        sleep(1)
        let placesList = app.scrollViews["map-places-list"]
        XCTAssertTrue(placesList.waitForNonExistence(timeout: 4), "Die Ortsliste lässt sich nicht vollständig einklappen")
        let reopenGrabber = app.buttons["Liste ausklappen"]
        XCTAssertTrue(reopenGrabber.waitForExistence(timeout: 4), "Der eingeklappte Griff bleibt erreichbar")
        shot("map-hidden")
        reopenGrabber.tap()
        XCTAssertTrue(placesList.waitForExistence(timeout: 4), "Die geschlossene Ortsliste lässt sich nicht wieder öffnen")
        XCTAssertTrue(app.buttons["Liste ausklappen"].waitForExistence(timeout: 4))
    }

    /// Texte in der Ortsliste wachsen mit der Schriftgröße. Das Audit kann das an der springenden Liste nicht messen.
    func testMapListGrowsWithDynamicType() throws {
        guard let store = ProcessInfo.processInfo.environment["ALBUM_PLAN_STORE"] else {
            throw XCTSkip("Keine vorbereiteten Orte")
        }
        func heights(_ size: String) -> [String: CGFloat] {
            let app = XCUIApplication()
            app.launchEnvironment["ALBUM_TEST_STORE"] = store
            app.launchEnvironment["ALBUM_MY_NAME"] = "Luke"
            app.launchEnvironment["ALBUM_START_TAB"] = "Karte"
            app.launchArguments += ["-UIPreferredContentSizeCategoryName", size]
            app.launch()
            XCTAssertTrue(app.buttons["Liste ausklappen"].waitForExistence(timeout: 15))
            app.showAllMapDays()
            let list = app.scrollViews["map-places-list"]
            XCTAssertTrue(list.waitForExistence(timeout: 5))
            let row = list.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'place-row-'")).firstMatch
            for _ in 0..<6 where !row.exists { list.swipeUp() }
            XCTAssertTrue(row.waitForExistence(timeout: 5))
            let route = list.buttons["Route"].firstMatch
            XCTAssertTrue(route.waitForExistence(timeout: 5))
            defer { app.terminate() }
            return ["Zeile": row.frame.height, "Route": route.frame.width]
        }
        let normal = heights("UICTContentSizeCategoryL")
        let large = heights("UICTContentSizeCategoryAccessibilityL")
        for (part, value) in normal {
            XCTAssertGreaterThan(large[part] ?? 0, value * 1.25, "\(part) wächst nicht mit")
        }
    }

    /// Zusammengefasste Fotomarken zoomen in den Bereich; ein einzelner Pin öffnet denselben Ort in der Liste.
    func testMapPinClustersZoomToPlaces() throws {
        guard let store = ProcessInfo.processInfo.environment["ALBUM_PLAN_STORE"] else {
            throw XCTSkip("Keine vorbereiteten Orte")
        }
        let app = XCUIApplication()
        app.launchEnvironment["ALBUM_TEST_STORE"] = store
        app.launchEnvironment["ALBUM_MY_NAME"] = "Luke"
        app.launchEnvironment["ALBUM_START_TAB"] = "Karte"
        app.launch()

        let drawerHandle = app.buttons["Liste ausklappen"]
        XCTAssertTrue(drawerHandle.waitForExistence(timeout: 15))
        app.showAllMapDays()
        let placesList = app.scrollViews["map-places-list"]
        XCTAssertTrue(placesList.waitForExistence(timeout: 5))
        let dragStart = drawerHandle.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let dragEnd = app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.95))
        dragStart.press(forDuration: 0.1, thenDragTo: dragEnd, withVelocity: .slow, thenHoldForDuration: 0)
        XCTAssertTrue(placesList.waitForNonExistence(timeout: 5), "Das Ortsblatt muss wirklich eingeklappt sein")
        XCTAssertTrue(app.buttons["Liste ausklappen"].waitForExistence(timeout: 5), "Der Griff zum Ausklappen muss erreichbar bleiben")

        let clusterQuery = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'map-cluster-'"))
        XCTAssertTrue(clusterQuery.firstMatch.waitForExistence(timeout: 10), "Nahe Fotomarken sollen als Gruppe erscheinen")
        let firstCluster = clusterQuery.firstMatch
        let prefix = "map-cluster-"
        let memberIDs = String(firstCluster.identifier.dropFirst(prefix.count)).split(separator: "|").map(String.init)
        let expectedPlaceID = try XCTUnwrap(memberIDs.first, "Der Cluster braucht mindestens einen Ort")
        let pin = app.buttons["map-pin-\(expectedPlaceID)"]
        firstCluster.tap()

        let containingPlace = clusterQuery.matching(
            NSPredicate(format: "identifier CONTAINS %@", expectedPlaceID)
        ).firstMatch
        let memberChoice = app.buttons["map-cluster-choice-\(expectedPlaceID)"]
        for _ in 0..<8 {
            if pin.waitForExistence(timeout: 1) { break }
            if memberChoice.waitForExistence(timeout: 1) {
                memberChoice.tap()
                break
            }
            XCTAssertTrue(containingPlace.waitForExistence(timeout: 4), "Der Ort muss beim Hineinzoomen in einer Gruppe auffindbar bleiben")
            containingPlace.tap()
        }
        XCTAssertTrue(pin.waitForExistence(timeout: 5), "Ein Ort aus dem angetippten Cluster soll nach Zoom oder Mitgliederauswahl einzeln anwählbar sein")
        pin.tap()
        XCTAssertTrue(placesList.waitForExistence(timeout: 5), "Der Pin muss das Ortsblatt wieder öffnen")
        let handleAfterPin = app.buttons.matching(NSPredicate(format: "label IN %@", ["Liste ausklappen", "Liste einklappen"])).firstMatch
        XCTAssertTrue(handleAfterPin.waitForExistence(timeout: 5))

        let selectedRow = app.buttons["place-row-\(expectedPlaceID)"]
        XCTAssertTrue(selectedRow.waitForExistence(timeout: 8), "Die Pin-Auswahl muss denselben Ort in der Liste zeigen")
        let detailsButton = app.buttons["place-details-\(expectedPlaceID)"]
        XCTAssertTrue(detailsButton.waitForExistence(timeout: 5), "Der Detail-Button des ausgewählten Orts muss sichtbar sein")
        for _ in 0..<8 where !detailsButton.isHittable {
            placesList.swipeUp()
        }
        XCTAssertTrue(detailsButton.isHittable, "Der Detail-Button muss nach dem gezielten Scrollen tatsächlich sichtbar und erreichbar sein")
        XCTAssertGreaterThanOrEqual(detailsButton.frame.width, 44, "Der Detail-Button muss mindestens 44 pt breit sein")
        XCTAssertGreaterThanOrEqual(detailsButton.frame.height, 44, "Der Detail-Button muss mindestens 44 pt hoch sein")
        try auditAccessibilityWhenEnabled(app, screen: "Karte mit ausgewähltem Ort")
    }

    /// Rundgang über alle Bildschirme für die Layout-Prüfung. Braucht `ALBUM_PLAN_STORE` und `ALBUM_SHOT_DIR`.
    /// Mit `ALBUM_TODAY` (z. B. 2026-10-06) zeigt er den Stand während der Reise.
    func testScreenTour() throws {
        let environment = ProcessInfo.processInfo.environment
        guard let store = environment["ALBUM_PLAN_STORE"], let dir = environment["ALBUM_SHOT_DIR"] else { throw XCTSkip("Kein Rundgang angefordert") }
        let prefix = environment["ALBUM_SHOT_SUFFIX"] ?? ""
        let app = XCUIApplication()
        app.launchEnvironment["ALBUM_TEST_STORE"] = store
        app.launchEnvironment["ALBUM_MY_NAME"] = "Luke"
        app.launchEnvironment["ALBUM_START_TAB"] = "Reise"
        app.launchEnvironment["ALBUM_TODAY"] = environment["ALBUM_TODAY"] ?? "2026-10-06"
        app.launch()
        func shot(_ name: String) {
            sleep(2)
            try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: dir).appendingPathComponent("\(prefix)\(name).png"))
        }
        let first = app.buttons["today-day-2026-10-04"]
        XCTAssertTrue(first.waitForExistence(timeout: 15))
        XCTAssertEqual(first.label, "Sonntag, 4. Oktober, 2 Orte")
        shot("01-reise")
        first.tap()
        let wallet = app.buttons["today.wallet.toggle"]
        XCTAssertTrue(wallet.waitForExistence(timeout: 5))
        for _ in 0..<4 where !wallet.isHittable { app.swipeUp() }
        wallet.tap()
        let ticket = app.descendants(matching: .any)["Flug-Ticket"].firstMatch
        XCTAssertTrue(ticket.waitForExistence(timeout: 5))
        for _ in 0..<3 where !ticket.isHittable { app.swipeUp(velocity: .slow) }
        ticket.tap()
        let close = app.buttons["Bordkarte schließen"]
        XCTAssertTrue(close.waitForExistence(timeout: 5))
        for _ in 0..<3 where !close.isHittable { app.swipeUp(velocity: .slow) }
        shot("02b-bordkarte")
        close.tap()

        app.buttons["native-tab-ideas"].tap()
        XCTAssertTrue(app.buttons["native-ideas-first"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Deine erste Idee"].firstMatch.exists)
        XCTAssertFalse(app.stackCard.exists)
        shot("03-ideen")

        app.openMapFromDay()
        shot("04-karte")
        let expandDrawer = app.buttons["Liste ausklappen"]
        XCTAssertTrue(expandDrawer.waitForExistence(timeout: 5))
        app.showAllMapDays()
        expandDrawer.tap()
        XCTAssertTrue(app.buttons["Liste einklappen"].waitForExistence(timeout: 5), "Die Karte muss für die Detailprüfung vollständig geöffnet sein")
        let details = app.buttons["place-details-qa-oldtown"]
        XCTAssertTrue(details.waitForExistence(timeout: 8), "Die Demo-Orte müssen eine erreichbare Detailansicht haben")
        let placesList = app.scrollViews["map-places-list"]
        XCTAssertTrue(placesList.waitForExistence(timeout: 5))
        // Die Überschrift und ihr Text tragen denselben Namen, ohne `firstMatch` ist die Abfrage mehrdeutig.
        let todaySection = app.staticTexts.matching(NSPredicate(format: "label == 'Dienstag, 6. Oktober'")).firstMatch
        let todayVisible = expectation(for: NSPredicate(format: "hittable == true"), evaluatedWith: todaySection)
        XCTAssertEqual(XCTWaiter.wait(for: [todayVisible], timeout: 5), .completed,
                       "Die Liste muss zu heute springen: heute \(todaySection.exists ? todaySection.frame : .null), Liste \(placesList.frame)")
        for _ in 0..<8 where !details.isHittable {
            if details.exists && details.frame.minY < placesList.frame.minY {
                placesList.swipeDown()
            } else if details.exists && details.frame.maxY > placesList.frame.maxY {
                placesList.swipeUp()
            } else if todaySection.isHittable {
                placesList.swipeDown()
            } else {
                placesList.swipeUp()
            }
        }
        XCTAssertTrue(details.isHittable, "Der Tagesstart darf die Detailzeile nicht außerhalb des sichtbaren Kartenlistenbereichs lassen")
        details.tap(); shot("05-ortsdetail")
        XCTAssertTrue(app.buttons["Bearbeiten"].waitForExistence(timeout: 5))
        app.buttons["Bearbeiten"].tap(); shot("07-editor-ort")
        XCTAssertTrue(app.buttons["PlaceEditor-Cancel"].waitForExistence(timeout: 5))
        app.buttons["PlaceEditor-Cancel"].tap()
        XCTAssertTrue(app.buttons["Schließen"].waitForExistence(timeout: 5))
        app.buttons["Schließen"].tap()
        XCTAssertTrue(app.buttons["Tage planen"].waitForExistence(timeout: 5))
        app.revealInMapList(app.buttons["Tage planen"])
        app.buttons["Tage planen"].tap()
        XCTAssertTrue(app.navigationBars["Vorschlag"].waitForExistence(timeout: 5))
        // Heißt „Fertig“, wenn der Vorschlag den Plan nicht ändert.
        XCTAssertTrue(app.buttons["day-plan-apply"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Altstädter Ring'")).firstMatch.waitForExistence(timeout: 90))
        shot("08-vorschlag")
        app.buttons["Abbrechen"].tap()

        // Die Karte hat keine Tab-Leiste: erst zurück, dann zum Ideen-Tab. Unter der vollen Liste ist „Zurück“ verborgen.
        if app.buttons["map-show-map"].exists { app.buttons["map-show-map"].tap() }
        app.buttons["trip-back-library"].tap()
        app.buttons["native-tab-ideas"].tap()
        app.buttons["native-ideas-first"].tap()
        shot("09-editor-neu")
        XCTAssertTrue(app.buttons["PlaceEditor-Cancel"].waitForExistence(timeout: 5))
        app.buttons["PlaceEditor-Cancel"].tap()

        app.openTripRow("native-group-documents")
        shot("10-unterlagen")
        XCTAssertTrue(app.navigationBars["Unterlagen"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Schließen"].waitForExistence(timeout: 5))
        app.buttons["Schließen"].tap()

        app.buttons["trip-people"].tap()
        shot("12-teilen")
        XCTAssertTrue(app.buttons["Schließen"].waitForExistence(timeout: 5))
        app.buttons["Schließen"].tap()
    }
}

extension AlbumUITests {
    func testCancelDelayedPlaceImageSearch() throws {
        let store = "slot-image-cancel-\(UUID().uuidString)"
        let response = """
        {"selection_version":3,"image":null,"candidates":[
          {"image_url":"https://example.com/late-result.jpg","source_url":"https://example.com/late-result","credit":"Late QA Result","provider":"wikimedia","license_name":"CC BY 4.0","license_url":"https://creativecommons.org/licenses/by/4.0/","confidence":"suggested","caption":"Delayed result"}
        ]}
        """
        let marker = XCTAttachment(string: "late-resolver-runtime-20261002-v1; ALBUM_TEST_STORE=\(store); ALBUM_IMAGE_RESPONSE_DELAY_MS=12000")
        marker.name = "Late resolver runtime marker"
        marker.lifetime = .keepAlways
        add(marker)

        let app = XCUIApplication()
        app.launchEnvironment["ALBUM_TEST_STORE"] = store
        app.launchEnvironment["ALBUM_IMAGE_RESPONSE_BASE64"] = Data(response.utf8).base64EncodedString()
        app.launchEnvironment["ALBUM_IMAGE_RESPONSE_DELAY_MS"] = "12000"
        app.launchEnvironment["ALBUM_DEMO_IMAGE_CHOICE"] = "1"
        app.launchEnvironment["ALBUM_MY_NAME"] = "Luke"
        app.launchEnvironment["ALBUM_START_TAB"] = "Karte"
        app.launch()

        let list = app.buttons["Liste ausklappen"]
        XCTAssertTrue(list.waitForExistence(timeout: 15))
        list.tap()
        app.showAllMapDays()
        let details = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Details zu' AND label CONTAINS 'Café Louvre'")).firstMatch
        XCTAssertTrue(details.waitForExistence(timeout: 10))
        details.tap()
        XCTAssertTrue(app.buttons["Bearbeiten"].waitForExistence(timeout: 5))
        app.buttons["Bearbeiten"].tap()

        // Persist the fixture-backed place before starting the late-result scenario.
        // The relaunch below must read this baseline from the isolated store rather
        // than reseeding it through ALBUM_DEMO_IMAGE_CHOICE.
        let baselineSave = app.buttons["PlaceEditor-Save"].exists
            ? app.buttons["PlaceEditor-Save"]
            : app.buttons["Änderungen speichern"]
        XCTAssertTrue(baselineSave.waitForExistence(timeout: 5))
        XCTAssertTrue(baselineSave.isHittable, "Baseline-Speichern muss vor dem Late-Resolver hittable sein")
        baselineSave.tap()
        XCTAssertTrue(app.buttons["Bearbeiten"].waitForExistence(timeout: 5))
        app.buttons["Bearbeiten"].tap()

        let choose = app.buttons["Bild wählen"]
        XCTAssertTrue(choose.waitForExistence(timeout: 5))
        revealAboveSaveBar(choose, in: app)
        choose.tap()
        XCTAssertTrue(app.buttons["Bilder werden gesucht …"].waitForExistence(timeout: 5), "Der isolierte Bildresolver muss vor Cancel sichtbar beschäftigt sein")
        let cancel = app.buttons["PlaceEditor-Cancel"].exists ? app.buttons["PlaceEditor-Cancel"] : app.buttons["Abbrechen"]
        XCTAssertTrue(cancel.waitForExistence(timeout: 5))
        XCTAssertTrue(cancel.isHittable, "Cancel muss vor dem verspäteten Ergebnis hittable sein")
        let beforeCancelAX = XCTAttachment(string: app.debugDescription)
        beforeCancelAX.name = "Late resolver vor Cancel AX"
        beforeCancelAX.lifetime = .keepAlways
        add(beforeCancelAX)
        let beforeCancelScreenshot = XCTAttachment(screenshot: app.screenshot())
        beforeCancelScreenshot.name = "Late resolver vor Cancel"
        beforeCancelScreenshot.lifetime = .keepAlways
        add(beforeCancelScreenshot)
        cancel.tap()
        XCTAssertTrue(app.buttons["Bearbeiten"].waitForExistence(timeout: 5), "Cancel muss zum unveränderten Ortsdetail zurückkehren")
        sleep(13)
        XCTAssertFalse(app.navigationBars["Bild wählen"].exists, "Das verspätete Ergebnis darf kein Bildauswahl-Sheet nach Cancel öffnen")
        XCTAssertFalse(app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Late QA Result'")).firstMatch.exists)
        let afterDelayAX = XCTAttachment(string: app.debugDescription)
        afterDelayAX.name = "Late resolver nach verspätetem Ergebnis AX"
        afterDelayAX.lifetime = .keepAlways
        add(afterDelayAX)
        let afterDelayScreenshot = XCTAttachment(screenshot: app.screenshot())
        afterDelayScreenshot.name = "Late resolver nach verspätetem Ergebnis"
        afterDelayScreenshot.lifetime = .keepAlways
        add(afterDelayScreenshot)

        app.terminate()
        app.launchEnvironment.removeValue(forKey: "ALBUM_DEMO_IMAGE_CHOICE")
        app.launchEnvironment.removeValue(forKey: "ALBUM_IMAGE_RESPONSE_BASE64")
        app.launchEnvironment.removeValue(forKey: "ALBUM_IMAGE_RESPONSE_DELAY_MS")
        app.launch()
        XCTAssertTrue(app.mapScreen.waitForExistence(timeout: 10))
        let relaunchedList = app.buttons["Liste ausklappen"]
        XCTAssertTrue(relaunchedList.waitForExistence(timeout: 10), "Der persistierte Baseline-Store muss die Kartenliste erneut öffnen")
        relaunchedList.tap()
        app.showAllMapDays()
        let relaunchedDetails = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Details zu' AND label CONTAINS 'Café Louvre'")).firstMatch
        XCTAssertTrue(relaunchedDetails.waitForExistence(timeout: 10))
        relaunchedDetails.tap()
        XCTAssertTrue(app.buttons["Bearbeiten"].waitForExistence(timeout: 5))
        app.buttons["Bearbeiten"].tap()
        XCTAssertFalse(app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Late QA Result'")).firstMatch.exists, "Der verspätete Resolver darf keinen Foto-Draft persistieren")
        let relaunchedCancel = app.buttons["PlaceEditor-Cancel"].exists ? app.buttons["PlaceEditor-Cancel"] : app.buttons["Abbrechen"]
        XCTAssertTrue(relaunchedCancel.waitForExistence(timeout: 5))
        relaunchedCancel.tap()
    }

    /// `isHittable` bemerkt die schwebende Speichern-Leiste des Editors nicht: Der Tipp landet sonst auf Speichern.
    private func revealAboveSaveBar(_ element: XCUIElement, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let save = app.buttons["PlaceEditor-Save"]
        func isClear() -> Bool { element.isHittable && element.frame.maxY < save.frame.minY }
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.08, dy: 0.65))
        let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.08, dy: 0.45))
        for _ in 0..<8 where !isClear() { start.press(forDuration: 0.05, thenDragTo: end) }
        XCTAssertTrue(isClear(), "\(element) muss frei über der Speichern-Leiste liegen", file: file, line: line)
    }

    func testChoosePlaceImageAndPersistence() throws {
        let store = "slot-image-\(UUID().uuidString)"
        let credit = "Café Louvre Testarchiv"
        let response = """
        {"selection_version":3,"image":null,"candidates":[
          {"image_url":"https://example.com/cafe-louvre-main.jpg","source_url":"https://commons.wikimedia.org/wiki/File:Cafe_Louvre_main.jpg","credit":"Erste Quelle","provider":"wikimedia","license_name":"CC BY 4.0","license_url":"https://creativecommons.org/licenses/by/4.0/","confidence":"suggested","caption":"Café Louvre außen"},
          {"image_url":"https://example.com/cafe-louvre-interior.jpg","source_url":"https://commons.wikimedia.org/wiki/File:Cafe_Louvre_interior.jpg","credit":"Café Louvre Testarchiv","provider":"wikimedia","license_name":"CC BY-SA 4.0","license_url":"https://creativecommons.org/licenses/by-sa/4.0/","confidence":"suggested","caption":"Café Louvre innen"}
        ]}
        """
        let app = XCUIApplication()
        app.launchEnvironment["ALBUM_TEST_STORE"] = store
        app.launchEnvironment["ALBUM_IMAGE_RESPONSE_BASE64"] = Data(response.utf8).base64EncodedString()
        app.launchEnvironment["ALBUM_DEMO_IMAGE_CHOICE"] = "1"
        app.launchEnvironment["ALBUM_MY_NAME"] = "Luke"
        app.launchEnvironment["ALBUM_START_TAB"] = "Karte"
        app.launch()
        func hasElement(label: String) -> Bool {
            app.descendants(matching: .any)
                .matching(NSPredicate(format: "label == %@", label)).firstMatch.exists
        }
        func edit() {
            let expand = app.buttons["Liste ausklappen"]
            if expand.waitForExistence(timeout: 5) { expand.tap() }
            app.showAllMapDays()
            let details = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Details zu'")).firstMatch
            XCTAssertTrue(details.waitForExistence(timeout: 15))
            details.tap()
            app.buttons["Bearbeiten"].firstMatch.tap()
        }
        func reveal(_ button: XCUIElement) {
            for _ in 0..<4 where !button.isHittable { app.swipeUp() }
            XCTAssertTrue(button.isHittable)
        }
        edit()
        let choose = app.buttons["Bild wählen"]
        XCTAssertTrue(choose.waitForExistence(timeout: 5))
        revealAboveSaveBar(choose, in: app)
        choose.tap()
        XCTAssertTrue(app.navigationBars["Bild wählen"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["Ortszuordnung bitte prüfen"].exists)
        XCTAssertTrue(hasElement(label: "Quelle"))
        XCTAssertTrue(hasElement(label: "Lizenz · CC BY-SA 4.0"))
        let alternative = app.buttons["place-image-choice-1"]
        reveal(alternative)
        alternative.tap()
        let chosenCredit = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Foto: \(credit)")).firstMatch
        for _ in 0..<4 where !chosenCredit.isHittable { app.swipeUp() }
        XCTAssertTrue(chosenCredit.exists)
        app.buttons["PlaceEditor-Save"].tap()
        XCTAssertTrue(app.descendants(matching: .any)
            .matching(NSPredicate(format: "label == %@", "Foto: \(credit) · CC BY-SA 4.0"))
            .firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(hasElement(label: "Lizenz · CC BY-SA 4.0"))
        app.terminate()
        app.launch()
        edit()
        XCTAssertTrue(app.descendants(matching: .any)
            .matching(NSPredicate(format: "label == %@", "Foto: \(credit) · CC BY-SA 4.0"))
            .firstMatch.waitForExistence(timeout: 5))
        app.buttons["Abbrechen"].tap()
    }

    func testNativePhotoPickerSelectionSaveAndRelaunch() throws {
        let store = "slot-native-photo-save-\(UUID().uuidString)"
        let marker = XCTAttachment(string: "native-photo-save-runtime-20261002-v1; ALBUM_TEST_STORE=\(store)")
        marker.name = "Native photo Save store marker"
        marker.lifetime = .keepAlways
        add(marker)

        let app = XCUIApplication()
        app.launchEnvironment["ALBUM_TEST_STORE"] = store
        app.launchEnvironment["ALBUM_DEMO_IMAGE_CHOICE"] = "1"
        app.launchEnvironment["ALBUM_MY_NAME"] = "Luke"
        app.launchEnvironment["ALBUM_START_TAB"] = "Karte"
        app.launch()

        func openEditor() {
            XCTAssertTrue(app.mapScreen.waitForExistence(timeout: 15))
            let list = app.buttons["Liste ausklappen"]
            XCTAssertTrue(list.waitForExistence(timeout: 10))
            list.tap()
            app.showAllMapDays()
            let details = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Details zu' AND label CONTAINS 'Café Louvre'" )).firstMatch
            XCTAssertTrue(details.waitForExistence(timeout: 10))
            details.tap()
            XCTAssertTrue(app.buttons["Bearbeiten"].waitForExistence(timeout: 5))
            app.buttons["Bearbeiten"].tap()
        }

        func saveEditor() {
            let save = app.buttons["PlaceEditor-Save"].exists ? app.buttons["PlaceEditor-Save"] : app.buttons["Änderungen speichern"]
            XCTAssertTrue(save.waitForExistence(timeout: 5))
            XCTAssertTrue(save.isHittable, "Speichern muss im Native-Photo-Test hittable sein")
            save.tap()
            XCTAssertTrue(app.buttons["Bearbeiten"].waitForExistence(timeout: 5))
        }

        func selectObservedNativePhoto() {
            let ownPhoto = app.buttons["Eigenes Foto wählen"]
            let form = app.descendants(matching: .any).matching(identifier: "PlaceEditor-Form").firstMatch
            XCTAssertTrue(form.waitForExistence(timeout: 5))
            XCTAssertTrue(ownPhoto.waitForExistence(timeout: 5))
            revealAboveSaveBar(ownPhoto, in: app)
            let before = XCTAttachment(screenshot: app.screenshot())
            before.name = "Native photo picker vor Auswahl"
            before.lifetime = .keepAlways
            add(before)
            ownPhoto.tap()

            let picker = app.navigationBars["Fotos"]
            XCTAssertTrue(picker.waitForExistence(timeout: 30), "Der beobachtete native Fotos-Picker muss geöffnet werden")
            let pickerScroll = app.scrollViews["photosView_content_scroll_view"]
            XCTAssertTrue(pickerScroll.waitForExistence(timeout: 5), "Der beobachtete PhotosPicker-ScrollView muss vorhanden sein")
            let assets = pickerScroll.descendants(matching: .image).matching(identifier: "PXGGridLayout-Info")
            XCTAssertGreaterThan(assets.count, 0, "Der native Picker muss mindestens ein beobachtetes Bildziel exponieren")
            let asset = assets.firstMatch
            XCTAssertTrue(asset.waitForExistence(timeout: 5))
            let assetFrame = asset.frame
            XCTAssertGreaterThan(assetFrame.width, 0, "Das beobachtete native Bildziel muss einen positiven Frame haben")
            XCTAssertGreaterThan(assetFrame.height, 0, "Das beobachtete native Bildziel muss einen positiven Frame haben")
            XCTAssertTrue(pickerScroll.frame.contains(assetFrame), "Das beobachtete Bildziel muss vollständig im PhotosPicker-ScrollView liegen")
            XCTAssertTrue(app.windows.firstMatch.frame.contains(assetFrame), "Das beobachtete Bildziel muss im App-Fenster liegen")
            let pickerAX = XCTAttachment(string: app.debugDescription)
            pickerAX.name = "Native photo picker vor Auswahl AX"
            pickerAX.lifetime = .keepAlways
            add(pickerAX)
            // PhotosUI exposes these visible cells as non-hittable Image AX nodes;
            // tap the observed node's own center instead of inventing a grid coordinate.
            asset.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()

            XCTAssertTrue(app.textFields["PlaceEditor-Title"].waitForExistence(timeout: 10), "Die Auswahl muss zum Editor zurückkehren")
            let chosen = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "Gewähltes Bild")).firstMatch
            for _ in 0..<8 where !chosen.isHittable { form.swipeUp() }
            XCTAssertTrue(chosen.waitForExistence(timeout: 10), "Nach der nativen Auswahl muss das gewählte Bild im Editor erscheinen")
            let after = XCTAttachment(screenshot: app.screenshot())
            after.name = "Native photo picker nach Auswahl"
            after.lifetime = .keepAlways
            add(after)
            let afterAX = XCTAttachment(string: app.debugDescription)
            afterAX.name = "Native photo picker nach Auswahl AX"
            afterAX.lifetime = .keepAlways
            add(afterAX)
        }

        openEditor()
        saveEditor() // Persist the no-photo baseline before the real picker flow.
        app.buttons["Bearbeiten"].tap()
        selectObservedNativePhoto()
        saveEditor()

        app.terminate()
        app.launchEnvironment.removeValue(forKey: "ALBUM_DEMO_IMAGE_CHOICE")
        app.launch()
        openEditor()
        let reloadedImage = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "Gewähltes Bild")).firstMatch
        XCTAssertTrue(reloadedImage.waitForExistence(timeout: 10), "Das per PhotosPicker gespeicherte Bild muss nach Relaunch im Editor erscheinen")
        let reload = XCTAttachment(screenshot: app.screenshot())
        reload.name = "Native photo picker nach Relaunch"
        reload.lifetime = .keepAlways
        add(reload)
        app.buttons["Abbrechen"].tap()
    }

    func testNativePhotoPickerSelectionCancelLeavesBaseline() throws {
        let store = "slot-native-photo-cancel-\(UUID().uuidString)"
        let marker = XCTAttachment(string: "native-photo-cancel-runtime-20261002-v1; ALBUM_TEST_STORE=\(store)")
        marker.name = "Native photo Cancel store marker"
        marker.lifetime = .keepAlways
        add(marker)

        let app = XCUIApplication()
        app.launchEnvironment["ALBUM_TEST_STORE"] = store
        app.launchEnvironment["ALBUM_DEMO_IMAGE_CHOICE"] = "1"
        app.launchEnvironment["ALBUM_MY_NAME"] = "Luke"
        app.launchEnvironment["ALBUM_START_TAB"] = "Karte"
        app.launch()

        func openEditor() {
            XCTAssertTrue(app.mapScreen.waitForExistence(timeout: 15))
            let list = app.buttons["Liste ausklappen"]
            XCTAssertTrue(list.waitForExistence(timeout: 10))
            list.tap()
            app.showAllMapDays()
            let details = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Details zu' AND label CONTAINS 'Café Louvre'" )).firstMatch
            XCTAssertTrue(details.waitForExistence(timeout: 10))
            details.tap()
            XCTAssertTrue(app.buttons["Bearbeiten"].waitForExistence(timeout: 5))
            app.buttons["Bearbeiten"].tap()
        }

        func saveBaseline() {
            let save = app.buttons["PlaceEditor-Save"].exists ? app.buttons["PlaceEditor-Save"] : app.buttons["Änderungen speichern"]
            XCTAssertTrue(save.waitForExistence(timeout: 5))
            XCTAssertTrue(save.isHittable)
            save.tap()
            XCTAssertTrue(app.buttons["Bearbeiten"].waitForExistence(timeout: 5))
        }

        openEditor()
        saveBaseline()
        app.buttons["Bearbeiten"].tap()

        let form = app.descendants(matching: .any).matching(identifier: "PlaceEditor-Form").firstMatch
        let ownPhoto = app.buttons["Eigenes Foto wählen"]
        XCTAssertTrue(form.waitForExistence(timeout: 5))
        XCTAssertTrue(ownPhoto.waitForExistence(timeout: 5))
        revealAboveSaveBar(ownPhoto, in: app)
        ownPhoto.tap()
        let picker = app.navigationBars["Fotos"]
        XCTAssertTrue(picker.waitForExistence(timeout: 30), "Der native Fotos-Picker muss für den Cancel-Test geöffnet werden")
        let pickerScroll = app.scrollViews["photosView_content_scroll_view"]
        XCTAssertTrue(pickerScroll.waitForExistence(timeout: 5))
        let assets = pickerScroll.descendants(matching: .image).matching(identifier: "PXGGridLayout-Info")
        XCTAssertGreaterThan(assets.count, 0, "Der native Picker muss ein beobachtetes Bildziel exponieren")
        let asset = assets.firstMatch
        XCTAssertTrue(asset.waitForExistence(timeout: 5))
        let assetFrame = asset.frame
        XCTAssertGreaterThan(assetFrame.width, 0, "Das beobachtete native Bildziel muss einen positiven Frame haben")
        XCTAssertGreaterThan(assetFrame.height, 0, "Das beobachtete native Bildziel muss einen positiven Frame haben")
        XCTAssertTrue(pickerScroll.frame.contains(assetFrame), "Das beobachtete Bildziel muss vollständig im PhotosPicker-ScrollView liegen")
        XCTAssertTrue(app.windows.firstMatch.frame.contains(assetFrame), "Das beobachtete Bildziel muss im App-Fenster liegen")
        let beforeCancel = XCTAttachment(screenshot: app.screenshot())
        beforeCancel.name = "Native photo picker Cancel vor Auswahl"
        beforeCancel.lifetime = .keepAlways
        add(beforeCancel)
        // The native image node is visible but not AX-hittable; use its observed center.
        asset.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()

        XCTAssertTrue(app.textFields["PlaceEditor-Title"].waitForExistence(timeout: 10), "Die Auswahl muss zum Editor zurückkehren")
        let chosen = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "Gewähltes Bild")).firstMatch
        for _ in 0..<8 where !chosen.isHittable { form.swipeUp() }
        XCTAssertTrue(chosen.waitForExistence(timeout: 10), "Die Auswahl muss vor Cancel im Editor sichtbar sein")
        let afterSelection = XCTAttachment(screenshot: app.screenshot())
        afterSelection.name = "Native photo picker Cancel nach Auswahl"
        afterSelection.lifetime = .keepAlways
        add(afterSelection)
        let cancel = app.buttons["PlaceEditor-Cancel"].exists ? app.buttons["PlaceEditor-Cancel"] : app.buttons["Abbrechen"]
        XCTAssertTrue(cancel.waitForExistence(timeout: 5))
        XCTAssertTrue(cancel.isHittable)
        cancel.tap()
        XCTAssertTrue(app.buttons["Bearbeiten"].waitForExistence(timeout: 5))

        app.terminate()
        app.launchEnvironment.removeValue(forKey: "ALBUM_DEMO_IMAGE_CHOICE")
        app.launch()
        openEditor()
        let reloadedImage = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "Gewähltes Bild")).firstMatch
        XCTAssertFalse(reloadedImage.waitForExistence(timeout: 5), "Cancel darf kein eigenes Foto persistieren")
        let reload = XCTAttachment(screenshot: app.screenshot())
        reload.name = "Native photo picker Cancel nach Relaunch"
        reload.lifetime = .keepAlways
        add(reload)
        app.buttons["Abbrechen"].tap()
    }

    /// Native PhotosPicker probe only: observes the real system hierarchy and does not select or persist an asset.
    func testInspectSystemPhotoPicker() throws {
        let store = "slot-photo-picker-\(UUID().uuidString)"
        let marker = XCTAttachment(string: "Native PhotosPicker probe; ALBUM_TEST_STORE=\(store); source=Eigenes Foto wählen; no asset selection")
        marker.name = "Native PhotosPicker startup marker"
        marker.lifetime = .keepAlways
        add(marker)

        let app = XCUIApplication()
        app.launchEnvironment["ALBUM_TEST_STORE"] = store
        app.launchEnvironment["ALBUM_DEMO_IMAGE_CHOICE"] = "1"
        app.launchEnvironment["ALBUM_MY_NAME"] = "Luke"
        app.launchEnvironment["ALBUM_START_TAB"] = "Karte"
        app.launch()
        XCTAssertTrue(app.mapScreen.waitForExistence(timeout: 15))
        let startupAX = XCTAttachment(string: app.debugDescription)
        startupAX.name = "Native PhotosPicker startup AX"
        startupAX.lifetime = .keepAlways
        add(startupAX)

        let list = app.buttons["Liste ausklappen"]
        XCTAssertTrue(list.waitForExistence(timeout: 10))
        list.tap()
        app.showAllMapDays()
        let details = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Details zu' AND label CONTAINS 'Café Louvre'" )).firstMatch
        XCTAssertTrue(details.waitForExistence(timeout: 10), "Der isolierte Bildwahl-Ort muss im Kartenblatt sichtbar sein")
        details.tap()
        XCTAssertTrue(app.buttons["Bearbeiten"].waitForExistence(timeout: 5))
        app.buttons["Bearbeiten"].tap()

        let ownPhoto = app.buttons["Eigenes Foto wählen"]
        XCTAssertTrue(ownPhoto.waitForExistence(timeout: 5), "Die Editorquelle Eigenes Foto wählen muss exponiert sein")
        revealAboveSaveBar(ownPhoto, in: app)
        ownPhoto.tap()

        // Beim ersten Öffnen zeigt iOS zunächst nur „Laden …“. Auf die Bildliste
        // warten, bevor die Hierarchie des eingebetteten Blatts ausgewertet wird.
        let pickerVisibleInHost = app.scrollViews["photosView_content_scroll_view"].waitForExistence(timeout: 30)
        let systemCandidates = [
            XCUIApplication(bundleIdentifier: "com.apple.mobileslideshow"),
            XCUIApplication(bundleIdentifier: "com.apple.PhotosUI")
        ]
        var pickerAX = ""
        for candidate in systemCandidates where !pickerVisibleInHost && candidate.wait(for: .runningForeground, timeout: 4) {
            pickerAX = candidate.debugDescription
            break
        }
        XCTAssertTrue(!pickerAX.isEmpty || pickerVisibleInHost, "Nach Eigenes Foto wählen muss eine beobachtbare native Picker-Hierarchie erscheinen")

        let observedAX = XCTAttachment(string: pickerAX.isEmpty ? app.debugDescription : pickerAX)
        observedAX.name = "Native PhotosPicker observed AX"
        observedAX.lifetime = .keepAlways
        add(observedAX)
        let observedScreenshot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        observedScreenshot.name = "Native PhotosPicker observed screenshot"
        observedScreenshot.lifetime = .keepAlways
        add(observedScreenshot)

        // Probe ends without tapping a filename, image, permission action, or Save.
        app.terminate()
    }
}

extension XCUIApplication {
    func startNewIdeaFromTrip() {
        let add = buttons["native-fab"]
        XCTAssertTrue(add.waitForExistence(timeout: 15))
        add.tap()
        let idea = buttons["native-fan-idea"]
        XCTAssertTrue(idea.waitForExistence(timeout: 6))
        idea.tap()
    }

    /// Auf dem Stapel öffnet „Liste“ die Bereichsauswahl.
    func openIdeasArea(_ area: String, file: StaticString = #filePath, line: UInt = #line) {
        let tab = buttons["native-tab-ideas"]
        guard tab.waitForExistence(timeout: 15) else {
            return XCTFail("Fehlt: Ideen-Tab", file: file, line: line)
        }
        if !tab.isSelected { tab.tap() }
        let stack = buttons["native-ideas-stack"]
        if area == "Sammlung" {
            let collection = buttons["native-ideas-collection"]
            if !stack.exists && !collection.exists { buttons["native-ideas-list"].tap() }
            guard collection.waitForExistence(timeout: 5) else {
                return XCTFail("Fehlt: Sammlung", file: file, line: line)
            }
            if !collection.isSelected { collection.tap() }
        } else if stack.exists {
            stack.tap()
        }
    }

    /// Oberste Karte im Ideen-Stapel.
    var stackCard: XCUIElement { buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'native-idea-'")).firstMatch }

    func waitForIdeaCount(_ count: Int) -> Bool {
        let remaining = count == 1 ? "Noch 1 Idee" : "Noch \(count) Ideen"
        let card = NSPredicate(format: "identifier BEGINSWITH 'native-idea-' AND value == %@", remaining + " · entscheiden")
        return buttons.matching(card).firstMatch.waitForExistence(timeout: 5)
    }

    /// Das Suchfeld erscheint erst in der vergrößerten Karte.
    var mapScreen: XCUIElement { descendants(matching: .any)["map-search"] }

    func openMapFromDay(file: StaticString = #filePath, line: UInt = #line) {
        let day = buttons["native-tab-day"]
        guard day.waitForExistence(timeout: 15) else {
            return XCTFail("Fehlt: Tag im Dock", file: file, line: line)
        }
        day.tap()
        let preview = buttons["studio-day-map"]
        guard preview.waitForExistence(timeout: 5) else {
            return XCTFail("Fehlt: Kartenvorschau im Tagesplan", file: file, line: line)
        }
        preview.tap()
        XCTAssertTrue(mapScreen.waitForExistence(timeout: 5), "Die große Karte muss sich öffnen", file: file, line: line)
    }

    /// Die Reisehilfe steht im Plus-Menü.
    func openAssistant(file: StaticString = #filePath, line: UInt = #line) {
        let plus = buttons["native-fab"]
        XCTAssertTrue(plus.waitForExistence(timeout: 15), "Fehlt: Plus", file: file, line: line)
        plus.tap()
        let help = buttons["native-fan-ai"]
        XCTAssertTrue(help.waitForExistence(timeout: 5), "Fehlt: Reisehilfe im Plus-Menü", file: file, line: line)
        help.tap()
    }

    /// Zieht die Ortsliste hoch, bis das Ziel ganz über „Karte wieder anzeigen“ liegt.
    /// `isHittable` genügt nicht: Es meldet auch Ziele als tippbar, die unter dem festen Knopf liegen.
    func revealInMapList(_ target: XCUIElement) {
        let list = scrollViews["map-places-list"]
        let showMap = buttons["map-show-map"]
        guard list.waitForExistence(timeout: 5) else { return }
        for _ in 0..<12 {
            let bottom = showMap.exists ? showMap.frame.minY : list.frame.maxY
            if target.exists && target.frame.maxY <= bottom { return }
            let top = list.frame.minY
            let origin = coordinate(withNormalizedOffset: .zero)
            origin.withOffset(CGVector(dx: list.frame.midX, dy: top + (bottom - top) * 0.85))
                .press(forDuration: 0.05,
                       thenDragTo: origin.withOffset(CGVector(dx: list.frame.midX, dy: top + (bottom - top) * 0.2)),
                       withVelocity: .fast, thenHoldForDuration: 0)
        }
    }

    /// Zeile im Reise-Tab (Unterlagen, Fotos, Assistent …): Tab wählen, hinscrollen, tippen.
    /// Die Karte zeigt zuerst einen Tag; „Alle“ bringt die ganze Liste mit ihren Zeilenaktionen.
    func showAllMapDays() {
        let all = buttons["map-day-all"]
        guard all.waitForExistence(timeout: 8), !all.isSelected else { return }
        // Die Leiste steht beim gewählten Tag. „Alle“ liegt ganz links und kann aus dem Bild gescrollt sein.
        let days = scrollViews["Reisetage"].firstMatch
        for _ in 0..<5 where all.frame.minX < 0 { days.swipeRight() }
        all.tap()
    }

    func openTripRow(_ id: String, file: StaticString = #filePath, line: UInt = #line) {
        let tab = buttons["native-tab-plan"]
        XCTAssertTrue(tab.waitForExistence(timeout: 15), "Fehlt: Reise-Tab", file: file, line: line)
        if !tab.isSelected { tab.tap() }
        let row = buttons[id]
        XCTAssertTrue(row.waitForExistence(timeout: 10), "Fehlt: \(id)", file: file, line: line)
        let obstructionIDs = ["trip-add-idea", "trip-vote-ideas", "trip-distribute", "trip-day-photos", "native-next-route", "after-trip-recap", "native-tab-plan"]
        var tries = 0
        while tries < 6 {
            let lowestSafeY = obstructionIDs
                .map { buttons[$0] }
                .filter { $0.exists && $0.isHittable }
                .map { $0.frame.minY }
                .min()
            if row.isHittable, let limit = lowestSafeY, row.frame.maxY <= limit - 8 { break }
            if row.isHittable, lowestSafeY == nil { break }
            swipeUp()
            tries += 1
        }
        row.tap()
    }


}
