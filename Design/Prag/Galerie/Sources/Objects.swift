import SwiftUI
import CoreLocation

extension EditionView {
    func vinyl(_ w: CGFloat, _ h: CGFloat) -> some View {
        let d = min(w * 0.81, h * 0.415)
        return VStack(spacing: 0) {
            bar { caption("Seite " + String(["A","B","C","D","E","F"][day]) + "  /  " + String(day + 4) + ". Oktober") }
            HStack {
                title(.system(size: 47, weight: .black).width(.expanded)).tracking(-2)
                Spacer(minLength: 4)
                Image(systemName: "waveform").font(.title).foregroundStyle(highlight)
            }.padding(.horizontal, 22)
            ZStack {
                Circle().fill(.black).shadow(color: .black.opacity(0.75), radius: 11, y: 7)
                Circle().fill(AngularGradient(colors: [.black, .white.opacity(0.22), .black, .black, .white.opacity(0.17), .black], center: .center))
                Canvas { ctx, s in
                    for i in 1...58 {
                        let inset = CGFloat(i) * s.width / 204
                        ctx.stroke(Path(ellipseIn: CGRect(origin: .zero, size: s).insetBy(dx: inset, dy: inset)),
                                   with: .color(.white.opacity(i % 18 == 0 ? 0.35 : 0.105)), lineWidth: 0.7)
                    }
                }
                ZStack {
                    scene(3, zoom: 1.18).clipShape(Circle())
                    Circle().strokeBorder(highlight, lineWidth: 7)
                    Circle().fill(.black).frame(width: 14).overlay { Circle().stroke(.white.opacity(0.7)) }
                    Circle().fill(highlight).frame(width: 7).offset(y: -d * 0.435)
                }
                .frame(width: d * 0.43, height: d * 0.43)
                .rotationEffect(.degrees(reduce ? 0 : Double(stop * 120) - pull * 0.7))
                ZStack(alignment: .top) {
                    Capsule().fill(LinearGradient(colors: [.gray, .white, .gray], startPoint: .leading, endPoint: .trailing))
                        .frame(width: 8, height: d * 0.47)
                    Circle().fill(.gray.gradient).frame(width: 33).overlay { Circle().stroke(.white.opacity(0.52)) }
                    RoundedRectangle(cornerRadius: 3).fill(highlight).frame(width: 17, height: 30).offset(y: d * 0.405)
                }
                .rotationEffect(.degrees(18 + Double(stop) * 9), anchor: .top)
                .offset(x: d * 0.49, y: -d * 0.21)
            }
            .frame(width: d, height: d).padding(.vertical, 11)
            .contentShape(Circle()).gesture(advanceFrame())
            HStack(spacing: 0) {
                ForEach(0..<6) { n in
                    dayButton(n) {
                        Text(["A","B","C","D","E","F"][n]).font(.system(.headline, design: .monospaced))
                            .frame(maxWidth: .infinity).frame(height: 44)
                            .background(n == day ? highlight : .clear)
                            .foregroundStyle(n == day ? paper : ink)
                    }
                }
            }.overlay { Rectangle().stroke(ink.opacity(0.28)) }.padding(.horizontal, 21)
            ForEach(0..<3) { n in
                stopButton(n) {
                    HStack(spacing: 14) {
                        if stop == n {
                            HStack(alignment: .center, spacing: 2) {
                                ForEach([8, 15, 23, 12, 17], id: \.self) { size in
                                    Capsule().frame(width: 3, height: CGFloat(size))
                                }
                            }.frame(width: 26)
                        } else {
                            Text(String(format: "%02d", n + 1)).font(.system(.callout, design: .monospaced)).frame(width: 26)
                        }
                        Text(sight(n).name).font(.system(size: 21, weight: .bold)).lineLimit(1).minimumScaleFactor(0.55)
                        Spacer(minLength: 0)
                        Text(time(n)).font(.system(size: 13, design: .monospaced))
                    }.foregroundStyle(n == stop ? highlight : ink)
                        .padding(.horizontal, 4).frame(maxHeight: .infinity)
                }
                .overlay(alignment: .bottom) { Rectangle().fill(ink.opacity(0.16)).frame(height: 1) }
                .padding(.horizontal, 21)
            }
        }.padding(.bottom, 12)
    }

