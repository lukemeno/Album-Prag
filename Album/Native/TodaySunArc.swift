import SwiftUI

struct SunArcScale {
    static let range = 360...1380
    let width: CGFloat
    static let height: CGFloat = 76
    private var radius: CGFloat { max(1, width / 2 - 22) }

    func point(at minute: Int) -> CGPoint {
        let t = CGFloat(Self.clamp(minute) - Self.range.lowerBound) / CGFloat(Self.range.count - 1)
        return CGPoint(x: width / 2 - radius * cos(.pi * t), y: Self.height * (1 - sin(.pi * t)))
    }

    func minute(at x: CGFloat) -> Int {
        let cosine = min(1, max(-1, (width / 2 - x) / radius))
        return Self.range.lowerBound + Int((acos(cosine) / .pi * CGFloat(Self.range.count - 1)).rounded())
    }

    func path(until minute: Int) -> Path {
        var path = Path()
        path.move(to: point(at: Self.range.lowerBound))
        let end = Self.clamp(minute)
        for value in stride(from: Self.range.lowerBound + 10, to: end, by: 10) {
            path.addLine(to: point(at: value))
        }
        path.addLine(to: point(at: end))
        return path
    }

    static func clamp(_ minute: Int) -> Int { min(range.upperBound, max(range.lowerBound, minute)) }

    static func snap(_ minute: Int, to stops: [Int], holding: Int?) -> Int? {
        if let holding, abs(holding - minute) <= 14, stops.contains(holding) { return holding }
        return stops.filter { range.contains($0) && abs($0 - minute) <= 10 }
            .min { (abs($0 - minute), $0) < (abs($1 - minute), $1) }
    }

    static func label(_ minute: Int) -> String {
        let value = min(1439, max(0, minute))
        return String(format: "%02d:%02d", value / 60, value % 60)
    }
}

struct TodaySunArc: View {
    let minute: Int
    let isPreview: Bool
    let stops: [PlanStop]
    let focusID: String?
    let referenceMinute: (Int) -> Double
    let isDaylight: (Int) -> Bool
    let onChange: (Int, Bool) -> Void
    let onNow: () -> Void
    var canReturnToNow = true

