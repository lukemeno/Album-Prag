import MapKit
import SwiftUI

struct Karteninhalt: Equatable {
    var fenster: [Fenster] = []
    /// Tagesroute in Reihenfolge; die ersten `gegangen` Strecken sind schon vorbei.
    var route: [Koordinate] = []
    var gegangen = 0
    var dunkel = false
    /// Eigene Position zeigen, nur nach ausdrücklichem Wunsch.
    var standort = false
}

/// Verbindung zwischen Karte und Oberfläche: wo ein Fenster steht, wohin die Kamera soll, was getippt wurde.
@MainActor @Observable final class Kartensteuerung {
    enum Aufziehen { case bewegt(CGFloat), ende(skala: CGFloat, tempo: CGFloat) }

    @ObservationIgnored fileprivate(set) weak var ansicht: Kartenansicht?
    @ObservationIgnored var aufTippen: (String) -> Void = { _ in }
    @ObservationIgnored var aufGruppe: ([String]) -> Void = { _ in }
    /// Zwei Finger ziehen über einem Fenster auf: hinein ins Bild.
    @ObservationIgnored var aufAufziehen: (String, Aufziehen) -> Void = { _, _ in }
    /// So weit herausgezoomt, dass die Reise nur noch ein Punkt ist: weiter zur Welt.
    @ObservationIgnored var aufWeite: () -> Void = {}
    @ObservationIgnored fileprivate var wartend: (() -> Void)?
    /// Die Karte konnte keine Kacheln laden. Fenster und Route stimmen trotzdem.
    fileprivate(set) var ohneStrassen = false
    /// Das Fenster, das gerade als Bild über der Karte liegt.
    var verborgen: String? { didSet { if verborgen != oldValue { ansicht?.aktualisiereVerborgen() } } }

    func rahme(_ orte: [Koordinate], rand: UIEdgeInsets, animiert: Bool, dauer: TimeInterval = 0.9) {
        guard !orte.isEmpty else { return }
        fuehreAus { $0.rahme(orte, rand: rand, dauer: animiert ? dauer : 0) }
    }

    func schaue(auf ort: Koordinate, abstand: CLLocationDistance, animiert: Bool, dauer: TimeInterval = 0.9, versatz: CGPoint = .zero) {
        fuehreAus { $0.schaue(auf: ort, abstand: abstand, dauer: animiert ? dauer : 0, versatz: versatz) }
    }

    /// Mitte und Größe eines Fensters in Bildschirmpunkten der Karte.
    func rahmen(von id: String) -> CGRect? { ansicht?.rahmen(von: id) }
    func punkt(_ ort: Koordinate) -> CGPoint? { ansicht?.punkt(ort) }

    private func fuehreAus(_ befehl: @escaping (Kartenansicht) -> Void) {
        guard let ansicht, ansicht.bounds.width > 1 else {
            wartend = { [weak self] in self?.ansicht.map(befehl) }
            return
        }
        befehl(ansicht)
    }

    fileprivate func verbinde(_ ansicht: Kartenansicht) { self.ansicht = ansicht }
    fileprivate func bereit() { let befehl = wartend; wartend = nil; befehl?() }
    fileprivate func strassenFehlen(_ fehlen: Bool) { if ohneStrassen != fehlen { ohneStrassen = fehlen } }
}

struct Kartenbuehne: UIViewRepresentable {
    var inhalt: Karteninhalt
    var steuerung: Kartensteuerung

    func makeUIView(context: Context) -> Kartenansicht {
        let ansicht = Kartenansicht(steuerung: steuerung)
        steuerung.verbinde(ansicht)
        ansicht.setze(inhalt)
        return ansicht
    }
    func updateUIView(_ ansicht: Kartenansicht, context: Context) { ansicht.setze(inhalt) }
}