    func fan(_ w: CGFloat, _ h: CGFloat) -> some View {
        let radius = min(w * 0.486, h * 0.29)
        let active = finger.map { fanDay($0, radius) } ?? day
        return VStack(spacing: 0) {
            bar { caption("Oktober", size: 12) }
            title(.custom("Baskerville", size: 67)).padding(.horizontal, 22)
            ZStack(alignment: .bottom) {
                ForEach(0..<6) { n in
                    let angle = Double(n) * 28 - 70
                    let raised = active == n
                    ZStack(alignment: .top) {
                        FanSlice().fill(paper)
                        scene(8, zoom: 1.1 + CGFloat(stop) * 0.13)
                            .frame(width: radius * 2, height: radius)
                            .offset(x: -radius * 0.75 - CGFloat(n - 2) * 0.11 * radius, y: radius * 0.08)
                            .frame(width: radius * 0.5, height: radius, alignment: .topLeading)
                            .overlay {
                                LinearGradient(colors: [.black.opacity(0.23), .clear, .white.opacity(0.17), .black.opacity(0.22)], startPoint: .leading, endPoint: .trailing)
                            }
                            .clipShape(FanSlice())
                        FanSlice().stroke(highlight, lineWidth: 1.4)
                        Text("\(n + 4)").font(.custom("Baskerville-Bold", size: 23))
                            .foregroundStyle(raised ? paper : ink)
                            .frame(width: 36, height: 36)
                            .background(raised ? highlight : paper, in: Circle()).padding(.top, 6)
                        Capsule().fill(highlight).frame(width: 3, height: radius * 0.36).offset(y: radius * 0.65)
                    }
                    .frame(width: radius * 0.5, height: radius)
                    .scaleEffect(raised && !reduce ? 1.08 : 1, anchor: .bottom)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                    .rotationEffect(.degrees(angle), anchor: .bottom)
                    .zIndex(raised ? 1 : 0)
                }
                Circle().fill(highlight).frame(width: 20).overlay { Circle().stroke(paper, lineWidth: 4).padding(4) }
                    .offset(y: 8).zIndex(2)
            }
            .frame(width: 2 * radius, height: radius, alignment: .bottom)
            .padding(.top, 17)
            .contentShape(Rectangle())
            .overlay {
                ForEach(0..<6) { n in
                    let angle = (Double(n) * 28 - 70) * .pi / 180
                    let distance = radius - 24
                    dayButton(n) { Color.clear.frame(width: 48, height: 48) }
                        .position(x: radius + distance * sin(angle),
                                  y: radius + 17 - distance * cos(angle))
                }
            }
            .coordinateSpace(name: "folds")
            .simultaneousGesture(DragGesture(minimumDistance: 0, coordinateSpace: .named("folds"))
                .updating($finger) { v, state, _ in state = v.location }
                .onEnded { v in selectDay(fanDay(v.location, radius)) })
            HStack(spacing: 10) {
                Rectangle().frame(height: 0.7)
                Text(date).font(.custom("Baskerville-Italic", size: 21)).fixedSize()
                Rectangle().frame(height: 0.7)
            }.foregroundStyle(highlight).padding(.horizontal, 24).padding(.vertical, 22)
            ForEach(0..<3) { n in
                stopButton(n) {
                    HStack(spacing: 15) {
                        ZStack {
                            Circle().stroke(highlight, lineWidth: 1)
                            Image(systemName: sight(n).symbol).font(.system(size: 17))
                        }.frame(width: 40, height: 40)
                        Text(sight(n).name).font(.custom("Baskerville", size: 24)).lineLimit(1).minimumScaleFactor(0.6)
                        Spacer(minLength: 0)
                        Text(time(n)).font(.custom("Baskerville", size: 17))
                    }.padding(.horizontal, 14)
                        .frame(maxHeight: .infinity)
                        .foregroundStyle(n == stop ? paper : ink)
                        .background(n == stop ? ink : .clear)
                }.padding(.horizontal, 17)
            }
        }.padding(.bottom, 16)
    }