    @Environment(AlbumStore.self) private var store
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.accessibilityReduceTransparency) private var opaque
    @Environment(\.colorSchemeContrast) private var contrast
    @AppStorage(TageslichtAppearance.key) private var appearance: TageslichtAppearance = .automatic
    @State private var choosingTime = false
    @State private var lastUpdate = ContinuousClock.now
    @GestureState private var drag = Scrub()

    private struct Scrub: Equatable {
        var horizontal: Bool?
        var minute: Int?
        var snap: Int?
    }

    var body: some View {
        let current = drag.minute ?? minute
        let daylight = isDaylight(current)
        let palette = TageslichtPalette(referenceMinute: referenceMinute(current), appearance: appearance)
        let focus = stops.first { $0.id == focusID }
        let shape = RoundedRectangle(cornerRadius: TageslichtMetrics.radius, style: .continuous)
        VStack(spacing: 0) {
            readout(at: current, focus: focus)
                .padding(.horizontal, Stitch.Space.m)
                .padding(.top, Stitch.Space.s)
            GeometryReader { proxy in
                let scale = SunArcScale(width: proxy.size.width)
                track(scale: scale, current: current, daylight: daylight, palette: palette)
                    .padding(.top, 19)
                    .frame(width: proxy.size.width, height: proxy.size.height, alignment: .top)
                    .contentShape(Rectangle())
                    .simultaneousGesture(scrub(scale))
            }
            .frame(height: SunArcScale.height + 38)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Sonnenbogen")
            .accessibilityIdentifier("tageslicht-arc")
            .accessibilityValue([SunArcScale.label(current), focus?.place.title].compactMap { $0 }.joined(separator: ", "))
            .accessibilityHint("In Schritten von 15 Minuten durch den Tag gehen.")
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: onChange(SunArcScale.clamp(current + 15), false)
                case .decrement: onChange(SunArcScale.clamp(current - 15), false)
                @unknown default: break
                }
            }
            timeControls
            if appearance != .automatic {
                Text("Darstellung fest: \(appearance.title)")
                    .schrift(.klein)
                    .foregroundStyle(ReiseStil.sekundaer)
                    .padding(.bottom, Stitch.Space.s)
            }
        }
        .foregroundStyle(ReiseStil.tinte)
        // Fläche und Schrift sind nur hell oder dunkel. Gleiten sie mit der Sonne, wird die Karte abends grau.
        .background {
            shape.fill(.regularMaterial)
                .overlay(shape.fill(Stitch.card.opacity(opaque || contrast == .increased ? 1 : TageslichtPalette.glassOpacity)))
                .overlay(shape.strokeBorder(contrast == .increased ? ReiseStil.sekundaer : Color.white.opacity(0.35), lineWidth: 1))
                .stitchElevation(.floating)
        }
        .sensoryFeedback(.selection, trigger: drag.snap) { _, snap in snap != nil }
        .onChange(of: drag) { old, new in
            if let value = new.minute {
                let now = ContinuousClock.now
                if old.minute == nil || old.snap != new.snap || now - lastUpdate >= .milliseconds(100) {
                    lastUpdate = now
                    onChange(value, true)
                }
            } else if let value = old.minute {
                onChange(value, false)
            }
        }
        .sheet(isPresented: $choosingTime) {
            SunArcTimePicker(minute: minute, stops: stops) { value in onChange(value, false) }
        }
    }

    private func scrub(_ scale: SunArcScale) -> some Gesture {
        DragGesture(minimumDistance: 8).updating($drag) { value, state, transaction in
            if state.horizontal == nil {
                state.horizontal = abs(value.translation.width) > abs(value.translation.height)
            }
            guard state.horizontal == true else { return }
            transaction.disablesAnimations = true
            let raw = scale.minute(at: value.location.x)
            state.snap = SunArcScale.snap(raw, to: stops.compactMap(\.arrivalMinute), holding: state.snap)
            state.minute = state.snap ?? raw
        }
    }

    private func readout(at time: Int, focus: PlanStop?) -> some View {
        let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout())
        return layout {
            Text(SunArcScale.label(time))
                .schrift(.seitentitel)
                .monospacedDigit()
                .minimumScaleFactor(0.75)
                .lineLimit(1)
                .layoutPriority(1)
            if !type.isAccessibilitySize { Spacer(minLength: 4) }
            VStack(alignment: type.isAccessibilitySize ? .leading : .trailing, spacing: 2) {
                if let focus {
                    Text(focus.place.title).schrift(.neben.semibold)
                        .lineLimit(type.isAccessibilitySize ? nil : 2)
                } else if !stops.isEmpty {
                    Text("Tagesende").schrift(.neben.semibold)
                }
                Text(isPreview || drag.minute != nil ? "Vorschau" : "Ortszeit")
                    .schrift(.klein)
                    .foregroundStyle(ReiseStil.sekundaer)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var timeControls: some View {
        let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout())
        return layout {
            if !type.isAccessibilitySize { Text("06:00").foregroundStyle(ReiseStil.sekundaer) }
            Button { choosingTime = true } label: {
                HStack(spacing: 5) {
                    Image(systemName: "clock").accessibilityHidden(true)
                    Text("Zeit wählen").fixedSize(horizontal: false, vertical: true)
                }
                .schrift(.neben.semibold)
                .foregroundStyle(ReiseStil.tinte)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Stitch.card, in: RoundedRectangle(cornerRadius: Stitch.Radius.small))
                .frame(maxWidth: .infinity, minHeight: TageslichtMetrics.hit)
                .contentShape(Rectangle())
            }
            .accessibilityIdentifier("tageslicht-choose-time")
            if isPreview && canReturnToNow {
                Button(action: onNow) {
                    Text("Jetzt")
                        .frame(minWidth: TageslichtMetrics.hit, minHeight: TageslichtMetrics.hit)
                        .contentShape(Rectangle())
                }
                .accessibilityIdentifier("tageslicht-now")
            }
            if !type.isAccessibilitySize { Text("23:00").foregroundStyle(ReiseStil.sekundaer) }
        }
        .buttonStyle(.plain)
        .foregroundStyle(ReiseStil.tinte)
        .schrift(.klein.semibold)
        .monospacedDigit()
        .padding(.horizontal, Stitch.Space.m)
    }

    private func track(scale: SunArcScale, current: Int, daylight: Bool, palette: TageslichtPalette) -> some View {
        let center = scale.point(at: current)
        let glow = daylight ? palette.sun : Color(red: 0.87, green: 0.9, blue: 1)
        let edge = daylight ? palette.sunEdge : Color(red: 0.66, green: 0.72, blue: 0.91)
        return ZStack(alignment: .topLeading) {
            scale.path(until: SunArcScale.range.upperBound)
                .stroke(ReiseStil.sekundaer, style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [2, 5]))
            scale.path(until: current)
                .stroke(LinearGradient(colors: [edge, palette.accent], startPoint: .leading, endPoint: .trailing),
                        style: StrokeStyle(lineWidth: 3, lineCap: .round))
            Rectangle().fill(ReiseStil.sekundaer.opacity(0.45)).frame(height: 1).offset(y: SunArcScale.height)
            ForEach(clusters(scale)) { cluster in
                let hot = cluster.stops.contains { $0.id == focusID }
                let stop = cluster.stops.first { $0.id == focusID } ?? cluster.first
                SunArcPhoto(stop: stop, root: store.root, grouped: cluster.stops.count > 1)
                    .equatable()
                    .frame(width: 24, height: 24)
                    .overlay(Circle().strokeBorder(hot ? ReiseStil.link : Stitch.card, lineWidth: 2))
                    .stitchElevation(.object)
                    .scaleEffect(hot ? 1.3 : 1)
                    .position(cluster.point)
            }
            Circle()
                .fill(RadialGradient(colors: [.white, glow, edge], center: UnitPoint(x: 0.35, y: 0.35),
                                     startRadius: 1, endRadius: 21))
                .frame(width: 30, height: 30)
                .overlay(Circle().strokeBorder(ReiseStil.sekundaer, lineWidth: 1))
                .background(Circle().fill(glow.opacity(0.26)).padding(-6))
                .shadow(color: glow.opacity(0.75), radius: 11)
                .overlay {
                    if !daylight {
                        Image(systemName: "moon.fill").font(.system(size: 15)).foregroundStyle(.indigo)
                    }
                }
                .position(center)
        }
        .frame(width: scale.width, height: SunArcScale.height)
    }

    private struct Cluster: Identifiable {
        let first: PlanStop
        let point: CGPoint
        var stops: [PlanStop]
        var id: String { first.id }
    }

    private func clusters(_ scale: SunArcScale) -> [Cluster] {
        var groups: [Cluster] = []
        for stop in stops {
            guard let minute = stop.arrivalMinute, SunArcScale.range.contains(minute) else { continue }
            let point = scale.point(at: minute)
            if let i = groups.lastIndex(where: { hypot($0.point.x - point.x, $0.point.y - point.y) < 32 }) {
                groups[i].stops.append(stop)
            } else {
                groups.append(Cluster(first: stop, point: point, stops: [stop]))
            }
        }
        return groups
    }
}

