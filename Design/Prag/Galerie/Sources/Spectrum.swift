import SwiftUI

extension EditionView {
    func prism(_ w: CGFloat, _ h: CGFloat) -> some View {
        let span = w - 32
        let band = h * 0.34
        let indexAt: (CGFloat) -> Int = { x in
            let unit = (span - 12) * 0.24
            let extra = (span - 12) * 0.28
            if x < 16 + unit + (stop == 0 ? extra : 0) + 3 { return 0 }
            if x > w - 16 - unit - (stop == 2 ? extra : 0) - 3 { return 2 }
            return 1
        }
        let active = finger.map { indexAt($0.x) } ?? stop
        let colors = [Color(rgb: 0xff532a), Color(rgb: 0xe7fb49), Color(rgb: 0xf3a4da)]
        return VStack(alignment: .leading, spacing: 0) {
            bar { caption(date) }
            title(.system(size: 88, weight: .black).width(.expanded), uppercase: true)
                .tracking(-4).padding(.horizontal, 16)
            HStack(alignment: .center, spacing: 6) {
                ForEach(0..<3) { n in
                    let width = (span - 12) * (n == active ? 0.52 : 0.24)
                    let height = band * (n == active ? 1 : 0.89)
                    Button { selectStop(n) } label: {
                        ZStack(alignment: .bottom) {
                            scene(3, zoom: 1.24, pan: CGFloat(1 - n) * 55)
                                .saturation(n == active ? 1.1 : 0.65)
                            Image(systemName: sight(n).symbol)
                                .font(.system(size: 21, weight: .semibold))
                                .foregroundStyle(ink).frame(width: 50, height: 50)
                                .background(colors[n], in: Circle()).padding(.bottom, 14)
                        }
                        .frame(width: width, height: height)
                        .clipShape(UnevenRoundedRectangle(topLeadingRadius: width / 2,
                                                          bottomLeadingRadius: n == 1 ? 2 : width / 2,
                                                          bottomTrailingRadius: width / 2,
                                                          topTrailingRadius: n == 2 ? 2 : width / 2))
                    }.accessibilityLabel(sight(n).name)
                }
            }
            .frame(width: span, height: band).padding(.horizontal, 16)
            .contentShape(Rectangle())
            .simultaneousGesture(DragGesture(minimumDistance: 8)
                .updating($finger) { v, state, _ in state = v.location }
                .onEnded { v in selectStop(indexAt(v.location.x)) })
            HStack(spacing: 0) {
                ForEach(0..<6) { n in
                    dayButton(n) {
                        Text("\(n + 4)").font(.system(size: 23, weight: .black))
                            .frame(maxWidth: .infinity).frame(height: 52)
                            .foregroundStyle(n == day ? paper : ink)
                            .background(n == day ? ink : .clear)
                            .overlay { Rectangle().stroke(ink, lineWidth: 1) }
                    }
                }
            }.padding(.horizontal, 16).padding(.vertical, 16)
            ForEach(0..<3) { n in
                stopButton(n) {
                    HStack(spacing: 13) {
                        Text(time(n)).font(.system(size: 14, weight: .bold, design: .monospaced))
                        Text(sight(n).name).font(.system(size: 23, weight: .bold).width(.condensed))
                            .lineLimit(1).minimumScaleFactor(0.6)
                        Spacer(minLength: 0)
                        Image(systemName: n == stop ? "arrow.up.right" : "arrow.right")
                            .font(.system(size: 21, weight: .bold))
                    }
                    .padding(.horizontal, 15).frame(maxHeight: .infinity)
                    .background(n == stop ? colors[n] : .clear)
                    .overlay(alignment: .bottom) { Rectangle().fill(ink).frame(height: 1.2) }
                }.padding(.horizontal, 16)
            }
        }.padding(.bottom, 10)
    }

