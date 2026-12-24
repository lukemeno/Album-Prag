import SwiftUI

extension EditionView {
    // The full-bleed illustration dissolves into the evening itinerary.
    func vesper(_ w: CGFloat, _ h: CGFloat) -> some View {
        let cover = h * 0.585
        return VStack(spacing: 0) {
            ZStack(alignment: .top) {
                scene(7, zoom: 1.18, pan: pull * 0.28 + CGFloat(day - 2) * 7)
                    .overlay {
                        LinearGradient(stops: [
                            .init(color: paper.opacity(0.66), location: 0),
                            .init(color: paper.opacity(0.05), location: 0.38),
                            .init(color: .clear, location: 0.61),
                            .init(color: paper, location: 1)
                        ], startPoint: .top, endPoint: .bottom)
                    }
                    .frame(height: cover + 110).offset(y: -104)
                VStack(spacing: 0) {
                    bar { caption("Album  ✳  Oktober") }
                    title(.custom("Didot-Italic", size: min(w * 0.32, 132)))
                        .tracking(-3).padding(.horizontal, 22)
                        .shadow(color: paper.opacity(0.35), radius: 12, y: 3)
                    Spacer()
                    HStack {
                        Text(dayName).font(.custom("Baskerville-Italic", size: 37))
                        Spacer()
                        ForEach([-1, 1], id: \.self) { direction in
                            Button { selectDay(day + direction) } label: {
                                Image(systemName: direction < 0 ? "arrow.left" : "arrow.right")
                                    .frame(width: 44, height: 44)
                                    .overlay { Circle().stroke(ink.opacity(0.5)) }
                            }
                            .disabled(!(0..<6).contains(day + direction))
                            .accessibilityLabel(direction < 0 ? "Vortag" : "Folgetag")
                        }
                    }.padding(.horizontal, 24)
                }
                .frame(height: cover)
            }
            .frame(width: w, height: cover, alignment: .top)
            .contentShape(Rectangle()).gesture(advanceDay())
            days(.custom("Baskerville", size: 25)).padding(.horizontal, 15).padding(.vertical, 11)
            VStack(spacing: 0) {
                ForEach(0..<3) { n in
                    Rectangle().fill(ink.opacity(0.22)).frame(height: 1)
                    HStack(spacing: 0) {
                        stopButton(n) {
                            HStack(spacing: 16) {
                                Text(time(n)).font(.system(size: 12, design: .monospaced))
                                    .foregroundStyle(highlight)
                                Text(sight(n).name).font(.custom(n == stop ? "Baskerville-Italic" : "Baskerville", size: 26))
                                    .lineLimit(1).minimumScaleFactor(0.64)
                                Spacer(minLength: 0)
                            }.frame(maxHeight: .infinity)
                        }
                        visit(n)
                    }
                }
            }.padding(.leading, 25).padding(.trailing, 13).padding(.bottom, 14)
        }
    }

