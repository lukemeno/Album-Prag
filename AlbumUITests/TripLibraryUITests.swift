import XCTest
import UIKit

/// Focused UI coverage for the empty-library and multi-trip entry points.
/// The normal product launch intentionally has no starter album; all data in
/// this test is created through the visible library UI.
final class TripLibraryUITests: XCTestCase {
    private let slot = "library-ui-\(UUID().uuidString)"

    override func setUp() {
        continueAfterFailure = false
    }

    private func launch(withName: Bool = true, deletionPreview: Bool = false, largeText: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["ALBUM_TEST_STORE"] = slot
        app.launchEnvironment["ALBUM_EMPTY_TEST_STORE"] = "1"
        app.launchEnvironment["ALBUM_LIBRARY_QA"] = "1"
        if deletionPreview { app.launchEnvironment["ALBUM_DELETION_PREVIEW"] = "1" }
        if withName { app.launchEnvironment["ALBUM_MY_NAME"] = "QA" }
        app.launchArguments += ["-AppleLanguages", "(de)", "-AppleLocale", "de_DE"]
        if largeText { app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL"] }
        app.launch()
        return app
    }

    private func tap(_ id: String, in app: XCUIApplication, timeout: TimeInterval = 8) {
        let element = app.buttons[id]
        XCTAssertTrue(element.waitForExistence(timeout: timeout), "Fehlt: \(id)\n\(app.debugDescription)")
        element.tap()
    }

    /// Ideen starten im Stapel; die Liste gibt es erst nach Tipp auf „Liste“.
    /// Bei leerem Ideen-Bestand (Leerzustand) existiert der Umschalter nicht.
    private func showIdeaListIfAvailable(in app: XCUIApplication) {
        let list = app.buttons["native-ideas-list"]
        if list.waitForExistence(timeout: 3) { list.tap() }
    }

    private func capture(_ name: String, from app: XCUIApplication) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "trip-library-\(name)"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// Neue Reise: nur „Wohin geht's?“; ohne `withDates` bewusst „Weiß ich noch nicht“.
    private func create(_ title: String, destination: String, withDates: Bool = false, in app: XCUIApplication) {
        let plus = app.buttons["library-create-trip"]
        tap(plus.waitForExistence(timeout: 3) ? "library-create-trip" : "library-create-trip-empty", in: app)
        let destinationField = app.textFields["trip-create-destination"]
        XCTAssertTrue(destinationField.waitForExistence(timeout: 5))
        XCTAssertFalse(app.textFields["trip-create-title"].exists, "Beim Anlegen gibt es nur ein Feld")
        destinationField.tap()
        destinationField.typeText(destination)
        app.chooseTripDates(withDates ? "Zeitraum wählen" : "Weiß ich noch nicht")
        tap("trip-create-save", in: app)
    }

    func testCreateStaysAtBottomWithLargeText() {
        let app = launch(largeText: true)
        let create = app.buttons["library-create-trip-empty"]
        XCTAssertTrue(create.waitForExistence(timeout: 15))
        let initial = create.frame
        XCTAssertGreaterThan(initial.midY, app.frame.height * 0.8)
        app.swipeUp()
        XCTAssertEqual(create.frame.midY, initial.midY, accuracy: 1)
        XCTAssertTrue(create.isHittable)
        let invitation = app.buttons["library-paste-invitation"]
        XCTAssertTrue(invitation.exists)
        XCTAssertLessThanOrEqual(invitation.frame.maxY, create.frame.minY)
        capture("gross", from: app)
    }

    func testEmptyLibraryOffersExamples() {
        let app = launch()
        XCTAssertTrue(app.buttons["library-examples"].waitForExistence(timeout: 8))
        capture("studio-empty", from: app)
        tap("library-examples", in: app)
        verifyExamples(in: app)
        XCTAssertTrue(app.buttons["library-create-trip-empty"].waitForExistence(timeout: 6))
    }

    private func verifyExamples(in app: XCUIApplication) {
        func trip(_ city: String) -> XCUIElement {
            app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'library-trip-' AND label CONTAINS %@", city)).firstMatch
        }
        func idea(_ name: String) -> XCUIElement {
            app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'native-idea-' AND label BEGINSWITH %@", name)).firstMatch
        }
        XCTAssertTrue(trip("Prag").waitForExistence(timeout: 8))
        XCTAssertTrue(trip("Porto").exists && trip("Luzern").exists)
        // XCUITest sieht auch die Bibliothek hinter dem Vollbild. Nur das vordere Dock ist bedienbar.
        let ideas = app.buttons.matching(NSPredicate(format: "identifier == 'native-tab-ideas' AND value == '3 offen'")).firstMatch
        XCTAssertTrue(ideas.isHittable)
        if trip("Paris").exists { XCTAssertFalse(trip("Paris").isHittable) }
        capture("studio-start", from: app)
        ideas.tap()
        let first = idea("An der Moldau")
        XCTAssertTrue(first.waitForExistence(timeout: 8), app.debugDescription)
        capture("studio-ideas", from: app)
        first.swipeRight()
        XCTAssertTrue(idea("Petřín").waitForExistence(timeout: 6))
        tap("native-decide-undo", in: app)
        XCTAssertTrue(first.waitForExistence(timeout: 5))
        tap("trip-back-library", in: app)
        XCTAssertTrue(trip("Prag").waitForExistence(timeout: 5))
        let days = app.buttons.matching(identifier: "native-tab-day").allElementsBoundByIndex.filter { $0.isHittable }
        XCTAssertEqual(days.count, 1)
        days.first?.tap()
        XCTAssertTrue(app.buttons["studio-day-map"].waitForExistence(timeout: 6))
        capture("studio-day", from: app)
        tap("trip-back-library", in: app)
        tap("library-examples-close", in: app)
    }

    func testLargeTextKeepsActionsSeparateAndScrollDoesNotVote() {
        let app = XCUIApplication()
        app.launchEnvironment = ["ALBUM_TEST_STORE": slot, "ALBUM_EMPTY_TEST_STORE": "1",
                                 "ALBUM_MY_NAME": "QA", "ALBUM_LIBRARY_QA": "1"]
        app.launchArguments = ["-AppleLanguages", "(de)", "-AppleLocale", "de_DE",
                               "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL",
                               "-AlbumBeispielreisen"]
        app.launch()
        let exit = app.buttons["library-examples-close"].firstMatch
        XCTAssertTrue(exit.waitForExistence(timeout: 15))
        let travelers = app.staticTexts["Mit Lena und Marek"].firstMatch
        XCTAssertTrue(travelers.exists)
        XCTAssertLessThanOrEqual(travelers.frame.maxY, exit.frame.minY + 1)
        let dock = ["plan", "ideas", "day", "album"].map { app.buttons["native-tab-" + $0].firstMatch }
        for button in dock {
            XCTAssertTrue(button.isHittable)
            XCTAssertGreaterThanOrEqual(button.frame.width, 44)
            XCTAssertGreaterThanOrEqual(button.frame.height, 44)
        }
        for (lhs, rhs) in zip(dock, dock.dropFirst()) {
            XCTAssertLessThanOrEqual(lhs.frame.maxX, rhs.frame.minX + 1)
        }
        dock[1].tap()
        let card = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'native-idea-' AND label BEGINSWITH 'An der Moldau'")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 6))
        let list = app.buttons["native-ideas-list"].firstMatch
        let add = app.buttons["native-new-place"].firstMatch
        // Die Liste steht im Kopf, das Plus unten neben der Leiste.
        XCTAssertLessThanOrEqual(list.frame.maxY, add.frame.minY)
        if card.frame.maxY > dock[1].frame.minY {
            let origin = card.frame.minY
            app.swipeUp()
            XCTAssertTrue(card.exists, "Scrollen zum Kartentext darf keine Stimme abgeben")
            XCTAssertLessThan(card.frame.minY, origin)
            XCTAssertFalse(app.buttons["native-decide-undo"].exists)
            for _ in 0..<3 where card.frame.maxY > dock[1].frame.minY { app.swipeUp() }
            XCTAssertTrue(card.exists)
            capture("studio-large-text", from: app)
            // Unter der Karte folgen noch die Richtungen. Erst wenn auch sie zu sehen sind, zählt der Wisch.
            let undo = app.buttons["native-decide-undo"]
            let start = app.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.48))
            for _ in 0..<4 where !undo.exists {
                start.press(forDuration: 0.08, thenDragTo: start.withOffset(.init(dx: 0, dy: -162)))
                _ = undo.waitForExistence(timeout: 2)
            }
            XCTAssertTrue(undo.exists,
                          "Am Ende der Karte soll der nächste Wisch nach oben die Idee zurücklegen")
            XCTAssertFalse(card.exists)
        }
    }

    private func openPragueExample() -> XCUIApplication {
        let app = launch()
        tap("library-examples", in: app)
        let prague = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'library-trip-' AND label CONTAINS 'Prag'")).firstMatch
        XCTAssertTrue(prague.waitForExistence(timeout: 10))
        prague.tap()
        return app
    }

    func testLocalAssistantOpensDayPlan() {
        let app = openPragueExample()
        app.openAssistant()
        tap("assistant-plan-day", in: app)
        XCTAssertTrue(app.scrollViews["day-plan-preview-list"].waitForExistence(timeout: 5))
        let apply = app.buttons["day-plan-apply"]
        XCTAssertTrue(apply.waitForExistence(timeout: 5))
        let ready = expectation(for: NSPredicate(format: "isEnabled == true"), evaluatedWith: apply)
        wait(for: [ready], timeout: 20)
        tap("Abbrechen", in: app)
        XCTAssertTrue(app.textFields["assistant-input"].waitForExistence(timeout: 5))
    }

    func testPopulatedDayOpensPlanPreviewWithoutReordering() {
        let app = openPragueExample()
        let days = app.buttons.matching(identifier: "native-tab-day").allElementsBoundByIndex.filter(\.isHittable)
        XCTAssertEqual(days.count, 1)
        days.first?.tap()
        XCTAssertTrue(app.buttons["studio-day-map"].waitForExistence(timeout: 6))
        XCTAssertTrue(app.buttons["studio-day-plan"].exists, "Der Beispieltag enthält mehrere Stopps")
        let propose = app.buttons["native-dayplan-propose"]
        XCTAssertTrue(propose.waitForExistence(timeout: 5))
        XCTAssertTrue(propose.isHittable, "Die Planung muss ohne Umweg über Ordnen erreichbar sein")
        capture("day-planning", from: app)
        propose.tap()
        let preview = app.scrollViews["day-plan-preview-list"]
        XCTAssertTrue(preview.waitForExistence(timeout: 5))
        let apply = app.buttons["day-plan-apply"]
        XCTAssertTrue(apply.waitForExistence(timeout: 5))
        let ready = expectation(for: NSPredicate(format: "isEnabled == true"), evaluatedWith: apply)
        wait(for: [ready], timeout: 20)
        let stop = preview.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'St. Nikolaus'")).firstMatch
        XCTAssertTrue(stop.waitForExistence(timeout: 5), "Die Vorschau muss den vorhandenen Prager Halt enthalten")
        XCTAssertTrue(app.staticTexts["day-plan-scope"].exists)
        XCTAssertTrue(app.staticTexts["day-plan-unchanged"].exists)
        XCTAssertEqual(apply.label, "Fertig")
        XCTAssertTrue(apply.isHittable)
        capture("day-preview", from: app)
        apply.tap()
        XCTAssertTrue(preview.waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.buttons["studio-day-map"].waitForExistence(timeout: 5))
    }

    func testDayPlanMovesStopAndKeepsReorderedRoute() {
        let app = launch()
        tap("library-examples", in: app)
        let prague = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'library-trip-' AND label CONTAINS 'Prag'")).firstMatch
        XCTAssertTrue(prague.waitForExistence(timeout: 10))
        let days = app.buttons.matching(identifier: "native-tab-day").allElementsBoundByIndex.filter(\.isHittable)
        XCTAssertEqual(days.count, 1)
        days.first?.tap()
        tap("studio-day-plan", in: app)
        // „Ordnen“ macht aus demselben Screen die Liste mit Ziehgriffen.
        let cells = app.cells
        let row = cells.containing(.staticText, identifier: "St. Nikolaus").firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 8), app.debugDescription)
        XCTAssertGreaterThan(cells.count, 1, "Zum Umsortieren werden mindestens zwei Halte benötigt")
        let allCells = cells.allElementsBoundByIndex
        let start = row.frame.midY
        let targetCell: XCUIElement
        if let below = allCells.filter({ $0.frame.midY > start + 4 }).min(by: { $0.frame.midY < $1.frame.midY }) {
            targetCell = below
        } else if let above = allCells.filter({ $0.frame.midY < start - 4 }).max(by: { $0.frame.midY < $1.frame.midY }) {
            targetCell = above
        } else {
            return XCTFail("Keine Nachbarzeile zum Umsortieren gefunden\n\(app.debugDescription)")
        }
        let grip = row.coordinate(withNormalizedOffset: CGVector(dx: 0.94, dy: 0.5))
        // Genau auf der Mitte der Nachbarzeile entscheidet ein Pixel, ob sie Platz macht. Darum klar darüber hinaus ziehen.
        let destination = targetCell.coordinate(withNormalizedOffset: CGVector(dx: 0.94, dy: targetCell.frame.midY > start ? 0.9 : 0.1))
        grip.press(forDuration: 0.5, thenDragTo: destination, withVelocity: .slow, thenHoldForDuration: 0.5)
        XCTAssertNotEqual(row.frame.midY, start, accuracy: 4, "Die Reihenfolge hat sich geändert\n\(app.debugDescription)")
        let moved = row.frame.midY
        tap("studio-day-plan", in: app)
        tap("studio-day-plan", in: app)
        XCTAssertTrue(row.waitForExistence(timeout: 8))
        XCTAssertEqual(row.frame.midY, moved, accuracy: 4, "Die neue Reihenfolge bleibt gespeichert")
    }

    func testStudioLaunchAndExampleSwipe() {
        let app = launch()
        func trip(_ city: String) -> XCUIElement {
            app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'library-trip-' AND label CONTAINS %@", city)).firstMatch
        }
        create("Paris", destination: "Paris", withDates: true, in: app)
        XCTAssertTrue(app.buttons["trip-back-library"].waitForExistence(timeout: 8))
        capture("paris-detail", from: app)
        app.terminate()
        app.launch()
        XCTAssertTrue(trip("Paris").waitForExistence(timeout: 8))
        XCTAssertFalse(trip("Prag").exists)
        capture("paris-start", from: app)
        tap("native-tab-ideas", in: app)
        XCTAssertTrue(app.staticTexts["Deine erste Idee"].waitForExistence(timeout: 5))
        capture("paris-empty", from: app)
        tap("trip-back-library", in: app)
        tap("library-examples", in: app)
        verifyExamples(in: app)
        XCTAssertTrue(trip("Paris").waitForExistence(timeout: 8))
        XCTAssertFalse(trip("Prag").exists)
        tap("native-tab-ideas", in: app)
        XCTAssertTrue(app.staticTexts["Deine erste Idee"].waitForExistence(timeout: 5))
    }

    func testEmptyLibraryCreateCancelAndSwitchTrips() {
        let app = launch()
        XCTAssertTrue(app.staticTexts["Noch keine Reise"].waitForExistence(timeout: 8), app.debugDescription)
        capture("empty-library", from: app)

        tap("library-create-trip-empty", in: app)
        XCTAssertTrue(app.buttons["trip-create-cancel"].waitForExistence(timeout: 4))
        capture("create-form", from: app)
        tap("trip-create-cancel", in: app)
        XCTAssertTrue(app.staticTexts["Noch keine Reise"].exists)

        create("Paris im Frühling", destination: "Paris", in: app)
        tap("trip-back-library", in: app)
        create("Berlin im Herbst", destination: "Berlin", in: app)

        tap("trip-back-library", in: app)
        let paris = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@ AND label CONTAINS %@", "library-trip-", "Paris")).firstMatch
        let berlin = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@ AND label CONTAINS %@", "library-trip-", "Berlin")).firstMatch
        XCTAssertTrue(paris.waitForExistence(timeout: 8), app.debugDescription)
        XCTAssertTrue(berlin.exists, app.debugDescription)
        capture("two-trip-cards", from: app)
        berlin.tap()
        XCTAssertTrue(app.buttons["native-tab-plan"].waitForExistence(timeout: 8), app.debugDescription)

        tap("trip-back-library", in: app)
        XCTAssertTrue(paris.waitForExistence(timeout: 8), app.debugDescription)
        paris.tap()
        XCTAssertTrue(app.buttons["native-tab-plan"].waitForExistence(timeout: 8), app.debugDescription)

        app.terminate()
        app.launch()
        XCTAssertTrue(paris.waitForExistence(timeout: 8), app.debugDescription)
        XCTAssertTrue(berlin.exists)
    }

    func testTripIdeasRemainIsolatedWhenSwitchingAndRelaunching() {
        let app = launch()
        create("Paris", destination: "Paris", in: app)
        tap("native-tab-ideas", in: app)
        tap("native-ideas-first", in: app)
        let title = app.textFields["PlaceEditor-Title"]
        XCTAssertTrue(title.waitForExistence(timeout: 5), app.debugDescription)
        title.tap()
        title.typeText("Nur in Paris")
        tap("PlaceEditor-Save", in: app)
        let throwButton = app.buttons["Einwurf-Knopf"]
        if throwButton.waitForExistence(timeout: 4) { throwButton.tap() }
        XCTAssertTrue(app.buttons["native-new-place"].waitForExistence(timeout: 8), app.debugDescription)
        showIdeaListIfAvailable(in: app)
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "Nur in Paris")).firstMatch.waitForExistence(timeout: 8), app.debugDescription)
        capture("paris-idea-retained", from: app)

        tap("trip-back-library", in: app)
        create("Berlin", destination: "Berlin", in: app)
        tap("native-tab-ideas", in: app)
        showIdeaListIfAvailable(in: app)
        XCTAssertFalse(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "Nur in Paris")).firstMatch.waitForExistence(timeout: 2))

        tap("trip-back-library", in: app)
        let paris = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@ AND label CONTAINS %@", "library-trip-", "Paris")).firstMatch
        XCTAssertTrue(paris.waitForExistence(timeout: 8), app.debugDescription)
        paris.tap()
        tap("native-tab-ideas", in: app)
        showIdeaListIfAvailable(in: app)
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "Nur in Paris")).firstMatch.waitForExistence(timeout: 8), app.debugDescription)

        app.terminate()
        app.launch()
        XCTAssertTrue(paris.waitForExistence(timeout: 8), app.debugDescription)
        tap("native-tab-ideas", in: app)
        showIdeaListIfAvailable(in: app)
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "Nur in Paris")).firstMatch.waitForExistence(timeout: 8), app.debugDescription)
    }

    /// Neue Reise ohne Datum: eine fertige Reise legt Zeitraum und Tagesplan in einem Schritt an.
    func testReadyTripFillsNewTrip() {
        let app = launch()
        create("Paris", destination: "Paris", in: app)
        XCTAssertTrue(app.buttons["trip-ready-trips"].waitForExistence(timeout: 8))
        capture("ready-start", from: app)
        tap("trip-ready-trips", in: app)
        XCTAssertTrue(app.buttons["trend-trip-paris-drei-tage"].waitForExistence(timeout: 8))
        capture("ready-trips", from: app)
        tap("discovery-mode-trends", in: app)
        XCTAssertTrue(app.buttons["trend-theme-all"].waitForExistence(timeout: 5))
        capture("ready-places", from: app)
        tap("discovery-mode-trips", in: app)
        tap("trend-trip-paris-drei-tage", in: app)
        XCTAssertTrue(app.descendants(matching: .any)["trend-start-date"].waitForExistence(timeout: 5))
        capture("ready-detail", from: app)
        tap("trend-adopt-plan", in: app)
        XCTAssertTrue(app.staticTexts["trend-adopted"].waitForExistence(timeout: 5))
        capture("ready-adopted", from: app)
        tap("trend-done", in: app)
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'today-day-'")).firstMatch.waitForExistence(timeout: 8))
        XCTAssertFalse(app.buttons["trip-ready-trips"].exists)
        capture("ready-plan", from: app)
    }

    /// Große Schrift: Texte brechen um, die Hauptaktion bleibt erreichbar.
    func testReadyTripWithLargeText() {
        let app = launch(largeText: true)
        create("Tokio", destination: "Tokio", in: app)
        capture("ready-large-start", from: app)
        tap("trip-ready-trips", in: app)
        XCTAssertTrue(app.buttons["trend-trip-tokio-drei-tage"].waitForExistence(timeout: 8))
        capture("ready-large-trips", from: app)
        tap("discovery-mode-trends", in: app)
        XCTAssertTrue(app.buttons["trend-theme-all"].waitForExistence(timeout: 5))
        app.swipeUp()
        capture("ready-large-places", from: app)
        tap("discovery-mode-trips", in: app)
        tap("trend-trip-tokio-drei-tage", in: app)
        XCTAssertTrue(app.buttons["trend-adopt-plan"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["trend-adopt-plan"].isHittable)
        capture("ready-large-detail", from: app)
    }

    /// Ohne Datum kann man sofort Ideen sammeln und später den Zeitraum festlegen.
    func testTripDatesCanBeSetAfterCreation() {
        let app = launch()
        create("Paris", destination: "Paris", in: app)
        let idea = app.buttons["trip-add-idea"]
        let dates = app.buttons["native-set-dates"]
        XCTAssertTrue(idea.waitForExistence(timeout: 8))
        XCTAssertTrue(dates.waitForExistence(timeout: 5))
        XCTAssertTrue(dates.isHittable)
        XCTAssertGreaterThan(idea.frame.midY, app.frame.height * 0.6)
        XCTAssertLessThanOrEqual(dates.frame.maxY, idea.frame.minY)
        XCTAssertLessThanOrEqual(idea.frame.maxY, app.buttons["native-tab-plan"].frame.minY)
        let ideaY = idea.frame.midY
        capture("open-trip", from: app)
        for (tab, action) in [("ideas", "native-ideas-first"), ("album", "album-empty-add-photos")] {
            tap("native-tab-" + tab, in: app)
            let button = app.buttons[action]
            XCTAssertTrue(button.waitForExistence(timeout: 5))
            XCTAssertTrue(button.isHittable)
            XCTAssertEqual(button.frame.midY, ideaY, accuracy: 2)
            capture("open-" + tab, from: app)
        }
        tap("native-tab-day", in: app)
        let dayDates = app.buttons["studio-day-edit"]
        XCTAssertTrue(dayDates.waitForExistence(timeout: 5))
        XCTAssertGreaterThan(dayDates.frame.midY, app.frame.height * 0.7)
        capture("open-day", from: app)
        tap("native-tab-plan", in: app)
        XCTAssertFalse(app.buttons["native-open-dayplan"].exists, "Ohne Zeitraum kein leerer Reiseplan")

        tap("native-set-dates", in: app)
        XCTAssertTrue(app.navigationBars["Reise bearbeiten"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.textFields["trip-create-title"].value as? String, "Paris", "Bearbeiten startet mit den Werten der Reise")
        XCTAssertTrue(app.buttons["Zeitraum wählen"].isSelected, "„Zeitraum festlegen“ öffnet mit gewähltem Zeitraum")
        tap("trip-create-save", in: app)

        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'today-day-'")).firstMatch.waitForExistence(timeout: 8))
        XCTAssertFalse(app.buttons["native-open-dayplan"].exists)
        XCTAssertFalse(app.buttons["trip-time-preview"].exists)
        XCTAssertFalse(dates.exists)
        XCTAssertTrue(idea.isHittable)
        XCTAssertGreaterThan(idea.frame.midY, app.frame.height * 0.7)
        capture("dates-set", from: app)

        tap("trip-back-library", in: app)
        let card = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@ AND label CONTAINS %@", "library-trip-", "Paris")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 5))
        XCTAssertFalse(card.label.contains("Zeitraum offen"), "Die Übersicht übernimmt den Zeitraum: \(card.label)")

        app.terminate()
        let relaunched = launch()
        let again = relaunched.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@ AND label CONTAINS %@", "library-trip-", "Paris")).firstMatch
        XCTAssertTrue(again.waitForExistence(timeout: 8))
        XCTAssertFalse(again.label.contains("Zeitraum offen"))
    }

    /// Wie ein Tipp in einer anderen App. `XCUIApplication.open` startet die App neu und schließt damit jedes offene Blatt.
    private func openLink(_ url: URL) {
        XCUIDevice.shared.system.open(url)
        let confirm = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.buttons
            .matching(NSPredicate(format: "label IN %@", ["Öffnen", "Open"])).firstMatch
        if confirm.waitForExistence(timeout: 2) { confirm.tap() }
    }

    /// Ein angetippter Link und jede Fehlermeldung müssen auch dann erscheinen, wenn gerade ein Blatt offen ist.
    func testLinksAndErrorsAppearOverAnOpenSheet() throws {
        let app = launch()
        create("Lissabon", destination: "Lissabon", in: app)
        tap("trip-back-library", in: app)
        tap("library-profile", in: app)
        XCTAssertTrue(app.navigationBars["Profil"].waitForExistence(timeout: 5), app.debugDescription)
        openLink(try XCTUnwrap(URL(string: "album://orte/kaputt")))
        let alert = app.alerts["Album"]
        XCTAssertTrue(alert.waitForExistence(timeout: 10), app.debugDescription)
        capture("error-over-sheet", from: app)
        alert.buttons["OK"].tap()
        XCTAssertTrue(app.navigationBars["Profil"].waitForExistence(timeout: 5), app.debugDescription)
        openLink(try XCTUnwrap(URL(string: "album://orte/q1YqULKKjlYKyS8qSlVISVVwSs1JzVXSMbbQM7M0NDPQ0bXUMwLSBjpKwakZqXnF5alFJUqxsTpKZUpWhrUA")))
        XCTAssertTrue(app.staticTexts["Torre de Belem"].waitForExistence(timeout: 10), app.debugDescription)
        capture("link-over-sheet", from: app)
    }

    /// Entfernt, im Profil zurückgeholt, wieder da.
    func testRemovedTripReturnsFromTrash() {
        let app = launch()
        create("Berlin", destination: "Berlin", in: app)
        tap("trip-more-menu", in: app)
        tap("trip-delete", in: app)
        let alert = app.alerts.firstMatch
        XCTAssertTrue(alert.waitForExistence(timeout: 5))
        alert.buttons["Löschen"].tap()
        tap("library-profile", in: app)
        XCTAssertTrue(app.buttons["library-restore-trip"].waitForExistence(timeout: 5), app.debugDescription)
        capture("trash-with-trip", from: app)
        tap("library-restore-trip", in: app)
        XCTAssertFalse(app.buttons["library-restore-trip"].waitForExistence(timeout: 2))
        app.buttons["Fertig"].firstMatch.tap()
        let card = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@ AND label CONTAINS %@", "library-trip-", "Berlin")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 5), app.debugDescription)
        card.tap()
        XCTAssertTrue(app.buttons["trip-more-menu"].waitForExistence(timeout: 8))
    }

    /// Paket 3: Aus der geöffneten Reise heraus löschen – derselbe Ablauf wie in der Übersicht, danach „Deine Reisen“.
    func testDeleteTripFromInsideTheTrip() {
        let app = launch()
        create("Paris", destination: "Paris", in: app)
        tap("trip-back-library", in: app)
        create("Berlin", destination: "Berlin", in: app)
        tap("trip-more-menu", in: app)
        tap("trip-delete", in: app)
        let alert = app.alerts.firstMatch
        XCTAssertTrue(alert.waitForExistence(timeout: 5))
        XCTAssertTrue(alert.label.contains("Berlin"), alert.label)
        alert.buttons["Löschen"].tap()

        let card = { (name: String) in
            app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@ AND label CONTAINS %@", "library-trip-", name)).firstMatch
        }
        XCTAssertTrue(card("Paris").waitForExistence(timeout: 8), "Nach dem Löschen steht man in „Deine Reisen“")
        XCTAssertFalse(card("Berlin").exists)
        capture("deleted-from-trip", from: app)
    }

    /// Paket 5: Eine neue Reise braucht nur das Ziel; der Zeitraum ist gleich gewählt und steht in der Übersicht.
    func testCreateTripWithOneFieldAndDates() {
        let app = launch()
        let first = app.buttons["library-create-trip-empty"]
        XCTAssertTrue(first.waitForExistence(timeout: 15))
        XCTAssertGreaterThan(first.frame.midY, app.frame.height * 0.8)
        XCTAssertTrue(first.isHittable)
        capture("erste", from: app)
        XCTAssertFalse(app.buttons["library-create-trip"].exists, "Ohne Reise gibt es nur den großen Knopf")
        create("Rom", destination: "Rom", withDates: true, in: app)
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'today-day-'")).firstMatch.waitForExistence(timeout: 8))
        XCTAssertFalse(app.buttons["native-open-dayplan"].exists)
        XCTAssertFalse(app.buttons["trip-time-preview"].exists)
        tap("trip-back-library", in: app)
        let card = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@ AND label CONTAINS %@", "library-trip-", "Rom")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 5))
        XCTAssertFalse(card.label.contains("Zeitraum offen"), card.label)
        let next = app.buttons["library-create-trip"]
        XCTAssertTrue(next.isHittable)
        XCTAssertGreaterThan(next.frame.midY, app.frame.height * 0.7)
        XCTAssertLessThanOrEqual(next.frame.maxY, app.buttons["native-tab-plan"].frame.minY)
        capture("weitere", from: app)
    }

    /// Eigene Reise behält ihre Daten über einen Neustart, und die echte Ortssuche findet den Ort.
    /// Braucht Netz, deshalb nur mit `ALBUM_LIVE_SEARCH_QA`, das diese Prüfung selbst setzt.
    func testNewTripKeepsItsDatesAndLiveSearchFindsThePlace() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["ALBUM_RUN_LIVE_QA"] == "1",
                          "Live-Netzsuche nur explizit ausführen")
        func start() -> XCUIApplication {
            let app = XCUIApplication()
            app.launchEnvironment["ALBUM_TEST_STORE"] = slot
            app.launchEnvironment["ALBUM_LIBRARY_QA"] = "1"
            app.launchEnvironment["ALBUM_MY_NAME"] = "QA"
            app.launchEnvironment["ALBUM_LIVE_SEARCH_QA"] = "1"
            app.launch()
            return app
        }
        var app = start()
        create("Paris", destination: "Paris", withDates: true, in: app)
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'today-day-'")).firstMatch.waitForExistence(timeout: 8))
        XCTAssertFalse(app.buttons["native-open-dayplan"].exists)
        XCTAssertFalse(app.buttons["trip-time-preview"].exists)
        let dayTile = NSPredicate(format: "identifier BEGINSWITH 'today-day-'")
        let dates = app.buttons.matching(dayTile).allElementsBoundByIndex.map(\.identifier)
        XCTAssertEqual(dates.count, 5, "Starttag und vier weitere Tage müssen sichtbar sein")
        app.terminate()
        app = start()
        let paris = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'library-trip-' AND label CONTAINS 'Paris'")).firstMatch
        XCTAssertTrue(paris.waitForExistence(timeout: 8))
        paris.tap()
        let restored = app.buttons.matching(dayTile)
        XCTAssertTrue(restored.firstMatch.waitForExistence(timeout: 15))
        XCTAssertEqual(restored.allElementsBoundByIndex.map(\.identifier), dates,
                       "Nach dem Neustart müssen dieselben Kalendertage erscheinen")
        capture("paris-dates", from: app)

        tap("native-tab-ideas", in: app)
        tap("Neue Idee", in: app)
        let title = app.textFields["PlaceEditor-Title"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        title.tap()
        title.typeText("Eiffeltower")
        let found = app.staticTexts["Meinst du diesen Ort?"]
        XCTAssertTrue(found.waitForExistence(timeout: 20), "Die Suche im Reiseziel muss einen Treffer liefern")
        capture("paris-eiffel", from: app)
        func saveFirstSuggestion(_ name: String) {
            let suggestion = app.buttons.matching(identifier: "PlaceEditor-IdeaSuggestion").firstMatch
            XCTAssertTrue(suggestion.waitForExistence(timeout: 20), "Vorschlag für \(name) fehlt")
            suggestion.tap()
            tap("PlaceEditor-Save", in: app)
            let drop = app.buttons["Nach oben einwerfen"]
            XCTAssertTrue(drop.waitForExistence(timeout: 8))
            drop.tap()
            let closed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: drop)
            XCTAssertEqual(XCTWaiter.wait(for: [closed], timeout: 10), .completed)
        }
        saveFirstSuggestion("Eiffeltower")

        // Ohne Menü: Eine neue Idee bekommt von selbst ein Bild, auch wenn Wikimedia nichts sicher zuordnet.
        for name in ["Louvre", "Cafe de Flore"] {
            tap("native-new-place", in: app)
            let field = app.textFields["PlaceEditor-Title"]
            XCTAssertTrue(field.waitForExistence(timeout: 5))
            field.tap()
            field.typeText(name)
            saveFirstSuggestion(name)
        }
        sleep(40)
        tap("native-ideas-list", in: app)
        sleep(2)
        capture("paris-auto-list", from: app)
    }

    /// Paket 5: „Einladung öffnen“ mit einem Text, der kein Einladungslink ist, erklärt, was fehlt.
    func testPastingSomethingElseExplainsItIsNoInvitation() {
        let app = launch()
        UIPasteboard.general.string = "Treffen wir uns am Bahnhof?"
        let paste = app.buttons["library-paste-invitation"]
        XCTAssertTrue(paste.waitForExistence(timeout: 8), app.debugDescription)
        paste.tap()
        app.allowPaste()
        XCTAssertTrue(app.staticTexts["library-invitation-error"].waitForExistence(timeout: 5),
                      XCUIApplication(bundleIdentifier: "com.apple.springboard").debugDescription)
        capture("paste-no-invitation", from: app)
    }

    func testDeleteTripAsksFirstAndOnlyRemovesThatTrip() {
        let app = launch()
        create("Paris", destination: "Paris", in: app)
        tap("trip-back-library", in: app)
        create("Berlin", destination: "Berlin", in: app)
        tap("trip-back-library", in: app)

        let card = { (name: String) in
            app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@ AND label CONTAINS %@", "library-trip-", name)).firstMatch
        }
        XCTAssertTrue(card("Berlin").waitForExistence(timeout: 8), app.debugDescription)

        // Abbrechen lässt alles, wie es war.
        card("Berlin").press(forDuration: 1.2)
        tap("library-trip-delete", in: app)
        let alert = app.alerts.firstMatch
        XCTAssertTrue(alert.waitForExistence(timeout: 4), app.debugDescription)
        XCTAssertTrue(alert.label.contains("Berlin"), "Rückfrage nennt die Reise nicht: \(alert.label)")
        capture("delete-confirm", from: app)
        alert.buttons["Abbrechen"].tap()
        XCTAssertTrue(card("Berlin").waitForExistence(timeout: 4), app.debugDescription)

        // Löschen entfernt nur Berlin, auch nach Neustart.
        card("Berlin").press(forDuration: 1.2)
        tap("library-trip-delete", in: app)
        XCTAssertTrue(alert.waitForExistence(timeout: 4), app.debugDescription)
        alert.buttons["Löschen"].tap()
        XCTAssertFalse(card("Berlin").waitForExistence(timeout: 3), app.debugDescription)
        XCTAssertTrue(card("Paris").exists, app.debugDescription)
        capture("after-delete", from: app)

        app.terminate()
        app.launch()
        if app.buttons["trip-back-library"].waitForExistence(timeout: 6) { app.buttons["trip-back-library"].tap() }
        XCTAssertTrue(card("Paris").waitForExistence(timeout: 8), app.debugDescription)
        XCTAssertFalse(card("Berlin").exists, app.debugDescription)
        tap("library-profile", in: app)
        let trash = app.buttons["library-empty-trash"]
        XCTAssertTrue(trash.waitForExistence(timeout: 5))
        trash.tap()
        XCTAssertTrue(alert.waitForExistence(timeout: 4))
        alert.buttons["Abbrechen"].tap()
        XCTAssertTrue(trash.waitForExistence(timeout: 4))
        trash.tap()
        XCTAssertTrue(alert.waitForExistence(timeout: 4))
        alert.buttons["Endgültig löschen"].tap()
        XCTAssertTrue(trash.waitForNonExistence(timeout: 4))
        tap("Fertig", in: app)
        XCTAssertTrue(card("Paris").exists)
    }

    func testAccountDeletionReviewsOwnedAndJoinedTripsAndAllowsCancellation() {
        let app = launch(deletionPreview: true)
        tap("library-profile", in: app)
        tap("library-delete-account", in: app)
        XCTAssertTrue(app.staticTexts["Für alle löschen (1)"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.staticTexts["Berlin"].exists)
        XCTAssertTrue(app.staticTexts["Nur verlassen (1)"].exists)
        XCTAssertTrue(app.staticTexts["Prag"].exists)
        XCTAssertFalse(app.alerts.firstMatch.exists)
        capture("account-review", from: app)
        let review = app.buttons["account-deletion-review"]
        if !review.isHittable { app.swipeUp() }
        tap("account-deletion-review", in: app)
        let confirm = app.alerts["Konto endgültig löschen?"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        XCTAssertTrue(confirm.buttons["Endgültig löschen"].exists)
        capture("account-confirm", from: app)
        confirm.buttons["Abbrechen"].tap()
        XCTAssertTrue(confirm.waitForNonExistence(timeout: 4))
        XCTAssertTrue(review.exists)
        XCTAssertFalse(app.staticTexts["account-deletion-success"].exists)
        tap("Schließen", in: app)
        tap("Fertig", in: app)
        XCTAssertTrue(app.buttons["library-create-trip-empty"].waitForExistence(timeout: 5))
    }

    func testAccountDeletionWithoutSessionOffersNoDestructiveAction() {
        let app = launch()
        tap("library-profile", in: app)
        tap("library-delete-account", in: app)
        XCTAssertTrue(app.staticTexts["account-deletion-error"].waitForExistence(timeout: 8))
        XCTAssertFalse(app.buttons["account-deletion-review"].exists)
        XCTAssertFalse(app.buttons["Endgültig löschen"].exists)
        XCTAssertFalse(app.staticTexts["account-deletion-success"].exists)
        tap("Schließen", in: app)
        tap("Fertig", in: app)
        XCTAssertTrue(app.buttons["library-create-trip-empty"].waitForExistence(timeout: 5))
    }

    func testFreshTripPromptsForNameBeforePlanIsUsable() {
        let app = launch(withName: false)
        create("Name-Test", destination: "Wien", in: app)
        XCTAssertTrue(app.staticTexts["Wie heißt du?"].waitForExistence(timeout: 8), app.debugDescription)
        let field = app.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5), app.debugDescription)
        field.tap()
        field.typeText("Alex")
        tap("Los geht’s", in: app)
        XCTAssertTrue(app.buttons["native-tab-plan"].waitForExistence(timeout: 8), app.debugDescription)
    }
}

extension XCUIApplication {
    /// Schließt erst die Tastatur und holt die Auswahl über den festen Knopf.
    /// Sonst liegt sie dahinter, und der Tipp trifft „Reise erstellen“.
    func chooseTripDates(_ choice: String) {
        if keyboards.firstMatch.exists {
            typeText("\n")
            XCTAssertTrue(keyboards.firstMatch.waitForNonExistence(timeout: 4))
        }
        let option = buttons[choice]
        let save = buttons["trip-create-save"]
        XCTAssertTrue(option.waitForExistence(timeout: 8) && save.exists, debugDescription)
        for _ in 0..<4 where option.frame.maxY > save.frame.minY { swipeUp() }
        XCTAssertLessThanOrEqual(option.frame.maxY, save.frame.minY)
        option.tap()
    }

    /// iOS fragt, bevor die App Fremdes aus der Zwischenablage liest.
    func allowPaste() {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let allow = springboard.buttons.matching(NSPredicate(
            format: "label IN {'Einsetzen erlauben', 'Einfügen erlauben', 'Allow Paste'}")).firstMatch
        if allow.waitForExistence(timeout: 5) { allow.tap() }
    }
}
