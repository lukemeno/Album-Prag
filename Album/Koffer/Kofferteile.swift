import SwiftUI

/// Anhänger aus Leder: der Name der Reise. Lange Namen brechen um, statt zu verschwinden.
struct Lederanhaenger: View {
    let titel: String
    var unterzeile: String?
    var gross = true

    var body: some View {
        HStack(spacing: gross ? 12 : 8) {
            StoffBild.oese.resizable().scaledToFit().frame(width: gross ? 24 : 16)
            VStack(alignment: .leading, spacing: gross ? 2 : 0) {
                Text(titel)
                    .font(Stitch.Face.place(gross ? 30 : 18, relativeTo: gross ? .title : .headline))
                    .tracking(gross ? -0.4 : -0.1)
                    .lineLimit(2).minimumScaleFactor(0.62)
                if let unterzeile {
                    Text(unterzeile).font(gross ? Stitch.Face.footnote.weight(.medium) : Stitch.Face.caption)
                        .lineLimit(2).minimumScaleFactor(0.8)
                }
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(Stitch.aufLeder)
        .padding(.leading, gross ? 12 : 9).padding(.trailing, gross ? 20 : 12)
        .padding(.vertical, gross ? 13 : 8)
        .frame(minHeight: gross ? 74 : 44)
        .background { Leder(form: Schildform()) .wurf(gross ? 7 : 4) }
    }
}

/// Links schmal zulaufend, dort sitzt die Öse.
struct Schildform: InsettableShape {
    var einzug: CGFloat = 0

    func inset(by amount: CGFloat) -> Schildform { Schildform(einzug: einzug + amount) }

    func path(in rect: CGRect) -> Path {
        let r = rect.insetBy(dx: einzug, dy: einzug)
        let spitze = min(16, r.height * 0.24)
        let ecke = max(2, 11 - einzug)
        return Path { p in
            p.move(to: CGPoint(x: r.minX + spitze + ecke, y: r.minY))
            p.addLine(to: CGPoint(x: r.maxX - ecke, y: r.minY))
            p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.minY + ecke), control: CGPoint(x: r.maxX, y: r.minY))
            p.addLine(to: CGPoint(x: r.maxX, y: r.maxY - ecke))
            p.addQuadCurve(to: CGPoint(x: r.maxX - ecke, y: r.maxY), control: CGPoint(x: r.maxX, y: r.maxY))
            p.addLine(to: CGPoint(x: r.minX + spitze + ecke, y: r.maxY))
            p.addQuadCurve(to: CGPoint(x: r.minX + spitze * 0.55, y: r.maxY - spitze * 0.55), control: CGPoint(x: r.minX + spitze, y: r.maxY))
            p.addLine(to: CGPoint(x: r.minX, y: r.maxY - spitze - ecke))
            p.addLine(to: CGPoint(x: r.minX, y: r.minY + spitze + ecke))
            p.addLine(to: CGPoint(x: r.minX + spitze * 0.55, y: r.minY + spitze * 0.55))
            p.addQuadCurve(to: CGPoint(x: r.minX + spitze + ecke, y: r.minY), control: CGPoint(x: r.minX + spitze, y: r.minY))
            p.closeSubpath()
        }
    }
}

/// Der geschlossene Koffer von außen: Schale, Rippen, Schlösser. Aufkleber liegen als Inhalt darauf.
struct Kofferaussen<Aufkleber: View>: View {
    let farbe: Kofferfarbe
    var radius: CGFloat = 30
    var rippen = 5
    @ViewBuilder var aufkleber: Aufkleber
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        GeometryReader { geo in
            let form = RoundedRectangle(cornerRadius: radius, style: .continuous)
            let breite = max(5, geo.size.width * 0.034)
            ZStack {
                Schale(form: form, farbe: farbe)
                ForEach(0..<rippen, id: \.self) { index in
                    let anteil = rippen == 2 ? (index == 0 ? 0.24 : 0.76) : 0.1 + 0.8 * Double(index) / Double(max(1, rippen - 1))
                    Capsule()
                        .fill(LinearGradient(colors: [.black.opacity(0.13), .white.opacity(scheme == .dark ? 0.1 : 0.3), .black.opacity(0.09)],
                                             startPoint: .leading, endPoint: .trailing))
                        .frame(width: breite, height: max(0, geo.size.height - radius * 1.2))
                        .position(x: geo.size.width * anteil, y: geo.size.height / 2)
                }
                aufkleber
                ForEach([0.24, 0.76], id: \.self) { anteil in
                    let schloss = min(40, geo.size.width * 0.13)
                    StoffBild.schloss.resizable().scaledToFit().frame(width: schloss)
                        .position(x: geo.size.width * anteil, y: geo.size.height - schloss * 0.12)
                }
            }
        }
    }
}

