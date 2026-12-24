import SwiftUI

// Szenen 0 (Fahrkarten), 3 (Papiertheater), 8 (Reisepass). Alle Helfer tragen das Präfix "paper".
extension Study {
    @ViewBuilder var paperScene: some View {
        switch i {
        case 0: paperTicketScene
        case 3: paperTheaterScene
        default: paperPassportScene
        }
    }

    // MARK: - Gemeinsame Formen

    /// Rechteck mit Rundung und halbrunden Ausbissen (Lochung) an Kanten.
    struct PaperNotchShape: Shape {
        var top: [CGFloat] = []
        var bottom: [CGFloat] = []
        var left = false
        var right = false
        var corner: CGFloat = 8
        var bite: CGFloat = 9
        func path(in rect: CGRect) -> Path {
            var p = Path()
            let c = corner
            func arc(_ p: inout Path, _ cx: CGFloat, _ cy: CGFloat, _ a0: Double, _ a1: Double) {
                for k in 0...16 {
                    let a = (a0 + (a1 - a0) * Double(k) / 16) * Double.pi / 180
                    p.addLine(to: CGPoint(x: cx + bite * CGFloat(cos(a)), y: cy + bite * CGFloat(sin(a))))
                }
            }
            p.move(to: CGPoint(x: rect.minX + c, y: rect.minY))
            for x in top.sorted() {
                p.addLine(to: CGPoint(x: rect.minX + x - bite, y: rect.minY))
                arc(&p, rect.minX + x, rect.minY, 180, 0)
            }
            p.addLine(to: CGPoint(x: rect.maxX - c, y: rect.minY))
            p.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY + c), control: CGPoint(x: rect.maxX, y: rect.minY))
            if right {
                p.addLine(to: CGPoint(x: rect.maxX, y: rect.midY - bite))
                arc(&p, rect.maxX, rect.midY, 270, 90)
            }
            p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - c))
            p.addQuadCurve(to: CGPoint(x: rect.maxX - c, y: rect.maxY), control: CGPoint(x: rect.maxX, y: rect.maxY))
            for x in bottom.sorted(by: >) {
                p.addLine(to: CGPoint(x: rect.minX + x + bite, y: rect.maxY))
                arc(&p, rect.minX + x, rect.maxY, 0, -180)
            }
            p.addLine(to: CGPoint(x: rect.minX + c, y: rect.maxY))
            p.addQuadCurve(to: CGPoint(x: rect.minX, y: rect.maxY - c), control: CGPoint(x: rect.minX, y: rect.maxY))
            if left {
                p.addLine(to: CGPoint(x: rect.minX, y: rect.midY + bite))
                arc(&p, rect.minX, rect.midY, 90, -90)
            }
            p.addLine(to: CGPoint(x: rect.minX, y: rect.minY + c))
            p.addQuadCurve(to: CGPoint(x: rect.minX + c, y: rect.minY), control: CGPoint(x: rect.minX, y: rect.minY))
            p.closeSubpath()
            return p
        }
    }

    struct PaperStampMark: View {
        let lines: [String]
        let color: Color
        var body: some View {
            VStack(spacing: 2) {
                ForEach(lines.indices, id: \.self) { n in
                    Text(lines[n]).font(.system(size: 13, weight: .heavy, design: .serif)).tracking(1.5)
                }
            }
            .foregroundStyle(color)
            .padding(.horizontal, 12).padding(.vertical, 8)
            .overlay { RoundedRectangle(cornerRadius: 4).stroke(color, lineWidth: 2.5) }
            .overlay { RoundedRectangle(cornerRadius: 2).stroke(color, lineWidth: 1).padding(4) }
            .opacity(0.85)
        }
    }

    struct PaperWave: Shape {
        var phase: CGFloat
        var amp: CGFloat
        var length: CGFloat
        func path(in rect: CGRect) -> Path {
            var p = Path()
            p.move(to: CGPoint(x: rect.minX, y: rect.maxY))
            var x = rect.minX
            while x <= rect.maxX {
                p.addLine(to: CGPoint(x: x, y: amp + amp * sin((x / length + phase) * 2 * CGFloat.pi)))
                x += 4
            }
            p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            p.closeSubpath()
            return p
        }
    }

    /// Stilisierte Burg-Silhouette. part 0 Stein, 1 Turmdächer, 2 rote Dächer.
    struct PaperCastleShape: Shape {
        let part: Int
        func path(in rect: CGRect) -> Path {
            var p = Path()
            let w = rect.width, h = rect.height
            func box(_ x: CGFloat, _ y: CGFloat, _ bw: CGFloat, _ bh: CGFloat) {
                p.addRect(CGRect(x: rect.minX + x * w, y: rect.minY + y * h, width: bw * w, height: bh * h))
            }
            func tri(_ x0: CGFloat, _ y0: CGFloat, _ x1: CGFloat, _ y1: CGFloat, _ x2: CGFloat, _ y2: CGFloat) {
                p.move(to: CGPoint(x: rect.minX + x0 * w, y: rect.minY + y0 * h))
                p.addLine(to: CGPoint(x: rect.minX + x1 * w, y: rect.minY + y1 * h))
                p.addLine(to: CGPoint(x: rect.minX + x2 * w, y: rect.minY + y2 * h))
                p.closeSubpath()
            }
            switch part {
            case 0:
                box(0, 0.66, 1, 0.34); box(0.18, 0.36, 0.34, 0.3)
                box(0.2, 0.2, 0.07, 0.2); box(0.43, 0.2, 0.07, 0.2); box(0.3, 0.12, 0.09, 0.26)
                box(0.62, 0.5, 0.3, 0.2)
            case 1:
                tri(0.19, 0.2, 0.28, 0.2, 0.235, 0.0)
                tri(0.42, 0.2, 0.51, 0.2, 0.465, 0.0)
                tri(0.29, 0.12, 0.4, 0.12, 0.345, -0.1)
                tri(0.17, 0.36, 0.53, 0.36, 0.35, 0.26)
            default:
                tri(0.6, 0.5, 0.94, 0.5, 0.77, 0.34)
                tri(0.0, 0.66, 0.16, 0.66, 0.08, 0.54)
            }
            return p
        }
    }

    // MARK: - 0 · Fahrkarten

    var paperTicketScene: some View {
        VStack(spacing: 12) {
            Text(trip.title).lineLimit(1).minimumScaleFactor(0.28).font(.system(size: 53, weight: .medium, design: .serif)).frame(maxWidth: .infinity)
            ZStack(alignment: .topTrailing) {
                city(235).clipShape(Rectangle()).overlay { Rectangle().stroke(ink.opacity(0.25), lineWidth: 1) }
            }.padding(.horizontal, 16)
            paperTicketDates.padding(.horizontal, 14)
            PaperTear(ink: ink, bg: bg, accent: accent, visited: done.contains(day * 10), reduce: reduce, number: "N° \(1000 + day)",
                      hint: "Fahrkarte nach rechts abreißen") { v in
                withAnimation(motion) { if v { done.insert(day * 10) } else { done.remove(day * 10) } }
            }.padding(.horizontal, 14)
            paperTicketRows
        }.padding(.bottom, 24)
    }

    var paperTicketDates: some View {
        HStack(spacing: 0) {
            ForEach(0..<6) { d in
                Button { select(d) } label: {
                    Text("\(d + 4)").font(.system(size: 26, design: .serif))
                        .frame(maxWidth: .infinity).frame(height: 44)
                        .foregroundStyle(day == d ? accent : ink)
                        .background { if day == d { RoundedRectangle(cornerRadius: 3).stroke(accent, lineWidth: 2).matchedGeometryEffect(id: "date", in: ns) } }
                }.accessibilityLabel("\(d + 4). Oktober").accessibilityAddTraits(d == day ? .isSelected : [])
                if d < 5 { Rectangle().fill(ink.opacity(0.3)).frame(width: 1, height: 22) }
            }
            Rectangle().fill(ink.opacity(0.3)).frame(width: 1, height: 22)
            Text("Oktober").font(.system(size: 17, design: .serif)).fixedSize().padding(.horizontal, 5)
        }
        .padding(.horizontal, 8).frame(height: 56)
        .overlay { RoundedRectangle(cornerRadius: 6).stroke(ink.opacity(0.65), lineWidth: 1.5) }
        .overlay { RoundedRectangle(cornerRadius: 3).stroke(ink.opacity(0.4), lineWidth: 1).padding(4) }
    }

    var paperTicketRows: some View {
        ZStack(alignment: .bottomTrailing) {
            VStack(spacing: 0) {
                ForEach(0..<3) { n in
                    Button { withAnimation(motion) { stop = n } } label: {
                        HStack(spacing: 14) {
                            Text(["09:00", "11:00", "15:00"][n]).font(.system(size: 22, design: .serif)).monospacedDigit().frame(width: 66, alignment: .leading)
                            Text(stops[places[n]]).font(.system(size: 24, weight: n == stop ? .semibold : .regular, design: .serif)).lineLimit(1).minimumScaleFactor(0.7)
                            Spacer(minLength: 6)
                            if done.contains(day * 10 + n) { Image(systemName: "checkmark.seal.fill").foregroundStyle(accent) }
                            badge(places[n]).frame(width: 52, height: 52)
                        }.frame(height: 64).contentShape(Rectangle())
                    }
                    if n < 2 { Rectangle().fill(ink.opacity(0.25)).frame(height: 1) }
                }
            }.padding(.horizontal, 22)
            Button { route = true } label: {
                ZStack {
                    Circle().fill(ink)
                    Circle().stroke(accent, lineWidth: 4).padding(2)
                    VStack(spacing: 2) {
                        Image(systemName: "map").font(.system(size: 22))
                        Text("Karte").font(.system(size: 14, weight: .semibold, design: .serif))
                    }.foregroundStyle(bg)
                }.frame(width: 76, height: 76)
            }.padding(.trailing, 22).offset(y: 0).accessibilityLabel("Route auf der Karte")
        }
    }

    struct PaperTear: View {
        let ink: Color
        let bg: Color
        let accent: Color
        let visited: Bool
        let reduce: Bool
        let number: String
        let hint: String
        let toggle: (Bool) -> Void
        @GestureState private var dx: CGFloat = 0
        var body: some View {
            GeometryReader { geo in
                let w = geo.size.width
                let h = geo.size.height
                let stubW = w * 0.17
                let bodyW = w - stubW
                let t: CGFloat = visited ? 1 : min(1, max(0, dx / (bodyW * 0.5)))
                let slide = t * bodyW
                ZStack(alignment: .topLeading) {
                    // Rückseite unter dem abgerissenen Teil
                    PaperNotchShape(corner: 6).fill(ink.opacity(0.07))
                        .overlay { PaperNotchShape(corner: 6).stroke(ink.opacity(0.5), lineWidth: 1) }
                        .frame(width: bodyW, height: h).offset(x: stubW)
                    if visited {
                        Button { toggle(false) } label: {
                            PaperStampMark(lines: ["ORT", "BESUCHT"], color: accent).rotationEffect(.degrees(-8))
                        }
                        .accessibilityLabel("Besuch zurücknehmen")
                        .position(x: stubW + bodyW * 0.5, y: h / 2)
                        .transition(.scale(scale: 1.4).combined(with: .opacity))
                    }
                    // Beleg links
                    ZStack {
                        PaperNotchShape(left: true, corner: 6).fill(bg)
                        PaperNotchShape(left: true, corner: 6).stroke(ink.opacity(0.7), lineWidth: 1.5)
                        ForEach(0..<3) { k in Circle().stroke(ink.opacity(0.18), lineWidth: 1).frame(width: 20 + CGFloat(k) * 16) }
                        Text(number).font(.system(size: 11, weight: .semibold, design: .serif)).tracking(2).foregroundStyle(ink.opacity(0.6)).rotationEffect(.degrees(-90)).fixedSize()
                    }.frame(width: stubW - 2, height: h)
                    // Lochreihe
                    ForEach(0..<7) { k in
                        let open = t > CGFloat(k + 1) / 8
                        Circle().fill(open ? Color.black.opacity(0.25) : ink.opacity(0.55))
                            .frame(width: open ? 6 : 3.5, height: open ? 6 : 3.5)
                            .position(x: stubW, y: 12 + CGFloat(k) * (h - 24) / 6)
                    }
                    // Abreißteil
                    ZStack {
                        PaperNotchShape(corner: 6).fill(bg)
                        PaperNotchShape(corner: 6).stroke(ink.opacity(0.7), lineWidth: 1.5)
                        RoundedRectangle(cornerRadius: 3).stroke(ink.opacity(0.45), lineWidth: 5).padding(9)
                        RoundedRectangle(cornerRadius: 2).stroke(ink.opacity(0.25), lineWidth: 1).padding(16)
                        SecurityPrint(color: accent).padding(18)
                    }
                    .frame(width: bodyW, height: h)
                    .rotationEffect(.degrees(reduce ? 0 : -5 * Double(t)), anchor: .bottomLeading)
                    .offset(x: stubW + slide)
                    .shadow(color: .black.opacity(0.2 * Double(t)), radius: 6, x: 4, y: 6)
                    .gesture(DragGesture(minimumDistance: 6).updating($dx) { v, state, _ in state = v.translation.width }.onEnded { v in
                        if v.translation.width >= bodyW * 0.3 { toggle(true) }
                    }, including: visited ? .subviews : .all)
                    .accessibilityElement().accessibilityLabel("Fahrkarte abreißen")
                    .accessibilityHidden(visited).accessibilityAction { toggle(true) }
                    .accessibilityHint(hint)
                }
            }.frame(height: 112).clipped()
        }
    }

    // MARK: - 3 · Papiertheater

    var paperTabs: some View {
        HStack(alignment: .bottom, spacing: 3) {
            ForEach(0..<6) { d in
                Button { select(d) } label: {
                    Text("\(d + 4)").font(.system(size: day == d ? 32 : 22, weight: day == d ? .semibold : .regular))
                        .foregroundStyle(day == d ? ink : ink.opacity(0.65))
                        .frame(maxWidth: .infinity).frame(height: day == d ? 62 : 50)
                        .background(UnevenRoundedRectangle(topLeadingRadius: 12, bottomLeadingRadius: 0, bottomTrailingRadius: 0, topTrailingRadius: 12)
                            .fill(Color(rgb: day == d ? 0xfbf1de : 0xe8d2ae)))
                }.accessibilityLabel("\(d + 4). Oktober").accessibilityAddTraits(d == day ? .isSelected : [])
            }
            Text("Oktober").font(.system(size: 20)).frame(width: 96).frame(height: 50)
                .background(UnevenRoundedRectangle(topLeadingRadius: 12, bottomLeadingRadius: 0, bottomTrailingRadius: 0, topTrailingRadius: 12).fill(Color(rgb: 0xe8d2ae)))
        }.animation(motion, value: day)
    }

    var paperTheaterScene: some View {
        PaperTheater(trip: trip, showCastle: trip.artwork == .prague && places[1] == 1, city: city(235), dates: paperTabs,
                     badges: (0..<3).map { AnyView(badge(places[$0])) },
                     names: (0..<3).map { stops[places[$0]] },
                     stop: stop, setStop: { n in withAnimation(motion) { stop = n } },
                     ink: ink, bg: bg, accent: accent, reduce: reduce, route: { route = true })
            .padding(.bottom, 24)
    }

    struct PaperTheater<City: View, Dates: View>: View {
        let trip: Destination
        let showCastle: Bool
        let city: City
        let dates: Dates
        let badges: [AnyView]
        let names: [String]
        let stop: Int
        let setStop: (Int) -> Void
        let ink: Color
        let bg: Color
        let accent: Color
        let reduce: Bool
        let route: () -> Void
        @GestureState private var drag: CGFloat = 0
        private let times = ["09:00", "11:00", "15:00"]

        var body: some View {
            GeometryReader { geo in content(width: geo.size.width) }.frame(height: 640)
        }

        func content(width w: CGFloat) -> some View {
            let live = min(1, max(0, -drag / (w * 0.5)))
            let p: CGFloat = stop == 1 ? 1 : live
            return VStack(spacing: 14) {
                Text(trip.title).lineLimit(1).minimumScaleFactor(0.28).font(.system(size: 53, weight: .heavy))
                    .foregroundStyle(Color(rgb: 0xe6d0ab))
                    .shadow(color: .white.opacity(0.9), radius: 0, x: -1.5, y: -1.5)
                    .shadow(color: Color(rgb: 0xa8845c).opacity(0.55), radius: 1, x: 1.5, y: 2.5)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 24)
                stage(p: p)
                dates.padding(.horizontal, 14)
                VStack(spacing: 14) {
                    ForEach(0..<3) { n in row(n, width: w - 44, live: live) }
                }.padding(.horizontal, 22)
            }
        }

        func stage(p: CGFloat) -> some View {
            ZStack(alignment: .bottom) {
                city.frame(height: 235).clipped()
                ZStack {
                    if showCastle {
                    PaperCastleShape(part: 0).fill(Color(rgb: 0xcdb892))
                    PaperCastleShape(part: 1).fill(accent)
                    PaperCastleShape(part: 2).fill(Color(rgb: 0xc4553a))
                    } else {
                        VStack(spacing: 8) {
                            Image(systemName: trip.artwork == .coast ? "sailboat.fill" : "mappin.circle.fill").font(.system(size: 48))
                            Text(names[1]).font(.headline).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.65)
                        }.foregroundStyle(ink).padding().background(bg, in: RoundedRectangle(cornerRadius: 12))
                    }
                }
                .frame(width: 190, height: 150)
                .shadow(color: ink.opacity(0.35 * Double(p)), radius: 6, x: -5, y: 3)
                .frame(maxWidth: .infinity, alignment: .trailing).padding(.trailing, 14)
                .offset(y: (1 - p) * 170 - 36)
                .opacity(p > 0.01 ? 1 : 0)
                TimelineView(.animation(paused: reduce)) { ctx in
                    let t = CGFloat(ctx.date.timeIntervalSinceReferenceDate)
                    ZStack(alignment: .bottom) {
                        PaperWave(phase: reduce ? 0 : t * 0.35, amp: 4, length: 90).fill(accent.opacity(0.55)).frame(height: 44)
                        PaperWave(phase: reduce ? 0.3 : -t * 0.5 + 0.3, amp: 5, length: 70).fill(accent).frame(height: 34)
                    }
                }.frame(height: 48)
            }
            .frame(height: 235).clipped()
            .shadow(color: ink.opacity(0.2), radius: 3, y: 3)
        }

        func row(_ n: Int, width w: CGFloat, live: CGFloat) -> some View {
            let shape = PaperNotchShape(top: [88], bottom: [88], right: n == 2, corner: 8)
            let selected = stop == n
            return ZStack(alignment: .leading) {
                if n != 1 {
                    shape.fill(Color(rgb: n == 0 ? 0xe2c9a1 : 0x9ac1b2)).offset(x: 5, y: n == 0 ? -5 : 5)
                }
                ZStack(alignment: .leading) {
                    shape.fill(Color(rgb: 0xfbf4e6))
                    HStack(spacing: 0) { Color(rgb: 0xe8d2ae).frame(width: 88); Color.clear }.clipShape(shape)
                    Rectangle().stroke(ink.opacity(0.35), style: StrokeStyle(lineWidth: 1, dash: [3, 3])).frame(width: 0, height: 56).offset(x: 88)
                    HStack(spacing: 0) {
                        Text(times[n]).font(.system(size: 20, weight: .medium)).monospacedDigit().frame(width: 88)
                        Text(names[n]).font(.system(size: 21, weight: selected ? .bold : .medium)).lineLimit(1).minimumScaleFactor(0.7).padding(.leading, 14)
                        Spacer(minLength: 4)
                        badges[n].frame(width: 52, height: 52).padding(.trailing, 12)
                    }
                }
                .shadow(color: .black.opacity(0.14), radius: 2, y: 2)
                .offset(x: n == 1 && stop != 1 ? max(-w * 0.45, drag) : 0)
                .rotationEffect(.degrees(n == 1 && !reduce ? -3 * Double(live) : 0), anchor: .trailing)
                .gesture(DragGesture(minimumDistance: 8).updating($drag) { v, state, _ in
                    if stop != 1 { state = min(0, v.translation.width) }
                }.onEnded { v in
                    if v.translation.width <= -w * 0.25 { setStop(1) }
                }, including: n == 1 ? .all : .none)
            }
            .frame(height: 68)
            .padding(.trailing, n == 2 ? 96 : 0)
            .overlay(alignment: .trailing) {
                if n == 2 {
                    Button(action: route) {
                        ZStack {
                            Circle().fill(Color(rgb: 0xcf8965))
                            Circle().fill(Color(rgb: 0xf3e3c7)).padding(8)
                            VStack(spacing: 1) {
                                Image(systemName: "map").font(.system(size: 22))
                                Text("Karte").font(.system(size: 13, weight: .medium))
                            }.foregroundStyle(ink)
                        }.frame(width: 80, height: 80).shadow(color: .black.opacity(0.2), radius: 3, y: 3)
                    }.accessibilityLabel("Route auf der Karte")
                }
            }
            .contentShape(Rectangle())
            .onTapGesture { setStop(n) }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
            .accessibilityHint(n == 1 ? "Billett nach links ziehen, der zweite Halt erscheint" : "")
        }
    }

    // MARK: - 8 · Reisepass

    var paperPassportScene: some View {
        let gold = Color(rgb: 0xd2ae69)
        return VStack(spacing: 0) {
            VStack(spacing: 12) {
                HStack(alignment: .top) {
                    Text(trip.title).lineLimit(1).minimumScaleFactor(0.28).font(.system(size: 54, weight: .medium, design: .serif)).foregroundStyle(gold)
                    Spacer()
                    Image(systemName: "bird").font(.system(size: 44, weight: .light)).foregroundStyle(gold).scaleEffect(x: -1)
                }.padding(.horizontal, 24)
                ZStack {
                    RoundedRectangle(cornerRadius: 26).stroke(gold.opacity(0.7), style: StrokeStyle(lineWidth: 7, dash: [1.5, 2.5]))
                    RoundedRectangle(cornerRadius: 22).stroke(gold, lineWidth: 1.5).padding(8)
                    city(170)
                        .clipShape(RoundedRectangle(cornerRadius: 6)).padding(.horizontal, 22).padding(.vertical, 18)
                }.frame(height: 214).padding(.horizontal, 16)
            }
            .padding(.top, 14).padding(.bottom, 18).frame(maxWidth: .infinity)
            .background(LinearGradient(colors: [ink, ink.opacity(0.88)], startPoint: .top, endPoint: .bottom))

            PaperPage(bg: bg, ink: ink, accent: accent, day: day, go: { d in select(day + d) }) {
                HStack(spacing: 0) {
                    ForEach(0..<6) { d in
                        Button { select(d) } label: {
                            VStack(spacing: 2) {
                                ZStack {
                                    if day == d {
                                        RoundedRectangle(cornerRadius: 12).fill(gold.opacity(0.75))
                                            .overlay { RoundedRectangle(cornerRadius: 12).stroke(accent, lineWidth: 2.5) }
                                            .matchedGeometryEffect(id: "date", in: ns)
                                    }
                                    Text("\(d + 4)").font(.system(size: 28, weight: day == d ? .bold : .regular, design: .serif))
                                        .foregroundStyle(day == d ? ink : ink.opacity(0.5))
                                }.frame(width: 50, height: 50)
                                Text("Oktober").font(.caption).opacity(day == d ? 1 : 0)
                            }.frame(maxWidth: .infinity)
                        }.accessibilityLabel("\(d + 4). Oktober").accessibilityAddTraits(d == day ? .isSelected : [])
                    }
                }.padding(.horizontal, 14).padding(.top, 22)
            }.frame(height: 118).zIndex(1)

            ZStack(alignment: .bottomTrailing) {
                VStack(spacing: 0) {
                    ForEach(0..<3) { n in
                        Button { withAnimation(motion) { stop = n } } label: {
                            HStack(spacing: 14) {
                                badge(places[n]).frame(width: 52, height: 52)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(["09:00", "11:00", "15:00"][n]).font(.system(size: 15)).monospacedDigit().foregroundStyle(ink.opacity(0.6))
                                    Text(stops[places[n]]).font(.system(size: 24, weight: n == stop ? .bold : .semibold)).lineLimit(1).minimumScaleFactor(0.7)
                                }
                                Spacer(minLength: 0)
                            }.frame(height: 76).contentShape(Rectangle())
                        }
                        if n < 2 { Rectangle().fill(ink.opacity(0.18)).frame(height: 1).padding(.leading, 66) }
                    }
                }.padding(.horizontal, 22)
                Button { route = true } label: {
                    ZStack {
                        Circle().fill(AngularGradient(colors: [gold, Color(rgb: 0xfff0c4), Color(rgb: 0xe7b6c8), Color(rgb: 0xb9d2e8), gold], center: .center))
                        Circle().stroke(gold, lineWidth: 2)
                        Circle().stroke(ink.opacity(0.35), style: StrokeStyle(lineWidth: 1, dash: [2, 3])).padding(7)
                        VStack(spacing: 1) {
                            Image(systemName: "map").font(.system(size: 22))
                            Text("Karte").font(.system(size: 14, weight: .medium))
                        }.foregroundStyle(ink)
                    }.frame(width: 80, height: 80).shadow(color: .black.opacity(0.25), radius: 3, y: 3)
                }.padding(.trailing, 20).offset(y: 6).accessibilityLabel("Route auf der Karte")
            }.padding(.bottom, 24)
        }
    }

    /// Seite mit abziehbarer rechter oberer Ecke. Vor der Mitte rastet sie zurück, danach folgt der nächste Tag.
    struct PaperPage<Content: View>: View {
        let bg: Color
        let ink: Color
        let accent: Color
        let day: Int
        let go: (Int) -> Void
        let content: Content
        @GestureState private var curl: CGFloat = 0

        init(bg: Color, ink: Color, accent: Color, day: Int, go: @escaping (Int) -> Void, @ViewBuilder content: () -> Content) {
            self.bg = bg; self.ink = ink; self.accent = accent; self.day = day; self.go = go; self.content = content()
        }

        var body: some View {
            GeometryReader { geo in
                let w = geo.size.width
                let s = 30 + curl * min(w * 0.75, 300)
                ZStack(alignment: .topLeading) {
                    Rectangle().fill(bg)
                    content
                    // aufgedeckte Folgeseite
                    Path { p in
                        p.move(to: CGPoint(x: w - s, y: 0)); p.addLine(to: CGPoint(x: w, y: 0)); p.addLine(to: CGPoint(x: w, y: s)); p.closeSubpath()
                    }.fill(Color(rgb: 0xefe0c2))
                    Text("\(((day + 1) % 6) + 4)").font(.system(size: 20, weight: .semibold, design: .serif)).foregroundStyle(accent.opacity(0.5))
                        .position(x: w - s * 0.22, y: s * 0.22).opacity(curl > 0.15 ? 1 : 0)
                    // umgeschlagene Ecke
                    Path { p in
                        p.move(to: CGPoint(x: w - s, y: 0)); p.addLine(to: CGPoint(x: w, y: s)); p.addLine(to: CGPoint(x: w - s, y: s)); p.closeSubpath()
                    }
                    .fill(LinearGradient(colors: [Color.white, Color(rgb: 0xe9d9b8)], startPoint: .topTrailing, endPoint: .bottomLeading))
                    .shadow(color: .black.opacity(0.25), radius: 5, x: -3, y: 4)
                }
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 10).updating($curl) { v, state, _ in
                    if v.startLocation.x > w * 0.55 && v.startLocation.y < 70 { state = min(1, max(0, -v.translation.width / (w * 0.55))) }
                }.onEnded { v in
                    if v.startLocation.x < 44 && v.translation.width > w * 0.3 { go(-1) }
                    else if v.startLocation.x > w * 0.55 && v.startLocation.y < 70 && v.translation.width <= -w * 0.275 { go(1) }
                })
                .accessibilityHint("Obere rechte Ecke nach links ziehen, um umzublättern. Vom linken Rand nach rechts ziehen, um zurückzublättern")
            }
        }
    }
}

private struct SecurityPrint: View {
    let color: Color
    var body: some View {
        Canvas { context, size in
            for line in 0...21 {
                let v = CGFloat(line) / 21
                var path = Path()
                for step in 0...160 {
                    let u = CGFloat(step) / 160
                    let ripple = sin(u * 39 + v * 5) * 3 + cos(u * 11 - v * 7) * 4
                    let p = CGPoint(x: size.width * u, y: 8 + (size.height - 16) * v + ripple)
                    if step == 0 { path.move(to: p) } else { path.addLine(to: p) }
                }
                context.stroke(path, with: .color(color.opacity(0.35)), lineWidth: 0.45)
            }
        }.accessibilityHidden(true)
    }
}