    private func fanDay(_ point: CGPoint, _ r: CGFloat) -> Int {
        let angle = atan2(point.x - r, max(0.01, r + 17 - point.y)) * 180 / .pi
        return min(5, max(0, Int(((angle + 70) / 28).rounded())))
    }

    func post(_ w: CGFloat, _ h: CGFloat) -> some View {
        let size = min(w * 0.75, h * 0.395)
        return VStack(spacing: 0) {
            bar { caption("Par avion  ·  Luftpost") }
            ZStack {
                let red = Color(rgb: 0xca402a)
                Color(rgb: 0xfff9e9).clipShape(StampEdge(), style: FillStyle(eoFill: true)).clipped()
                    .shadow(color: ink.opacity(0.3), radius: 6, y: 5)
                VStack(spacing: 6) {
                    scene(1, zoom: 1.16, pan: CGFloat(day - 2) * 4)
                    HStack(alignment: .lastTextBaseline) {
                        title(.custom("Georgia-Bold", size: 34))
                        Spacer(minLength: 8)
                        Text("0\(day + 4)").font(.custom("Georgia-Bold", size: 31)).foregroundStyle(red)
                    }.padding(.horizontal, 3)
                }.padding(17)
                ZStack {
                    Circle().stroke(ink, lineWidth: 2)
                    Circle().stroke(ink, lineWidth: 1).padding(5)
                    VStack(spacing: 4) {
                        Image(systemName: "airplane").font(.title2)
                        Text("0\(day + 4).10.").font(.system(size: 12, weight: .bold, design: .monospaced))
                    }.rotationEffect(.degrees(-14))
                    Canvas { context, s in
                        for i in 0..<4 {
                            var path = Path()
                            let y = CGFloat(i * 6 + 30)
                            path.move(to: CGPoint(x: 0, y: y))
                            for k in 0...40 {
                                path.addLine(to: CGPoint(x: Double(k) * 2, y: y + sin(Double(k) * 0.24) * 3))
                            }
                            context.stroke(path, with: .color(ink), lineWidth: 1.4)
                        }
                    }.offset(x: 78)
                }.frame(width: 79, height: 79).opacity(0.85)
                    .offset(x: size * 0.43, y: -size * 0.22)
            }
            .frame(width: size, height: size * 0.96)
            .rotationEffect(.degrees(reduce ? 0 : -6 + Double(day) * 1.2 + pull / 10))
            .offset(x: reduce ? 0 : pull * 0.35)
            .contentShape(Rectangle()).gesture(advanceDay())
            .frame(height: size * 1.12)
            days(.system(size: 19, weight: .bold, design: .monospaced)).padding(.horizontal, 18)
            VStack(spacing: 0) {
                HStack {
                    Text(dayName + ", " + String(day + 4) + ". Oktober").font(.custom("SnellRoundhand-Bold", size: 27))
                        .lineLimit(1).minimumScaleFactor(0.7)
                    Spacer()
                    Image(systemName: "envelope.open").foregroundStyle(highlight)
                }.padding(.horizontal, 18).padding(.top, 11)
                ForEach(0..<3) { n in
                    HStack(spacing: 0) {
                        stopButton(n) {
                            HStack(spacing: 14) {
                                Text(time(n)).font(.system(size: 12, weight: .bold, design: .monospaced))
                                Text(sight(n).name).font(.custom("Georgia", size: 19))
                                    .lineLimit(1).minimumScaleFactor(0.6)
                                Spacer(minLength: 0)
                            }.foregroundStyle(n == stop ? highlight : ink).frame(maxHeight: .infinity)
                        }
                        visit(n)
                    }.overlay(alignment: .bottom) { Rectangle().fill(ink.opacity(0.22)).frame(height: 0.6) }
                        .padding(.leading, 17).padding(.trailing, 9)
                }
            }.padding(.bottom, 15)
                .background(Color(rgb: 0xfff9e9))
                .overlay(alignment: .top) {
                    Canvas { ctx, size in
                        for i in 0...Int(size.width / 16) {
                            var slash = Path()
                            slash.move(to: CGPoint(x: i * 16, y: 7))
                            slash.addLine(to: CGPoint(x: i * 16 + 6, y: 0))
                            ctx.stroke(slash, with: .color(i.isMultiple(of: 2) ? ink : highlight), lineWidth: 6)
                        }
                    }.frame(height: 6).clipped()
                }
                .shadow(color: ink.opacity(0.12), radius: 6, y: 4)
                .padding(.horizontal, 19).padding(.vertical, 13)
        }
    }