extension Kofferaussen where Aufkleber == EmptyView {
    init(farbe: Kofferfarbe, radius: CGFloat = 30, rippen: Int = 5) {
        self.init(farbe: farbe, radius: radius, rippen: rippen) { EmptyView() }
    }
}

/// Ganzer geschlossener Koffer mit Griff und Anhänger, wie er auf dem Tuch liegt.
struct Kofferzu<Aufkleber: View>: View {
    let farbe: Kofferfarbe
    let titel: String
    var unterzeile: String?
    var gross = true
    var hoehe: CGFloat = 220
    @ViewBuilder var aufkleber: Aufkleber

    var body: some View {
        VStack(spacing: gross ? -14 : -8) {
            Kofferaussen(farbe: farbe, radius: gross ? 30 : 19, rippen: gross ? 5 : 2) { aufkleber }
                .frame(height: hoehe)
                .background(alignment: .bottom) {
                    StoffBild.griff.resizable().scaledToFit()
                        .frame(width: gross ? 104 : 62)
                        .rotationEffect(.degrees(180))
                        .offset(y: gross ? 24 : 14)
                        .wurf(5)
                }
                .wurf(gross ? 16 : 9)
            Lederanhaenger(titel: titel, unterzeile: unterzeile, gross: gross)
                .rotationEffect(.degrees(gross ? -1.5 : 0))
                .padding(.top, gross ? 28 : 17)
        }
    }
}

/// Papierabzug mit Rand: Fotos als Aufkleber, in Listen und auf Blättern.
struct Abzug<Content: View>: View {
    var rand: CGFloat = 4
    var elevation: Stitch.Elevation = .pinned
    @ViewBuilder var content: Content

    var body: some View {
        content
            .clipShape(RoundedRectangle(cornerRadius: 3, style: .continuous))
            .padding(rand)
            .background(Color(red: 0.976, green: 0.969, blue: 0.949), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
            .stitchElevation(elevation)
    }
}

/// Ein Tag als Packwürfel aus Stoff. Ziehen am Reißverschluss oder Tippen öffnet ihn.
struct Packwuerfel<Inhalt: View>: View {
    var heute = false
    /// Der Würfel, in den eine Idee gleich fällt.
    var ziel = false
    var weit = 0.0
    @ViewBuilder var inhalt: Inhalt
    @Environment(\.colorScheme) private var scheme

    private var stoff: Color {
        scheme == .dark ? Color(red: 0.30, green: 0.28, blue: 0.245) : Color(red: 0.925, green: 0.905, blue: 0.86)
    }

    var body: some View {
        let form = RoundedRectangle(cornerRadius: 16, style: .continuous)
        inhalt
            .padding(.top, 20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background { Stoff(form: form, farbe: stoff, staerke: 0.8) }
            .overlay { Lichtkante(form: form) }
            .overlay { Naht(form: form, abstand: 4.5, farbe: Stitch.ink.opacity(0.14)) }
            .overlay(alignment: .top) { Reissverschluss(weit: weit, heute: heute).padding(.horizontal, 22).padding(.top, 5) }
            .overlay { if ziel { form.strokeBorder(Stitch.actionFill, lineWidth: 2) } }
            .compositingGroup()
            .wurf(4)
    }
}

/// Zettel, der oben aus dem Fach im Deckel schaut.
struct Fachzettel: View {
    let titel: String
    let art: String
    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(titel).font(Stitch.Face.footnote.weight(.medium)).lineLimit(1)
            Text(art).font(Stitch.Face.caption).foregroundStyle(Stitch.inkSoft).lineLimit(1)
        }
        .foregroundStyle(Stitch.ink)
        .padding(.horizontal, 10).padding(.top, 8).padding(.bottom, 26)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Stitch.card) }
        .wurf(2)
    }
}
