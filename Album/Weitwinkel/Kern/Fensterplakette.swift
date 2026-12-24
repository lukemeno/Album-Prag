import MapKit
import UIKit

struct Koordinate: Hashable, Sendable {
    var breite: Double
    var laenge: Double

    init(breite: Double, laenge: Double) { self.breite = breite; self.laenge = laenge }
    init(_ punkt: CLLocationCoordinate2D) { self.init(breite: punkt.latitude, laenge: punkt.longitude) }
    var cl: CLLocationCoordinate2D { .init(latitude: breite, longitude: laenge) }
}

/// Ein Bild, das erst beim Anzeigen geladen wird. Gleicher Schlüssel heißt gleiches Bild.
struct Bildauftrag: Equatable {
    let schluessel: String
    let laden: @MainActor (_ breite: CGFloat) async -> UIImage?
    static func == (l: Bildauftrag, r: Bildauftrag) -> Bool { l.schluessel == r.schluessel }
}

/// Ein Ort auf der Karte: rundes Fenster an seiner echten Stelle.
struct Fenster: Identifiable, Equatable {
    enum Zustand: Int {
        case naechster, geplant, erinnerung, lose, offen, vorbei
        var durchmesser: CGFloat {
            switch self {
            case .naechster: 86
            case .geplant, .erinnerung: 64
            case .lose, .vorbei: 54
            case .offen: 50
            }
        }
    }
    let id: String
    var ort: Koordinate
    var titel: String
    var unterzeile: String?
    var art: Ortsart
    var zustand: Zustand
    var bild: Bildauftrag?
    var kennung: String
    /// Was VoiceOver zusätzlich zum Titel sagt.
    var ansage: String?
}

final class Fenstermarke: NSObject, MKAnnotation {
    var fenster: Fenster
    @objc dynamic var coordinate: CLLocationCoordinate2D
    init(_ fenster: Fenster) { self.fenster = fenster; coordinate = fenster.ort.cl }
}

/// Zeichnet ein Fenster samt Beschriftung. Verschieben und Bündeln entscheidet die Karte.
final class Fensterplakette: MKAnnotationView {
    enum Seite: CaseIterable { case unten, rechts, links, oben }

    private let knopf = UIButton(type: .custom)
    private let scheibe = UIView()
    private let bild = UIImageView()
    private let zeichen = UIImageView()
    private let zeichenscheibe = UIView()
    private let strich = CAShapeLayer()
    private let faden = CAShapeLayer()
    private let schrift = UILabel()
    private let zahl = UILabel()
    private var auftrag: Task<Void, Never>?
    private var bildschluessel: String?
    private(set) var durchmesser: CGFloat = 64
    private(set) var mitglieder: [String] = []
    var aufTippen: (() -> Void)?