private struct SunArcPhoto: View, Equatable {
    let stop: PlanStop
    let root: URL
    let grouped: Bool

    var body: some View {
        ZStack {
            if let image = stop.place.displayImage {
                AlbumPhoto(asset: image, root: root, thumbnailWidth: 180)
            } else {
                Circle().fill(.background)
                Image(systemName: "mappin").font(.system(size: 13))
            }
        }
        .clipShape(Circle())
        .background {
            if grouped { Circle().fill(.background).offset(x: 4, y: -3).stitchElevation(.pinned) }
        }
    }
}

private struct SunArcTimePicker: View {
    @Environment(\.dismiss) private var dismiss
    @State private var hour: Int
    @State private var minute: Int
    let stops: [PlanStop]
    let choose: (Int) -> Void

    init(minute: Int, stops: [PlanStop], choose: @escaping (Int) -> Void) {
        let value = SunArcScale.clamp(minute)
        _hour = State(initialValue: value / 60)
        _minute = State(initialValue: value % 60)
        self.stops = stops
        self.choose = choose
    }

    var body: some View {
        NavigationStack {
            List {
                HStack(spacing: 0) {
                    Picker("Stunde", selection: $hour) {
                        ForEach(6...23, id: \.self) { Text(String(format: "%02d", $0)) }
                    }
                    Text(":").schrift(.titel)
                    Picker("Minute", selection: $minute) {
                        ForEach(0..<(hour == 23 ? 1 : 60), id: \.self) { Text(String(format: "%02d", $0)) }
                    }
                }
                .pickerStyle(.wheel)
                .onChange(of: hour) { if hour == 23 { minute = 0 } }
                .listRowBackground(Stitch.card)
                if stops.contains(where: { $0.arrivalMinute != nil }) {
                    Section {
                        ForEach(stops) { stop in
                            if let arrival = stop.arrivalMinute, TodaySelection.dayMinutes.contains(arrival) {
                                Button {
                                    choose(arrival)
                                    dismiss()
                                } label: {
                                    HStack(spacing: Stitch.Space.s) {
                                        Text(SunArcScale.label(arrival))
                                            .schrift(.neben.semibold)
                                            .monospacedDigit()
                                            .foregroundStyle(Stitch.ink)
                                        Text(stop.place.title)
                                            .schrift(.text)
                                            .foregroundStyle(Stitch.ink)
                                    }
                                    .frame(maxWidth: .infinity, minHeight: TageslichtMetrics.hit, alignment: .leading)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .listRowBackground(Stitch.card)
                            } else if stop.arrivalMinute != nil {
                                Text("\(stop.place.title) · Außerhalb des Reisetags")
                                    .schrift(.neben)
                                    .foregroundStyle(Stitch.inkSoft)
                                    .listRowBackground(Stitch.card)
                            }
                        }
                    } header: {
                        Text("Geplante Stopps")
                            .schrift(.klein.semibold)
                            .foregroundStyle(Stitch.inkSoft)
                            .textCase(nil)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(PaperBackground())
            .blattKopf("Zeit wählen", closeLabel: "Abbrechen", onClose: { dismiss() })
            .festeAktion {
                Button("Übernehmen") {
                    choose(SunArcScale.clamp(hour * 60 + minute))
                    dismiss()
                }
                .buttonStyle(StitchButton(primary: true))
            }
        }
    }
}
