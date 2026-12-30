import XCTest

/// Läuft die App ab und legt nummerierte Screenshots ab, damit dieselben Seiten vor und nach
/// Design-Änderungen verglichen werden können. Mit `TEST_RUNNER_ALBUM_SHOT_DIR=<Ordner>` landen
/// die PNGs zusätzlich als `<name>.png` in diesem Ordner.
/// Datum und Uhrzeit sind fest, damit zwei Läufe dieselben Seiten zeigen.
final class ScreenKatalogUITests: XCTestCase {
    private var app = XCUIApplication()

    private enum Variant {
        case normal, dunkel, ax3
        var suffix: String {
            switch self {
            case .normal: ""
            case .dunkel: "-dunkel"
            case .ax3: "-ax3"
            }
        }
    }

    private enum Fixture {
        /// Die drei Beispielreisen über einer leeren Übersicht (immer hell).
        case beispiele
        case erinnerungen, unterwegs, eingang, einig, leereReise, leereUebersicht
    }

    private var variant = Variant.normal

    override func setUp() {
        continueAfterFailure = false
    }

    override func tearDown() {
        XCUIDevice.shared.appearance = .light
        XCUIDevice.shared.orientation = .portrait
        app.terminate()
    }

    // MARK: Start und Helfer

    private func launch(_ fixture: Fixture, _ variant: Variant = .normal, web: Bool = false, time: String? = nil) {
        self.variant = variant
        XCUIDevice.shared.appearance = variant == .dunkel ? .dark : .light
        app = XCUIApplication()
        var env = [
            "ALBUM_TEST_STORE": "katalog-" + UUID().uuidString, "ALBUM_MY_NAME": "Luke",
            "ALBUM_TODAY": "2026-10-01", "ALBUM_TAGESLICHT_TIME": "13:00"
        ]
        var args = ["-AppleLanguages", "(de)", "-AppleLocale", "de_DE"]
        switch fixture {
        case .beispiele:
            env["ALBUM_LIBRARY_QA"] = "1"
            env["ALBUM_EMPTY_TEST_STORE"] = "1"
            args.append("-AlbumBeispielreisen")
        case .erinnerungen:
            env["ALBUM_DEMO_MEMORIES"] = "1"
            env["ALBUM_DEMO_TITLE"] = "Prag"
            env["ALBUM_TODAY"] = "2026-10-10"
        case .unterwegs:
            env["ALBUM_DEMO_TRAVEL"] = "1"
            env["ALBUM_TODAY"] = "2026-10-04"
            env["ALBUM_TAGESLICHT_TIME"] = "10:00"
        case .eingang:
            env["ALBUM_DEMO_INBOX"] = "1"
        case .einig:
            env["ALBUM_DEMO_INBOX"] = "1"
            env["ALBUM_DEMO_AGREE"] = "1"
        case .leereReise:
            env["ALBUM_EMPTY_TEST_STORE"] = "1"
            env["ALBUM_LINK_PREVIEW_TITLE"] = "Café Savoy"
            env["ALBUM_LINK_PREVIEW_DESCRIPTION"] = "Frühstück im Café Savoy in Prag"
        case .leereUebersicht:
            env["ALBUM_LIBRARY_QA"] = "1"
            env["ALBUM_DELETION_PREVIEW"] = "1"
            env["ALBUM_EMPTY_TEST_STORE"] = "1"
        }
        if let time { env["ALBUM_TAGESLICHT_TIME"] = time }
        if web { env["ALBUM_DEMO_WEB_URL"] = "https://album.example" }
        if variant == .dunkel { args += ["-tageslicht.appearance", "dark"] }
        if variant == .ax3 {
            args += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXL"]
        }
        app.launchEnvironment = env
        app.launchArguments = args
        app.launch()
    }

    private func button(_ id: String) -> XCUIElementQuery {
        app.buttons.matching(NSPredicate(format: "identifier == %@ OR label == %@", id, id))
    }

