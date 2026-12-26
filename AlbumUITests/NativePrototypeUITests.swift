import XCTest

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
        let row = reveal(id, in: app, file: file, line: line)
        // Die feste Hauptaktion und die Tab-Leiste liegen über der Liste; die Zeile muss frei darüber stehen.
        let obstructionIDs = ["trip-add-idea", "trip-vote-ideas", "trip-distribute", "trip-day-photos", "native-next-route", "after-trip-recap", "native-tab-plan"]
        var tries = 0
        while tries < 6 {
            let lowestSafeY = obstructionIDs
                .map { app.buttons[$0] }
                .filter { $0.exists && $0.isHittable }
                .map { $0.frame.minY }
                .min()
            if row.isHittable, let limit = lowestSafeY, row.frame.maxY <= limit - 8 { break }
            if row.isHittable, lowestSafeY == nil { break }
            app.swipeUp()
            tries += 1
        }
        tap(id, in: app, file: file, line: line)
        let leftTrip = XCTNSPredicateExpectation(predicate: NSPredicate(format: "isHittable == false"), object: app.buttons["native-tab-plan"])
        XCTAssertEqual(XCTWaiter.wait(for: [leftTrip], timeout: 6), .completed,
                       "Zielansicht für \(id) hat sich nicht geöffnet", file: file, line: line)
        XCTAssertFalse(app.buttons["PlaceEditor-Cancel"].exists,
                       "Tippen auf \(id) hat versehentlich den Ortseditor geöffnet", file: file, line: line)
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
        // Ein SwiftUI-Link meldet sich je nach iOS als Link oder als Taste.
        let credit = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", expectedCredit)).firstMatch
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

    func testHomeAndTripTabs() {
        let app = launch()
        XCTAssertTrue(app.buttons["native-trip-prag"].waitForExistence(timeout: 10))
        capture("home")
        tap("native-trip-prag", in: app)
        XCTAssertTrue(app.buttons["native-tab-plan"].waitForExistence(timeout: 8))
        capture("plan")
        tap("native-tab-ideas", in: app)
        capture("ideas")
        app.openMapFromDay()
        capture("map")
        // Die Karte hat keine Leiste: erst zurück, dann zum Reise-Tab.
        app.buttons["trip-back-library"].tap()
        tap("native-tab-plan", in: app)
        XCTAssertTrue(reveal("native-group-expenses", in: app).isHittable)
        XCTAssertTrue(app.buttons["native-group-documents"].exists)
        XCTAssertFalse(app.buttons["native-group-memories"].exists, "Fotos stehen im Album, nicht noch einmal hier")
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
        let fanDoc = app.buttons["native-fan-doc"]
        XCTAssertTrue(fanDoc.waitForExistence(timeout: 4), "Unterlagen bleiben im Aktionsmenü erreichbar")
        XCTAssertTrue(fanDoc.isHittable, "Unterlagen bleiben im Aktionsmenü erreichbar")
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
        // Zielposition dynamisch aus dem geöffneten Schnellmenü messen statt feste Pixelwerte zu raten.
        fab.tap()
        let expenseRow = app.buttons["native-fan-exp"]
        XCTAssertTrue(expenseRow.waitForExistence(timeout: 4), app.debugDescription)
        Thread.sleep(forTimeInterval: 0.45)
        let fabFrame = fab.frame
        let expFrame = expenseRow.frame
        let offset = CGVector(dx: expFrame.midX - fabFrame.midX, dy: expFrame.midY - fabFrame.midY)
        fab.tap()
        let closed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: expenseRow)
        XCTAssertEqual(XCTWaiter.wait(for: [closed], timeout: 4), .completed)

        let center = fab.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        center.press(forDuration: 0.45, thenDragTo: center.withOffset(offset))
        XCTAssertTrue(app.textFields["expense-title"].waitForExistence(timeout: 8))
        capture("fan-drag-expense")
    }

    func testFanOpensAssistantFromQuickMenu() {
        let app = launch()
        tap("native-trip-prag", in: app)
        tap("native-fab", in: app)
        let actions = app.buttons["native-fab"]
        let expanded = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == 'Aktionen schließen'"), object: actions)
        XCTAssertEqual(XCTWaiter.wait(for: [expanded], timeout: 4), .completed, app.debugDescription)
        XCTAssertTrue(app.buttons["native-fan-doc"].waitForExistence(timeout: 4), app.debugDescription)
        tap("native-fan-ai", in: app)
        XCTAssertTrue(app.descendants(matching: .any)["assistant-input"].waitForExistence(timeout: 12), app.debugDescription)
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
        tap("Dafür", in: app)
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
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Korrekturtest,")).firstMatch.tap()
        tap("Ausgabe Korrekturtest bearbeiten", in: app)
        XCTAssertEqual(app.textFields["expense-title"].value as? String, "Korrekturtest")
        replace(app.textFields["expense-title"], with: "Korrigiert")
        replace(app.textFields["expense-amount"], with: "20,00")
        tap("expense-save", in: app)
        capture("expense-edited")
        app.terminate(); app.launch()
        openExpenses()
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Korrigiert,")).firstMatch.tap()
        tap("Ausgabe Korrigiert bearbeiten", in: app)
        XCTAssertEqual(app.textFields["expense-amount"].value as? String, "20,00")
        tap("Abbrechen", in: app)
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Korrigiert,")).firstMatch.tap()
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
        showIdeaList(in: app)
        tap("native-discover", in: app)
        tap("discovery-mode-search", in: app)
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
        showIdeaList(in: app)
        tap("native-discover", in: app)
        tap("discovery-mode-search", in: app)
        XCTAssertTrue(app.staticTexts["discovery-existing-Q193369"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["discovery-restore-Q5949"].exists)
        capture("discovery-relaunch")
    }

    func testTrendPlaceAndReadyTripFillTheTrip() {
        let app = launch(discovery: true)
        tap("native-trip-prag", in: app)
        tap("native-tab-ideas", in: app)
        showIdeaList(in: app)
        XCTAssertTrue(app.buttons["native-discover"].waitForExistence(timeout: 8))
        capture("trend-ideas-before")
        tap("native-discover", in: app)
        XCTAssertTrue(app.buttons["trend-theme-all"].waitForExistence(timeout: 8))
        capture("trend-places")
        tap("trend-theme-nightlife", in: app)
        XCTAssertTrue(app.buttons["trend-add-prag-hemingway-bar"].waitForExistence(timeout: 5))
        tap("trend-add-prag-hemingway-bar", in: app)
        XCTAssertTrue(app.descendants(matching: .any)["trend-added-prag-hemingway-bar"].waitForExistence(timeout: 5))
        capture("trend-nightlife")

        tap("discovery-mode-trips", in: app)
        XCTAssertTrue(app.buttons["trend-trip-prag-drei-tage"].waitForExistence(timeout: 5))
        capture("trend-trips")
        tap("trend-trip-prag-drei-tage", in: app)
        XCTAssertTrue(app.buttons["trend-adopt-plan"].waitForExistence(timeout: 5))
        capture("trend-trip-detail")
        tap("trend-adopt-plan", in: app)
        XCTAssertTrue(app.staticTexts["trend-adopted"].waitForExistence(timeout: 5))
        capture("trend-trip-adopted")
        tap("trend-undo", in: app)
        XCTAssertTrue(app.buttons["trend-adopt-plan"].waitForExistence(timeout: 5))
        tap("trend-adopt-plan", in: app)
        XCTAssertTrue(app.staticTexts["trend-adopted"].waitForExistence(timeout: 5))
        tap("trend-done", in: app)
        XCTAssertTrue(app.buttons["native-tab-ideas"].waitForExistence(timeout: 5))
        capture("trend-ideas-after")
    }

    func testMemoriesHasSeparateCameraAndLibraryActions() {
        let app = launch()
        tap("native-trip-prag", in: app)
        tap("native-tab-album", in: app)
        let add = app.buttons["album-add-photos"]
        XCTAssertTrue(add.waitForExistence(timeout: 8))
        add.tap()
        XCTAssertTrue(app.buttons["memories-camera"].waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertTrue(app.buttons["memories-library"].exists)
        capture("memories")
    }
}