    override init(annotation: MKAnnotation?, reuseIdentifier: String?) {
        super.init(annotation: annotation, reuseIdentifier: reuseIdentifier)
        displayPriority = .required
        collisionMode = .none
        canShowCallout = false
        layer.addSublayer(faden)
        faden.lineWidth = 1.2
        faden.fillColor = nil
        knopf.addTarget(self, action: #selector(getippt), for: .touchUpInside)
        knopf.addTarget(self, action: #selector(gedrueckt), for: [.touchDown, .touchDragEnter])
        knopf.addTarget(self, action: #selector(losgelassen), for: [.touchUpInside, .touchUpOutside, .touchCancel, .touchDragExit])
        addSubview(knopf)
        scheibe.isUserInteractionEnabled = false
        scheibe.layer.shadowOffset = CGSize(width: 0, height: 5)
        scheibe.layer.shadowRadius = 9
        scheibe.layer.shadowColor = UIColor.black.cgColor
        knopf.addSubview(scheibe)
        bild.contentMode = .scaleAspectFill
        bild.clipsToBounds = true
        scheibe.addSubview(bild)
        zeichenscheibe.backgroundColor = UIColor(rgb: 0xFFFDFA)
        zeichenscheibe.addSubview(zeichen)
        zeichen.contentMode = .center
        zeichen.tintColor = UIColor(rgb: 0x3B3632)
        scheibe.addSubview(zeichenscheibe)
        strich.fillColor = nil
        strich.lineWidth = 2
        strich.lineDashPattern = [5, 4.5]
        strich.lineCap = .round
        scheibe.layer.addSublayer(strich)
        schrift.numberOfLines = 0
        schrift.layer.shadowOpacity = 1
        schrift.layer.shadowRadius = 2.2
        schrift.layer.shadowOffset = .zero
        schrift.layer.masksToBounds = false
        schrift.isAccessibilityElement = false
        addSubview(schrift)
        zahl.textAlignment = .center
        zahl.font = .systemFont(ofSize: 13, weight: .semibold)
        zahl.layer.masksToBounds = true
        zahl.isAccessibilityElement = false
        scheibe.addSubview(zahl)
        isAccessibilityElement = false
        knopf.isAccessibilityElement = true
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (selbst: Fensterplakette, _) in selbst.faerbe() }
    }
    required init?(coder: NSCoder) { nil }

    override func prepareForReuse() {
        super.prepareForReuse()
        auftrag?.cancel(); auftrag = nil
        bild.image = nil; bildschluessel = nil
        aufTippen = nil
        alpha = 1; transform = .identity; centerOffset = .zero
    }

    private var fenster: Fenster? { (annotation as? Fenstermarke)?.fenster }

    func zeige(mitglieder: [String], skala: CGFloat) {
        guard let fenster else { return }
        self.mitglieder = mitglieder
        durchmesser = fenster.zustand.durchmesser * skala
        let d = durchmesser
        bounds = CGRect(x: 0, y: 0, width: max(44, d), height: max(44, d))
        knopf.frame = bounds
        scheibe.bounds = CGRect(x: 0, y: 0, width: d, height: d)
        scheibe.center = CGPoint(x: bounds.midX, y: bounds.midY)
        scheibe.layer.shadowPath = UIBezierPath(ovalIn: scheibe.bounds).cgPath
        bild.frame = scheibe.bounds
        bild.layer.cornerRadius = d / 2
        let offen = fenster.zustand == .offen
        bild.layer.borderWidth = offen ? 0 : fenster.zustand == .naechster ? 3.5 : 2.5
        strich.isHidden = !offen
        strich.frame = scheibe.bounds
        strich.path = UIBezierPath(ovalIn: scheibe.bounds.insetBy(dx: 1, dy: 1)).cgPath
        zeichenscheibe.frame = CGRect(x: d * 0.29, y: d * 0.29, width: d * 0.42, height: d * 0.42)
        zeichenscheibe.layer.cornerRadius = d * 0.21
        zeichen.frame = zeichenscheibe.bounds
        zeichen.image = UIImage(systemName: fenster.art.zeichen, withConfiguration: UIImage.SymbolConfiguration(pointSize: d * 0.19, weight: .medium))
        let mehr = mitglieder.count - 1
        zahl.isHidden = mehr < 1
        if mehr > 0 {
            zahl.text = "+\(mehr)"
            let breite = max(24, zahl.intrinsicContentSize.width + 12)
            zahl.frame = CGRect(x: d - breite * 0.72, y: -4, width: breite, height: 24)
            zahl.layer.cornerRadius = 12
        }
        knopf.accessibilityIdentifier = fenster.kennung
        knopf.accessibilityLabel = mehr > 0 ? "\(fenster.titel) und \(mehr) weitere" : fenster.titel
        knopf.accessibilityValue = fenster.ansage ?? fenster.unterzeile
        knopf.accessibilityHint = mehr > 0 ? "Zeigt die Orte an dieser Stelle" : "Öffnet das Bild"
        faerbe()
        ladeBild(fenster)
    }

    private func faerbe() {
        guard let fenster else { return }
        let dunkel = traitCollection.userInterfaceStyle == .dark
        let ton = fenster.art.ton(fenster.titel)
        let papier = dunkel ? UIColor(rgb: 0x17181B) : UIColor(rgb: 0xF3F0EA)
        let offen = fenster.zustand == .offen
        bild.backgroundColor = offen ? papier.withAlphaComponent(0.62) : ton
        bild.alpha = offen ? (bild.image == nil ? 1 : 0.9) : fenster.zustand == .vorbei ? 0.78 : 1
        bild.layer.borderColor = (dunkel ? UIColor(rgb: 0xF1EEE8) : UIColor(rgb: 0xFFFEFC)).cgColor
        strich.strokeColor = (dunkel ? ton.heller(0.35) : ton.dunkler(0.18)).cgColor
        scheibe.layer.shadowOpacity = offen ? 0 : dunkel ? 0.5 : 0.22
        zeichenscheibe.isHidden = fenster.bild != nil && bild.image != nil && !(bild.image?.istKartenbild ?? false)
        zeichenscheibe.backgroundColor = offen ? .clear : UIColor(rgb: 0xFFFDFA)
        zeichen.tintColor = offen ? (dunkel ? ton.heller(0.5) : ton.dunkler(0.38)) : UIColor(rgb: 0x3B3632)
        zahl.backgroundColor = Weit.Farbe.uiDynamisch(0x2B2725, 0xF4F1EB).resolvedColor(with: traitCollection)
        zahl.textColor = Weit.Farbe.uiDynamisch(0xFFFDFA, 0x1B1917).resolvedColor(with: traitCollection)
        schrift.layer.shadowColor = papier.cgColor
        faden.strokeColor = UIColor(rgb: dunkel ? 0xF1EEE8 : 0x3B3632, alpha: 0.55).cgColor
    }

    private func ladeBild(_ fenster: Fenster) {
        guard bildschluessel != fenster.bild?.schluessel else { return }
        bildschluessel = fenster.bild?.schluessel
        auftrag?.cancel()
        guard let wunsch = fenster.bild else { bild.image = nil; faerbe(); return }
        auftrag = Task { [weak self] in
            let geladen = await wunsch.laden(180)
            guard !Task.isCancelled, let self, self.bildschluessel == wunsch.schluessel else { return }
            if UIAccessibility.isReduceMotionEnabled || self.window == nil { self.bild.image = geladen }
            else { UIView.transition(with: self.bild, duration: 0.25, options: [.transitionCrossDissolve, .allowUserInteraction]) { self.bild.image = geladen } }
            self.faerbe()
        }
    }

    // MARK: Beschriftung

    /// Text und Größe für die Platzsuche der Karte.
    func beschriftung(kurz: Bool) -> (text: NSAttributedString, groesse: CGSize) {
        guard let fenster else { return (NSAttributedString(), .zero) }
        let wichtig = fenster.zustand == .naechster
        let masse = UIFontMetrics(forTextStyle: .subheadline)
        let grenze = UITraitCollection(preferredContentSizeCategory: min(traitCollection.preferredContentSizeCategory, .accessibilityLarge))
        let deskriptor = UIFontDescriptor.preferredFontDescriptor(withTextStyle: .body).withDesign(.serif) ?? .preferredFontDescriptor(withTextStyle: .body)
        let titelschrift = masse.scaledFont(for: UIFont(descriptor: deskriptor, size: wichtig ? 18 : 15.5), compatibleWith: grenze)
        let zeitschrift = masse.scaledFont(for: .systemFont(ofSize: 13, weight: .medium), compatibleWith: grenze)
        let absatz = NSMutableParagraphStyle()
        absatz.lineBreakMode = .byTruncatingTail
        let farbe = Weit.Farbe.uiDynamisch(0x24211F, 0xF4F1EB).resolvedColor(with: traitCollection)
        let text = NSMutableAttributedString(string: fenster.titel, attributes: [.font: titelschrift, .foregroundColor: farbe, .paragraphStyle: absatz])
        let zeile = mitglieder.count > 1 ? "und \(mitglieder.count - 1) weitere" : fenster.unterzeile
        if !kurz, let zeile, !zeile.isEmpty {
            text.append(NSAttributedString(string: "\n" + zeile, attributes: [.font: zeitschrift, .foregroundColor: farbe.withAlphaComponent(0.86), .paragraphStyle: absatz]))
        }
        let breite: CGFloat = wichtig ? 190 : 148
        let mass = text.boundingRect(with: CGSize(width: breite, height: 200), options: [.usesLineFragmentOrigin], context: nil)
        return (text, CGSize(width: ceil(min(breite, mass.width)) + 4, height: ceil(mass.height) + 2))
    }

    static func rahmen(_ seite: Seite, groesse: CGSize, durchmesser d: CGFloat) -> CGRect {
        switch seite {
        case .unten: CGRect(x: -groesse.width / 2, y: d / 2 + 6, width: groesse.width, height: groesse.height)
        case .oben: CGRect(x: -groesse.width / 2, y: -d / 2 - 6 - groesse.height, width: groesse.width, height: groesse.height)
        case .rechts: CGRect(x: d / 2 + 8, y: -groesse.height / 2, width: groesse.width, height: groesse.height)
        case .links: CGRect(x: -d / 2 - 8 - groesse.width, y: -groesse.height / 2, width: groesse.width, height: groesse.height)
        }
    }

    func beschrifte(_ text: NSAttributedString?, seite: Seite, groesse: CGSize) {
        schrift.isHidden = text == nil
        guard let text else { return }
        if schrift.attributedText != text { schrift.attributedText = text }
        schrift.textAlignment = seite == .rechts ? .left : seite == .links ? .right : .center
        schrift.frame = Self.rahmen(seite, groesse: groesse, durchmesser: durchmesser).offsetBy(dx: bounds.midX, dy: bounds.midY)
    }

    /// Schiebt das Fenster zur Seite und zeigt mit einem Faden, wo der Ort wirklich liegt.
    func verschiebe(_ weg: CGPoint) {
        centerOffset = weg
        let weit = hypot(weg.x, weg.y) > durchmesser * 0.42
        faden.isHidden = !weit
        guard weit else { return }
        let pfad = UIBezierPath()
        let mitte = CGPoint(x: bounds.midX, y: bounds.midY)
        let ziel = CGPoint(x: mitte.x - weg.x, y: mitte.y - weg.y)
        pfad.move(to: mitte); pfad.addLine(to: ziel)
        pfad.append(UIBezierPath(arcCenter: ziel, radius: 2.2, startAngle: 0, endAngle: .pi * 2, clockwise: true))
        faden.path = pfad.cgPath
    }

    @objc private func getippt() { aufTippen?() }
    @objc private func gedrueckt() { druecke(0.94) }
    @objc private func losgelassen() { druecke(1) }
    private func druecke(_ skala: CGFloat) {
        guard !UIAccessibility.isReduceMotionEnabled else { return }
        UIView.animate(withDuration: 0.32, delay: 0, usingSpringWithDamping: 0.7, initialSpringVelocity: 0, options: [.allowUserInteraction, .beginFromCurrentState]) {
            self.scheibe.transform = CGAffineTransform(scaleX: skala, y: skala)
        }
    }
}

extension UIColor {
    func gemischt(_ andere: UIColor, _ anteil: CGFloat) -> UIColor {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        var r2: CGFloat = 0, g2: CGFloat = 0, b2: CGFloat = 0, a2: CGFloat = 0
        getRed(&r, green: &g, blue: &b, alpha: &a)
        andere.getRed(&r2, green: &g2, blue: &b2, alpha: &a2)
        return UIColor(red: r + (r2 - r) * anteil, green: g + (g2 - g) * anteil, blue: b + (b2 - b) * anteil, alpha: a + (a2 - a) * anteil)
    }
    func heller(_ anteil: CGFloat) -> UIColor { gemischt(.white, anteil) }
    func dunkler(_ anteil: CGFloat) -> UIColor { gemischt(.black, anteil) }
}

private var kartenbildSchluessel: UInt8 = 0
extension UIImage {
    /// Getönter Kartenausschnitt statt Foto: Darauf steht zusätzlich das Zeichen der Ortsart.
    var istKartenbild: Bool {
        get { objc_getAssociatedObject(self, &kartenbildSchluessel) as? Bool ?? false }
        set { objc_setAssociatedObject(self, &kartenbildSchluessel, newValue, .OBJC_ASSOCIATION_RETAIN_NONATOMIC) }
    }
}