    func compass(_ w: CGFloat, _ h: CGFloat) -> some View {
        let diameter = min(h * 0.405, w * 0.78)
        let origin = sight(0).coordinate
        let bearing = heading(from: origin, to: current.coordinate)
        return VStack(spacing: 0) {
            bar { caption("Meridian  /  Oktober") }
            title(.system(size: 43, weight: .medium, design: .serif))
            caption(coordinates(current.coordinate), size: 10).foregroundStyle(highlight).padding(.vertical, 6)
            ZStack {
                scene(1, zoom: 1.1).saturation(0).colorMultiply(highlight)
                    .opacity(0.32).clipShape(Circle()).padding(33)
                compassRose
                ForEach(0..<3) { n in
                    let angle = (-64 + Double(n) * 64) * .pi / 180
                    Button { selectStop(n) } label: {
                        Image(systemName: sight(n).symbol)
                            .font(.system(size: 17, weight: .medium))
                            .foregroundStyle(n == stop ? paper : ink)
                            .frame(width: 45, height: 45)
                            .background(n == stop ? highlight : paper, in: Circle())
                            .overlay { Circle().stroke(highlight, lineWidth: 1) }
                    }
                    .offset(x: diameter * 0.335 * sin(angle), y: -diameter * 0.335 * cos(angle))
                    .accessibilityLabel(sight(n).name)
                }
                CompassNeedle().fill(Color(rgb: 0xff774d))
                    .frame(width: 17, height: diameter * 0.48)
                    .rotationEffect(.degrees(reduce ? bearing : bearing + pull * 0.5))
                    .allowsHitTesting(false)
                Circle().fill(ink).frame(width: 13).overlay { Circle().stroke(paper).padding(3) }
                Text(stop == 0 ? "Start" : distance(from: origin, to: current.coordinate))
                    .font(.system(size: 13, weight: .semibold, design: .monospaced))
                    .padding(.horizontal, 8).padding(.vertical, 4).background(paper, in: Capsule())
                    .offset(y: diameter * 0.31)
            }
            .frame(width: diameter, height: diameter).padding(.vertical, 8)
            .contentShape(Circle()).simultaneousGesture(advanceFrame())
            days(.system(size: 16, weight: .semibold, design: .monospaced)).padding(.horizontal, 20)
            ForEach(0..<3) { n in
                stopButton(n) {
                    HStack(spacing: 16) {
                        Text(time(n)).font(.system(size: 13, design: .monospaced))
                        Text(sight(n).name).font(.system(size: 21, design: .serif)).lineLimit(1).minimumScaleFactor(0.6)
                        Spacer(minLength: 0)
                        if n == 0 { Image(systemName: "flag.fill") }
                        else {
                            Text(String(format: "%03.0f°", heading(from: origin, to: sight(n).coordinate)))
                                .font(.system(size: 12, design: .monospaced))
                        }
                    }
                    .foregroundStyle(stop == n ? highlight : ink)
                    .frame(maxHeight: .infinity)
                    .overlay(alignment: .top) { Rectangle().fill(highlight.opacity(0.32)).frame(height: 1) }
                }.padding(.horizontal, 23)
            }
        }.padding(.bottom, 10)
    }

