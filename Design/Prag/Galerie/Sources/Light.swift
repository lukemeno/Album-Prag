import SwiftUI

// MARK: - Helfer (Präfix light)

func lightFract(_ v: Double) -> Double { v - floor(v) }
func lightClamp(_ v: Double, _ a: Double = 0, _ b: Double = 1) -> Double { min(b, max(a, v)) }
func lightMix(_ a: Int, _ b: Int, _ t: Double) -> Color {
    let t = lightClamp(t)
    func c(_ s: Int, _ sh: Int) -> Double { Double((s >> sh) & 255) }
    func m(_ sh: Int) -> Double { (c(a, sh) + (c(b, sh) - c(a, sh)) * t) / 255 }
    return Color(red: m(16), green: m(8), blue: m(0))
}
func lightRand(_ k: Int, _ salt: Double) -> Double { lightFract(sin(Double(k) * 12.9898 + salt * 78.233) * 43758.5453) }

private let lightTimes = ["09:00", "11:00", "15:00"]
private let lNavy = Color(rgb: 0x101e30)
private let lGold = Color(rgb: 0xffe3b1)
private let lAmber = Color(rgb: 0xffc064)
private let lSteel = Color(rgb: 0x34485f)
private let sCream = Color(rgb: 0xfff0d6)
private let sBrown = Color(rgb: 0x5a2c20)
private let sRed = Color(rgb: 0xa23b21)
private let sSun = Color(rgb: 0xf6b048)
private let cNavy = Color(rgb: 0x10172f)
private let cGold = Color(rgb: 0xf7dfad)
private let cBright = Color(rgb: 0xf5c668)
private let cSlate = Color(rgb: 0x394874)

struct LightPoly: Shape {
    var pts: [CGPoint]   // Einheitskoordinaten 0...1
    func path(in r: CGRect) -> Path {
        var p = Path()
        guard let f = pts.first else { return p }
        p.move(to: CGPoint(x: r.minX + f.x * r.width, y: r.minY + f.y * r.height))
        for q in pts.dropFirst() { p.addLine(to: CGPoint(x: r.minX + q.x * r.width, y: r.minY + q.y * r.height)) }
        return p
    }
}

/// Linienzug, der sich beim Erscheinen (und nach `.id`-Wechsel) einzeichnet.
struct LightDraw: View {
    let pts: [CGPoint]
    let color: Color
    var width: CGFloat = 1.5
    var delay: Double = 0.15
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var t: CGFloat = 0
    var body: some View {
        LightPoly(pts: pts).trim(from: 0, to: t)
            .stroke(color, style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
            .shadow(color: color.opacity(0.65), radius: 3)
            .onAppear {
                if reduce { t = 1 } else { withAnimation(.easeInOut(duration: 0.9).delay(delay)) { t = 1 } }
            }
    }
}

struct LightSpark: Shape {
    func path(in r: CGRect) -> Path {
        let a = r.width / 2, b = a * 0.2
        var p = Path()
        for k in 0..<8 {
            let ang = Double(k) * Double.pi / 4 - Double.pi / 2
            let rad = k % 2 == 0 ? a : b
            let pt = CGPoint(x: r.midX + CGFloat(cos(ang)) * rad, y: r.midY + CGFloat(sin(ang)) * rad)
            if k == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        p.closeSubpath()
        return p
    }
}

struct LightRain: View {
    let paused: Bool
    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: paused)) { tl in
            Canvas { ctx, size in
                let t = tl.date.timeIntervalSinceReferenceDate
                for k in 0..<70 {
                    let x = lightRand(k, 1) * size.width
                    let speed = 0.35 + 0.5 * lightRand(k, 2)
                    let y = lightFract(lightRand(k, 3) + t * speed) * (size.height + 20) - 10
                    var p = Path()
                    p.move(to: CGPoint(x: x, y: y))
                    p.addLine(to: CGPoint(x: x - 3, y: y + 12 + 8 * lightRand(k, 4)))
                    ctx.stroke(p, with: .color(.white.opacity(0.12 + 0.2 * lightRand(k, 5))), lineWidth: 1)
                }
            }
        }
    }
}

struct LightNightMap: View {
    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            for k in 0..<26 {
                var p = Path()
                p.move(to: CGPoint(x: lightRand(k, 1) * w, y: lightRand(k, 2) * h))
                p.addLine(to: CGPoint(x: lightRand(k, 3) * w, y: lightRand(k, 4) * h))
                ctx.stroke(p, with: .color(lAmber.opacity(0.13)), lineWidth: 1)
            }
            var river = Path()
            river.move(to: CGPoint(x: w * 0.62, y: 0))
            river.addCurve(to: CGPoint(x: w * 0.05, y: h * 0.9),
                           control1: CGPoint(x: w * 1.15, y: h * 0.3),
                           control2: CGPoint(x: w * 0.0, y: h * 0.35))
            ctx.stroke(river, with: .color(Color(rgb: 0x0a1220)), lineWidth: 26)
            ctx.stroke(river, with: .color(lAmber.opacity(0.22)), lineWidth: 28)
            ctx.stroke(river, with: .color(Color(rgb: 0x0a1220)), lineWidth: 25)
        }
        .background(LinearGradient(colors: [lNavy, Color(rgb: 0x16263b)], startPoint: .top, endPoint: .bottom))
    }
}

