import XCTest
import UIKit

final class NativePrototypeUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }
    private func launch(reduced: Bool = false, globalImages: Bool = false, discovery: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["ALBUM_TEST_STORE"] = "slot-native-port-\(UUID().uuidString)"
        app.launchEnvironment["ALBUM_MY_NAME"] = "QA"
        app.launchEnvironment["ALBUM_TODAY"] = "2026-10-06"
        app.launchEnvironment["ALBUM_ASSISTANT_FIXTURE"] = "Antwort aus dem Testalbum."
        // Legacy card-first assertions are an explicit fixture; production
        // starts in the selected trip/library flow.
        app.launchEnvironment["ALBUM_LEGACY_HOME_QA"] = "1"
        if reduced { app.launchEnvironment["ALBUM_QA_REDUCE_MOTION"] = "1" }
        if globalImages {
            app.launchEnvironment["ALBUM_EMPTY_TEST_STORE"] = "1"
            app.launchEnvironment["ALBUM_GLOBAL_IMAGE_QA"] = "1"
        }
        if discovery {
            app.launchEnvironment["ALBUM_EMPTY_TEST_STORE"] = "1"
            app.launchEnvironment["ALBUM_DISCOVERY_QA"] = "1"
        }
        app.launchArguments += ["-AppleLanguages", "(de)", "-AppleLocale", "de_DE"]
        app.launch()
        return app
    }

    private func tap(_ id: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let button = app.buttons[id]
        XCTAssertTrue(button.waitForExistence(timeout: 10), "Fehlt: \(id)", file: file, line: line)
        XCTAssertEqual(app.buttons.matching(identifier: id).count, 1, app.debugDescription, file: file, line: line)
        if button.exists { button.tap() }
    }


    /// Scrollt (max. 6 Wischer) bis das Element sichtbar und tippbar ist.
    @discardableResult
    private func reveal(_ id: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        let element = app.buttons[id]
        XCTAssertTrue(element.waitForExistence(timeout: 10), "Fehlt: \(id)", file: file, line: line)
        var tries = 0
        while !element.isHittable && tries < 6 { app.swipeUp(); tries += 1 }
        return element
    }

    /// Reise-Tab, dann zum Element der früheren Gruppe scrollen und tippen.
    private func tapGroup(_ id: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        tap("native-tab-plan", in: app, file: file, line: line)
        reveal(id, in: app, file: file, line: line)
        tap(id, in: app, file: file, line: line)
    }

    /// Ideen starten im Stapel; die Zeilenliste erscheint erst nach Tipp auf „Liste“.
    private func showIdeaList(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        tap("native-ideas-list", in: app, file: file, line: line)
    }

    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIApplication().screenshot())
        attachment.name = "native-\(name)"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func testNewIdeaLoadsPhotoAutomaticallyAndKeepsItAfterRelaunch() {
        let app = XCUIApplication()
        let live = ProcessInfo.processInfo.environment["ALBUM_LIVE_AUTO_PHOTO_UI_QA"] == "1"
        let ideaTitle = live ? "Knedlín" : "Auto Photo Café"
        let expectedCredit = live ? "Website-Vorschau" : "Automatisches Testfoto"
        app.launchEnvironment["ALBUM_TEST_STORE"] = "slot-auto-photo-ui-\(UUID().uuidString)"
        app.launchEnvironment["ALBUM_EMPTY_TEST_STORE"] = "1"
        app.launchEnvironment["ALBUM_LEGACY_HOME_QA"] = "1"
        app.launchEnvironment[live ? "ALBUM_AUTO_PHOTO_LIVE_QA" : "ALBUM_AUTO_PHOTO_QA"] = "1"
        app.launchEnvironment["ALBUM_MY_NAME"] = "QA"
        app.launchArguments += ["-AppleLanguages", "(de)", "-AppleLocale", "de_DE"]
        app.launch()
        tap("native-trip-prag", in: app)
        tap("native-tab-ideas", in: app)
        tap("native-new-place", in: app)
        let title = app.textFields["PlaceEditor-Title"]
        XCTAssertTrue(title.waitForExistence(timeout: 8))
        title.tap()
        title.typeText(ideaTitle)
        tap("PlaceEditor-Save", in: app)
        let throwButton = app.buttons["Einwurf-Knopf"]
        if throwButton.waitForExistence(timeout: 4) { throwButton.tap() }
        XCTAssertTrue(app.buttons["native-new-place"].waitForExistence(timeout: 10))
        showIdeaList(in: app)
        if live {
            let resolve = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "native-resolve-")).firstMatch
            if resolve.waitForExistence(timeout: 8) {
                resolve.tap()
                let branch = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@ AND label CONTAINS[cd] %@", "native-resolution-candidate-", "Národní")).firstMatch
                XCTAssertTrue(branch.waitForExistence(timeout: 8), app.debugDescription)
                branch.tap()
            }
        }
        let row = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@ AND label CONTAINS %@", "native-idea-", ideaTitle)).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 15), app.debugDescription)
        let rowReady = XCTNSPredicateExpectation(predicate: NSPredicate(format: "hittable == true"), object: row)
        XCTAssertEqual(XCTWaiter.wait(for: [rowReady], timeout: 12), .completed, app.debugDescription)
        row.tap()
        let credit = app.links.matching(NSPredicate(format: "label CONTAINS %@", expectedCredit)).firstMatch
        XCTAssertTrue(credit.waitForExistence(timeout: 15), app.debugDescription)
        capture(live ? "live-automatic-photo-after-save" : "automatic-photo-after-save")
        app.terminate()
        app.launch()
        tap("native-trip-prag", in: app)
        tap("native-tab-ideas", in: app)
        showIdeaList(in: app)
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        row.tap()
        XCTAssertTrue(credit.waitForExistence(timeout: 10), app.debugDescription)
        capture(live ? "live-automatic-photo-after-relaunch" : "automatic-photo-after-relaunch")
    }

    func testImportAndAdventureFromTrip() {
        let app = launch()
        tap("native-trip-prag", in: app)
        tap("native-tab-ideas", in: app)
        tap("ideas-import", in: app)
        XCTAssertTrue(app.navigationBars["Ideen erkennen"].waitForExistence(timeout: 8))
        tap("magic-import-close", in: app)
        tap("native-tab-plan", in: app)
        tap("trip-more-menu", in: app)
        app.descendants(matching:.any).matching(NSPredicate(format:"label == %@", "Unterwegs")).firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Unterwegs"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["adventure-live"].waitForExistence(timeout: 8))
        capture("unterwegs")
        tap("adventure-dismiss", in: app)
    }

    func testDestinationWeatherWithConsent() throws {
        guard ProcessInfo.processInfo.environment["ALBUM_TRIP_DEVICE_QA"] == "1" else {
            throw XCTSkip("Nur für den isolierten Test von Wetter und Live-Aktivität")
        }
        let app = launch()
        tap("native-trip-prag", in: app)
        tap("native-tab-plan", in: app)
        func setWeather(_ enabled:Bool) {
            let action = app.buttons[enabled ? "destination-weather-on" : "destination-weather-off"]
            let reverse = app.buttons[enabled ? "destination-weather-off" : "destination-weather-on"]
            if reverse.exists { return }
            for _ in 0..<8 {
                if action.isHittable, action.frame.maxY < app.frame.height - 110 { break }
                app.swipeUp()
            }
            XCTAssertTrue(action.isHittable)
            action.tap()
            XCTAssertTrue(reverse.waitForExistence(timeout:6))
        }
        setWeather(false)
        setWeather(true)
        let forecast = app.staticTexts.matching(NSPredicate(format:"label CONTAINS %@", "°C")).firstMatch
        let received = forecast.waitForExistence(timeout:25)
        setWeather(false)
        XCTAssertTrue(received)
    }

    func testLockScreenWithConsent() throws {
        guard ProcessInfo.processInfo.environment["ALBUM_TRIP_DEVICE_QA"] == "1" else {
            throw XCTSkip("Nur für den isolierten Test der Live-Aktivität")
        }
        let app = launch()
        tap("native-trip-prag", in: app)
        tap("native-tab-plan", in: app)
        tap("trip-more-menu", in: app)
        app.descendants(matching:.any).matching(NSPredicate(format:"label == %@", "Unterwegs")).firstMatch.tap()
        tap("adventure-live", in: app)
        let consent = app.buttons["Einblenden"].firstMatch
        XCTAssertTrue(consent.waitForExistence(timeout:5))
        consent.tap()
        let live = app.buttons["adventure-live"]
        XCTAssertTrue(live.wait(for: \.label, toEqual: "Live-Aktivität beenden", timeout: 8))
        live.tap()
        XCTAssertTrue(live.wait(for: \.label, toEqual: "Auf dem Sperrbildschirm", timeout: 8))
        tap("adventure-dismiss", in: app)
    }

    func testGuideProposalMapDraftCancelAndApply() {
        let app = XCUIApplication()
        app.launchEnvironment = ["ALBUM_TEST_STORE": "slot-guide-" + UUID().uuidString,
                                 "ALBUM_MY_NAME": "Alex", "ALBUM_TODAY": "2026-10-04", "ALBUM_GUIDE_QA": "1"]
        app.launchArguments += ["-AppleLanguages", "(de)", "-AppleLocale", "de_DE"]
        app.launch()
        tap("native-open-dayplan", in: app)
        let bridge = app.buttons["guide-stop-guide-bridge"]
        XCTAssertTrue(bridge.waitForExistence(timeout: 8))
        capture("tagesplan")
        tap("native-dayplan-propose", in: app)
        XCTAssertTrue(app.buttons["day-plan-apply"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.navigationBars["Vorschlag"].exists)
        capture("vorschlag")
        let draft = app.scrollViews["day-plan-preview-list"]
        draft.buttons["guide-map"].tap()
        tap("Nächster Ort", in: app)
        XCTAssertTrue(app.buttons["guide-map-close"].waitForExistence(timeout: 4))
        capture("routenkarte")
        tap("guide-map-close", in: app)
        draft.buttons["guide-stop-guide-bridge"].tap()
        XCTAssertTrue(app.buttons["draft-move-2026-10-05"].waitForExistence(timeout: 4))
        capture("verschieben")
        tap("draft-move-2026-10-05", in: app)
        XCTAssertTrue(app.buttons["guide-stop-guide-park"].waitForExistence(timeout: 5))
        capture("entwurf")
        tap("Abbrechen", in: app)
        XCTAssertTrue(app.buttons["native-dayplan-propose"].waitForExistence(timeout: 5))
        XCTAssertTrue(bridge.exists)
        tap("native-dayplan-propose", in: app)
        XCTAssertTrue(draft.buttons["guide-stop-guide-bridge"].waitForExistence(timeout: 5))
        draft.buttons["guide-stop-guide-bridge"].tap()
        tap("draft-move-2026-10-05", in: app)
        tap("day-plan-apply", in: app)
        XCTAssertTrue(app.buttons["native-dayplan-propose"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["guide-stop-guide-park"].exists)
        XCTAssertTrue(bridge.exists)
        tap("guide-day-2026-10-04", in: app)
        XCTAssertTrue(bridge.waitForNonExistence(timeout: 5))
        app.terminate()
        app.launch()
        tap("native-open-dayplan", in: app)
        tap("guide-day-2026-10-05", in: app)
        XCTAssertTrue(bridge.waitForExistence(timeout: 5))
    }

    func testGuideStartingFromIdeas() {
        let app = XCUIApplication()
        app.launchEnvironment = ["ALBUM_TEST_STORE": "slot-guide-" + UUID().uuidString,
                                 "ALBUM_MY_NAME": "Alex", "ALBUM_TODAY": "2026-10-04", "ALBUM_QA_REDUCE_MOTION": "1"]
        app.launchArguments += ["-AppleLanguages", "(de)", "-AppleLocale", "de_DE"]
        app.launch()
        tap("native-open-dayplan", in: app)
        XCTAssertTrue(app.buttons["guide-discover"].waitForExistence(timeout: 5))
        capture("erster-tag")
        tap("guide-add-example-letna", in: app)
        XCTAssertTrue(app.buttons["guide-stop-example-letna"].waitForExistence(timeout: 5))
        tap("native-dayplan-propose", in: app)
        XCTAssertTrue(app.buttons["day-plan-apply"].waitForExistence(timeout: 5))
        tap("Abbrechen", in: app)
    }

    func testGuideAssistantItinerary() {
        let app = XCUIApplication()
        app.launchEnvironment = ["ALBUM_TEST_STORE": "slot-guide-" + UUID().uuidString,
                                 "ALBUM_MY_NAME": "Alex", "ALBUM_TODAY": "2026-10-04", "ALBUM_GUIDE_QA": "1",
                                 "ALBUM_ASSISTANT_FIXTURE": #"{"protocol_version":2,"answer":"Vom Altstädter Ring geht es zur Moldau. Im Café Slavia habt ihr einen Blick auf den Fluss.","sources":[],"places":[],"plan":[{"date":"2026-10-05","place_ids":["guide-square","guide-bridge","guide-cafe"],"note":"Für den Spaziergang lohnt sich ein früher Start."}],"preferences":[]}"#]
        app.launchArguments += ["-AppleLanguages", "(de)", "-AppleLocale", "de_DE"]
        app.launch()
        app.openTripRow("assistant-launch")
        XCTAssertTrue(app.buttons["assistant-suggestion-Plane-morgen"].waitForExistence(timeout: 5))
        capture("assistent")
        tap("assistant-suggestion-Plane-morgen", in: app)
        XCTAssertTrue(app.buttons["Plan prüfen und übernehmen"].waitForExistence(timeout: 8))
        capture("assistent-route")
        app.buttons["Plan prüfen und übernehmen"].tap()
        XCTAssertTrue(app.alerts["Plan übernehmen?"].waitForExistence(timeout: 4))
        app.alerts.buttons["Abbrechen"].tap()
    }

    func testPosterMatchesFilmAndMuseum() {
        let app = XCUIApplication()
        app.launchEnvironment = ["ALBUM_TEST_STORE": "slot-world-" + UUID().uuidString,
                                 "ALBUM_MY_NAME": "Alex", "ALBUM_TODAY": "2026-09-11"]
        app.launchArguments += ["-AppleLanguages", "(de)", "-AppleLocale", "de_DE"]
        app.launch()
        let title = app.staticTexts["trip-poster-title"]
        XCTAssertTrue(title.waitForExistence(timeout: 10))
        XCTAssertEqual(title.label, "Prag")
        capture("store-poster")
        tap("trip-more-menu", in: app)
        app.descendants(matching:.any).matching(NSPredicate(format:"label == %@", "Travel Match")).firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Travel Match"].waitForExistence(timeout: 6))
        capture("store-match")
        app.buttons["Fertig"].tap()
        tap("trip-more-menu", in: app)
        app.descendants(matching:.any).matching(NSPredicate(format:"label == %@", "Reisefilm")).firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Reisefilm"].waitForExistence(timeout: 6))
        app.buttons["Schließen"].tap()
        tap("trip-back-library", in: app)
        tap("library-museum", in: app)
        XCTAssertTrue(app.navigationBars["Reisemuseum"].waitForExistence(timeout: 6))
        let trip = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Prag")).firstMatch
        XCTAssertTrue(trip.waitForExistence(timeout: 8))
        capture("store-museum")
    }

    func testPosterIgnoresLegacyStyleAndKeepsDay() throws {
        let app = XCUIApplication()
        app.launchEnvironment = ["ALBUM_TEST_STORE": "slot-print-" + UUID().uuidString,
                                 "ALBUM_MY_NAME": "Alex", "ALBUM_TODAY": "2026-09-11"]
        app.launchArguments += ["-AppleLanguages", "(de)", "-AppleLocale", "de_DE", "-album.tripStyle", "transit"]
        app.launch()
        let title = app.staticTexts["trip-poster-title"]
        XCTAssertTrue(title.waitForExistence(timeout: 25))
        XCTAssertEqual(title.label, "Prag")
        let retired = ["miniature-preview", "miniature-spin", "miniature-zoom", "miniature-close",
                       "miniature-scene", "trip-style-picker", "switch-cover-art"]
        XCTAssertFalse(app.descendants(matching: .any).matching(NSPredicate(format: "identifier IN %@", retired)).firstMatch.exists)
        let monday = app.buttons["Montag, 5. Oktober"]
        XCTAssertTrue(monday.waitForExistence(timeout: 6))
        let plan = app.buttons["native-open-dayplan"]
        let dates = app.staticTexts["4.–9. Oktober · 6 Tage"].firstMatch
        XCTAssertTrue(dates.exists)
        XCTAssertEqual(title.frame.midX, app.frame.midX, accuracy: 3)
        XCTAssertEqual(dates.frame.midX, app.frame.midX, accuracy: 3)
        XCTAssertLessThan(title.frame.midY, dates.frame.minY)
        XCTAssertLessThanOrEqual(dates.frame.minY - title.frame.maxY, 12)
        XCTAssertGreaterThan(plan.frame.minY - dates.frame.maxY, app.frame.width * 0.62)
        XCTAssertLessThanOrEqual(plan.frame.maxY, monday.frame.minY + 2)
        XCTAssertLessThan(monday.frame.minY - plan.frame.maxY, 18)
        let poster = app.screenshot()
        let attachment = XCTAttachment(screenshot: poster)
        attachment.name = "native-reiseplakat"
        attachment.lifetime = .keepAlways
        add(attachment)
        try assertTramVisible(poster, edge: (plan.frame.minY - app.frame.minY) / app.frame.height)
        monday.tap()
        XCTAssertTrue(monday.isSelected)
        tap("native-open-dayplan", in: app)
        XCTAssertTrue(app.buttons["guide-day-2026-10-05"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["guide-day-2026-10-05"].isSelected)
    }

    // Compare the broad red tram stripe, away from the red sun and system controls.
    // Downsampling keeps the check independent of pixel density and exact anti-aliasing.
    private func assertTramVisible(_ screenshot: XCUIScreenshot, edge: CGFloat) throws {
        let image = try XCTUnwrap(screenshot.image.cgImage)
        let bottom = CGFloat(image.height) * edge
        let band = CGRect(x: 0, y: bottom * 0.78, width: CGFloat(image.width), height: bottom * 0.19)
        let tram = try XCTUnwrap(image.cropping(to: band))
        let context = try XCTUnwrap(CGContext(data: nil, width: 48, height: 12, bitsPerComponent: 8,
                                             bytesPerRow: 48 * 4, space: CGColorSpaceCreateDeviceRGB(),
                                             bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.draw(tram, in: CGRect(x: 0, y: 0, width: 48, height: 12))
        let pixels = try XCTUnwrap(context.data).assumingMemoryBound(to: UInt8.self)
        let red = (0..<(48 * 12)).filter { i in
            pixels[4 * i] > 160 && pixels[4 * i + 1] < 102 && pixels[4 * i + 2] < 85
        }
        XCTAssertGreaterThan(red.count, 38, "Die rote Straßenbahn fehlt am unteren Rand des Prag-Plakats.")
    }

    func testHomeAndTripTabs() {
        let app = launch()
        XCTAssertTrue(app.buttons["native-trip-prag"].waitForExistence(timeout: 10))
        capture("home")
        tap("native-trip-prag", in: app)
        XCTAssertTrue(app.buttons["native-tab-plan"].waitForExistence(timeout: 8))
        capture("plan")
        tap("native-tab-ideas", in: app)
        capture("ideas")
        tap("native-tab-map", in: app)
        capture("map")
        tap("native-tab-plan", in: app)
        XCTAssertTrue(reveal("native-group-expenses", in: app).isHittable)
        XCTAssertTrue(app.buttons["native-group-documents"].exists)
        XCTAssertTrue(app.buttons["native-group-memories"].exists)
        capture("group")
        reveal("native-group-documents", in: app)
        tap("native-group-documents", in: app)
        XCTAssertTrue(app.navigationBars["Unterlagen"].exists || app.staticTexts["Unterlagen"].waitForExistence(timeout: 5))
        capture("documents")
    }

    /// Der Fächer hält nur Aktionen fürs Unterwegs-Festhalten: „Ausgabe erfassen“ öffnet gleich die Eingabe.
    func testFanOpensExpenseEntryAndCanReturn() {
        let app = launch(reduced: true)
        tap("native-trip-prag", in: app)
        tap("native-fab", in: app)
        capture("fan")
        XCTAssertFalse(app.buttons["native-fan-doc"].exists, "Unterlagen sind ein Weg, keine Fächer-Aktion")
        tap("native-fan-exp", in: app)
        XCTAssertTrue(app.textFields["expense-title"].waitForExistence(timeout: 5), app.debugDescription)
        app.buttons["Abbrechen"].tap()
        tap("Ausgaben schließen", in: app)
        XCTAssertTrue(app.buttons["native-fab"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["native-fan-exp"].exists)
    }

    func testHoldAndDragFromFabToExpenseEntry() {
        let app = launch()
        tap("native-trip-prag", in: app)
        let fab = app.buttons["native-fab"]
        XCTAssertTrue(fab.waitForExistence(timeout: 5))
        let center = fab.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        center.press(forDuration: 0.45, thenDragTo: center.withOffset(CGVector(dx: -170, dy: 0)))
        XCTAssertTrue(app.textFields["expense-title"].waitForExistence(timeout: 8))
        capture("fan-drag-expense")
    }

    func testFanSuggestionUsesRealAssistantSessionWithFixture() {
        let app = launch()
        tap("native-trip-prag", in: app)
        tap("native-fab", in: app)
        tap("native-fan-ai", in: app)
        XCTAssertTrue(app.buttons["native-fan-sub-food"].waitForExistence(timeout: 5))
        capture("fan-submenu")
        tap("native-fan-sub-food", in: app)
        XCTAssertTrue(app.staticTexts["Antwort aus dem Testalbum."].waitForExistence(timeout: 12))
        capture("assistant")
    }

    func testExpensePersistsAcrossRelaunch() {
        let app = launch()
        tap("native-trip-prag", in: app)
        tapGroup("native-group-expenses", in: app)
        tap("expenses-add", in: app)
        let title = app.textFields["expense-title"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        title.tap(); title.typeText("Testrechnung")
        let amount = app.textFields["expense-amount"]
        amount.tap(); amount.typeText("1.234,56")
        tap("expense-save", in: app)
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", "Testrechnung")).firstMatch.waitForExistence(timeout: 5))
        capture("expenses")
        app.terminate(); app.launch()
        tap("native-trip-prag", in: app)
        tapGroup("native-group-expenses", in: app)
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", "Testrechnung")).firstMatch.waitForExistence(timeout: 5))
    }

    func testApprovalDoesNotPlanUntilDayIsChosen() {
        let app = launch()
        tap("native-trip-prag", in: app)
        tap("native-tab-ideas", in: app)
        showIdeaList(in: app)
        tap("Mehr für Letná Park", in: app)
        tap("Für mich", in: app)
        XCTAssertTrue(app.buttons["native-idea-example-letna"].exists)
        tap("native-tab-plan", in: app)
        XCTAssertFalse(app.staticTexts["Letná Park"].exists)
        tap("native-tab-ideas", in: app)
        showIdeaList(in: app)
        tap("Mehr für Letná Park", in: app)
        tap("Auf Tag legen", in: app)
        tap("native-day-2026-10-06", in: app)
        tap("native-tab-plan", in: app)
        XCTAssertTrue(app.staticTexts["Letná Park"].waitForExistence(timeout: 5))
        capture("explicit-day-plan")
        app.terminate(); app.launch()
        tap("native-trip-prag", in: app)
        XCTAssertTrue(app.staticTexts["Letná Park"].waitForExistence(timeout: 5))
    }

    func testExpenseEditDeleteAndRelaunch() {
        let app = launch()
        func openExpenses() {
            tap("native-trip-prag", in: app)
            tapGroup("native-group-expenses", in: app)
        }
        func replace(_ field: XCUIElement, with value: String) {
            field.tap()
            let old = field.value as? String ?? ""
            field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: old.count))
            field.typeText(value)
        }
        openExpenses()
        tap("expenses-add", in: app)
        app.textFields["expense-title"].tap()
        app.textFields["expense-title"].typeText("Korrekturtest")
        app.textFields["expense-amount"].tap()
        app.textFields["expense-amount"].typeText("12,50")
        tap("expense-save", in: app)
        tap("Aktionen für Korrekturtest", in: app)
        tap("Ausgabe Korrekturtest bearbeiten", in: app)
        XCTAssertEqual(app.textFields["expense-title"].value as? String, "Korrekturtest")
        replace(app.textFields["expense-title"], with: "Korrigiert")
        replace(app.textFields["expense-amount"], with: "20,00")
        tap("expense-save", in: app)
        capture("expense-edited")
        app.terminate(); app.launch()
        openExpenses()
        tap("Aktionen für Korrigiert", in: app)
        tap("Ausgabe Korrigiert bearbeiten", in: app)
        XCTAssertEqual(app.textFields["expense-amount"].value as? String, "20,00")
        tap("Abbrechen", in: app)
        tap("Aktionen für Korrigiert", in: app)
        tap("Ausgabe Korrigiert löschen", in: app)
        let confirmation = app.buttons.matching(identifier: "expense-delete-confirm").firstMatch
        XCTAssertTrue(confirmation.waitForExistence(timeout: 5))
        confirmation.tap()
        XCTAssertTrue(app.staticTexts["Noch keine Ausgabe eingetragen"].waitForExistence(timeout: 5))
        app.terminate(); app.launch()
        openExpenses()
        XCTAssertTrue(app.staticTexts["Noch keine Ausgabe eingetragen"].waitForExistence(timeout: 5))
        capture("expense-deleted")
    }

    func testGlobalImageResolutionReviewAndRetry() {
        let app = launch(globalImages: true)
        tap("native-trip-prag", in: app)
        tap("native-tab-ideas", in: app)
        showIdeaList(in: app)
        tap("Ideenbereiche", in: app) // „Bilder ergänzen“ liegt im Menü des Ideen-Tabs
        tap("native-refresh-images", in: app)
        XCTAssertTrue(app.buttons["native-resolve-global-cafe"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.staticTexts["native-image-status-global-ramen"].exists)
        XCTAssertEqual(app.staticTexts["native-image-status-global-ramen"].label, "Ort bitte ergänzen")
        tap("native-resolve-global-cafe", in: app)
        tap("native-resolution-candidate-qa-tokyo", in: app)
        XCTAssertTrue(app.buttons["native-retry-image-global-retry"].waitForExistence(timeout: 5))
        // Der Knopf darf nicht unter der schwebenden Tab-Leiste liegen, sonst trifft der Tipp die Leiste.
        app.swipeUp(); app.swipeUp()
        tap("native-retry-image-global-retry", in: app)
        let retry = app.buttons["native-retry-image-global-retry"]
        let gone = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: retry)
        XCTAssertEqual(XCTWaiter.wait(for: [gone], timeout: 8), .completed)
        XCTAssertFalse(app.buttons["native-resolve-global-cafe"].exists)
        capture("global-image-results")
        app.terminate(); app.launch()
        tap("native-trip-prag", in: app)
        tap("native-tab-ideas", in: app)
        showIdeaList(in: app)
        XCTAssertTrue(app.buttons["native-idea-global-tokyo"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["native-resolve-global-cafe"].exists)
        capture("global-image-relaunch")
    }

    func testDiscoveryInterestCityAdoptionAndRelaunch() {
        let app = launch(discovery: true)
        tap("native-trip-prag", in: app)
        tap("native-tab-ideas", in: app)
        tap("native-discover", in: app)
        capture("entdecken")
        tap("discovery-interest-architecture", in: app)
        tap("discovery-search-cities", in: app)
        tap("discovery-city-Q1085", in: app)
        XCTAssertTrue(app.buttons["discovery-adopt-Q193369"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.staticTexts["discovery-existing-Q204871"].exists)
        XCTAssertTrue(app.buttons["discovery-restore-Q5949"].exists)
        tap("discovery-adopt-Q193369", in: app)
        if app.alerts.firstMatch.waitForExistence(timeout: 2) { app.alerts.buttons["OK"].tap() }
        XCTAssertTrue(app.staticTexts["discovery-existing-Q193369"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["discovery-adopt-Q193369"].exists)
        capture("discovery-adopted")
        tap("discovery-close", in: app)
        showIdeaList(in: app)
        XCTAssertTrue(app.buttons["native-idea-discovery-q193369"].waitForExistence(timeout: 5))
        app.terminate(); app.launch()
        tap("native-trip-prag", in: app)
        tap("native-tab-ideas", in: app)
        tap("native-discover", in: app)
        XCTAssertTrue(app.staticTexts["discovery-existing-Q193369"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["discovery-restore-Q5949"].exists)
        capture("discovery-relaunch")
    }

    func testMemoriesHasSeparateCameraAndLibraryActions() {
        let app = launch()
        tap("native-trip-prag", in: app)
        tapGroup("native-group-memories", in: app)
        XCTAssertTrue(app.buttons["memories-camera"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["memories-library"].exists)
        capture("memories")
    }
}