    private var compassRose: some View {
        Canvas { ctx, s in
            let r = s.width / 2
            ctx.translateBy(x: r, y: r)
            for inset in [1.0, 5, 23, 31, 76] {
                let d = r - inset
                ctx.stroke(Path(ellipseIn: CGRect(x: -d, y: -d, width: 2*d, height: 2*d)),
                           with: .color(highlight.opacity(0.55)), lineWidth: 0.8)
            }
            for i in 0..<120 {
                var tick = Path()
                tick.move(to: CGPoint(x: 0, y: 6 - r))
                tick.addLine(to: CGPoint(x: 0, y: (i.isMultiple(of: 5) ? 20 : 12) - r))
                ctx.stroke(tick, with: .color(ink.opacity(0.8)), lineWidth: 1)
                ctx.rotate(by: .degrees(3))
            }
            for (i, label) in ["N","O","S","W"].enumerated() {
                let a = Double(i) * .pi / 2
                ctx.draw(Text(label).font(.system(size: 11, weight: .bold)), at: CGPoint(x: sin(a) * (r - 27), y: -cos(a) * (r - 27)))
            }
        }
    }

    private func heading(from a: CLLocationCoordinate2D, to b: CLLocationCoordinate2D) -> Double {
        let rad = Double.pi / 180
        let delta = (b.longitude - a.longitude) * rad
        let y = sin(delta) * cos(b.latitude * rad)
        let x = cos(a.latitude * rad) * sin(b.latitude * rad) - sin(a.latitude * rad) * cos(b.latitude * rad) * cos(delta)
        return (atan2(y, x) / rad + 360).truncatingRemainder(dividingBy: 360)
    }

    private func distance(from a: CLLocationCoordinate2D, to b: CLLocationCoordinate2D) -> String {
        let start = CLLocation(latitude: a.latitude, longitude: a.longitude)
        let meters = start.distance(from: CLLocation(latitude: b.latitude, longitude: b.longitude))
        return meters < 1000 ? String(format: "%.0f m", meters) : String(format: "%.1f km", meters / 1000)
    }

    private func coordinates(_ p: CLLocationCoordinate2D) -> String {
        String(format: "%.3f° %@   %.3f° %@", abs(p.latitude), p.latitude < 0 ? "S" : "N",
               abs(p.longitude), p.longitude < 0 ? "W" : "O")
    }
}

private struct CompassNeedle: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.midX, y: 0))
        p.addLine(to: CGPoint(x: r.maxX, y: r.midY))
        p.addLine(to: CGPoint(x: r.midX, y: r.midY + 10))
        p.addLine(to: CGPoint(x: 0, y: r.midY))
        p.closeSubpath()
        return p
    }
}

private struct FanSlice: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.midX, y: r.height))
        p.addLine(to: CGPoint(x: 0, y: 6))
        p.addQuadCurve(to: CGPoint(x: r.maxX, y: 6), control: CGPoint(x: r.midX, y: -5))
        p.closeSubpath()
        return p
    }
}

private struct StampEdge: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path(r)
        for x in stride(from: 6.0, to: r.width, by: 13) {
            for y in [0.0, r.height] { p.addEllipse(in: CGRect(x: x-3, y: y-3, width: 6, height: 6)) }
        }
        for y in stride(from: 6.0, to: r.height, by: 13) {
            for x in [0.0, r.width] { p.addEllipse(in: CGRect(x: x-3, y: y-3, width: 6, height: 6)) }
        }
        return p
    }
}
