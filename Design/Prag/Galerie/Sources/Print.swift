import SwiftUI

// Druck-Szenen der Galerie: 2 Riso-Atlas, 4 Scrapbook, 5 Aquarell, 7 Liniennetz.
// Erwartet von außen: city(_:) und badge(_:). Eigene Helfer tragen das Präfix print.

// MARK: - Helfer

private struct PrintRide: GeometryEffect {
    var t: Double
    let at: @Sendable (Double) -> CGPoint
    var animatableData: Double { get { t } set { t = newValue } }
    func effectValue(size: CGSize) -> ProjectionTransform {
        let p = at(t)
        return ProjectionTransform(CGAffineTransform(translationX: p.x, y: p.y))
    }
}

private struct PrintBrush: Shape {
    var a: CGPoint, c: CGPoint, b: CGPoint
    var t: Double
    var animatableData: Double { get { t } set { t = newValue } }
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: a)
        p.addQuadCurve(to: b, control: c)
        return p.trimmedPath(from: 0, to: max(0.001, min(1, t)))
    }
}

private func printBezier(_ a: CGPoint, _ c: CGPoint, _ b: CGPoint, _ t: Double) -> CGPoint {
    let u = 1 - t
    return CGPoint(x: u*u*a.x + 2*u*t*c.x + t*t*b.x, y: u*u*a.y + 2*u*t*c.y + t*t*b.y)
}

private func printAlong(_ pts: [CGPoint], _ s: Double) -> CGPoint {
    var lens = [Double]()
    for k in 1..<pts.count { lens.append(hypot(pts[k].x - pts[k-1].x, pts[k].y - pts[k-1].y)) }
    var rest = max(0, min(1, s)) * lens.reduce(0, +)
    for k in 0..<lens.count {
        if rest <= lens[k] || k == lens.count - 1 {
            let f = lens[k] == 0 ? 0 : min(1, rest / lens[k])
            return CGPoint(x: pts[k].x + (pts[k+1].x - pts[k].x) * f, y: pts[k].y + (pts[k+1].y - pts[k].y) * f)
        }
        rest -= lens[k]
    }
    return pts[0]
}

// MARK: - Szenen

extension Study {
    private var painting: Bool { printDrag != nil }

    @ViewBuilder var printScene: some View {
        switch i {
        case 2: printRiso
        case 4: printScrap
        case 5: printAqua
        case 7: printLine
        default: EmptyView()
        }
    }

    private func printVisit(_ n: Int) -> Bool { done.contains(day * 10 + n) }

    private func printToggle(_ n: Int) {
        let token = day * 10 + n
        withAnimation(motion) { if !done.insert(token).inserted { done.remove(token) } }
    }

    // MARK: 2 · Riso-Atlas