/// Eine Ziffernkarte der Anzeigetafel. `p` ist der Kippfortschritt 0…1.
struct LightFlip: View {
    let digit: Int
    let p: Double
    let active: Bool
    let reduce: Bool
    private let h: CGFloat = 64

    private func half(_ top: Bool) -> some View {
        Text("\(digit)")
            .font(.system(size: 46, weight: .semibold))
            .foregroundStyle(active ? lAmber : lGold)
            .shadow(color: active ? lAmber.opacity(0.7) : .clear, radius: 6)
            .frame(maxWidth: .infinity).frame(height: h)
            .frame(height: h / 2, alignment: top ? .top : .bottom)
            .clipped()
            .background(LinearGradient(colors: top ? [Color(rgb: 0x2b2d31), Color(rgb: 0x1b1c1f)] : [Color(rgb: 0x151618), Color(rgb: 0x232427)], startPoint: .top, endPoint: .bottom))
    }

    var body: some View {
        let q = reduce ? 0 : p
        VStack(spacing: 0) { half(true); half(false) }
            .overlay(alignment: .top) {
                if q > 0 && q < 0.5 {
                    half(true).rotation3DEffect(.degrees(-q * 180), axis: (x: 1, y: 0, z: 0), anchor: .bottom, perspective: 0.6)
                }
            }
            .overlay(alignment: .bottom) {
                if q >= 0.5 && q < 1 {
                    half(false).rotation3DEffect(.degrees((1 - (q - 0.5) * 2) * 90), axis: (x: 1, y: 0, z: 0), anchor: .top, perspective: 0.6)
                }
            }
            .overlay { Rectangle().fill(.black.opacity(0.85)).frame(height: 2) }
            .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .strokeBorder(active ? lAmber : Color.white.opacity(0.08), lineWidth: active ? 2 : 1)
            }
            .shadow(color: active ? lAmber.opacity(0.45) : .black.opacity(0.4), radius: active ? 8 : 3, y: 2)
    }
}

struct LightArc: Shape {
    var from = 0.0, to = 1.0
    static func y(_ t: Double, _ h: CGFloat) -> CGFloat { h - 14 - 40 * CGFloat(sin(Double.pi * t)) }
    func path(in r: CGRect) -> Path {
        var p = Path()
        var t = from
        p.move(to: CGPoint(x: r.width * CGFloat(t), y: LightArc.y(t, r.height)))
        while t < to {
            t = min(to, t + 0.01)
            p.addLine(to: CGPoint(x: r.width * CGFloat(t), y: LightArc.y(t, r.height)))
        }
        return p
    }
}

struct LightBridgeIcon: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        let w = r.width, h = r.height
        for x in [0.0, 0.84] {
            p.addRect(CGRect(x: w * x, y: h * 0.05, width: w * 0.16, height: h * 0.6))
            p.move(to: CGPoint(x: w * x, y: h * 0.05)); p.addLine(to: CGPoint(x: w * (x + 0.08), y: h * -0.05)); p.addLine(to: CGPoint(x: w * (x + 0.16), y: h * 0.05))
        }
        p.move(to: CGPoint(x: w * 0.16, y: h * 0.5)); p.addLine(to: CGPoint(x: w * 0.84, y: h * 0.5))
        for k in 0..<2 {
            let x0 = w * (0.16 + 0.34 * Double(k)), x1 = x0 + w * 0.34
            p.move(to: CGPoint(x: x0, y: h * 0.95))
            p.addQuadCurve(to: CGPoint(x: x1, y: h * 0.95), control: CGPoint(x: (x0 + x1) / 2, y: h * 0.3))
        }
        return p
    }
}

struct LightTowerIcon: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        let w = r.width, h = r.height
        p.addRect(CGRect(x: w * 0.22, y: h * 0.38, width: w * 0.56, height: h * 0.62))
        p.move(to: CGPoint(x: w * 0.18, y: h * 0.38)); p.addLine(to: CGPoint(x: w * 0.5, y: 0)); p.addLine(to: CGPoint(x: w * 0.82, y: h * 0.38))
        p.move(to: CGPoint(x: w * 0.38, y: h)); p.addLine(to: CGPoint(x: w * 0.38, y: h * 0.78))
        p.addQuadCurve(to: CGPoint(x: w * 0.62, y: h * 0.78), control: CGPoint(x: w * 0.5, y: h * 0.58))
        p.addLine(to: CGPoint(x: w * 0.62, y: h))
        return p
    }
}

// MARK: - Szenen

