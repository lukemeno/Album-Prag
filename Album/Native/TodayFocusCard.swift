import SwiftUI

/// Der Halt, um den es gerade geht: großes Bild, Name, Zeit. Tippen öffnet den Ort.
struct TodayFocusCard: View {
    @Environment(AlbumStore.self) private var store
    @Environment(\.dynamicTypeSize) private var type
    let plan: TodayPresentation
    let stop: PlanStop
    let live: Bool
    let previewingTime: Bool
    let open: (Place) -> Void

    private var status: String {
        if live { return stop.isRunning(at: plan.defaultMinute) ? "Jetzt" : "Als Nächstes" }
        return previewingTime ? "Zeitvorschau" : "Erster Halt"
    }

    var body: some View {
        Button { open(stop.place) } label: {
            VStack(alignment: .leading, spacing: type.isAccessibilitySize ? Stitch.Space.xs : Stitch.Space.xxs) {
                Text(status).schrift(.klein.semibold)
                Text(stop.place.title)
                    .schrift(.ortGross)
                    .ohneWortbruch(stop.place.title)
                Text([stop.zeitraum, stop.note].compactMap { $0 }.joined(separator: ", "))
                    .schrift(.neben).monospacedDigit()
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .foregroundStyle(.white)
            .padding(.horizontal, Stitch.Space.page)
            .padding(.vertical, type.isAccessibilitySize ? Stitch.Space.l : Stitch.Space.page)
            .frame(maxWidth: .infinity, minHeight: 204, alignment: .bottomLeading)
            .background {
                ZStack {
                    ReiseOrtsbild(place: stop.place, root: store.root, width: 900)
                    if type.isAccessibilitySize {
                        Color.black.opacity(0.45)
                    }
                    LinearGradient(
                        stops: type.isAccessibilitySize
                            ? [.init(color: .black.opacity(0.2), location: 0),
                               .init(color: .black.opacity(0.65), location: 0.4),
                               .init(color: .black.opacity(0.88), location: 1)]
                            : [.init(color: .clear, location: 0),
                               .init(color: .black.opacity(0.5), location: 0.5),
                               .init(color: .black.opacity(0.8), location: 1)],
                        startPoint: .top, endPoint: .bottom
                    )
                }
                .accessibilityHidden(true)
            }
            .clipShape(RoundedRectangle(cornerRadius: Stitch.Radius.stage, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: Stitch.Radius.stage, style: .continuous))
        }
        .buttonStyle(KartenDruck())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Öffnet den Ort")
        .accessibilityIdentifier("native-next-stop")
    }
}

extension PlanStop {
    /// „10:06 bis 10:51“, ohne feste Uhrzeit die Tageszeit.
    var zeitraum: String {
        guard let start = arrivalMinute else { return slot.capitalized }
        guard let duration = durationMinutes else { return SunArcScale.label(start) }
        return "\(SunArcScale.label(start)) bis \(SunArcScale.label(start + duration))"
    }
    var uhrzeit: String { arrivalMinute.map(SunArcScale.label) ?? slot.capitalized }
    var fussweg: String? { walkingMinutes.map { "\($0) Min. zu Fuß" } }
}

/// Die Nummer eines Halts: Haken für „Besucht“, dunkel für den nächsten Halt.
struct HaltKreis: View {
    let number: Int
    var visited = false
    var next = false
    var size: CGFloat = 30
    @ScaledMetric(relativeTo: .footnote) private var scaledDiameter: CGFloat = 30
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let factor = min(1.35, max(1, scaledDiameter / 30))
        let diameter = size * factor
        ZStack {
            if visited {
                Image(systemName: "checkmark").transition(.scale(scale: 0.2).combined(with: .opacity))
            } else {
                Text("\(number)").contentTransition(.numericText()).transition(.opacity)
            }
        }
        .font(.system(size: size * 0.46 * factor, weight: .bold))
        .foregroundStyle(visited ? Stitch.Stamp.ink : next ? ReiseStil.papier : ReiseStil.tinte)
        .frame(width: diameter, height: diameter)
        .background(visited ? Stitch.Stamp.mint : next ? ReiseStil.link : ReiseStil.auswahl, in: Circle())
        // Ein abgehakter Halt springt kurz auf, die Markierung wandert zum nächsten.
        .animation(reduceMotion ? nil : .spring(response: 0.36, dampingFraction: 0.6), value: visited)
        .animation(reduceMotion ? nil : .smooth(duration: 0.3), value: next)
        .accessibilityLabel(visited ? "Besucht" : "Halt \(number)")
    }
}