    @ViewBuilder var printRiso: some View {
        let rowH: CGFloat = 66
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text("Album").font(.system(size: 22, weight: .bold)).foregroundStyle(ink)
                    .padding(.horizontal, 24).padding(.top, 8)
                ZStack(alignment: .leading) {
                    Text(trip.title).lineLimit(1).minimumScaleFactor(0.28).foregroundStyle(accent).offset(x: 3, y: 3)
                    Text(trip.title).lineLimit(1).minimumScaleFactor(0.28).foregroundStyle(ink)
                }
                .font(.system(size: 80, weight: .black)).italic().padding(.horizontal, 24)
                .padding(.top, -4).accessibilityElement(children: .ignore).accessibilityLabel(trip.title)

                city(205).padding(.horizontal, 24).padding(.top, 10)
                    .overlay {
                        city(205).padding(.horizontal, 24).colorMultiply(accent).blendMode(.multiply)
                            .opacity(painting ? 0.55 : 0).offset(x: painting ? 8 : 0, y: painting ? -4 : 0)
                            .animation(motion, value: painting).allowsHitTesting(false)
                    }

                HStack(spacing: 0) {
                    ForEach(0..<6, id: \.self) { d in
                        Button { select(d) } label: {
                            Text("\(d + 4)").font(.system(size: 20, weight: day == d ? .heavy : .regular))
                                .frame(maxWidth: .infinity).frame(height: 44)
                        }.accessibilityLabel("\(d + 4). Oktober").accessibilityAddTraits(day == d ? .isSelected : [])
                    }
                    Text("Oktober").font(.system(size: 18)).frame(width: 84, alignment: .trailing)
                }.padding(.horizontal, 24).padding(.top, 14)

                ZStack(alignment: .topLeading) {
                    VStack(spacing: 0) {
                        ForEach(0..<3, id: \.self) { n in
                            VStack(spacing: 0) {
                                Rectangle().fill(ink.opacity(0.22)).frame(height: 1)
                                Button { withAnimation(motion) { stop = n } } label: {
                                    HStack(spacing: 18) {
                                        Text(["09:00", "11:00", "15:00"][n]).font(.system(size: 18)).monospacedDigit()
                                        Text(places[n] < stops.count ? stops[places[n]] : "")
                                            .font(.system(size: 23, weight: .bold)).lineLimit(1).minimumScaleFactor(0.7)
                                        Spacer(minLength: 0)
                                        Button { printToggle(n) } label: {
                                            badge(places[n]).overlay(alignment: .topTrailing) {
                                                if printVisit(n) {
                                                    Image(systemName: "checkmark.seal.fill").foregroundStyle(accent).background(bg, in: Circle())
                                                }
                                            }
                                        }.accessibilityLabel(printVisit(n) ? "Besuch zurücknehmen" : "Als besucht markieren")
                                    }.frame(height: rowH - 1).contentShape(Rectangle())
                                }
                            }
                        }
                        Rectangle().fill(ink.opacity(0.22)).frame(height: 1)
                    }
                    // pinkes Band mit Raster-Auslauf
                    LinearGradient(stops: [.init(color: ink, location: 0), .init(color: accent, location: 0.38),
                                           .init(color: accent.opacity(0.55), location: 0.62), .init(color: accent.opacity(0), location: 1)],
                                   startPoint: .leading, endPoint: .trailing)
                        .frame(height: rowH).padding(.leading, -24).blendMode(.multiply)
                        .opacity(0.40)
                        .offset(y: (printDrag.map { min(rowH * 2.5, max(rowH * 0.5, $0.y)) } ?? (CGFloat(stop) + 0.5) * rowH) - rowH / 2 + 1)
                        .shadow(color: ink.opacity(0.18), radius: painting ? 8 : 3, y: 3)
                        .contentShape(Rectangle())
                        .highPriorityGesture(DragGesture(minimumDistance: 4, coordinateSpace: .named("printRows"))
                            .updating($printDrag) { value, state, _ in state = value.location }
                            .onEnded { value in
                                withAnimation(motion) { stop = min(2, max(0, Int(value.location.y / rowH))) }
                            })
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("Auswahlband").accessibilityValue(places[stop] < stops.count ? stops[places[stop]] : "")
                        .accessibilityAdjustableAction { dir in
                            withAnimation(motion) { stop = min(2, max(0, stop + (dir == .increment ? 1 : -1))) }
                        }
                }.coordinateSpace(name: "printRows").padding(.horizontal, 24).padding(.top, 8)

                HStack(alignment: .center) {
                    Text("Zieh das pinke Band zum zweiten Halt.").font(.footnote).foregroundStyle(ink.opacity(0.7))
                    Spacer(minLength: 12)
                    Button { route = true } label: {
                        VStack(spacing: 3) {
                            Image(systemName: "map").font(.title3)
                            Text("Karte").font(.caption.bold())
                        }.foregroundStyle(bg).frame(width: 74, height: 74)
                            .background(ink, in: Circle())
                            .background(accent, in: Circle()).shadow(color: accent, radius: 0, x: 4, y: 4)
                    }.accessibilityLabel("Route auf der Karte")
                }.padding(.horizontal, 24).padding(.top, 12).padding(.bottom, 20)
            }
        }.scrollDisabled(painting).scrollIndicators(.hidden)
    }

    // MARK: 4 · Scrapbook

    @ViewBuilder var printScrap: some View {
        let paper = Color(rgb: 0xf3e8cc)
        let hand = { (s: CGFloat) -> Font in .custom("BradleyHandITCTT-Bold", size: s) }
        ScrollView {
            GeometryReader { g in
                let w = g.size.width
                let chip = { (d: Int) -> CGPoint in CGPoint(x: 26 + CGFloat(d) * 41 + 18, y: 356) }
                let base = CGPoint(x: w * 0.64, y: 505)
                let pinned = assigned != nil
                let photoStop = assigned ?? places[2]
                let offset = printDrag ?? .zero
                let cur = pinned ? chip(2) : CGPoint(x: base.x + offset.x, y: base.y + offset.y)
                ZStack {
                    Text("Album").font(hand(34)).foregroundStyle(ink).rotationEffect(.degrees(-3)).position(x: 82, y: 46)
                    ZStack {
                        Rectangle().fill(paper).shadow(color: .black.opacity(0.18), radius: 2, y: 1)
                        Text(trip.title).lineLimit(1).minimumScaleFactor(0.28).font(.system(size: 38, weight: .bold, design: .serif)).foregroundStyle(ink)
                    }.frame(width: 118, height: 54).rotationEffect(.degrees(2))
                    .overlay(alignment: .topTrailing) {
                        Rectangle().fill(.white.opacity(0.45)).frame(width: 46, height: 18).rotationEffect(.degrees(35)).offset(x: 12, y: -4)
                    }.position(x: w - 84, y: 48)

                    // Sofortbild mit Brückenfoto
                    ZStack {
                        Rectangle().fill(.white).shadow(color: .black.opacity(0.22), radius: 4, y: 2)
                        city((w - 92) * 0.52).padding(10).padding(.bottom, 40)
                    }.frame(width: w - 72, height: (w - 92) * 0.52 + 66).rotationEffect(.degrees(-1.2))
                    .overlay(alignment: .topLeading) {
                        Rectangle().fill(paper.opacity(0.8)).frame(width: 60, height: 20).rotationEffect(.degrees(-30)).offset(x: -10, y: 4)
                    }.position(x: w / 2 - 6, y: 188)

                    // Tageszettel
                    ForEach(0..<6, id: \.self) { d in
                        Button { select(d) } label: {
                            Text("\(d + 4)").font(hand(22)).foregroundStyle(ink)
                                .frame(width: 36, height: 42)
                                .background(paper.opacity(d % 2 == 0 ? 1 : 0.8), in: Rectangle())
                                .shadow(color: .black.opacity(0.12), radius: 1, y: 1)
                                .overlay { if day == d { Circle().stroke(accent, lineWidth: 2.5).padding(-4) } }
                                .rotationEffect(.degrees(Double((d * 3) % 5) - 2))
                        }.position(chip(d)).accessibilityLabel("\(d + 4). Oktober")
                            .accessibilityAddTraits(day == d ? .isSelected : [])
                    }
                    Text("Oktober").font(hand(20)).foregroundStyle(ink).position(x: 26 + 6 * 41 + 38, y: 356)
                    if painting {
                        Circle().stroke(accent, style: StrokeStyle(lineWidth: 2, dash: [4, 3])).frame(width: 52, height: 52)
                            .position(chip(2)).transition(.opacity)
                    }

                    // Zettel Stopp 1 und 2
                    ForEach(0..<2, id: \.self) { n in
                        Button { withAnimation(motion) { stop = n } } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(["09:00", "11:00"][n]).font(hand(22))
                                Text(places[n] < stops.count ? stops[places[n]] : "").font(hand(24)).lineLimit(1).minimumScaleFactor(0.7)
                                Spacer(minLength: 0)
                                HStack { Spacer(); badge(places[n]) }
                            }.foregroundStyle(ink).padding(12)
                            .frame(width: w * 0.46, height: n == 0 ? 142 : 148, alignment: .topLeading)
                            .background(paper, in: Rectangle()).shadow(color: .black.opacity(0.16), radius: 2, y: 2)
                            .overlay(alignment: .top) {
                                if n == 0 { Rectangle().fill(.white.opacity(0.4)).frame(width: 64, height: 18).offset(y: -9) }
                                else { Circle().fill(Color(rgb: 0x9a6b3a)).frame(width: 12).offset(y: -6) }
                            }
                            .overlay { if stop == n { Rectangle().stroke(accent, lineWidth: 1.5).padding(3) } }
                            .overlay(alignment: .topTrailing) {
                                if printVisit(n) { Image(systemName: "checkmark.seal.fill").foregroundStyle(accent).padding(6) }
                            }
                        }.position(x: 22 + w * 0.23, y: n == 0 ? 470 : 628)
                        .rotationEffect(.degrees(n == 0 ? -1 : 0.8), anchor: .topLeading)
                        .accessibilityAction(named: printVisit(n) ? "Besuch zurücknehmen" : "Als besucht markieren") { printToggle(n) }
                    }

                    // freie Stelle und Notiz unter dem Abzug
                    if painting || pinned {
                        RoundedRectangle(cornerRadius: 3).stroke(ink.opacity(0.4), style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                            .frame(width: w * 0.46, height: 205).position(base).transition(.opacity)
                        VStack(alignment: .leading, spacing: 8) {
                            Capsule().fill(accent).frame(width: w * 0.34, height: 3)
                            Capsule().fill(accent).frame(width: w * 0.2, height: 3)
                        }.position(x: base.x, y: base.y + 78).transition(.opacity)
                    }

                    // loser Abzug (Stopp 3)
                    VStack(spacing: 6) {
                        ZStack {
                            LinearGradient(colors: [Color(rgb: 0xd9b27a), Color(rgb: 0x8a3a2c)], startPoint: .top, endPoint: .bottom)
                            if trip.artwork == .prague, photoStop == 2, let photo = UIImage(named: "05-badge-2.png") { Image(uiImage: photo).resizable().scaledToFill() } else { badge(photoStop) }
                        }.frame(width: w * 0.46 - 20, height: w * 0.46 - 26).clipped()
                        Text("15:00 " + stops[photoStop])
                            .font(hand(19)).foregroundStyle(ink).lineLimit(1).minimumScaleFactor(0.6)
                    }.padding(10).padding(.bottom, 6).frame(width: w * 0.46)
                    .background(.white, in: Rectangle())
                    .shadow(color: .black.opacity(painting ? 0.35 : 0.2), radius: painting ? 12 : 4, y: painting ? 8 : 2)
                    .scaleEffect(pinned ? 0.17 : painting ? 1.06 : 1)
                    .rotationEffect(.degrees(pinned ? 0 : 6 + Double(offset.x) * 0.04))
                    .position(cur)
                    .gesture(DragGesture(minimumDistance: 4)
                        .updating($printDrag) { v, state, _ in
                            if !pinned { state = CGPoint(x: v.translation.width, y: v.translation.height) }
                        }
                        .onEnded { v in
                            guard !pinned else { return }
                            let c = CGPoint(x: base.x + v.translation.width, y: base.y + v.translation.height)
                            let hit = hypot(c.x - chip(2).x, c.y - chip(2).y) < 60
                            if hit { withAnimation(motion) { assigned = photoStop } }
                        })
                    .onTapGesture { if pinned { withAnimation(motion) { assigned = nil } } }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(pinned ? "Foto auf die 6 geheftet" : "Foto vom dritten Halt")
                    .accessibilityValue(stops[photoStop])
                    .accessibilityAction(named: pinned ? "Foto lösen" : "An den 6. Oktober heften") {
                        withAnimation(motion) { assigned = pinned ? nil : photoStop }
                    }

                    Button { route = true } label: {
                        VStack(spacing: 2) {
                            Image(systemName: "map").font(.title3)
                            Text("Karte").font(hand(16))
                        }.foregroundStyle(ink).frame(width: 78, height: 78)
                            .background(paper, in: Circle()).overlay(Circle().stroke(ink.opacity(0.5), style: StrokeStyle(lineWidth: 1.5, dash: [2, 3])).padding(5))
                            .shadow(color: .black.opacity(0.2), radius: 3, y: 2)
                    }.position(x: w - 62, y: 662).accessibilityLabel("Route auf der Karte")
                }.frame(width: w, height: 720)
            }.frame(height: 720)
        }.scrollDisabled(painting).scrollIndicators(.hidden)
    }

    // MARK: 5 · Aquarell

    @ViewBuilder var printAqua: some View {
        let sand = Color(rgb: 0xd8bb89), blue = Color(rgb: 0x235d89), brown = Color(rgb: 0x393020)
        let rowH: CGFloat = 76
        ScrollView {
            VStack(spacing: 0) {
                Text("Album").font(.custom("SnellRoundhand-Bold", size: 58)).foregroundStyle(brown).padding(.top, 10)
                Text(trip.title).lineLimit(1).minimumScaleFactor(0.28).font(.system(size: 30, weight: .regular)).foregroundStyle(brown.opacity(0.75)).padding(.top, -6)
                city(264).padding(.horizontal, 12).padding(.top, 10)
                    .mask(LinearGradient(stops: [.init(color: .black, location: 0.78), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom))

                HStack(spacing: 4) {
                    ForEach(0..<6, id: \.self) { d in
                        Button { select(d) } label: {
                            Text("\(d + 4)").font(.system(size: 21, weight: day == d ? .semibold : .regular)).foregroundStyle(brown)
                                .frame(maxWidth: 42).frame(height: 44)
                                .background { if day == d { Circle().fill(brown.opacity(0.12)).matchedGeometryEffect(id: "date", in: ns) } }
                        }.accessibilityLabel("\(d + 4). Oktober").accessibilityAddTraits(day == d ? .isSelected : [])
                    }
                    Text("Oktober").font(.system(size: 18)).foregroundStyle(brown.opacity(0.7)).padding(.leading, 6)
                }.padding(.top, 14)

                GeometryReader { g in
                    let w = g.size.width
                    let a = CGPoint(x: w - 40, y: 30), b = CGPoint(x: w * 0.56, y: rowH + 38)
                    let c = CGPoint(x: w * 0.55, y: 4)
                    let vx = b.x - a.x, vy = b.y - a.y
                    let progress: (CGPoint) -> Double = { point in
                        let projection = ((point.x - a.x) * vx + (point.y - a.y) * vy) / (vx * vx + vy * vy)
                        return Double(min(1, max(0, projection)))
                    }
                    let p = printDrag.map(progress) ?? (stop == 1 ? 1 : 0)
                    ZStack(alignment: .topLeading) {
                        ForEach(0..<3, id: \.self) { n in
                            RoundedRectangle(cornerRadius: 22).fill(sand.opacity(0.42)).blur(radius: 5)
                                .frame(width: w * 0.7, height: rowH - 14).offset(x: 44, y: CGFloat(n) * rowH + 7)
                        }
                        // Pinselzug hinter der Schrift: Ränder laufen aus, Mitte bleibt blau
                        PrintBrush(a: a, c: c, b: b, t: p).stroke(blue.opacity(0.28), style: StrokeStyle(lineWidth: 26, lineCap: .round)).blur(radius: 5)
                        PrintBrush(a: a, c: c, b: b, t: p).stroke(blue.opacity(0.5), style: StrokeStyle(lineWidth: 15, lineCap: .round)).blur(radius: 1.5)
                        PrintBrush(a: a, c: c, b: b, t: p).stroke(blue.opacity(0.9), style: StrokeStyle(lineWidth: 5, lineCap: .round))
                        Circle().stroke(blue.opacity(0.75), lineWidth: 3).blur(radius: 1).frame(width: 36, height: 36)
                            .position(b).opacity(p > 0.9 && !painting ? 1 : 0)
                        VStack(spacing: 0) {
                            ForEach(0..<3, id: \.self) { n in
                                HStack(spacing: 12) {
                                    Button { printToggle(n) } label: {
                                        badge(places[n]).overlay(alignment: .bottomTrailing) {
                                            if printVisit(n) { Image(systemName: "checkmark.seal.fill").foregroundStyle(blue).background(.white, in: Circle()) }
                                        }
                                    }.accessibilityLabel(printVisit(n) ? "Besuch zurücknehmen" : "Als besucht markieren")
                                    Button { withAnimation(motion) { stop = n } } label: {
                                        VStack(alignment: .leading, spacing: 0) {
                                            Text(["09:00", "11:00", "15:00"][n]).font(.system(size: 18)).foregroundStyle(brown.opacity(0.75))
                                            Text(places[n] < stops.count ? stops[places[n]] : "")
                                                .font(.custom("Noteworthy-Bold", size: 25)).foregroundStyle(brown).lineLimit(1).minimumScaleFactor(0.7)
                                        }.contentShape(Rectangle())
                                    }
                                    Spacer(minLength: 0)
                                }.frame(height: rowH)
                            }
                        }
                        // Tropfen
                        Circle().fill(RadialGradient(colors: [blue, blue.opacity(0.75)], center: .center, startRadius: 0, endRadius: 16))
                            .frame(width: 30, height: 30).shadow(color: blue.opacity(0.4), radius: 4, y: 2)
                            .offset(x: -15, y: -15)
                            .modifier(PrintRide(t: p, at: { t in printBezier(a, c, b, t) }))
                            .scaleEffect(painting ? 1.15 : 1)
                            .gesture(DragGesture(minimumDistance: 2, coordinateSpace: .named("printAqua"))
                                .updating($printDrag) { value, state, _ in state = value.location }
                                .onEnded { value in
                                    let released = progress(value.location)
                                    withAnimation(motion) {
                                        if released >= 0.7 { stop = 1 }
                                        if released <= 0.3 { stop = 0 }
                                    }
                                })
                            .accessibilityLabel("Tropfen").accessibilityValue(stops[places[stop]])
                            .accessibilityAction(named: stop == 1 ? "Zum ersten Halt" : "Zum zweiten Halt ziehen") {
                                withAnimation(motion) { stop = stop == 1 ? 0 : 1 }
                            }
                    }.coordinateSpace(name: "printAqua")
                }.frame(height: rowH * 3).padding(.horizontal, 24).padding(.top, 6)

                HStack(alignment: .center) {
                    Text("Zieh den blauen Tropfen zum zweiten Halt.").font(.footnote).foregroundStyle(brown.opacity(0.7))
                    Spacer(minLength: 12)
                    Button { route = true } label: {
                        VStack(spacing: 3) {
                            Image(systemName: "map").font(.title3)
                            Text("Karte").font(.caption.bold())
                        }.foregroundStyle(.white).frame(width: 76, height: 76)
                        .background(RadialGradient(colors: [blue.opacity(0.85), blue], center: .topLeading, startRadius: 0, endRadius: 80), in: Circle())
                        .shadow(color: blue.opacity(0.35), radius: 8, y: 4)
                    }.accessibilityLabel("Route auf der Karte")
                }.padding(.horizontal, 24).padding(.top, 8).padding(.bottom, 20)
            }
            .background(alignment: .top) {
                ZStack {
                    Ellipse().fill(sand.opacity(0.55)).frame(width: 320, height: 210).offset(x: -60, y: 60)
                    Ellipse().fill(blue.opacity(0.22)).frame(width: 230, height: 150).offset(x: 80, y: 20)
                    Ellipse().fill(sand.opacity(0.4)).frame(width: 260, height: 160).offset(x: 40, y: 290)
                }.blur(radius: 28).allowsHitTesting(false)
            }
        }.scrollDisabled(painting).scrollIndicators(.hidden)
    }

    // MARK: 7 · Liniennetz

    @ViewBuilder var printLine: some View {
        let red = Color(rgb: 0xc62a19), yellow = Color(rgb: 0xf6ba19)
        let rowH: CGFloat = 76
        let x0: CGFloat = 72, len: CGFloat = 170
        let pts = [CGPoint(x: x0, y: rowH), CGPoint(x: x0 + len, y: rowH), CGPoint(x: x0 + len, y: rowH + 10),
                   CGPoint(x: x0, y: rowH + 10), CGPoint(x: x0, y: rowH * 1.5)]
        let total = Double(len + 10 + len + rowH * 0.5 - 10)
        let sk = Double(len) / total
        let progress: (CGPoint) -> Double = { point in
            let x = min(len, max(0, point.x - x0))
            if point.y < rowH + 5 { return Double(x) / total }
            let back = x < 12 ? min(rowH * 0.5 - 10, max(0, point.y - rowH - 10)) : 0
            return Double(len + 10 + (len - x) + back) / total
        }
        let s = printDrag.map(progress) ?? (stop >= 1 ? 1 : 0)
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text("Album").font(.system(size: 22)).padding(.horizontal, 24).padding(.top, 8)
                Text(trip.title).lineLimit(1).minimumScaleFactor(0.28).font(.system(size: 76, weight: .black)).padding(.horizontal, 24).padding(.top, -4)
                city(215).padding(.horizontal, 24).padding(.top, 8)

                HStack(spacing: 0) {
                    ForEach(0..<6, id: \.self) { d in
                        Button { select(d) } label: {
                            Text("\(d + 4)").font(.system(size: 20, weight: day == d ? .bold : .regular))
                                .foregroundStyle(day == d ? Color.white : ink)
                                .frame(maxWidth: 42).frame(height: 44)
                                .background { if day == d { Circle().fill(red).matchedGeometryEffect(id: "date", in: ns) } }
                                .frame(maxWidth: .infinity)
                        }.accessibilityLabel("\(d + 4). Oktober").accessibilityAddTraits(day == d ? .isSelected : [])
                    }
                    Text("Oktober").font(.system(size: 18)).frame(width: 84, alignment: .trailing)
                }.padding(.horizontal, 24).padding(.top, 12)

                ZStack(alignment: .topLeading) {
                    // Hairlines
                    VStack(spacing: 0) {
                        ForEach(0..<4, id: \.self) { _ in
                            Rectangle().fill(ink.opacity(0.18)).frame(height: 1)
                            Spacer(minLength: 0).frame(height: rowH - 1)
                        }
                    }.frame(height: rowH * 3 + 1, alignment: .top).clipped()
                    // ein durchgehendes Gleis
                    Path { p in p.move(to: CGPoint(x: x0, y: rowH * 0.5)); p.addLine(to: CGPoint(x: x0, y: rowH - 8))
                        p.addQuadCurve(to: CGPoint(x: x0 + 8, y: rowH), control: CGPoint(x: x0, y: rowH))
                        p.addLine(to: CGPoint(x: x0 + len, y: rowH)) }
                        .stroke(red, style: StrokeStyle(lineWidth: 6, lineCap: .round, lineJoin: .round))
                    Path { p in p.move(to: CGPoint(x: x0 + len, y: rowH + 10)); p.addLine(to: CGPoint(x: x0 + 10, y: rowH + 10))
                        p.addQuadCurve(to: CGPoint(x: x0, y: rowH + 20), control: CGPoint(x: x0, y: rowH + 10))
                        p.addLine(to: CGPoint(x: x0, y: rowH * 1.5)) }
                        .stroke(yellow, style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
                    Path { p in p.move(to: CGPoint(x: x0, y: rowH * 1.5)); p.addLine(to: CGPoint(x: x0, y: rowH * 3)) }
                        .stroke(ink, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                    VStack(spacing: 0) {
                        ForEach(0..<3, id: \.self) { n in
                            Button { withAnimation(motion) { stop = n } } label: {
                                HStack(spacing: 0) {
                                    Text(["09:00", "11:00", "15:00"][n]).font(.system(size: 16)).monospacedDigit()
                                        .foregroundStyle(ink.opacity(0.6)).frame(width: 54, alignment: .leading)
                                    ZStack {
                                        Circle().fill(n == 0 ? red : n == 1 ? yellow : ink).frame(width: n == stop ? 24 : 20)
                                        if n == 2 { Circle().fill(red).frame(width: 10) }
                                        if n == 1 && stop >= 1 { Circle().stroke(yellow.opacity(0.5), lineWidth: 5).frame(width: 30) }
                                    }.frame(width: 36)
                                    Text(places[n] < stops.count ? stops[places[n]] : "")
                                        .font(.system(size: 22, weight: n == stop ? .bold : .semibold)).lineLimit(1).minimumScaleFactor(0.7)
                                        .padding(.leading, 6)
                                    Spacer(minLength: 0)
                                }.frame(height: rowH).contentShape(Rectangle())
                            }
                        }
                    }
                    // weißer Kern
                    Circle().fill(.white).overlay(Circle().stroke(s > sk ? yellow : red, lineWidth: 5))
                        .shadow(color: (s > sk ? yellow : red).opacity(0.7), radius: 7)
                        .frame(width: 20, height: 20).offset(x: -10, y: -10)
                        .padding(12).contentShape(Circle()).padding(-12)
                        .modifier(PrintRide(t: s, at: { t in printAlong(pts, t) }))
                        .gesture(DragGesture(minimumDistance: 1, coordinateSpace: .named("printLine"))
                            .updating($printDrag) { value, state, _ in state = value.location }
                            .onEnded { value in
                                let reached = progress(value.location) >= sk * 0.85
                                withAnimation(motion) { stop = reached ? 1 : 0 }
                            })
                        .accessibilityLabel("Zug").accessibilityValue(stop >= 1 ? "Umstieg in der Kehre" : "Abfahrt am ersten Halt")
                        .accessibilityAction(named: stop >= 1 ? "Zum ersten Halt" : "Zum zweiten Halt fahren") {
                            withAnimation(motion) { stop = stop >= 1 ? 0 : 1 }
                        }
                }.coordinateSpace(name: "printLine").frame(height: rowH * 3 + 1)
                .overlay(alignment: .bottomTrailing) {
                    Button { route = true } label: {
                        VStack(spacing: 3) {
                            Image(systemName: "map").font(.title3)
                            Text("Karte").font(.caption.bold())
                        }.foregroundStyle(.white).frame(width: 78, height: 78)
                            .background(red, in: Circle()).shadow(color: red.opacity(0.4), radius: 8, y: 5)
                    }.offset(y: 22).accessibilityLabel("Route auf der Karte")
                }.padding(.horizontal, 24).padding(.top, 10)

                Text("Zieh den weißen Kern auf der roten Strecke nach rechts.").font(.footnote).foregroundStyle(ink.opacity(0.65))
                    .padding(.horizontal, 24).padding(.top, 34).padding(.bottom, 16)
            }
        }.scrollDisabled(painting).scrollIndicators(.hidden)
    }
}