    func hotel(_ w: CGFloat, _ h: CGFloat) -> some View {
        let windowWidth = min(w * 0.70, h * 0.37)
        let windowHeight = h * 0.335
        return VStack(spacing: 0) {
            bar { caption("Grand Hôtel", size: 13) }.foregroundStyle(highlight)
            ZStack(alignment: .bottom) {
                Canvas { context, size in
                    let center = CGPoint(x: size.width / 2, y: size.height)
                    for n in 0...48 {
                        let angle = .pi * Double(n) / 48
                        var ray = Path()
                        ray.move(to: center)
                        ray.addLine(to: CGPoint(x: center.x + cos(angle) * size.height * 1.4,
                                                y: center.y - sin(angle) * size.height * 1.4))
                        context.stroke(ray, with: .color(highlight.opacity(n % 4 == 0 ? 0.7 : 0.32)), lineWidth: 0.7)
                    }
                }.mask(LinearGradient(colors: [.clear, .white, .white], startPoint: .top, endPoint: .bottom))
                scene(4, zoom: 1.14, pan: CGFloat(2 - day) * 4 + pull * 0.1)
                    .frame(width: windowWidth, height: windowHeight)
                    .clipShape(HotelArch())
                    .overlay { HotelArch().stroke(highlight, lineWidth: 2) }
                    .padding(6).background(paper, in: HotelArch())
                    .overlay { HotelArch().stroke(highlight, lineWidth: 1) }
                HStack(spacing: 0) {
                    ForEach(0..<3) { n in
                        VStack(spacing: 0) {
                            Image(systemName: "diamond.fill").font(.system(size: 6))
                            Rectangle().frame(width: 1, height: CGFloat(32 + 13 * n))
                        }
                    }
                }.foregroundStyle(highlight).frame(maxWidth: .infinity, alignment: .leading).padding(.leading, 16)
            }
            .frame(height: windowHeight + 23)
            .contentShape(Rectangle()).gesture(advanceDay())
            Rectangle().fill(highlight).frame(height: 1)
            title(.custom("Didot", size: 53), uppercase: true)
                .tracking(4).padding(.horizontal, 20).padding(.vertical, 5)
            HStack(spacing: 0) {
                ForEach(0..<6) { n in
                    dayButton(n) {
                        VStack(spacing: 3) {
                            Image(systemName: n == day ? "key.fill" : "diamond").font(.system(size: 10))
                            Text(String(format: "%02d", n + 4)).font(.custom("Baskerville", size: 20))
                        }
                        .frame(maxWidth: .infinity).frame(height: 53)
                        .background(n == day ? highlight : .clear, in: UnevenRoundedRectangle(topLeadingRadius: 24, topTrailingRadius: 24))
                        .foregroundStyle(n == day ? paper : highlight)
                    }
                }
            }.padding(.horizontal, 22)
            Rectangle().fill(highlight).frame(height: 1)
            caption(date).foregroundStyle(highlight).padding(.top, 14)
            ForEach(0..<3) { n in
                stopButton(n) {
                    HStack(spacing: 12) {
                        Text(time(n)).font(.custom("Baskerville", size: 18))
                        Rectangle().fill(highlight.opacity(0.55)).frame(height: 1).frame(maxWidth: 36)
                        Text(sight(n).name).font(.custom(stop == n ? "Baskerville-Italic" : "Baskerville", size: 24))
                            .lineLimit(1).minimumScaleFactor(0.58)
                        Spacer(minLength: 0)
                        Image(systemName: stop == n ? "diamond.fill" : "diamond")
                            .font(.system(size: 11)).foregroundStyle(highlight)
                    }.frame(maxHeight: .infinity).padding(.horizontal, 32)
                }
            }
        }
        .padding(.bottom, 14)
        .overlay {
            Rectangle().stroke(highlight.opacity(0.65), lineWidth: 0.7)
                .padding(.horizontal, 10).padding(.bottom, 4).allowsHitTesting(false)
        }
    }