    func twilight(_ w: CGFloat, _ h: CGFloat) -> some View {
        let width = w - 40
        let imageHeight = h * 0.41
        let fraction = finger.map { min(0.94, max(0.06, $0.x / width)) } ?? [0.72, 0.50, 0.26][stop]
        let split = fraction * width
        return VStack(spacing: 0) {
            bar { caption("Blaue Stunde") }
            title(.custom("Didot", size: 60)).padding(.horizontal, 18)
            ZStack(alignment: .leading) {
                filteredScene(night: true)
                filteredScene(night: false)
                    .mask(alignment: .leading) { Rectangle().frame(width: split) }
                Rectangle().fill(.white).frame(width: 1.5).offset(x: split - 0.75)
                HStack {
                    Image(systemName: "sun.max.fill")
                    Spacer()
                    Image(systemName: "moon.stars.fill")
                }.font(.system(size: 19)).foregroundStyle(.white).shadow(radius: 3)
                    .padding(22).frame(maxHeight: .infinity, alignment: .top)
                Image(systemName: "arrow.left.and.right")
                    .font(.system(size: 16, weight: .semibold)).foregroundStyle(paper)
                    .frame(width: 42, height: 42).background(ink, in: Circle())
                    .shadow(color: paper.opacity(0.32), radius: 5, y: 3)
                    .offset(x: split - 21, y: imageHeight * 0.19)
            }
            .frame(width: width, height: imageHeight)
            .clipShape(.rect(cornerRadius: 28))
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0)
                .updating($finger) { value, state, _ in state = value.location }
                .onEnded { v in
                    let x = v.location.x / width
                    selectStop(x > 0.61 ? 0 : x > 0.38 ? 1 : 2)
                })
            .accessibilityElement(children: .ignore).accessibilityLabel("Lichtwechsel")
            .accessibilityValue(current.name)
            .accessibilityAdjustableAction { selectStop(stop + ($0 == .increment ? 1 : -1)) }
            .padding(.top, 6)
            HStack {
                Text(date).font(.custom("Didot-Italic", size: 22)).lineLimit(1).minimumScaleFactor(0.7)
                Spacer()
                Image(systemName: "calendar").font(.body)
            }.foregroundStyle(highlight).padding(.horizontal, 23).padding(.top, 13)
            days(.system(size: 17, weight: .medium, design: .rounded)).padding(.horizontal, 12).padding(.vertical, 5)
            ForEach(0..<3) { n in
                stopButton(n) {
                    HStack(spacing: 13) {
                        Image(systemName: ["sunrise", "sun.max", "sunset"][n]).frame(width: 24)
                        Text(time(n)).font(.system(size: 13, weight: .medium, design: .rounded))
                        Text(sight(n).name).font(.system(size: 20, weight: .medium, design: .serif))
                            .lineLimit(1).minimumScaleFactor(0.6)
                        Spacer(minLength: 0)
                        if stop == n { Image(systemName: "circle.fill").font(.system(size: 8)) }
                    }.frame(maxHeight: .infinity).padding(.horizontal, 16)
                        .foregroundStyle(n == stop ? paper : ink)
                        .background(n == stop ? highlight : .clear, in: RoundedRectangle(cornerRadius: 17))
                }.padding(.horizontal, 17)
            }
        }.padding(.bottom, 10)
    }

    private func filteredScene(night: Bool) -> some View {
        scene(5, zoom: 1.05)
            .saturation(night ? 0.32 : 1.15)
            .colorMultiply(night ? Color(rgb: 0x637dc2) : Color(rgb: 0xffe6c6))
            .overlay {
                if night {
                    LinearGradient(colors: [paper, paper.opacity(0.12), .clear], startPoint: .top, endPoint: .bottom)
                    Canvas { ctx, s in
                        for i in 1...44 {
                            let x = Double((i * 197) % 283) / 283 * s.width
                            let y = Double((i * i * 17) % 149) / 149 * s.height * 0.25
                            let d = i.isMultiple(of: 7) ? 2.5 : 1.0
                            ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: d, height: d)), with: .color(ink.opacity(0.8)))
                        }
                    }
                } else {
                    LinearGradient(colors: [.orange.opacity(0.36), .clear], startPoint: .top, endPoint: .bottom)
                }
            }
    }
}