extension Study {
    @ViewBuilder var lightScene: some View {
        switch i {
        case 1: lightNight
        case 6: lightSun
        default: lightStars
        }
    }

    // MARK: 02 · Nachtzug

    var lightNight: some View {
        ScrollView {
            VStack(spacing: 0) {
                lightNightHero
                lightNightBoard.padding(.horizontal, 12).padding(.top, -46)
                lightNightList
            }
        }
    }

    var lightNightHero: some View {
        ZStack(alignment: .topLeading) {
            city(310).frame(maxWidth: .infinity)
                .overlay {
                    LinearGradient(stops: [
                        .init(color: lNavy.opacity(0.92), location: 0),
                        .init(color: lNavy.opacity(0.3), location: 0.4),
                        .init(color: .clear, location: 0.7),
                        .init(color: lNavy.opacity(0.75), location: 1)], startPoint: .top, endPoint: .bottom)
                }
            LightRain(paused: reduce).allowsHitTesting(false)
            VStack(alignment: .leading, spacing: 0) {
                Text("Album").font(.system(size: 24, weight: .regular)).foregroundStyle(lGold.opacity(0.75))
                Text(trip.title).lineLimit(1).minimumScaleFactor(0.28).font(.system(size: 56, weight: .bold)).foregroundStyle(lGold)
            }
            .padding(.leading, 26).padding(.top, 30)
        }
        .frame(height: 310).clipped()
    }

    func lightFlipCard(_ d: Int) -> some View {
        let live = d == day + 1
        let g = DragGesture(minimumDistance: 4)
            .updating($lightDrag) { value, state, _ in state = value.translation }
            .onEnded { v in
                if v.translation.height > 32 { select(d) }
            }
        return LightFlip(digit: d + 4, p: live ? lightClamp(Double(lightDrag.height) / 64) : 0, active: d == day, reduce: reduce)
            .onTapGesture { select(d) }
            .highPriorityGesture(g, including: live ? .all : .subviews)
            .accessibilityElement()
            .accessibilityLabel("\(d + 4). Oktober")
            .accessibilityAddTraits(d == day ? [.isButton, .isSelected] : .isButton)
            .accessibilityAction { select(d) }
    }