    func film(_ w: CGFloat, _ h: CGFloat) -> some View {
        let frameWidth = w * 0.77
        let imageHeight = h * 0.315
        return VStack(alignment: .leading, spacing: 0) {
            bar { caption("Kontaktbogen  /  Oktober") }
            HStack(alignment: .lastTextBaseline, spacing: 12) {
                title(.system(size: 65, weight: .black).width(.condensed)).tracking(-2)
                Spacer(minLength: 2)
                Text("0\(day + 4)").font(.system(size: 49, weight: .light, design: .monospaced))
                    .foregroundStyle(highlight).contentTransition(.numericText())
            }.padding(.horizontal, 20)
            VStack(spacing: 9) {
                sprockets
                ZStack {
                    ForEach(0..<3) { n in
                        let x = CGFloat(n - stop) * (frameWidth + 9)
                        scene(5, zoom: 1.44, pan: CGFloat(1 - n) * frameWidth * 0.18)
                            .frame(width: frameWidth, height: imageHeight)
                            .overlay(alignment: .bottomLeading) {
                                Text(time(n)).font(.system(size: 13, weight: .bold, design: .monospaced))
                                    .foregroundStyle(.white).padding(7).background(.black.opacity(0.6)).padding(8)
                            }
                            .opacity(n == stop ? 1 : 0.62)
                            .offset(x: x + (reduce ? 0 : pull))
                    }
                }.frame(width: w, height: imageHeight).clipped()
                sprockets
            }
            .padding(.vertical, 9).background(ink)
            .contentShape(Rectangle()).gesture(advanceFrame())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Filmstreifen")
            .accessibilityValue(current.name)
            .accessibilityAdjustableAction { selectStop(stop + ($0 == .increment ? 1 : -1)) }
            .padding(.top, 12)
            HStack {
                caption(dayName)
                Spacer()
                Button { selectStop(stop - 1) } label: { Image(systemName: "arrow.left").frame(width: 44, height: 44) }
                    .disabled(stop == 0).accessibilityLabel("Voriger Halt")
                Button { selectStop(stop + 1) } label: { Image(systemName: "arrow.right").frame(width: 44, height: 44) }
                    .disabled(stop == 2).accessibilityLabel("Nächster Halt")
            }.padding(.horizontal, 20)
            days(.system(size: 18, weight: .bold, design: .monospaced), square: true).padding(.horizontal, 10)
            ForEach(0..<3) { n in
                Rectangle().frame(height: 1).padding(.horizontal, 20)
                HStack(spacing: 0) {
                    stopButton(n) {
                        HStack(spacing: 12) {
                            Image(systemName: stop == n ? "play.fill" : "minus").frame(width: 16)
                            Text(sight(n).name).font(.system(size: 21, weight: .bold).width(.condensed))
                                .lineLimit(1).minimumScaleFactor(0.65)
                            Spacer(minLength: 0)
                            Text(time(n)).font(.system(.caption, design: .monospaced))
                        }
                        .foregroundStyle(stop == n ? highlight : ink).frame(maxHeight: .infinity)
                    }
                    visit(n)
                }.padding(.leading, 21).padding(.trailing, 8)
            }.padding(.top, 5)
        }.padding(.bottom, 8)
    }

    private var sprockets: some View {
        HStack(spacing: 7) {
            ForEach(0..<20) { _ in
                RoundedRectangle(cornerRadius: 1.5).fill(paper).frame(height: 8)
            }
        }.padding(.horizontal, 5)
    }

    func advanceFrame() -> some Gesture {
        DragGesture(minimumDistance: 8, coordinateSpace: .global)
            .updating($pull) { v, state, _ in
                state = v.translation.width * ((stop == 0 && v.translation.width > 0) || (stop == 2 && v.translation.width < 0) ? 0.18 : 1)
            }
            .onEnded { v in
                let x = v.predictedEndTranslation.width
                if abs(x) > 46 { selectStop(stop + (x < 0 ? 1 : -1)) }
            }
    }

    func garden(_ w: CGFloat, _ h: CGFloat) -> some View {
        let diameter = min(h * 0.34, w * 0.66)
        return VStack(spacing: 0) {
            bar { caption("Herbarium  ✳  Oktober") }
            title(.custom("Baskerville-Italic", size: 70)).padding(.horizontal, 22)
            ZStack {
                scene(6, zoom: 1.1 + CGFloat(stop) * 0.12)
                    .frame(width: diameter, height: diameter)
                    .clipShape(PetalEdge())
                    .overlay { PetalEdge().stroke(ink, lineWidth: 1.2) }
                    .padding(6).overlay { PetalEdge().stroke(ink.opacity(0.45), lineWidth: 0.7) }
                ForEach(0..<2) { side in
                    BlossomBranch(ink: ink, bloom: Color(rgb: 0xe3493b))
                        .frame(width: w * 0.29, height: diameter * 0.9)
                        .scaleEffect(x: side == 0 ? 1 : -1, y: 1)
                        .rotationEffect(.degrees(reduce ? 0 : Double(side == 0 ? 1 : -1) * (Double(day - 2) * 2 + pull / 15)))
                        .offset(x: (side == 0 ? -1 : 1) * w * 0.334, y: 15)
                }
            }
            .frame(width: w, height: diameter + 18)
            .contentShape(Rectangle()).gesture(advanceDay())
            Text(date).font(.custom("Baskerville-Italic", size: 20)).padding(.vertical, 6)
            HStack(spacing: 0) {
                ForEach(0..<6) { n in
                    dayButton(n) {
                        Text("\(n + 4)").font(.custom("Baskerville", size: 23))
                            .foregroundStyle(day == n ? paper : ink)
                            .frame(maxWidth: .infinity).frame(height: 48)
                            .background {
                                if n == day { PetalEdge(count: 9, depth: 0.12).fill(ink).frame(width: 46, height: 46) }
                            }
                    }
                }
            }.padding(.horizontal, 19)
            ForEach(0..<3) { n in
                HStack(spacing: 0) {
                    stopButton(n) {
                        HStack(spacing: 11) {
                            Image(systemName: stop == n ? "leaf.fill" : "leaf").frame(width: 20)
                            Text(sight(n).name).font(.custom("Baskerville", size: 24))
                                .lineLimit(1).minimumScaleFactor(0.6)
                            Spacer(minLength: 2)
                            Text(time(n)).font(.custom("Baskerville-Italic", size: 17))
                        }.frame(maxHeight: .infinity)
                    }
                    visit(n)
                }
                .overlay(alignment: .bottom) { Rectangle().fill(ink.opacity(0.26)).frame(height: 0.7) }
                .padding(.leading, 24).padding(.trailing, 14)
            }
        }.padding(.bottom, 9)
    }
}