final class Kartenansicht: UIView, MKMapViewDelegate, UIGestureRecognizerDelegate {
    let karte = MKMapView()
    private unowned let steuerung: Kartensteuerung
    private var inhalt = Karteninhalt()
    private var marken: [String: Fenstermarke] = [:]
    private var gruppen: [String: [String]] = [:]
    private var linien: [MKPolyline] = []
    private let entsaettigung = Farbebene(.entsaettigung)
    private let waerme = Farbebene(.waerme)
    private var letzterMassstab: Double = 0
    private var geordnet = false
    private lazy var aufziehen = UIPinchGestureRecognizer(target: self, action: #selector(aufgezogen))
    private var aufgezogenes: String?
    private var gerahmteWeite: CLLocationDistance = 0

    init(steuerung: Kartensteuerung) {
        self.steuerung = steuerung
        super.init(frame: .zero)
        let stil = MKStandardMapConfiguration(elevationStyle: .flat, emphasisStyle: .muted)
        stil.pointOfInterestFilter = .excludingAll
        stil.showsTraffic = false
        karte.preferredConfiguration = stil
        karte.isRotateEnabled = false
        karte.isPitchEnabled = false
        karte.showsCompass = false
        karte.showsScale = false
        karte.delegate = self
        karte.register(Fensterplakette.self, forAnnotationViewWithReuseIdentifier: "fenster")
        // Zwei Ebenen über den Kacheln machen aus Apples Farben Kalk, Salbei und Blau. Fenster liegen darüber.
        karte.addOverlay(entsaettigung.flaeche, level: .aboveLabels)
        karte.addOverlay(waerme.flaeche, level: .aboveLabels)
        karte.accessibilityIdentifier = "trip-map"
        addSubview(karte)
        aufziehen.delegate = self
        karte.addGestureRecognizer(aufziehen)
        registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) { (selbst: Kartenansicht, _) in selbst.ordne(sofort: true) }
    }
    required init?(coder: NSCoder) { nil }

    override func layoutSubviews() {
        super.layoutSubviews()
        let neu = karte.frame.size != bounds.size
        karte.frame = bounds
        guard neu, bounds.width > 1 else { return }
        steuerung.bereit()
        ordne(sofort: true)
    }

    // MARK: Inhalt

    func setze(_ neu: Karteninhalt) {
        guard neu != inhalt || !geordnet else { return }
        let alt = inhalt
        inhalt = neu
        if neu.dunkel != alt.dunkel || !geordnet { karte.overrideUserInterfaceStyle = neu.dunkel ? .dark : .unspecified }
        if neu.standort != alt.standort { karte.showsUserLocation = neu.standort }
        let ids = Set(neu.fenster.map(\.id))
        let weg = marken.filter { !ids.contains($0.key) }
        if !weg.isEmpty { karte.removeAnnotations(Array(weg.values)); weg.keys.forEach { marken[$0] = nil } }
        for fenster in neu.fenster {
            if let marke = marken[fenster.id] {
                if marke.fenster.ort != fenster.ort { marke.coordinate = fenster.ort.cl }
                marke.fenster = fenster
            } else {
                let marke = Fenstermarke(fenster)
                marken[fenster.id] = marke
                karte.addAnnotation(marke)
            }
        }
        if neu.route != alt.route || neu.gegangen != alt.gegangen { zeichneRoute() }
        geordnet = true
        ordne(sofort: false)
    }

    private func zeichneRoute() {
        karte.removeOverlays(linien)
        linien = []
        let punkte = inhalt.route.map(\.cl)
        guard punkte.count > 1 else { return }
        let grenze = min(max(0, inhalt.gegangen), punkte.count - 1)
        func linie(_ teil: ArraySlice<CLLocationCoordinate2D>, _ art: String) {
            guard teil.count > 1 else { return }
            let linie = MKPolyline(coordinates: Array(teil), count: teil.count)
            linie.title = art
            linien.append(linie)
            karte.addOverlay(linie, level: .aboveLabels)
        }
        linie(punkte[0...], "unterlage")
        linie(punkte[...grenze], "gegangen")
        linie(punkte[grenze...], "kommend")
    }

