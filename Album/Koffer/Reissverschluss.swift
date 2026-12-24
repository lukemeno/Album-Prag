import SwiftUI

/// Reißverschluss über die volle Breite. `weit` ist die Stellung des Schiebers von 0 bis 1.
struct Reissverschluss: View, Animatable {
    var weit: Double
    var heute = false

    nonisolated var animatableData: Double {
        get { weit }
        set { weit = newValue }
    }

    var body: some View {
        GeometryReader { geo in
            let p = geo.size.width * weit
            ZStack(alignment: .topLeading) {
                Canvas { context, size in
                    let mitte = size.height / 2
                    let auf = p > 2 ? min(7, 2 + p * 0.045) : 0
                    let stoff = Color(red: 0.43, green: 0.38, blue: 0.28)
                    let zaehne = StrokeStyle(lineWidth: 2.4, dash: [1.5, 1.7])
                    context.fill(Path(roundedRect: CGRect(x: -2, y: mitte - 4.5, width: size.width + 4, height: 9), cornerRadius: 4.5),
                                 with: .color(stoff.opacity(0.14)))
                    if p > 2 {
                        var oben = Path(), unten = Path()
                        oben.move(to: CGPoint(x: 0, y: mitte - auf))
                        oben.addCurve(to: CGPoint(x: p, y: mitte - 1), control1: CGPoint(x: p * 0.45, y: mitte - auf), control2: CGPoint(x: p * 0.7, y: mitte - 1))
                        unten.move(to: CGPoint(x: 0, y: mitte + auf))
                        unten.addCurve(to: CGPoint(x: p, y: mitte + 1), control1: CGPoint(x: p * 0.45, y: mitte + auf), control2: CGPoint(x: p * 0.7, y: mitte + 1))
                        var spalt = oben
                        spalt.addLine(to: CGPoint(x: p, y: mitte + 1))
                        spalt.addCurve(to: CGPoint(x: 0, y: mitte + auf), control1: CGPoint(x: p * 0.7, y: mitte + 1), control2: CGPoint(x: p * 0.45, y: mitte + auf))
                        spalt.closeSubpath()
                        context.fill(spalt, with: .color(Color(red: 0.36, green: 0.32, blue: 0.24)))
                        context.stroke(oben, with: .color(Color(red: 0.69, green: 0.64, blue: 0.53)), style: zaehne)
                        context.stroke(unten, with: .color(Color(red: 0.69, green: 0.64, blue: 0.53)), style: zaehne)
                    }
                    var rest = Path()
                    rest.move(to: CGPoint(x: p, y: mitte)); rest.addLine(to: CGPoint(x: size.width, y: mitte))
                    context.stroke(rest, with: .color(Color(red: 0.66, green: 0.61, blue: 0.5)), style: zaehne)
                }
                Image(heute ? "Koffer/Stoff/zugHeute" : "Koffer/Stoff/zug")
                    .resizable().scaledToFit().frame(width: 20, height: 32.5)
                    .rotationEffect(.degrees(weit > 0.01 && weit < 0.99 ? -14 : 0), anchor: .top)
                    .offset(x: p - 10, y: geo.size.height / 2 - 6)
            }
        }
        .frame(height: 16)
        .accessibilityHidden(true)
    }
}

/// Zieht den Reißverschluss mit dem Finger. Ab knapp der Hälfte oder mit Schwung geht er ganz auf.
/// Nur waagerechte Züge zählen, damit die Liste weiter rollt.
struct Reissverschlusszug: ViewModifier {
    @Binding var weit: Double
    let breite: CGFloat
    let auf: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var zahn = 0
    @State private var waagerecht: Bool?

    func body(content: Content) -> some View {
        content.simultaneousGesture(
            DragGesture(minimumDistance: 10)
                .onChanged { zug in
                    if waagerecht == nil {
                        waagerecht = abs(zug.translation.width) > abs(zug.translation.height) * 1.2
                        if waagerecht == true { Haptik.bereit() }
                    }
                    guard waagerecht == true else { return }
                    weit = Double(zug.translation.width / max(1, breite * 0.8)).clamped(to: 0...1)
                    let neu = Int(weit * 14)
                    if neu != zahn { zahn = neu; Haptik.zahn() }
                }
                .onEnded { zug in
                    let war = waagerecht == true
                    waagerecht = nil; zahn = 0
                    guard war else { return }
                    if weit > 0.45 || (zug.predictedEndTranslation.width > breite * 0.7 && weit > 0.1) { auf() }
                    else { withAnimation(reduceMotion ? nil : Feder.zurueck) { weit = 0 } }
                }
        )
    }
}