private struct HotelArch: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: 0, y: r.height))
        p.addArc(center: CGPoint(x: r.midX, y: r.midX), radius: r.midX,
                 startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
        p.closeSubpath()
        return p
    }
}

struct PetalEdge: Shape {
    var count = 24
    var depth = 0.04
    func path(in r: CGRect) -> Path {
        var p = Path()
        for i in 0...(count * 20) {
            let a = Double(i) * .pi / Double(count * 10)
            let radius = 1 - depth * (1 + cos(a * Double(count))) / 2
            let point = CGPoint(x: r.midX * (1 + radius * cos(a)), y: r.midY * (1 + radius * sin(a)))
            if i == 0 { p.move(to: point) } else { p.addLine(to: point) }
        }
        p.closeSubpath()
        return p
    }
}

private struct BlossomBranch: View {
    let ink: Color
    let bloom: Color
    var body: some View {
        Canvas { ctx, s in
            var stem = Path()
            stem.move(to: CGPoint(x: s.width, y: s.height))
            stem.addCurve(to: CGPoint(x: s.width * 0.36, y: s.height * 0.12),
                          control1: CGPoint(x: s.width * 0.06, y: s.height * 0.8),
                          control2: CGPoint(x: s.width * 0.18, y: s.height * 0.4))
            ctx.stroke(stem, with: .color(ink), lineWidth: 1.6)
            for i in 0..<7 {
                let t = Double(i) / 7
                var leaf = ctx
                leaf.translateBy(x: s.width * (0.25 + 0.53 * t * t), y: s.height * (0.24 + 0.7 * t))
                leaf.rotate(by: .degrees(i % 2 == 0 ? -33 : 56))
                let length = s.width * (i % 2 == 0 ? 0.49 : 0.63)
                var blade = Path()
                blade.move(to: .zero)
                blade.addQuadCurve(to: CGPoint(x: 0, y: -length), control: CGPoint(x: 21, y: -length / 2))
                blade.addQuadCurve(to: .zero, control: CGPoint(x: -17, y: -length / 2))
                leaf.fill(blade, with: .color(Color(rgb: 0x425c3e)))
                leaf.stroke(Path(CGRect(x: 0, y: -length * 0.82, width: 0.5, height: length * 0.82)), with: .color(.white.opacity(0.7)), lineWidth: 0.5)
            }
            for (x, y, radius) in [(0.36, 0.12, 0.26), (0.61, 0.72, 0.21), (0.21, 0.5, 0.17)] {
                var flower = ctx
                flower.translateBy(x: s.width * x, y: s.height * y)
                let r = radius * s.width
                for _ in 0..<8 {
                    flower.rotate(by: .degrees(45))
                    flower.fill(Path(ellipseIn: CGRect(x: -r * 0.32, y: -r, width: r * 0.64, height: r)), with: .color(bloom))
                }
                flower.fill(Path(ellipseIn: CGRect(x: -r * 0.28, y: -r * 0.28, width: r * 0.56, height: r * 0.56)), with: .color(ink))
            }
        }.allowsHitTesting(false)
    }
}