/// Der gepunktete Weg zwischen zwei Halten.
struct WegPunkte: View {
    var body: some View {
        GeometryReader { proxy in
            Path { path in
                path.move(to: CGPoint(x: proxy.size.width / 2, y: 0))
                path.addLine(to: CGPoint(x: proxy.size.width / 2, y: proxy.size.height))
            }
            .stroke(ReiseStil.sekundaer.opacity(0.5), style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [0.1, 5]))
        }
        .frame(width: 2)
        .accessibilityHidden(true)
    }
}

/// Ein Halt als Zeile in einer weißen Karte: Nummer, Name, eine Unterzeile, rechts die Uhrzeit.
struct HaltZeile: View {
    @Environment(\.dynamicTypeSize) private var type
    let number: Int
    let stop: PlanStop
    var next = false
    let detail: String
    /// Gepunkteter Weg zum nächsten Halt.
    var connected = false
    var showsArrow = false

    var body: some View {
        let compact = type >= .xxLarge
        HStack(alignment: .top, spacing: Stitch.Space.s) {
            VStack(spacing: Stitch.Space.xxs) {
                HaltKreis(number: number, visited: stop.place.visited, next: next && !stop.place.visited)
                if connected { WegPunkte() }
            }
            VStack(alignment: .leading, spacing: 0) {
                if compact { time }
                Text(stop.place.title).schrift(.ort).foregroundStyle(ReiseStil.tinte)
                    .ohneWortbruch(stop.place.title)
                Text(detail).schrift(next && !stop.place.visited ? .klein.semibold : .klein)
                    .foregroundStyle(next && !stop.place.visited ? ReiseStil.link : ReiseStil.sekundaer)
            }
            .multilineTextAlignment(.leading)
            .padding(.bottom, connected ? Stitch.Space.m : 0)
            .frame(maxWidth: .infinity, alignment: .leading)
            if !compact { time.padding(.top, Stitch.Space.xxs) }
            if showsArrow { ZeilenPfeil().padding(.top, Stitch.Space.xs) }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.top, Stitch.Space.xs)
        .padding(.bottom, connected ? 0 : Stitch.Space.xs)
        .contentShape(Rectangle())
    }

    private var time: some View {
        Text(stop.uhrzeit).schrift(.neben.semibold).foregroundStyle(ReiseStil.tinte).monospacedDigit()
    }
}

/// „Route zu …“, der dunkle Hauptknopf unterwegs.
struct RouteKnopf: View {
    let place: Place
    var title: String?
    var body: some View {
        Button { openWalkingRoute(to: place) } label: {
            Label(title ?? "Route zu \(place.title)", systemImage: "location").lineLimit(2)
        }
        .buttonStyle(StitchButton(primary: true))
        .accessibilityHint("Öffnet den Fußweg in Apple Karten")
    }
}

struct VisitSparkles: View {
    @State private var expanded = false
    var body: some View {
        ZStack {
            ForEach(0..<9) { index in
                Capsule().fill([Stitch.Stamp.butter, Stitch.Stamp.rose, Stitch.Stamp.mint][index % 3])
                    .frame(width: 3, height: 8)
                    .offset(y: expanded ? -60 : -24)
                    .rotationEffect(.degrees(Double(index) * 40))
            }
        }
        .opacity(expanded ? 0 : 1)
        .onAppear { withAnimation(.easeOut(duration: 0.55)) { expanded = true } }
        .accessibilityHidden(true)
    }
}