    private func buttonStarting(_ label: String) -> XCUIElementQuery {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", label))
    }

    /// Erstes bedienbares Element; hinter Vollbildern liegende Treffer zählen nicht.
    private func hittable(_ query: XCUIElementQuery, timeout: TimeInterval = 20) -> XCUIElement? {
        let end = Date().addingTimeInterval(timeout)
        repeat {
            if query.firstMatch.waitForExistence(timeout: 1),
               let match = query.allElementsBoundByIndex.first(where: { $0.exists && $0.isHittable }) {
                return match
            }
        } while Date() < end
        return nil
    }

    private func tap(_ query: XCUIElementQuery, _ what: String, file: StaticString = #filePath, line: UInt = #line) {
        guard let element = hittable(query) else {
            shot("fehler-" + what)
            return XCTFail("Fehlt: \(what)\n\(app.debugDescription)", file: file, line: line)
        }
        element.tap()
    }

    private func tap(_ id: String, file: StaticString = #filePath, line: UInt = #line) {
        tap(button(id), id, file: file, line: line)
    }

    /// Bei großer Schrift liegt ein Ziel oft unter dem Rand.
    private func scrollTap(_ query: XCUIElementQuery, _ what: String) {
        // Im Raster entstehen Karten erst beim Hinscrollen.
        for _ in 0..<8 where !query.firstMatch.waitForExistence(timeout: 2) { app.swipeUp() }
        XCTAssertTrue(query.firstMatch.waitForExistence(timeout: 20), "Fehlt: \(what)")
        for _ in 0..<8 where hittable(query, timeout: 1) == nil { app.swipeUp() }
        tap(query, what)
    }

    private func expect(_ element: XCUIElement, _ what: String, file: StaticString = #filePath, line: UInt = #line) {
        if !element.waitForExistence(timeout: 20) {
            shot("fehler-" + what)
            XCTFail("Fehlt: \(what)\n\(app.debugDescription)", file: file, line: line)
        }
    }

    /// Wartet, bis zwei Aufnahmen nacheinander gleich sind (Bewegungen und Bilder fertig), höchstens 8 s.
    private func settledScreenshot() -> XCUIScreenshot {
        var last = XCUIScreen.main.screenshot()
        let end = Date().addingTimeInterval(8)
        var same = 0
        while Date() < end && same < 2 {
            _ = XCTWaiter.wait(for: [XCTestExpectation(description: "Bild ruht")], timeout: 0.6)
            let next = XCUIScreen.main.screenshot()
            same = next.pngRepresentation == last.pngRepresentation ? same + 1 : 0
            last = next
        }
        return last
    }

    private func shot(_ name: String) {
        let full = name + variant.suffix
        let screenshot = settledScreenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = full
        attachment.lifetime = .keepAlways
        add(attachment)
        guard let dir = ProcessInfo.processInfo.environment["ALBUM_SHOT_DIR"], !dir.isEmpty else { return }
        let url = URL(fileURLWithPath: dir, isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
            try screenshot.pngRepresentation.write(to: url.appendingPathComponent(full + ".png"))
        } catch { XCTFail("Screenshot nicht gespeichert: \(error)") }
    }

    // MARK: Wege

    private func openPrague() {
        let prague = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'library-trip-' AND label BEGINSWITH 'Prag'"))
        scrollTap(prague, "Reise Prag")
        expect(app.buttons["native-tab-plan"].firstMatch, "Dock")
    }

    private func openTab(_ tab: String) {
        tap("native-tab-" + tab)
    }

    private func openPragueTab(_ tab: String, _ variant: Variant = .normal) {
        launch(.beispiele, variant)
        openPrague()
        openTab(tab)
    }

    private func openMap(_ variant: Variant = .normal) {
        openPragueTab("day", variant)
        tap("studio-day-map")
        expect(app.descendants(matching: .any)["map-search"].firstMatch, "Karte")
    }

