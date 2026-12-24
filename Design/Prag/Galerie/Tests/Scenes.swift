import XCTest

final class Scenes: XCTestCase {
    @MainActor func testEdition() throws {
        let app = XCUIApplication()
        app.launch()
        let titles = ["Abendrot", "Grand Hôtel", "Kontaktbogen", "Herbarium", "Vinyl",
                      "Fächer", "Luftpost", "Meridian", "Prisma", "Blaue Stunde"]
        for n in 1...10 {
            let code = String(format: "%02d", n)
            let tile = app.buttons[titles[n - 1]]
            if !tile.exists || !tile.isHittable || tile.frame.midY > app.frame.maxY - 44 { app.swipeUp() }
            XCTAssertTrue(tile.waitForExistence(timeout: 3), code)
            tile.tap()
            let back = app.buttons["Galerie"]
            XCTAssertTrue(back.waitForExistence(timeout: 4), code)
            XCTAssertTrue(app.buttons["5. Oktober"].isSelected, code)
            let shot = XCTAttachment(screenshot: app.screenshot())
            shot.name = "Edition-" + code
            shot.lifetime = .keepAlways
            add(shot)
            app.buttons["6. Oktober"].tap()
            XCTAssertTrue(app.buttons["6. Oktober"].isSelected, code)
            let stop = app.buttons["halt-1"]
            XCTAssertTrue(stop.isHittable, code)
            stop.tap()
            XCTAssertTrue(stop.isSelected, code)
            checkRoute(in: app, closingAt: "Café Louvre")
            back.tap()
        }
    }

    @MainActor func testEditionCoast() {
        let app = XCUIApplication()
        app.launch()
        app.buttons["destination"].tap()
        app.buttons["Amalfiküste"].tap()
        app.buttons["Kontaktbogen"].tap()
        let film = element("Filmstreifen", in: app)
        XCTAssertTrue(film.waitForExistence(timeout: 5))
        drag(film, by: CGVector(dx: -120, dy: 0))
        XCTAssertTrue(app.buttons["halt-1"].isSelected)
        checkRoute(in: app, closingAt: "Amalfi")
        app.buttons["Galerie"].tap()
        app.buttons["Originale"].tap()
        XCTAssertTrue(app.buttons["study-01"].waitForExistence(timeout: 5))
    }

    @MainActor func testCoast() {
        let app = XCUIApplication()
        app.launch()
        app.buttons["Originale"].tap()
        app.buttons["destination"].tap()
        app.buttons["Amalfiküste"].tap()
        checkStudies(in: app, firstStop: "Amalfi", recordScreenshots: false)
        app.buttons["destination"].tap()
        app.buttons["Prag"].tap()
        XCTAssertTrue(app.navigationBars["Prag"].waitForExistence(timeout: 5))
    }

    @MainActor func testGallery() throws {
        let app = XCUIApplication()
        app.launch()
        app.buttons["Originale"].tap()
        checkStudies(in: app, firstStop: "Prager Burg", recordScreenshots: true)
    }