    func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
        if overlay === entsaettigung.flaeche { return entsaettigung.zeichner }
        if overlay === waerme.flaeche { return waerme.zeichner }
        guard let linie = overlay as? MKPolyline else { return MKOverlayRenderer(overlay: overlay) }
        let stift = MKPolylineRenderer(polyline: linie)
        stift.lineCap = .round
        stift.lineJoin = .round
        switch linie.title {
        case "unterlage":
            stift.strokeColor = Weit.Farbe.uiDynamisch(0xFFFDFA, 0x15171A).withAlphaComponent(0.92)
            stift.lineWidth = 6
        case "gegangen":
            stift.strokeColor = Weit.Farbe.uiDynamisch(0x3B3632, 0xE9E5DE)
            stift.lineWidth = 2.2
            stift.lineDashPattern = [0.1, 6]
        default:
            stift.strokeColor = Weit.Farbe.uiDynamisch(0x2B2725, 0xF4F1EB)
            stift.lineWidth = 2
        }
        return stift
    }

    func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
        guard let marke = annotation as? Fenstermarke else { return nil }
        let ansicht = mapView.dequeueReusableAnnotationView(withIdentifier: "fenster", for: annotation) as! Fensterplakette
        ansicht.annotation = marke
        richte(ansicht, marke)
        return ansicht
    }

    func mapView(_ mapView: MKMapView, didAdd views: [MKAnnotationView]) { ordne(sofort: true) }
    func mapView(_ mapView: MKMapView, didSelect annotation: MKAnnotation) { mapView.deselectAnnotation(annotation, animated: false) }
    func mapViewDidFailLoadingMap(_ mapView: MKMapView, withError error: Error) { steuerung.strassenFehlen(true) }
    func mapViewDidFinishLoadingMap(_ mapView: MKMapView) { steuerung.strassenFehlen(false) }

    private func richte(_ ansicht: Fensterplakette, _ marke: Fenstermarke) {
        let id = marke.fenster.id
        ansicht.zeige(mitglieder: gruppen[id] ?? [id], skala: skala)
        ansicht.zPriority = MKAnnotationViewZPriority(rawValue: Float(1000 - marke.fenster.zustand.rawValue * 100))
        ansicht.aufTippen = { [weak self] in self?.tippe(id) }
        ansicht.isHidden = steuerung.verborgen == id
    }

    private func tippe(_ id: String) {
        let mitglieder = gruppen[id] ?? [id]
        guard mitglieder.count > 1 else { steuerung.aufTippen(id); return }
        let orte = mitglieder.compactMap { marken[$0]?.fenster.ort }
        let weite = Self.weite(orte)
        // Liegen die Orte praktisch aufeinander, hilft Heranzoomen nicht. Dann entscheidet eine Liste.
        if weite < 45 || karte.camera.centerCoordinateDistance < 700 { steuerung.aufGruppe(mitglieder) }
        else { rahme(orte, rand: UIEdgeInsets(top: 150, left: 70, bottom: 170, right: 70), dauer: 0.7) }
    }

    func aktualisiereVerborgen() {
        for (id, marke) in marken { karte.view(for: marke)?.isHidden = steuerung.verborgen == id }
    }

    // MARK: Ordnung

    /// Kleine Geräte und viele Orte bekommen kleinere Fenster.
    private var skala: CGFloat {
        let platz = min(1, max(0.82, bounds.width / 393))
        return platz * (inhalt.fenster.count > 14 ? 0.84 : inhalt.fenster.count > 8 ? 0.92 : 1)
    }

    func mapViewDidChangeVisibleRegion(_ mapView: MKMapView) {
        let massstab = mapView.visibleMapRect.width
        guard abs(massstab - letzterMassstab) > letzterMassstab * 0.004 else { return }
        letzterMassstab = massstab
        ordne(sofort: false)
    }

    func mapView(_ mapView: MKMapView, regionDidChangeAnimated animated: Bool) {
        letzterMassstab = mapView.visibleMapRect.width
        ordne(sofort: false)
    }

    private struct Platz {
        let id: String
        let echt: CGPoint
        let radius: CGFloat
        var punkt: CGPoint
        var mitglieder: [String]
    }

    /// Bündelt, was übereinander läge, schiebt Nachbarn auseinander und sucht jeder Beschriftung einen freien Platz.
    private func ordne(sofort: Bool) {
        guard bounds.width > 1, !inhalt.fenster.isEmpty else { return }
        let rang = Dictionary(uniqueKeysWithValues: inhalt.fenster.enumerated().map { ($1.id, $0) })
        let reihe = inhalt.fenster.sorted {
            ($0.zustand.rawValue, rang[$0.id] ?? 0) < ($1.zustand.rawValue, rang[$1.id] ?? 0)
        }
        var plaetze: [Platz] = []
        for fenster in reihe {
            let punkt = karte.convert(fenster.ort.cl, toPointTo: self)
            guard punkt.x.isFinite, punkt.y.isFinite else { continue }
            let radius = fenster.zustand.durchmesser * skala / 2
            if let nah = plaetze.firstIndex(where: { hypot($0.echt.x - punkt.x, $0.echt.y - punkt.y) < ($0.radius + radius) * 0.46 }) {
                plaetze[nah].mitglieder.append(fenster.id)
            } else {
                plaetze.append(Platz(id: fenster.id, echt: punkt, radius: radius, punkt: punkt, mitglieder: [fenster.id]))
            }
        }
        for _ in 0..<14 {
            var ruhig = true
            for i in plaetze.indices {
                for j in plaetze.indices where j > i {
                    let dx = plaetze[j].punkt.x - plaetze[i].punkt.x, dy = plaetze[j].punkt.y - plaetze[i].punkt.y
                    let abstand = max(0.01, hypot(dx, dy)), soll = plaetze[i].radius + plaetze[j].radius + 5
                    guard abstand < soll else { continue }
                    ruhig = false
                    // Das wichtigere Fenster bleibt eher stehen.
                    let schub = soll - abstand, x = dx / abstand, y = dy / abstand
                    plaetze[i].punkt.x -= x * schub * 0.3; plaetze[i].punkt.y -= y * schub * 0.3
                    plaetze[j].punkt.x += x * schub * 0.7; plaetze[j].punkt.y += y * schub * 0.7
                }
            }
            for i in plaetze.indices {
                let dx = plaetze[i].punkt.x - plaetze[i].echt.x, dy = plaetze[i].punkt.y - plaetze[i].echt.y
                let weg = hypot(dx, dy), grenze = plaetze[i].radius * 1.25
                if weg > grenze {
                    plaetze[i].punkt = CGPoint(x: plaetze[i].echt.x + dx / weg * grenze, y: plaetze[i].echt.y + dy / weg * grenze)
                }
            }
            if ruhig { break }
        }

        var neueGruppen: [String: [String]] = [:]
        plaetze.forEach { neueGruppen[$0.id] = $0.mitglieder }
        let gruppenNeu = neueGruppen != gruppen
        gruppen = neueGruppen
        let aenderung = {
            var belegt = plaetze.map { CGRect(x: $0.punkt.x - $0.radius, y: $0.punkt.y - $0.radius, width: $0.radius * 2, height: $0.radius * 2) }
            for (index, platz) in plaetze.enumerated() {
                guard let marke = self.marken[platz.id], let ansicht = self.karte.view(for: marke) as? Fensterplakette else { continue }
                self.richte(ansicht, marke)
                ansicht.alpha = 1
                ansicht.verschiebe(CGPoint(x: platz.punkt.x - platz.echt.x, y: platz.punkt.y - platz.echt.y))
                var gefunden: (Fensterplakette.Seite, NSAttributedString, CGSize)?
                suche: for kurz in [false, true] {
                    let (text, groesse) = ansicht.beschriftung(kurz: kurz)
                    for seite in Fensterplakette.Seite.allCases {
                        let rahmen = Fensterplakette.rahmen(seite, groesse: groesse, durchmesser: platz.radius * 2)
                            .offsetBy(dx: platz.punkt.x, dy: platz.punkt.y)
                        let frei = !belegt.enumerated().contains { $0.offset != index && $0.element.intersects(rahmen.insetBy(dx: 1, dy: 1)) }
                        let imBild = rahmen.minX > 6 && rahmen.maxX < self.bounds.width - 6
                        if frei && (imBild || !self.bounds.contains(platz.punkt)) { gefunden = (seite, text, groesse); belegt.append(rahmen); break suche }
                    }
                }
                ansicht.beschrifte(gefunden?.1, seite: gefunden?.0 ?? .unten, groesse: gefunden?.2 ?? .zero)
            }
            for (id, marke) in self.marken where neueGruppen[id] == nil { self.karte.view(for: marke)?.alpha = 0 }
        }
        // Während der Finger zoomt, muss alles sofort stimmen. Nur das Auflösen einer Gruppe darf weich sein.
        if gruppenNeu && !sofort && !UIAccessibility.isReduceMotionEnabled {
            UIView.animate(withDuration: 0.25, delay: 0, options: [.beginFromCurrentState, .allowUserInteraction], animations: aenderung)
        } else {
            UIView.performWithoutAnimation(aenderung)
        }
        for (id, marke) in marken { karte.view(for: marke)?.isUserInteractionEnabled = neueGruppen[id] != nil }
    }

    // MARK: Kamera

    func rahmen(von id: String) -> CGRect? {
        let anker = gruppen.first { $0.value.contains(id) }?.key ?? id
        guard let marke = marken[anker] else { return nil }
        let mitte = karte.convert(marke.coordinate, toPointTo: self)
        guard mitte.x.isFinite, mitte.y.isFinite else { return nil }
        let ansicht = karte.view(for: marke) as? Fensterplakette
        let d = ansicht?.durchmesser ?? marke.fenster.zustand.durchmesser * skala
        let weg = ansicht?.centerOffset ?? .zero
        return CGRect(x: mitte.x + weg.x - d / 2, y: mitte.y + weg.y - d / 2, width: d, height: d)
    }

    func punkt(_ ort: Koordinate) -> CGPoint? {
        let p = karte.convert(ort.cl, toPointTo: self)
        return p.x.isFinite && p.y.isFinite ? p : nil
    }

    static func weite(_ orte: [Koordinate]) -> CLLocationDistance {
        guard let erster = orte.first else { return 0 }
        let start = CLLocation(latitude: erster.breite, longitude: erster.laenge)
        return orte.map { start.distance(from: CLLocation(latitude: $0.breite, longitude: $0.laenge)) }.max() ?? 0
    }

    func rahme(_ orte: [Koordinate], rand: UIEdgeInsets, dauer: TimeInterval) {
        let punkte = orte.map { MKMapPoint($0.cl) }
        var rechteck = punkte.reduce(MKMapRect.null) { $0.union(MKMapRect(origin: $1, size: MKMapSize(width: 0, height: 0))) }
        // Ein einzelner Ort oder zwei Nachbarn: mindestens gut ein Kilometer Umgebung.
        let mindest = 1_300 * MKMapPointsPerMeterAtLatitude(orte[0].breite)
        if rechteck.width < mindest { rechteck = rechteck.insetBy(dx: (rechteck.width - mindest) / 2, dy: 0) }
        if rechteck.height < mindest * 0.6 { rechteck = rechteck.insetBy(dx: 0, dy: (rechteck.height - mindest * 0.6) / 2) }
        let ziel = karte.mapRectThatFits(rechteck, edgePadding: rand)
        bewege(dauer) { self.karte.setVisibleMapRect(ziel, animated: false) }
        gerahmteWeite = max(ziel.width / MKMapPointsPerMeterAtLatitude(orte[0].breite), 2_000)
    }

    func schaue(auf ort: Koordinate, abstand: CLLocationDistance, dauer: TimeInterval, versatz: CGPoint) {
        let kamera = MKMapCamera(lookingAtCenter: ort.cl, fromDistance: abstand, pitch: 0, heading: 0)
        bewege(dauer) { self.karte.setCamera(kamera, animated: false) }
        gerahmteWeite = max(abstand, 2_000)
    }

    private func bewege(_ dauer: TimeInterval, _ tat: @escaping () -> Void) {
        guard dauer > 0, !UIAccessibility.isReduceMotionEnabled else {
            UIView.performWithoutAnimation(tat); return
        }
        UIView.animate(withDuration: dauer, delay: 0, usingSpringWithDamping: 0.94, initialSpringVelocity: 0, options: [.allowUserInteraction, .beginFromCurrentState], animations: tat)
    }

    // MARK: Hineinzoomen

    override func gestureRecognizerShouldBegin(_ geste: UIGestureRecognizer) -> Bool {
        guard geste === aufziehen else { return true }
        aufgezogenes = nil
        guard aufziehen.scale >= 1, aufziehen.numberOfTouches >= 2 else { return false }
        let mitte = aufziehen.location(in: self)
        aufgezogenes = gruppen.filter { $0.value.count == 1 }.keys
            .compactMap { id in rahmen(von: id).map { (id, hypot($0.midX - mitte.x, $0.midY - mitte.y), $0.width / 2) } }
            .filter { $0.1 < $0.2 + 26 }
            .min { $0.1 < $1.1 }?.0
        return aufgezogenes != nil
    }

    func gestureRecognizer(_ geste: UIGestureRecognizer, shouldBeRequiredToFailBy andere: UIGestureRecognizer) -> Bool {
        geste === aufziehen && andere is UIPinchGestureRecognizer && andere.view?.isDescendant(of: karte) == true
    }

    @objc private func aufgezogen() {
        guard let id = aufgezogenes else { return }
        switch aufziehen.state {
        case .began, .changed: steuerung.aufAufziehen(id, .bewegt(aufziehen.scale))
        case .ended: steuerung.aufAufziehen(id, .ende(skala: aufziehen.scale, tempo: aufziehen.velocity)); aufgezogenes = nil
        case .cancelled, .failed: steuerung.aufAufziehen(id, .ende(skala: 1, tempo: 0)); aufgezogenes = nil
        default: break
        }
    }

    func mapView(_ mapView: MKMapView, regionWillChangeAnimated animated: Bool) {
        guard !animated, let zoomt = Self.zoomgeste(in: mapView), zoomt.scale < 1 else { return }
        zoomt.addTarget(self, action: #selector(herausgezogen))
    }

    private static func zoomgeste(in ansicht: UIView) -> UIPinchGestureRecognizer? {
        for geste in ansicht.gestureRecognizers ?? [] {
            if let zwei = geste as? UIPinchGestureRecognizer, zwei.state == .began || zwei.state == .changed { return zwei }
        }
        for kind in ansicht.subviews { if let zwei = zoomgeste(in: kind) { return zwei } }
        return nil
    }

    @objc private func herausgezogen(_ geste: UIPinchGestureRecognizer) {
        guard geste.state == .ended || geste.state == .cancelled else { return }
        geste.removeTarget(self, action: #selector(herausgezogen))
        let weite = karte.visibleMapRect.width / MKMapPointsPerMeterAtLatitude(karte.centerCoordinate.latitude)
        if gerahmteWeite > 0, geste.scale < 1, weite > max(gerahmteWeite * 14, 220_000) { steuerung.aufWeite() }
    }
}

/// Vollflächige Mischebene über den Kacheln. Als Polygon folgt sie dem Zoomen ohne Nachladen.
private final class Farbebene {
    enum Art { case entsaettigung, waerme }
    let flaeche: MKPolygon
    let zeichner: MKPolygonRenderer

    init(_ art: Art) {
        let welt = MKMapRect.world
        // Etwas über die Datumsgrenze hinaus, damit Fidschi oder Neuseeland keine Farbkante bekommen.
        let ecken = [MKMapPoint(x: welt.minX, y: welt.minY), MKMapPoint(x: welt.midX, y: welt.minY), MKMapPoint(x: welt.maxX, y: welt.minY),
                     MKMapPoint(x: welt.maxX, y: welt.maxY), MKMapPoint(x: welt.midX, y: welt.maxY), MKMapPoint(x: welt.minX, y: welt.maxY)]
        flaeche = MKPolygon(points: ecken, count: ecken.count)
        zeichner = MKPolygonRenderer(polygon: flaeche)
        switch art {
        case .entsaettigung:
            zeichner.fillColor = Weit.Farbe.uiDynamisch(0x808080, 0x808080).withAlphaComponent(0.70)
            zeichner.blendMode = .saturation
        case .waerme:
            zeichner.fillColor = Weit.Farbe.uiDynamisch(0xF4F1EB, 0xE9E4DC)
            zeichner.blendMode = .multiply
        }
    }
}