    /// Zeile eines Halts im Blatt über der Karte.
    private func mapRow(_ title: String) -> XCUIElementQuery {
        app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'place-row-' AND label CONTAINS %@", title))
    }

    // MARK: Start, Übersicht, Reise

    func test01_ErsterStart() {
        launch(.leereUebersicht)
        expect(app.buttons["library-create-trip-empty"], "Leere Übersicht")
        shot("01-erster-start")
    }

    func test02_Reisen() {
        launch(.beispiele)
        expect(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'library-trip-'")).firstMatch, "Übersicht")
        shot("02-reisen")
    }

    private func schnellmenue(_ variant: Variant) {
        launch(.unterwegs, variant)
        expect(app.buttons["native-tab-plan"], "Dock")
        openTab("plan")
        tap("native-fab")
        expect(app.buttons["native-fan-idea"], "Schnellmenü")
        shot("07-schnellmenue")
    }

    func test07_Schnellmenue() { schnellmenue(.normal) }
    func test07_SchnellmenueDunkel() { schnellmenue(.dunkel) }

    /// Kurz nach Sonnenuntergang: Zeitkarte und Seite müssen denselben Ton haben.
    func test08_ReiseInDerDaemmerung() {
        launch(.unterwegs, time: "18:40")
        expect(app.buttons["native-tab-plan"], "Dock")
        openTab("plan")
        tap("trip-time-preview")
        expect(app.descendants(matching: .any)["tageslicht-arc"].firstMatch, "Zeitkarte")
        shot("08-reise-daemmerung")
    }

    private func ideenFertig(_ variant: Variant) {
        launch(.eingang, variant)
        expect(app.buttons["native-tab-ideas"], "Dock")
        openTab("ideas")
        let cards = app.otherElements.matching(NSPredicate(format: "identifier BEGINSWITH 'native-idea-'"))
        let buttons = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'native-idea-'"))
        for _ in 0..<6 {
            if let card = hittable(buttons, timeout: 4) ?? hittable(cards, timeout: 1) { card.swipeRight() } else { break }
        }
        shot("23-ideen-fertig")
    }

    func test23_IdeenFertig() { ideenFertig(.normal) }
    func test23_IdeenFertigDunkel() { ideenFertig(.dunkel) }

    private func nachDerReise(_ variant: Variant) {
        launch(.erinnerungen, variant)
        expect(app.buttons["native-tab-plan"], "Dock")
        openTab("plan")
        expect(app.buttons["after-trip-recap"].firstMatch, "Nach der Reise")
        shot("36-nach-der-reise")
        tap("after-trip-recap")
        expect(app.buttons["recap-close"], "Rückblick")
        shot("40-rueckblick")
    }

    func test36_NachDerReise() { nachDerReise(.normal) }
    func test36_NachDerReiseDunkel() { nachDerReise(.dunkel) }

    private func reisePrag(_ variant: Variant) {
        if variant == .dunkel {
            // Beispielreisen sind immer hell, dunkel deshalb mit der Unterwegs-Reise.
            launch(.unterwegs, .dunkel)
            expect(app.buttons["native-tab-plan"], "Dock")
            openTab("plan")
        } else {
            launch(.beispiele, variant)
            openPrague()
        }
        shot("03-reise-prag")
    }

    func test03_ReisePrag() { reisePrag(.normal) }
    func test03_ReisePragDunkel() { reisePrag(.dunkel) }
    func test03_ReisePragAX3() { reisePrag(.ax3) }

    func test05_ReiseBearbeiten() {
        launch(.beispiele)
        openPrague()
        tap("trip-more-menu")
        tap("trip-edit")
        expect(app.buttons["trip-create-cancel"], "Reise bearbeiten")
        shot("05-reise-bearbeiten")
    }

    func test11_Ausgaben() {
        launch(.beispiele)
        openPrague()
        tap("native-fab")
        tap("native-fan-exp")
        expect(app.textFields["expense-title"], "Neue Ausgabe")
        tap("Abbrechen")
        expect(app.buttons["Ausgaben schließen"], "Ausgabenliste")
        shot("11-ausgaben")
    }

    func test14_HinweisBeispielreise() {
        launch(.beispiele)
        openPrague()
        tap("Reisegruppe und Einladungen")
        expect(app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Beispiel'")).firstMatch, "Hinweis")
        shot("14-hinweis-beispielreise")
    }

    // MARK: Ideen

    private func ideen(_ variant: Variant) {
        if variant == .dunkel {
            launch(.eingang, .dunkel)
            expect(app.buttons["native-tab-ideas"], "Dock")
            openTab("ideas")
        } else {
            openPragueTab("ideas", variant)
        }
        expect(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'native-idea-'")).firstMatch, "Ideenstapel")
        shot("15-ideen")
    }

    func test15_Ideen() { ideen(.normal) }
    func test15_IdeenDunkel() { ideen(.dunkel) }
    func test15_IdeenAX3() { ideen(.ax3) }

    func test16_IdeenListeUndEinplanen() {
        openPragueTab("ideas")
        tap("native-ideas-list")
        expect(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Mehr für'")).firstMatch, "Ideenliste")
        shot("16-ideen-liste")
        tap(buttonStarting("Mehr für"), "Kartenmenü")
        tap("Auf Tag legen")
        expect(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'native-day-2'")).firstMatch, "Tagesauswahl")
        shot("21-idee-einplanen")
    }

    // MARK: Tag und Karte

    private func tagesplan(_ variant: Variant) {
        if variant == .dunkel {
            launch(.unterwegs, .dunkel)
            expect(app.buttons["native-tab-day"], "Dock")
            openTab("day")
        } else {
            openPragueTab("day", variant)
        }
        expect(app.buttons["studio-day-map"].firstMatch, "Tagesplan")
        shot("26-tagesplan")
    }

    func test26_Tagesplan() {
        tagesplan(.normal)
        // Zweite Aufnahme, um eine laufende Bewegung oben am Bildschirm auszuschließen.
        _ = XCTWaiter.wait(for: [XCTestExpectation(description: "Abstand")], timeout: 2)
        shot("26-tagesplan-zweite-aufnahme")
        app.swipeUp()
        shot("32-tagesplan-unten")
    }

    func test26_TagesplanDunkel() { tagesplan(.dunkel) }
    func test26_TagesplanAX3() { tagesplan(.ax3) }

    func test27_Karte() {
        openMap()
        // Apple verlangt, dass Logo und Rechtslink sichtbar sind, also über dem Blatt.
        let legal = app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Rechtl. Informationen'")).firstMatch
        expect(legal, "Rechtslink der Karte")
        XCTAssertLessThanOrEqual(legal.frame.maxY, app.buttons["Liste ausklappen"].firstMatch.frame.minY + 1, "Rechtslink liegt unter dem Blatt")
        shot("27-karte")
        tap("Liste ausklappen")
        expect(app.buttons["Liste einklappen"], "Volle Ortsliste")
        shot("28-karte-liste")
    }

    /// In sehr großer Schrift darf der feste Knopf unten der Liste nicht den Platz nehmen.
    func test28_KartenlisteAX3() {
        openMap(.ax3)
        shot("27-karte")
        tap("Liste ausklappen")
        let button = app.buttons["map-show-map"]
        expect(button, "Karte wieder anzeigen")
        shot("28-karte-liste")
        XCTAssertLessThan(button.frame.height, 110)
    }

    func test29_Ort() {
        openMap()
        // St. Nikolaus ist noch offen: so zeigt die Aufnahme „Besucht“ und „Route“.
        tap(mapRow("St. Nikolaus"), "Halt St. Nikolaus")
        expect(app.buttons["place-detail-plan"].firstMatch, "Ortsdetails")
        shot("29-ort")
        if app.buttons["Besucht-Spur"].firstMatch.exists {
            tap("Besucht-Spur")
            expect(app.buttons["besucht-rueckgaengig"], "Besucht")
            shot("29-ort-besucht")
        }
        let editQuery = app.buttons.matching(NSPredicate(format: "label IN %@", ["Bearbeiten", "Ort bearbeiten"]))
        if !editQuery.firstMatch.exists || hittable(editQuery, timeout: 1) == nil {
            for _ in 0..<6 where hittable(editQuery, timeout: 1) == nil { app.swipeUp() }
        }
        guard let editButton = hittable(editQuery, timeout: 10) else {
            shot("fehler-Ort bearbeiten")
            return XCTFail("Fehlt: Ort bearbeiten\n\(app.debugDescription)")
        }
        // Nicht unter der festen unteren Aktionsleiste tippen.
        let bottomObstruction = [app.buttons["Besucht-Spur"].firstMatch, app.buttons["besucht-rueckgaengig"].firstMatch]
            .filter { $0.exists && $0.isHittable }
            .map { $0.frame.minY }
            .min()
        if let limit = bottomObstruction, editButton.frame.maxY > limit - 8 {
            app.swipeUp()
        }
        tap(editQuery, "Ort bearbeiten")
        expect(app.textFields["PlaceEditor-Title"], "Ort bearbeiten")
        shot("31-ort-bearbeiten")
    }

    // MARK: Album und Gruppe

    private func album(_ variant: Variant) {
        if variant == .dunkel {
            launch(.erinnerungen, .dunkel)
            expect(app.buttons["native-tab-album"], "Dock")
            openTab("album")
        } else {
            openPragueTab("album", variant)
        }
        expect(app.descendants(matching: .any)["Reiseerinnerungen"].firstMatch, "Album")
        shot("34-album")
    }

    func test34_Album() { album(.normal) }
    func test34_AlbumDunkel() { album(.dunkel) }
    func test34_AlbumAX3() { album(.ax3) }

    func test37_AlbumMitFotos() {
        launch(.erinnerungen)
        openTab("album")
        expect(app.staticTexts["Sonntag, 4. Oktober"], "Album mit Fotos")
        shot("37-album-mit-fotos")
        scrollTap(buttonStarting("Foto von Letná"), "Foto")
        expect(app.buttons["Foto schließen"], "Fotobetrachter")
        shot("38-foto")
    }

    func test42_Gruppe() {
        launch(.erinnerungen)
        tap("Reisegruppe und Einladungen")
        expect(app.buttons["Schließen"].firstMatch, "Reisegruppe")
        shot("42-gruppe")
    }

    /// Melden und Datenschutz müssen für die Prüfung im App Store in der App erreichbar sein.
    func test43_GeteilteDaten() {
        launch(.erinnerungen, web: true)
        tap("Reisegruppe und Einladungen")
        scrollTap(button("sharing-more"), "Mehr zu geteilten Daten")
        expect(app.descendants(matching: .any)["sharing-report"].firstMatch, "Melden")
        expect(app.descendants(matching: .any)["sharing-privacy"].firstMatch, "Datenschutz")
        shot("43-geteilte-daten")
    }

    func test44_PersonEntfernen() {
        launch(.einig)
        tap("Reisegruppe und Einladungen")
        expect(app.buttons["Mia: Entfernen"], "Mitglieder")
        expect(app.buttons["Person ohne Namen: Entfernen"], "Mitglied ohne Namen")
        expect(app.buttons["Tom: Zulassen"], "Gesperrte Person")
        shot("44-mitglieder")
        tap("Mia: Entfernen")
        expect(app.buttons["Entfernen und sperren"], "Rückfrage")
        shot("44-person-entfernen")
    }

    // MARK: Entdecken, Überraschung, fertige Reisen

    private func entdecken(_ variant: Variant) {
        launch(.eingang, variant)
        expect(app.buttons["native-tab-ideas"], "Dock")
        openTab("ideas")
        tap("native-ideas-list")
        scrollTap(button("native-discover"), "Orte vorschlagen")
        expect(app.buttons["trend-theme-all"], "Angesagte Orte")
        shot("60-entdecken")
        tap("discovery-mode-trips")
        let trip = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'trend-trip-'"))
        expect(trip.firstMatch, "Fertige Reisen")
        shot("61-fertige-reisen")
        scrollTap(trip, "Fertige Reise")
        expect(app.buttons["trend-adopt-plan"], "Fertige Reise im Detail")
        shot("62-fertige-reise")
    }

    func test60_Entdecken() { entdecken(.normal) }
    func test60_EntdeckenDunkel() { entdecken(.dunkel) }
    func test60_EntdeckenAX3() { entdecken(.ax3) }

    private func ueberraschung(_ variant: Variant) {
        launch(.leereUebersicht, variant)
        scrollTap(button("library-surprise"), "Überraschung")
        let mood = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'surprise-mood-'"))
        tap(mood, "Stimmung")
        shot("63-ueberraschung-stimmung")
        tap("surprise-show")
        let card = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'surprise-card-'")).firstMatch
        expect(card, "Stadtkarte")
        shot("64-ueberraschung-karte")
        card.swipeRight()
        expect(app.buttons["surprise-go"], "Los nach")
        shot("65-ueberraschung-ja")
    }

    func test63_Ueberraschung() { ueberraschung(.normal) }
    func test63_UeberraschungAX3() { ueberraschung(.ax3) }

    func test66_IdeenFuerSpaeter() {
        launch(.eingang)
        expect(app.buttons["native-tab-ideas"], "Dock")
        openTab("ideas")
        let card = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'native-idea-'"))
        for _ in 0..<3 {
            guard let front = hittable(card) else { return XCTFail("Ideenkarte fehlt") }
            let id = front.identifier
            front.swipeUp()
            _ = app.buttons[id].waitForNonExistence(timeout: 5)
        }
        expect(app.staticTexts["Für später"], "Für später")
        shot("66-ideen-fuer-spaeter")
    }

    // MARK: Seltenere Seiten

    func test17_IdeenEinig() {
        launch(.einig)
        expect(app.buttons["native-tab-ideas"], "Dock")
        openTab("ideas")
        tap("Dafür stimmen")
        let match = app.buttons["native-match-close"].firstMatch
        expect(match, "Ihr seid euch einig")
        shot("17-ideen-einig")
    }

    func test18_IdeeLoeschen() {
        openPragueTab("ideas")
        tap("native-ideas-list")
        tap(buttonStarting("Mehr für"), "Kartenmenü")
        tap("Löschen")
        expect(app.buttons["Behalten"].firstMatch, "Löschen bestätigen")
        shot("18-idee-loeschen")
    }

    func test41_RueckblickVerbindungenUndVideo() {
        launch(.erinnerungen)
        openTab("album")
        tap("recap-open")
        expect(app.buttons["recap-close"], "Rückblick")
        tap("recap-pause")
        shot("41-rueckblick-titel")
        let right = app.coordinate(withNormalizedOffset: .init(dx: 0.85, dy: 0.4))
        for _ in 0..<3 { right.tap() }
        shot("41-rueckblick-verbindungen")
        right.tap()
        tap("recap-video")
        expect(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'recap-video-'")).firstMatch, "Video")
        shot("41-rueckblick-video")
    }

    func test56_UnterlagenUndReisehilfe() {
        launch(.unterwegs)
        tap("native-fab")
        tap("native-fan-doc")
        expect(app.buttons["documents-add-pdf"].firstMatch, "Unterlagen")
        shot("56-unterlagen")
        tap("Schließen")
        tap("native-fab")
        tap("native-fan-ai")
        expect(app.descendants(matching: .any)["assistant-input"].firstMatch, "Reisehilfe")
        shot("57-reisehilfe")
    }

    func test58_Sammlung() {
        launch(.leereReise)
        expect(app.buttons["native-tab-ideas"], "Dock")
        openTab("ideas")
        tap("native-ideas-collection")
        shot("58-sammlung-leer")
        tap("collection-first")
        let link = app.textFields["Collection-URL"]
        expect(link, "Neuer Beitrag")
        link.tap()
        link.typeText("https://www.tiktok.com/@creator/video/123")
        shot("58-sammlung-neu")
        tap("Collection-Save")
        tap(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'Collection-Post-'")), "Beitrag")
        expect(app.buttons["Collection-Heart"], "Beitrag offen")
        shot("58-sammlung-beitrag")
        tap("Orte erkennen")
        shot("59-orte-erkennen")
    }

    func test67_ProfilUndKonto() {
        launch(.leereUebersicht, web: true)
        tap("library-profile")
        expect(app.buttons["library-delete-account"], "Profil")
        expect(app.descendants(matching: .any)["library-help"].firstMatch, "Hilfe und Kontakt")
        expect(app.descendants(matching: .any)["library-privacy"].firstMatch, "Datenschutz")
        shot("67-profil")
        tap("library-delete-account")
        expect(app.buttons["account-deletion-review"], "Konto löschen")
        shot("68-konto-loeschen")
    }

    /// Die App bleibt im Hochformat, auch wenn das iPhone quer gehalten wird.
    func test69_BleibtImHochformat() {
        launch(.unterwegs)
        expect(app.buttons["native-tab-plan"], "Dock")
        addTeardownBlock { XCUIDevice.shared.orientation = .portrait }
        for orientation in [UIDeviceOrientation.landscapeLeft, .landscapeRight] {
            XCUIDevice.shared.orientation = orientation
            sleep(2)
            let frame = app.windows.firstMatch.frame
            XCTAssertLessThan(frame.width, frame.height)
            XCTAssertTrue(app.buttons["native-tab-plan"].isHittable)
        }
    }

    // MARK: Neu, leer, unterwegs

    func test45_NeueReise() {
        launch(.leereUebersicht)
        tap("library-create-trip-empty")
        expect(app.textFields["trip-create-destination"], "Neue Reise")
        shot("45-neue-reise")
    }

    func test51_KarteLeer() {
        launch(.leereReise)
        expect(app.buttons["native-tab-album"], "Dock")
        openTab("album")
        tap("Karte öffnen")
        expect(app.descendants(matching: .any)["map-search"].firstMatch, "Karte")
        shot("51-karte-leer")
    }

    func test53_IdeeEingeworfen() {
        launch(.leereReise)
        tap("Idee hinzufügen")
        let title = app.textFields["PlaceEditor-Title"]
        expect(title, "Neue Idee")
        title.tap()
        title.typeText("Café Savoy")
        tap("PlaceEditor-Save")
        tap("Nach oben einwerfen")
        expect(app.staticTexts["Liegt bei Ideen"], "Eingeworfen")
        shot("53-idee-eingeworfen")
        expect(app.buttons["trip-add-idea"], "Reise nach dem Einwurf")
        XCTAssertTrue(app.staticTexts["Idee hinzugefügt"].waitForNonExistence(timeout: 20), "Meldung bleibt stehen")
        shot("53-nach-dem-einwurf")
    }

    func test55_UnterwegsAnreise() {
        launch(.unterwegs)
        expect(app.buttons["native-tab-plan"], "Dock")
        openTab("plan")
        shot("55-unterwegs-anreise")
    }

    // MARK: Abläufe

    private func waitUntil(_ what: String, _ condition: () -> Bool) {
        let end = Date().addingTimeInterval(15)
        while Date() < end {
            if condition() { return }
            Thread.sleep(forTimeInterval: 0.1)
        }
        shot("fehler-" + what)
        XCTFail("Nicht erreicht: \(what)\n\(app.debugDescription)")
    }

    /// Ein Fotobetrachter: blättern, doppelt tippen zoomt (dann blättert Ziehen nicht), herunterziehen schließt.
    func testAblauf_FotosBlaetternZoomenSchliessen() {
        launch(.erinnerungen)
        openTab("album")
        scrollTap(buttonStarting("Foto von Letná"), "Foto")
        let first = app.buttons["Foto 1 wählen"], second = app.buttons["Foto 2 wählen"]
        expect(first, "Vorschaustreifen")
        waitUntil("Erstes Foto") { first.isSelected }
        let middle = app.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.45))
        middle.press(forDuration: 0.05, thenDragTo: middle.withOffset(.init(dx: -180, dy: 0)))
        waitUntil("Zweites Foto") { second.isSelected }
        shot("ablauf-foto-2")
        middle.doubleTap()
        waitUntil("Vergrößert") { !second.isHittable }
        middle.press(forDuration: 0.05, thenDragTo: middle.withOffset(.init(dx: 120, dy: 0)))
        shot("ablauf-foto-2-zoom")
        XCTAssertFalse(first.exists && first.isSelected, "Im vergrößerten Foto verschiebt Ziehen nur den Ausschnitt")
        middle.doubleTap()
        waitUntil("Wieder ganz") { second.isHittable }
        XCTAssertTrue(second.isSelected, "Das Ziehen hat nicht weitergeblättert")
        middle.press(forDuration: 0.05, thenDragTo: middle.withOffset(.init(dx: 0, dy: 240)))
        waitUntil("Geschlossen") { !app.buttons["Foto schließen"].exists }
    }

    func testAblauf_RueckblickTeilenUndHerunterziehen() {
        launch(.erinnerungen)
        openTab("album")
        tap("recap-open")
        // Ohne Bedienhilfen blättert ein Tippen rechts weiter.
        expect(app.buttons["recap-close"], "Rückblick")
        for _ in 0..<4 { app.coordinate(withNormalizedOffset: .init(dx: 0.85, dy: 0.4)).tap() }
        expect(app.buttons["recap-share"], "Rückblick teilen")
        shot("ablauf-rueckblick-letzte-seite")
        tap("recap-share")
        waitUntil("Teilen-Blatt") { app.otherElements["ActivityListView"].exists || app.sheets.firstMatch.exists || app.collectionViews.cells.count > 2 }
        shot("ablauf-rueckblick-teilen")
        app.terminate()

        launch(.erinnerungen)
        openTab("album")
        tap("recap-open")
        expect(app.buttons["recap-close"], "Rückblick")
        let top = app.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.3))
        top.press(forDuration: 0.05, thenDragTo: top.withOffset(.init(dx: 0, dy: 260)))
        waitUntil("Rückblick geschlossen") { !app.buttons["recap-close"].exists }
    }

    func testAblauf_BeispielFuehrtZurEigenenReise() {
        launch(.beispiele)
        openPrague()
        tap("Reisegruppe und Einladungen")
        tap("example-create-trip")
        expect(app.buttons["trip-create-cancel"], "Neue Reise")
        shot("ablauf-beispiel-neue-reise")
        tap("trip-create-cancel")
        expect(app.staticTexts["Noch keine Reise"], "Eigene leere Übersicht")
    }

    func testAblauf_ZweitesTippenScrolltNachOben() {
        // Große Schrift: erst dann ist die kurze Liste länger als der Bildschirm.
        launch(.eingang, .ax3)
        openTab("ideas")
        tap("native-ideas-list")
        let title = app.staticTexts["Ideen"].firstMatch
        expect(title, "Ideenliste")
        let start = title.frame.minY
        app.swipeUp()
        waitUntil("Liste gescrollt") { !title.exists || title.frame.minY < start - 20 }
        openTab("ideas")
        waitUntil("Wieder oben") { title.exists && abs(title.frame.minY - start) < 2 }
        XCTAssertTrue(app.buttons["native-ideas-list"].isSelected, "Der Bereich bleibt derselbe")
    }
}