    var lightNightBoard: some View {
        HStack(spacing: 6) {
            ForEach(0..<6) { d in lightFlipCard(d) }
            Text("Oktober").font(.system(size: 15, weight: .semibold)).foregroundStyle(lGold)
                .lineLimit(1).minimumScaleFactor(0.6).frame(width: 60)
        }
        .padding(.horizontal, 10).padding(.vertical, 12)
        .background {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(LinearGradient(colors: [Color(rgb: 0x2a2a2c), Color(rgb: 0x141416)], startPoint: .top, endPoint: .bottom))
                .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(lGold.opacity(0.18), lineWidth: 1))
                .shadow(color: .black.opacity(0.5), radius: 10, y: 6)
        }
    }

    var lightNightList: some View {
        let rowH: CGFloat = 80
        return ZStack(alignment: .topLeading) {
            LightNightMap().overlay { LinearGradient(colors: [lNavy, .clear], startPoint: .top, endPoint: .init(x: 0.5, y: 0.25)) }
            // goldene Linie – läuft erst nach dem Aufschlag zum ersten Halt
            LightNightLine(rowH: rowH).id(day)
                .padding(.leading, 89 - 2).padding(.top, 32)
            VStack(spacing: 0) {
                ForEach(0..<3) { n in
                    Button { withAnimation(motion) { stop = n } } label: {
                        HStack(spacing: 0) {
                            Text(lightTimes[n]).font(.system(size: 17, weight: .medium)).monospacedDigit()
                                .foregroundStyle(lGold.opacity(n == stop ? 1 : 0.7)).frame(width: 56, alignment: .trailing)
                            ZStack {
                                Circle().fill(lNavy).frame(width: 22)
                                Circle().strokeBorder(lAmber, lineWidth: 3).frame(width: 22)
                                if n == stop { Circle().fill(lAmber).frame(width: 10).matchedGeometryEffect(id: "station", in: ns) }
                            }
                            .shadow(color: lAmber.opacity(n == stop ? 0.9 : 0.35), radius: n == stop ? 8 : 4)
                            .frame(width: 34)
                            VStack(alignment: .leading, spacing: 5) {
                                Text(stops[places[n]]).font(.system(size: 23, weight: .semibold)).foregroundStyle(lGold)
                                    .lineLimit(1).minimumScaleFactor(0.7)
                                HStack(spacing: 10) {
                                    if n == 0 { Image(systemName: "airplane") }
                                    Image(systemName: "tram.fill")
                                }.font(.system(size: 16)).foregroundStyle(lAmber.opacity(0.9))
                            }
                            Spacer(minLength: 0)
                        }
                        .frame(height: rowH).padding(.leading, 16).contentShape(Rectangle())
                    }
                    .accessibilityLabel(lightTimes[n] + " " + stops[places[n]])
                }
            }
            .padding(.top, -8)
            Button { route = true } label: {
                VStack(spacing: 1) {
                    Image(systemName: "map").font(.system(size: 24, weight: .regular))
                    Text("Karte").font(.system(size: 13, weight: .medium))
                }
                .foregroundStyle(Color(rgb: 0x2b1c05)).frame(width: 66, height: 66)
                .background(Circle().fill(LinearGradient(colors: [Color(rgb: 0xffe3a0), lAmber], startPoint: .top, endPoint: .bottom)))
                .shadow(color: lAmber.opacity(0.65), radius: 14)
            }
            .accessibilityLabel("Route auf der Karte")
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
            .padding(.trailing, 22).padding(.bottom, 26)
        }
        .frame(height: rowH * 3 + 44)
    }

    // MARK: 07 · Sonnenlinse

    func lightDial(_ w: CGFloat) -> some View {
        let cell = w / 7
        let tl = 0.12 + 0.76 * fraction
        let ts = min(0.96, tl + 0.1)
        let te = min(0.99, ts + 0.22)
        let H: CGFloat = 118
        func ay(_ t: Double) -> CGFloat { LightArc.y(t, H) }
        return ZStack(alignment: .topLeading) {
            LightArc().stroke(sBrown.opacity(0.22), lineWidth: 2)
            LightArc(from: 0, to: ts).stroke(LinearGradient(colors: [Color(rgb: 0xc4673a), sSun], startPoint: .leading, endPoint: .trailing), lineWidth: 2.5)
            LightArc(from: ts, to: te).stroke(sSun.opacity(0.85), style: StrokeStyle(lineWidth: 7, lineCap: .round))
                .shadow(color: sSun.opacity(0.6), radius: 5)
            Circle().fill(Color(rgb: 0xf7bd4f)).frame(width: 14).overlay(Circle().strokeBorder(.white.opacity(0.7), lineWidth: 1.5))
                .position(x: w * te, y: ay(te))
            ForEach(0..<14) { k in
                let t = Double(k) / 14 + 0.5 / 14
                let major = k % 2 == 0
                let sel = major && k / 2 == day
                let len: CGFloat = sel ? 20 : major ? 11 : 6
                Rectangle().fill(sel ? sBrown : sBrown.opacity(major ? 0.4 : 0.22))
                    .frame(width: sel ? 2.5 : 1.5, height: len)
                    .position(x: w * t, y: ay(t) - len / 2 - 2)
            }
            ForEach(0..<6) { d in
                Text("\(d + 4)")
                    .font(.system(size: d == day ? 32 : 20, weight: d == day ? .bold : .regular))
                    .foregroundStyle(d == day ? sBrown : sBrown.opacity(0.62))
                    .position(x: cell * (Double(d) + 0.5) + 0, y: 24)
            }
            Text("Oktober").font(.system(size: 17)).foregroundStyle(sBrown.opacity(0.65)).lineLimit(1).minimumScaleFactor(0.6)
                .frame(width: cell).position(x: cell * 6.5, y: 24)
            // Sonne mit Strahlen
            ZStack {
                ForEach(0..<8) { k in
                    Capsule().fill(Color(rgb: 0xf3a52e)).frame(width: 3, height: 9)
                        .offset(y: -23).rotationEffect(.degrees(Double(k) * 45))
                }
                Circle().fill(RadialGradient(colors: [Color(rgb: 0xffe48a), sSun], center: .center, startRadius: 2, endRadius: 18)).frame(width: 34)
            }
            .shadow(color: sSun.opacity(0.9), radius: 10)
            .position(x: w * ts, y: ay(ts) - 4)
        }
        .frame(width: w, height: H)
    }

    var lightHourText: String { "\(9 + Int((9 * fraction).rounded())) Uhr" }

    var lightSunControl: some View {
        GeometryReader { g in
            let w = g.size.width
            let lcx = w * (0.12 + 0.76 * fraction)
            let lens = DragGesture(minimumDistance: 4, coordinateSpace: .named("lightDial"))
                .onChanged { v in
                    let f = lightClamp((Double(v.location.x / w) - 0.12) / 0.76)
                    fraction = f
                    let hour = 9 + (9 * f).rounded()
                    let s = hour >= 15 ? 2 : hour >= 11 ? 1 : 0
                    if s != stop { stop = s }
                }
            ZStack(alignment: .topLeading) {
                lightDial(w)
                // Linse
                ZStack {
                    Circle().fill(sCream)
                    lightDial(w).offset(x: w / 2 - lcx, y: 7).scaleEffect(1.45)
                }
                .frame(width: 100, height: 100).clipShape(Circle())
                .overlay { Circle().fill(RadialGradient(colors: [.white.opacity(0.3), .clear], center: .init(x: 0.3, y: 0.25), startRadius: 2, endRadius: 60)) }
                .overlay { Circle().strokeBorder(LinearGradient(colors: [.white, Color(rgb: 0x9a9690), .white.opacity(0.9), Color(rgb: 0x77736d)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 5) }
                .shadow(color: .black.opacity(0.28), radius: 8, y: 5)
                .accessibilityElement()
                .accessibilityLabel("Sonnenlinse")
                .accessibilityValue(lightHourText)
                .accessibilityAdjustableAction { dir in
                    fraction = lightClamp(fraction + (dir == .increment ? 0.1 : -0.1))
                    let hour = 9 + (9 * fraction).rounded()
                    stop = hour >= 15 ? 2 : hour >= 11 ? 1 : 0
                }
                .position(x: lcx, y: 56)
                .allowsHitTesting(false)
                Color.clear
                    .frame(width: w, height: 74)
                    .contentShape(Rectangle())
                    .position(x: w / 2, y: 81)
                    .highPriorityGesture(lens)
                    .accessibilityHidden(true)
                HStack(spacing: 0) {
                    ForEach(0..<6) { d in
                        Button { select(d) } label: {
                            Color.clear.frame(width: w / 7, height: 44).contentShape(Rectangle())
                        }
                        .accessibilityLabel("\(d + 4). Oktober")
                        .accessibilityAddTraits(d == day ? .isSelected : [])
                    }
                }
                .padding(.leading, w / 14)
                Text(lightHourText).font(.system(size: 12, weight: .semibold)).foregroundStyle(sBrown.opacity(0.55))
                    .position(x: w - 40, y: 84)
            }
            .coordinateSpace(name: "lightDial")
        }
        .frame(height: 118)
        .sensoryFeedback(.selection, trigger: stop)
    }

    func lightOutlined(_ s: String, _ size: CGFloat, _ fill: Color, _ edge: Color) -> some View {
        ZStack {
            Text(s).foregroundStyle(edge).offset(y: 5)
            ForEach(0..<8) { k in
                Text(s).foregroundStyle(edge)
                    .offset(x: CGFloat(cos(Double(k) * Double.pi / 4)) * 3, y: CGFloat(sin(Double(k) * Double.pi / 4)) * 3)
            }
            Text(s).foregroundStyle(fill)
        }
        .font(.system(size: size, weight: .black, design: .serif)).lineLimit(1).minimumScaleFactor(0.3)
    }

    var lightSunHero: some View {
        let sunX = 0.12 + 0.76 * fraction
        let dusk = lightClamp((fraction - 0.8) / 0.15)
        return ZStack(alignment: .top) {
            city(340).frame(maxWidth: .infinity)
                .overlay {
                    LinearGradient(colors: [lightMix(0xf2b79b, 0xe0583a, fraction).opacity(0.75), lightMix(0xf6c27a, 0xf08a3c, fraction).opacity(0.3), .clear],
                                   startPoint: .top, endPoint: .init(x: 0.5, y: 0.7))
                }
                .overlay {
                    Canvas { ctx, size in
                        for k in 0..<16 {
                            let y = size.height * (0.68 + 0.26 * lightRand(k, 1))
                            let wd = 10 + 34 * lightRand(k, 2)
                            let x = size.width * (sunX + (lightRand(k, 3) - 0.5) * 0.5)
                            ctx.fill(Path(roundedRect: CGRect(x: x - wd / 2, y: y, width: wd, height: 2.5), cornerRadius: 1.2),
                                     with: .color(Color(rgb: 0xffe3a0).opacity(0.55)))
                        }
                    }
                }
                .overlay(alignment: .topLeading) {
                    Circle().fill(Color(rgb: 0xffd37a)).frame(width: 9).blur(radius: 2.5)
                        .shadow(color: Color(rgb: 0xffc060), radius: 10)
                        .opacity(dusk).padding(.leading, 44).padding(.top, 238)
                }
            VStack(spacing: -6) {
                lightOutlined("Album", 28, Color(rgb: 0xfff3dc), Color(rgb: 0xc4533a))
                lightOutlined(trip.title, trip.title.count > 6 ? 48 : 84, Color(rgb: 0xfff3dc), Color(rgb: 0xb23f2a))
            }
            .padding(.top, 44)
        }
        .frame(height: 340)
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .padding(.horizontal, 16)
    }

    var lightSunList: some View {
        ZStack(alignment: .topLeading) {
            VStack(spacing: 0) {
                ForEach(0..<3) { n in
                    Button { withAnimation(motion) { stop = n; fraction = [0, 2.0/9, 6.0/9][n] } } label: {
                        HStack(spacing: 16) {
                            badge(places[n]).frame(width: 52, height: 52).clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                            VStack(alignment: .leading, spacing: 1) {
                                Text(lightTimes[n]).font(.system(size: 17)).monospacedDigit().foregroundStyle(sBrown.opacity(0.6))
                                Text(stops[places[n]]).font(.system(size: 24, weight: .bold))
                                    .foregroundStyle(n == stop ? sRed : sBrown).lineLimit(1).minimumScaleFactor(0.7)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(.vertical, 14).contentShape(Rectangle())
                    }
                    .accessibilityLabel(lightTimes[n] + " " + stops[places[n]])
                    if n < 2 { Rectangle().fill(sBrown.opacity(0.16)).frame(height: 1).padding(.leading, 68) }
                }
            }
            .padding(.horizontal, 20)
            Button { route = true } label: {
                VStack(spacing: 2) {
                    Image(systemName: "map").font(.system(size: 26))
                    Text("Karte").font(.system(size: 14, weight: .medium))
                }
                .foregroundStyle(Color(rgb: 0xfff3dc)).frame(width: 70, height: 70)
                .background(Circle().fill(Color(rgb: 0xc4472c)))
                .overlay(Circle().strokeBorder(sSun, lineWidth: 3))
                .shadow(color: .black.opacity(0.25), radius: 8, y: 4)
            }
            .accessibilityLabel("Route auf der Karte")
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
            .padding(.trailing, 22).padding(.bottom, 4)
        }
        .id(day)
        .transition(reduce ? .opacity : .opacity.combined(with: .move(edge: .trailing)))
        .frame(height: 3 * 84 + 8)
    }

    var lightSun: some View {
        ScrollView {
            VStack(spacing: 6) {
                lightSunHero
                lightSunControl.padding(.horizontal, 14).padding(.top, 2)
                lightSunList
            }
            .padding(.top, 6).padding(.bottom, 20)
        }
    }

    // MARK: 10 · Sternenkarte

    func lightStarPoint(_ k: Int) -> CGPoint {
        CGPoint(x: 0.04 + 0.92 * lightRand(k, 1), y: 0.05 + 0.6 * lightRand(k, 2))
    }

    var lightSky: some View {
        let a = (day * 5 + 3) % 26, b = (day * 7 + 11) % 26, c = (day * 3 + 19) % 26
        let tri = [a, b == a ? (b + 1) % 26 : b, c == a || c == b ? (c + 2) % 26 : c]
        return ZStack {
            city(205).frame(maxWidth: .infinity)
                .overlay { LinearGradient(colors: [cNavy.opacity(0.75), .clear, cNavy.opacity(0.6)], startPoint: .top, endPoint: .bottom) }
            TimelineView(.animation(minimumInterval: 1.0 / 20, paused: reduce)) { tl in
                Canvas { ctx, size in
                    let t = tl.date.timeIntervalSinceReferenceDate
                    for k in 0..<26 {
                        let p = lightStarPoint(k)
                        let tw = reduce ? 1 : 0.6 + 0.4 * sin(t * (0.8 + lightRand(k, 3)) + Double(k))
                        let r = (tri.contains(k) ? 4.5 : 1 + 1.6 * lightRand(k, 4)) as Double
                        let rect = CGRect(x: p.x * size.width - r, y: p.y * size.height - r, width: 2 * r, height: 2 * r)
                        if tri.contains(k) {
                            ctx.fill(LightSpark().path(in: rect.insetBy(dx: -3, dy: -3)), with: .color(cBright))
                        } else {
                            ctx.fill(Path(ellipseIn: rect), with: .color(cGold.opacity(0.85 * tw)))
                        }
                    }
                }
            }
            LightDraw(pts: tri.map { lightStarPoint($0) }, color: cBright, width: 1.4).id(day)
        }
        .frame(height: 205).clipped()
    }

    var lightStars: some View {
        ScrollView {
            VStack(spacing: 0) {
                Text("Album").font(.system(size: 17, weight: .semibold)).foregroundStyle(cGold).padding(.top, 6)
                HStack(spacing: 14) {
                    LightSpark().fill(cBright).frame(width: 16, height: 16)
                    Text(trip.title).lineLimit(1).minimumScaleFactor(0.28).font(.system(size: 58, weight: .regular, design: .serif)).foregroundStyle(cBright)
                    LightSpark().fill(cBright).frame(width: 12, height: 12)
                }
                .padding(.top, 14).padding(.bottom, 8)
                lightSky
                lightStarDial.padding(.top, -6)
            }
        }
    }

    var lightStarDial: some View {
        GeometryReader { g in lightStarDialBody(g.size.width) }
            .frame(height: 540)
    }

    func lightStarDialBody(_ w: CGFloat) -> some View {
        let R = w * 1.15, topY: CGFloat = 40, cy = topY + R, cx = w / 2
            let Rn = R - 30, Ri = R - 58
            func xOf(_ d: Int) -> CGFloat { w * (0.1 + 0.16 * CGFloat(d)) }
            func yAt(_ x: CGFloat) -> CGFloat { cy - sqrt(max(1, Rn * Rn - (x - cx) * (x - cx))) }
            let ringX = min(xOf(5), max(xOf(0), xOf(day) + lightDrag.width))
            let ring = DragGesture(minimumDistance: 2)
                .updating($lightDrag) { value, state, _ in state = value.translation }
                .onEnded { v in
                    let x = min(xOf(5), max(xOf(0), xOf(day) + v.translation.width))
                    let near = (0..<6).min { abs(xOf($0) - x) < abs(xOf($1) - x) } ?? day
                    select(near)
                }
            let P: [CGPoint] = [CGPoint(x: 0.40, y: 200), CGPoint(x: 0.51, y: 305), CGPoint(x: 0.44, y: 440)]
            let cl: [CGPoint] = (0..<5).map { k in
                CGPoint(x: 0.07 + 0.075 * Double(k) + 0.03 * sin(Double(day) * 2 + Double(k) * 1.7),
                        y: 0.58 + 0.07 * cos(Double(day) * 1.3 + Double(k) * 2.1))
            }
        return ZStack(alignment: .topLeading) {
                Canvas { ctx, size in
                    let disc = Path(ellipseIn: CGRect(x: cx - R, y: cy - R, width: 2 * R, height: 2 * R))
                    ctx.fill(disc, with: .linearGradient(Gradient(colors: [Color(rgb: 0x1d2860), Color(rgb: 0x0f1636)]),
                                                         startPoint: CGPoint(x: 0, y: topY), endPoint: CGPoint(x: 0, y: size.height)))
                    func circle(_ r: CGFloat) -> Path { Path(ellipseIn: CGRect(x: cx - r, y: cy - r, width: 2 * r, height: 2 * r)) }
                    ctx.stroke(circle(R), with: .color(cBright), lineWidth: 2.5)
                    ctx.stroke(circle(R - 5), with: .color(cBright.opacity(0.45)), lineWidth: 1)
                    ctx.stroke(circle(Ri), with: .color(cBright.opacity(0.9)), lineWidth: 1.5)
                    for k in -62...62 {
                        let ang = Double(k) * 0.0075
                        let len: CGFloat = k % 5 == 0 ? 12 : 6
                        var p = Path()
                        p.move(to: CGPoint(x: cx + sin(ang) * Ri, y: cy - cos(ang) * Ri))
                        p.addLine(to: CGPoint(x: cx + sin(ang) * (Ri + len), y: cy - cos(ang) * (Ri + len)))
                        ctx.stroke(p, with: .color(cGold.opacity(0.7)), lineWidth: 1)
                    }
                    for j in 1...6 { ctx.stroke(circle(Ri - 58 * CGFloat(j)), with: .color(cSlate.opacity(0.85)), lineWidth: 1) }
                    for k in -9...9 {
                        let ang = Double(k) * 0.055
                        var p = Path()
                        p.move(to: CGPoint(x: cx + sin(ang) * Ri, y: cy - cos(ang) * Ri))
                        p.addLine(to: CGPoint(x: cx + sin(ang) * (Ri - 380), y: cy - cos(ang) * (Ri - 380)))
                        ctx.stroke(p, with: .color(cSlate.opacity(0.7)), lineWidth: 1)
                    }
                }
                .frame(width: w, height: 540)
                // Nordstern
                LightSpark().fill(cBright).frame(width: 26, height: 26).shadow(color: cBright, radius: 6)
                    .position(x: cx, y: topY - 6)
                ForEach(0..<6) { d in
                    let x = xOf(d)
                    Text("\(d + 4)")
                        .font(.system(size: d == day ? 34 : 30, weight: .regular, design: .serif))
                        .foregroundStyle(d == day ? cGold : cBright)
                        .rotationEffect(.radians(asin(Double((x - cx) / Rn))))
                        .position(x: x, y: yAt(x) - 4)
                        .onTapGesture { select(d) }
                        .accessibilityLabel("\(d + 4). Oktober")
                        .accessibilityAddTraits(d == day ? [.isButton, .isSelected] : .isButton)
                .accessibilityAction { select(d) }
                }
                Text("Oktober").font(.system(size: 17)).foregroundStyle(cGold.opacity(0.85))
                    .position(x: xOf(2) + 0.08 * w, y: yAt(xOf(2)) + 32)
                // Messingring
                ZStack {
                    Circle().fill(cSlate.opacity(0.35))
                    Circle().strokeBorder(AngularGradient(colors: [Color(rgb: 0xf7dfad), Color(rgb: 0xa57c32), Color(rgb: 0xf5c668), Color(rgb: 0x8c6424), Color(rgb: 0xf7dfad)], center: .center), lineWidth: 6)
                    Circle().strokeBorder(.white.opacity(0.25), lineWidth: 1).padding(7)
                    LightSpark().fill(cBright).frame(width: 12, height: 12).offset(y: -35)
                    LightSpark().fill(cBright).frame(width: 12, height: 12).offset(y: 35)
                }
                .frame(width: 72, height: 72)
                .shadow(color: cBright.opacity(0.7), radius: 10)
                .position(x: ringX, y: yAt(ringX) - 4)
                .gesture(ring)
                .accessibilityElement().accessibilityLabel("Datumsring")
                .accessibilityValue("\(day + 4). Oktober")
                .accessibilityAdjustableAction { dir in
                    select(min(5, max(0, day + (dir == .increment ? 1 : -1))))
                }
                // Konstellation des Tages
                lightConstellation(w: w, P: P, cl: cl)
                ForEach(0..<3) { n in
                    let sel = n == stop
                    let px = P[n].x * w, py = P[n].y
                    Button { withAnimation(motion) { stop = n } } label: {
                        ZStack {
                            LightSpark().fill(cBright).frame(width: sel ? 30 : 20, height: sel ? 30 : 20)
                                .shadow(color: cBright, radius: sel ? 10 : 5)
                            Circle().fill(cBright).frame(width: 5)
                        }.frame(width: 44, height: 44).contentShape(Rectangle())
                    }
                    .position(x: px, y: py)
                    .accessibilityLabel(lightTimes[n] + " " + stops[places[n]])
                    if n < 2 {
                        HStack(spacing: 10) {
                            Group {
                                if trip.artwork == .prague && places[n] == 0 { LightBridgeIcon().stroke(cBright, style: StrokeStyle(lineWidth: 1.6, lineJoin: .round)).frame(width: 40, height: 32) }
                                else if trip.artwork == .prague && places[n] == 1 { LightTowerIcon().stroke(cBright, style: StrokeStyle(lineWidth: 1.6, lineJoin: .round)).frame(width: 30, height: 44) }
                                else { badge(places[n]) }
                            }
                            lightStopLabel(n, trailing: false)
                        }
                        .position(x: n == 0 ? px - 36 : px + 8, y: n == 0 ? py - 34 : py - 6)
                        .offset(x: n == 0 ? 80 : 52).allowsHitTesting(false)
                    } else {
                        lightStopLabel(n, trailing: true).position(x: px - 78, y: py + 12)
                    }
                }
                Button { route = true } label: {
                    VStack(spacing: 1) {
                        Image(systemName: "map").font(.system(size: 24))
                        Text("Karte").font(.system(size: 13, weight: .medium))
                    }
                    .foregroundStyle(Color(rgb: 0x2b1c05)).frame(width: 68, height: 68)
                    .background(Circle().fill(LinearGradient(colors: [Color(rgb: 0xf7dfad), Color(rgb: 0xc99a42)], startPoint: .top, endPoint: .bottom)))
                    .overlay(Circle().strokeBorder(Color(rgb: 0x7a5a20), lineWidth: 2))
                    .shadow(color: cBright.opacity(0.6), radius: 12)
                }
                .accessibilityLabel("Route auf der Karte")
                .position(x: w - 50, y: 490)
            }
            .frame(width: w, height: 540, alignment: .topLeading)
            .clipped()
    }

    func lightStopLabel(_ n: Int, trailing: Bool) -> some View {
        VStack(alignment: trailing ? .trailing : .leading, spacing: 1) {
            Text(lightTimes[n]).font(.system(size: 17, weight: .semibold)).monospacedDigit().foregroundStyle(cBright)
            Text(stops[places[n]]).font(.system(size: 19, weight: n == stop ? .semibold : .regular)).foregroundStyle(.white.opacity(0.92))
                .lineLimit(1).minimumScaleFactor(0.7)
        }
    }

    func lightConstellation(w: CGFloat, P: [CGPoint], cl: [CGPoint]) -> some View {
        let H: CGFloat = 540
        let route = [CGPoint(x: P[0].x, y: P[0].y / H), CGPoint(x: P[1].x, y: P[1].y / H), CGPoint(x: P[2].x, y: P[2].y / H)]
        let tail = cl.map { CGPoint(x: $0.x, y: $0.y * (H - 150) / H + 150 / H) } + [route[0]]
        return ZStack {
            LightDraw(pts: route, color: cBright.opacity(0.9), width: 1.3, delay: 0.5)
            LightDraw(pts: tail, color: cBright, width: 1.3)
            ForEach(0..<cl.count, id: \.self) { k in
                LightSpark().fill(cGold).frame(width: 9, height: 9)
                    .position(x: tail[k].x * w, y: tail[k].y * H)
            }
        }
        .frame(width: w, height: H)
        .id(day)
        .allowsHitTesting(false)
    }
}

/// Goldene Linie der Nachtzug-Liste: zeichnet sich nach dem Aufschlag von oben nach unten.
struct LightNightLine: View {
    let rowH: CGFloat
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var t: CGFloat = 0
    var body: some View {
        Capsule().fill(LinearGradient(colors: [lAmber, lGold.opacity(0.85)], startPoint: .top, endPoint: .bottom))
            .frame(width: 4, height: rowH * 2)
            .shadow(color: lAmber.opacity(0.7), radius: 5)
            .scaleEffect(y: t, anchor: .top)
            .onAppear {
                if reduce { t = 1 } else { withAnimation(.easeInOut(duration: 0.8).delay(0.45)) { t = 1 } }
            }
    }
}
