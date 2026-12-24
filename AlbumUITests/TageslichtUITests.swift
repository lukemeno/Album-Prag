import XCTest

final class TageslichtUITests: XCTestCase {
    private var store = ""
    private var runnerEnvironment: [String: String] { ProcessInfo.processInfo.environment }

    override func setUp() {
        super.setUp()
        store = "slot-tageslicht-\(UUID().uuidString)"
    }

    private func launch(time: String, store: String = "slot-tageslicht-acceptance", empty: Bool = false, size: String? = nil) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["ALBUM_TEST_STORE"] = store
        app.launchEnvironment["ALBUM_MY_NAME"] = "Luke"
        app.launchEnvironment["ALBUM_START_TAB"] = "Reise"
        app.launchEnvironment["ALBUM_TODAY"] = "2026-10-05"
        app.launchEnvironment["ALBUM_TAGESLICHT_TIME"] = time
        app.launchEnvironment[empty ? "ALBUM_DEMO_TODAY_EMPTY" : "ALBUM_DEMO_TRAVEL"] = "1"
        if let size { app.launchEnvironment["UIPreferredContentSizeCategoryName"] = size }
        if runnerEnvironment["TEST_RUNNER_ALBUM_RUN_ACCESSIBILITY_AUDITS"] == "1" {
            app.launchEnvironment["ALBUM_RUN_ACCESSIBILITY_AUDITS"] = "1"
        }
        app.launch()
        return app
    }

    private func capture(_ app: XCUIApplication, name: String) {
        guard let directory = runnerEnvironment["ALBUM_SHOT_DIR"] ?? runnerEnvironment["TEST_RUNNER_ALBUM_SHOT_DIR"] else { return }
        try? FileManager.default.createDirectory(atPath: directory, withIntermediateDirectories: true)
        let file = URL(fileURLWithPath: directory).appendingPathComponent(name + ".png")
        try? app.screenshot().pngRepresentation.write(to: file)
    }

    private func audit(_ app: XCUIApplication, state: String) throws {
        guard runnerEnvironment["ALBUM_RUN_ACCESSIBILITY_AUDITS"] == "1" || runnerEnvironment["TEST_RUNNER_ALBUM_RUN_ACCESSIBILITY_AUDITS"] == "1" else { return }
        print("Running Apple Accessibility Audit: Tageslicht \(state)")
        var findingCount = 0
        try app.performAccessibilityAudit { issue in
            if findingCount < 24 {
                let element = issue.element.map { "id=\($0.identifier) label=\($0.label) value=\(String(describing: $0.value)) \($0.debugDescription)" } ?? "no element"
                print("AX FINDING [\(state)]: \(issue.compactDescription) | \(element)")
            }
            findingCount += 1
            return false
        }
    }

    func testTimePreviewAndAppearanceControl() throws {
        let app = launch(time: "07:10")
        XCTAssertTrue(app.buttons["tageslicht-appearance"].waitForExistence(timeout: 15))
        app.buttons["tageslicht-appearance"].tap()
        app.buttons["Automatisch"].tap()
        XCTAssertTrue(app.buttons["Zeit wählen"].waitForExistence(timeout: 5))
        capture(app, name: "01-morgen")
        try audit(app, state: "Morgen")

        let chooseTime = app.buttons["Zeit wählen"]
        XCTAssertTrue(chooseTime.waitForExistence(timeout: 5))
        chooseTime.tap()
        XCTAssertTrue(app.datePickers["today-time-picker"].waitForExistence(timeout: 5))
        app.buttons["Fertig"].tap()
        XCTAssertTrue(app.buttons["today-now"].waitForExistence(timeout: 5))
        app.buttons["today-now"].tap()
        XCTAssertFalse(app.buttons["today-now"].exists)

        app.buttons["tageslicht-appearance"].tap()
        app.buttons["Dunkel"].tap()
        XCTAssertEqual(app.buttons["tageslicht-appearance"].value as? String, "Dunkel")
        capture(app, name: "05-dunkel-fixiert")
        app.terminate()

        let relaunched = launch(time: "18:30")
        XCTAssertTrue(relaunched.buttons["tageslicht-appearance"].waitForExistence(timeout: 15))
        XCTAssertEqual(relaunched.buttons["tageslicht-appearance"].value as? String, "Dunkel")
        capture(relaunched, name: "02-daemmerung")
        try audit(relaunched, state: "Dämmerung, Dunkel fixiert")
        relaunched.buttons["tageslicht-appearance"].tap()
        relaunched.buttons["Hell"].tap()
        XCTAssertEqual(relaunched.buttons["tageslicht-appearance"].value as? String, "Hell")
        capture(relaunched, name: "04-hell-fixiert")
        relaunched.buttons["tageslicht-appearance"].tap()
        relaunched.buttons["Automatisch"].tap()
        relaunched.terminate()

        let night = launch(time: "22:10", size: "UICTContentSizeCategoryAccessibilityXXXL")
        XCTAssertTrue(night.buttons["tageslicht-appearance"].waitForExistence(timeout: 15))
        capture(night, name: "03-nacht-grosse-schrift")
        try audit(night, state: "Nacht und Accessibility XXXL")
        night.terminate()

        let empty = launch(time: "10:00", store: "slot-tageslicht-empty-\(UUID().uuidString)", empty: true)
        XCTAssertTrue(empty.staticTexts["Noch nichts geplant"].waitForExistence(timeout: 15))
        capture(empty, name: "06-leerer-plan")
        try audit(empty, state: "Leerer Plan")
    }
}