    @MainActor func testTearAndUndo() {
        let app = XCUIApplication()
        app.launchEnvironment["STUDY"] = "0"
        app.launch()
        let ticket = app.descendants(matching: .any)["Fahrkarte abreißen"].firstMatch
        XCTAssertTrue(ticket.waitForExistence(timeout: 5))
        let start = ticket.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.5))
        start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 25, dy: 0)))
        let stamp = app.buttons["Besuch zurücknehmen"]
        XCTAssertFalse(stamp.exists)
        start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 130, dy: 0)))
        XCTAssertTrue(stamp.waitForExistence(timeout: 5))
        stamp.tap()
        XCTAssertTrue(ticket.waitForExistence(timeout: 5))
    }

    @MainActor func testDateRingInBothDirections() {
        let app = XCUIApplication()
        app.launchEnvironment["STUDY"] = "9"
        app.launch()
        let ring = app.descendants(matching: .any)["Datumsring"].firstMatch
        XCTAssertTrue(ring.waitForExistence(timeout: 5))
        XCTAssertEqual(ring.value as? String, "5. Oktober")
        for (direction, expected) in [(1.0, "7. Oktober"), (-1.0, "5. Oktober")] {
            let center = ring.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            center.press(forDuration: 0.05, thenDragTo: center.withOffset(CGVector(dx: app.frame.width * 0.32 * direction, dy: 0)))
            XCTAssertEqual(ring.value as? String, expected)
        }
    }

    @MainActor func testFlipBoardAndSunLens() {
        let app = XCUIApplication()
        app.launchEnvironment["STUDY"] = "1"
        app.launch()
        let flap = app.buttons["6. Oktober"]
        XCTAssertTrue(flap.waitForExistence(timeout: 5))
        drag(flap, by: CGVector(dx: 0, dy: 52))
        checkRoute(in: app, closingAt: "Prager Burg")

        app.terminate()
        app.launchEnvironment["STUDY"] = "6"
        app.launch()
        let lens = element("Sonnenlinse", in: app)
        XCTAssertTrue(lens.waitForExistence(timeout: 5))
        drag(lens, by: CGVector(dx: app.frame.width * 0.73, dy: 0))
        XCTAssertEqual(lens.value as? String, "18 Uhr")
        drag(lens, by: CGVector(dx: -app.frame.width * 0.73, dy: 0))
        XCTAssertEqual(lens.value as? String, "9 Uhr")
        app.buttons["6. Oktober"].tap()
        checkRoute(in: app, closingAt: "Prager Burg")
    }

    @MainActor func testTheaterAndPassport() {
        let app = XCUIApplication()
        app.launchEnvironment["STUDY"] = "3"
        app.launch()
        let ticket = app.staticTexts["Prager Burg"]
        XCTAssertTrue(ticket.waitForExistence(timeout: 5))
        drag(ticket, by: CGVector(dx: -120, dy: 0))
        checkRoute(in: app, closingAt: "Prager Burg")

        app.terminate()
        app.launchEnvironment["STUDY"] = "8"
        app.launch()
        let right = app.buttons["9. Oktober"]
        XCTAssertTrue(right.waitForExistence(timeout: 5))
        drag(right, by: CGVector(dx: -155, dy: 0))
        XCTAssertTrue(app.buttons["6. Oktober"].isSelected)
        let left = app.buttons["4. Oktober"]
        let edge = left.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.5))
        edge.press(forDuration: 0.05, thenDragTo: edge.withOffset(CGVector(dx: 155, dy: 0)))
        XCTAssertTrue(app.buttons["5. Oktober"].isSelected)
    }

    @MainActor func testPrintGestures() {
        let app = XCUIApplication()
        app.launchEnvironment["STUDY"] = "2"
        app.launch()
        let band = element("Auswahlband", in: app)
        XCTAssertTrue(band.waitForExistence(timeout: 5))
        drag(band, by: CGVector(dx: 0, dy: 66))
        XCTAssertEqual(band.value as? String, "Prager Burg")

        app.terminate()
        app.launchEnvironment["STUDY"] = "4"
        app.launch()
        let photo = element("Foto vom dritten Halt", in: app)
        XCTAssertTrue(photo.waitForExistence(timeout: 5))
        XCTAssertEqual(photo.value as? String, "Café Louvre")
        let target = app.buttons["6. Oktober"]
        let start = photo.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        start.press(forDuration: 0.05, thenDragTo: target.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)))
        let pinned = element("Foto auf die 6 geheftet", in: app)
        XCTAssertTrue(pinned.waitForExistence(timeout: 5))
        app.buttons["7. Oktober"].tap()
        XCTAssertEqual(pinned.value as? String, "Café Louvre")
        pinned.tap()
        XCTAssertTrue(photo.waitForExistence(timeout: 5))

        app.terminate()
        app.launchEnvironment["STUDY"] = "5"
        app.launch()
        let drop = element("Tropfen", in: app)
        XCTAssertTrue(drop.waitForExistence(timeout: 5))
        drag(drop, by: CGVector(dx: -100, dy: 84))
        XCTAssertEqual(drop.value as? String, "Prager Burg")

        app.terminate()
        app.launchEnvironment["STUDY"] = "7"
        app.launch()
        let train = element("Zug", in: app)
        XCTAssertTrue(train.waitForExistence(timeout: 5))
        drag(train, by: CGVector(dx: 165, dy: 0))
        XCTAssertEqual(train.value as? String, "Umstieg in der Kehre")
    }

    @MainActor private func element(_ label: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)[label].firstMatch
    }

    @MainActor private func drag(_ element: XCUIElement, by translation: CGVector) {
        let center = element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        center.press(forDuration: 0.05, thenDragTo: center.withOffset(translation))
    }

    @MainActor private func checkRoute(in app: XCUIApplication, closingAt stop: String) {
        let map = app.buttons["Route auf der Karte"]
        if !map.isHittable { app.swipeUp() }
        XCTAssertTrue(map.isHittable)
        map.tap()
        let close = app.buttons["Zurück · " + stop]
        XCTAssertTrue(close.waitForExistence(timeout: 5))
        close.tap()
    }

    @MainActor private func checkStudies(in app: XCUIApplication, firstStop: String, recordScreenshots: Bool) {
        for i in 1...10 {
            let code = String(format: "%02d", i)
            let tile = app.buttons["study-" + code]
            if !tile.waitForExistence(timeout: 2) || !tile.isHittable { app.swipeUp() }
            XCTAssertTrue(tile.waitForExistence(timeout: 5))
            tile.tap()
            let back = app.buttons["Galerie"]
            XCTAssertTrue(back.waitForExistence(timeout: 5))
            if recordScreenshots {
                let shot = XCTAttachment(screenshot: app.screenshot())
                shot.name = code
                shot.lifetime = .keepAlways
                add(shot)
            }
            let day = app.buttons["6. Oktober"]
            XCTAssertTrue(day.isHittable, code)
            day.tap()
            let map = app.buttons["Route auf der Karte"]
            if !map.isHittable { app.swipeUp() }
            if map.isHittable {
                map.tap()
                let close = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Zurück ·'")).firstMatch
                XCTAssertTrue(close.waitForExistence(timeout: 5))
                XCTAssertEqual(close.label, "Zurück · " + firstStop, code)
                close.tap()
            } else { XCTFail("Karte fehlt " + code) }
            back.tap()
        }
    }
}
