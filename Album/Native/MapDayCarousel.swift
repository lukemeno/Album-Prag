import MapKit
import SwiftUI

struct MapDayRoute: Identifiable {
    struct Line: Identifiable {
        let id: String
        let coordinates: [CLLocationCoordinate2D]
    }

    let day: TripDay
    let places: [Place]
    let lines: [Line]
    let distance: Double?
    var id: TripDay { day }
    var estimatedMinutes: Int? { distance.map(DayPlanGenerator.walkingMinutes) }

    /// Die Reihenfolge stammt aus dem Tagesplan. Lücken trennen sichtbare Teilstrecken.
    init(day: TripDay, ordered: [Place], matches: (Place) -> Bool = { _ in true }) {
        self.day = day
        var visible: [Place] = []
        var result: [Line] = []
        var points: [CLLocationCoordinate2D] = []
        var meters = 0.0
        func finishLine() {
            if points.count > 1 {
                result.append(Line(id: "\(day.rawValue)-\(result.count)", coordinates: points))
            }
            points.removeAll()
        }
        for place in ordered {
            guard matches(place) else { finishLine(); continue }
            visible.append(place)
            guard let coordinate = place.coordinate else { finishLine(); continue }
            if let previous = points.last { meters += DayPlanGenerator.distance(previous, coordinate) }
            points.append(coordinate)
        }
        finishLine()
        places = visible
        lines = result
        distance = meters > 0 ? meters : nil
    }

    /// Feste Anzahl vorab berechneter Zwischenstände, auch für eine Strecke mit nur zwei Punkten.
    func frames() -> [[Line]] {
        guard !lines.isEmpty else { return [] }
        let edgeCount = lines.reduce(0) { $0 + $1.coordinates.count - 1 }
        return (1...12).map { frame in
            var remaining = Double(edgeCount * frame) / 12
            var visible: [Line] = []
            for line in lines where remaining > 0 {
                let edges = line.coordinates.count - 1
                if remaining >= Double(edges) {
                    visible.append(line)
                    remaining -= Double(edges)
                    continue
                }
                let index = Int(remaining)
                var points = Array(line.coordinates.prefix(index + 1))
                let t = remaining - Double(index)
                if t > 0 {
                    let a = line.coordinates[index], b = line.coordinates[index + 1]
                    let delta = (b.longitude - a.longitude).remainder(dividingBy: 360)
                    points.append(CLLocationCoordinate2D(
                        latitude: a.latitude + (b.latitude - a.latitude) * t,
                        longitude: (a.longitude + delta * t).remainder(dividingBy: 360)
                    ))
                }
                visible.append(Line(id: line.id, coordinates: points))
                break
            }
            return visible
        }
    }
}

struct MapDayCarousel: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var type
    let routes: [MapDayRoute]
    let selectedDay: TripDay?
    let selectedID: String?
    let calendar: TripCalendar
    let root: URL
    let onPickDay: (TripDay) -> Void
    let onShow: (Place) -> Void
    let onDetails: (Place) -> Void
    let onRainPlan: (() -> Void)?

    private var route: MapDayRoute? { routes.first { $0.day == selectedDay } }

    var body: some View {
        VStack(alignment: .leading, spacing: Stitch.Space.s) {
            let layout = type >= .xxLarge ? AnyLayout(VStackLayout(alignment: .leading, spacing: Stitch.Space.xxs)) : AnyLayout(HStackLayout(spacing: Stitch.Space.s))
            layout {
                Menu {
                    ForEach(routes) { entry in
                        Button {
                            onPickDay(entry.day)
                        } label: {
                            if entry.day == selectedDay {
                                Label(calendar.dayTitle(entry.day), systemImage: "checkmark")
                            } else { Text(calendar.dayTitle(entry.day)) }
                        }
                        .accessibilityIdentifier("map-day-\(entry.day.rawValue)")
                    }
                } label: {
                    HStack(spacing: 6) {
                        Text(selectedDay.map(calendar.shortDate) ?? "Tagesroute")
                        if !routes.isEmpty { Image(systemName: "chevron.down").font(.caption.bold()) }
                    }
                    .schrift(.text.semibold)
                    .foregroundStyle(ReiseStil.tinte)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .disabled(routes.isEmpty)
                .accessibilityLabel(selectedDay.map { "Tag wechseln, aktuell \(calendar.dayTitle($0))" } ?? "Tag wechseln")
                .accessibilityIdentifier("map-day-menu")
                if type < .xxLarge { Spacer(minLength: 0) }
                if let onRainPlan {
                    Button(action: onRainPlan) {
                        Label("Regenplan", systemImage: "cloud.rain")
                            .schrift(.neben.semibold)
                            .foregroundStyle(ReiseStil.link)
                            .frame(minWidth: 44, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel("Regenplan öffnen")
                    .accessibilityIdentifier("map-rain-plan")
                }
            }
            .padding(.horizontal, Stitch.Space.page)

            if let route, !route.places.isEmpty {
                let next = route.places.first { !$0.visited }?.id
                ScrollViewReader { proxy in
                    ScrollView(.horizontal) {
                        LazyHStack(spacing: 10) {
                            ForEach(route.places) { place in
                                card(place, isNext: place.id == next).id(place.id)
                            }
                        }
                        .scrollTargetLayout()
                    }
                    .safeAreaPadding(.horizontal, 20)
                    .scrollTargetBehavior(.viewAligned)
                    .scrollIndicators(.hidden)
                    .accessibilityIdentifier("map-day-carousel")
                    .onChange(of: selectedID, initial: true) { previous, id in
                        guard let target = id ?? route.places.first?.id else { return }
                        withAnimation(reduceMotion || previous == id ? nil : .snappy) {
                            proxy.scrollTo(target, anchor: .center)
                        }
                    }
                    .id(route.day)
                }
                if let meters = route.distance, let minutes = route.estimatedMinutes {
                    let km = (meters * 1.3 / 1000).formatted(.number.precision(.fractionLength(1)))
                    Text("Geschätzt · \(km) km · \(max(1, minutes)) Min. zu Fuß")
                        .schrift(.klein)
                        .foregroundStyle(ReiseStil.sekundaer)
                        .padding(.horizontal, Stitch.Space.page)
                        .accessibilityIdentifier("map-day-estimate")
                }
            } else {
                Text("Für diesen Tag ist noch nichts geplant.")
                    .schrift(.text)
                    .foregroundStyle(ReiseStil.sekundaer)
                    .padding(.horizontal, Stitch.Space.page)
            }
        }
        .padding(.bottom, 12)
    }

    private func card(_ place: Place, isNext: Bool) -> some View {
        let selected = place.id == selectedID
        let shape = RoundedRectangle(cornerRadius: Stitch.Radius.card, style: .continuous)
        return HStack(spacing: 4) {
            Button { onShow(place) } label: {
                HStack(spacing: 12) {
                    if !type.isAccessibilitySize {
                        ReiseOrtsbild(place: place, root: root, width: 150)
                            .frame(width: 64, height: 64)
                            .clipShape(RoundedRectangle(cornerRadius: Stitch.Radius.small, style: .continuous))
                            .accessibilityHidden(true)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        if isNext && !place.visited {
                            Text("Als Nächstes")
                                .schrift(.klein.semibold)
                                .foregroundStyle(ReiseStil.link)
                        }
                        Text(place.title)
                            .schrift(.ort)
                            .foregroundStyle(ReiseStil.tinte)
                        Text(place.coordinate == nil ? "Ohne Kartenposition" : place.category)
                            .schrift(.klein)
                            .foregroundStyle(ReiseStil.sekundaer)
                    }
                    .lineLimit(type.isAccessibilitySize ? nil : 2)
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                }
                .frame(minHeight: 68)
                .contentShape(Rectangle())
            }
            .accessibilityLabel(place.title)
            .accessibilityAddTraits(selected ? .isSelected : [])
            .accessibilityIdentifier("map-card-\(place.id)")
            .accessibilityHint(place.coordinate == nil ? "Öffnet die Ortsdetails" : "Zeigt den Ort auf der Karte")
            Button { onDetails(place) } label: {
                Image(systemName: "chevron.right")
                    .font(.body.bold())
                    .foregroundStyle(ReiseStil.link)
                    .frame(width: 44, height: 52)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Details zu \(place.title)")
            .accessibilityIdentifier("map-card-details-\(place.id)")
        }
        .buttonStyle(.plain)
        .padding(10)
        .frame(width: type.isAccessibilitySize ? 300 : 268)
        .background(isNext ? ReiseStil.auswahl : ReiseStil.papier, in: shape)
        .overlay(shape.strokeBorder(selected ? ReiseStil.link : ReiseStil.auswahl, lineWidth: selected ? 2 : 1))
        .contentShape(shape)
    }
}

/// Die gepunktete Strecke auf Karte und Tagesplan. Eigene Marken statt `MapPolyline`: MapKit streckt
/// gezeichnete Linien je nach Zoomstufe, die Punkte werden dann doppelt so groß und unscharf.
struct RouteDots: MapContent {
    let lines: [MapDayRoute.Line]
    /// Ausschnitt und Breite der Karte; ohne beides ist der Punktabstand noch unbekannt.
    let region: MKCoordinateRegion?
    let width: CGFloat
    var opacity = 1.0

    private struct Dot: Identifiable {
        let id: String
        let coordinate: CLLocationCoordinate2D
    }

    var body: some MapContent {
        ForEach(dots) { dot in
            Annotation("", coordinate: dot.coordinate, anchor: .center) {
                Circle().fill(ReiseStil.link.opacity(opacity))
                    .frame(width: 6, height: 6)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            .annotationTitles(.hidden)
        }
    }

    /// Ein Punkt alle 12 pt, nur im Ausschnitt und seinem Rand. Um die Halte bleibt Platz,
    /// sonst lägen die Punkte auf den Marken.
    private var dots: [Dot] {
        guard let region, width > 0, region.span.longitudeDelta > 0 else { return [] }
        let pitch = region.span.longitudeDelta / width * 12
        let stretch = 1 / max(0.2, cos(region.center.latitude * .pi / 180))
        var result: [Dot] = []
        let stops = lines.flatMap(\.coordinates)
        for line in lines {
            var carry = 0.0
            var index = 0
            for (from, to) in zip(line.coordinates, line.coordinates.dropFirst()) {
                let dLat = to.latitude - from.latitude, dLon = to.longitude - from.longitude
                let length = hypot(dLon, dLat * stretch)
                var at = carry
                while at <= length && length > 0 {
                    let coordinate = CLLocationCoordinate2D(latitude: from.latitude + dLat * at / length,
                                                            longitude: from.longitude + dLon * at / length)
                    if abs(coordinate.latitude - region.center.latitude) <= region.span.latitudeDelta,
                       abs(coordinate.longitude - region.center.longitude) <= region.span.longitudeDelta,
                       !stops.contains(where: { hypot($0.longitude - coordinate.longitude,
                                                      ($0.latitude - coordinate.latitude) * stretch) < pitch * 1.6 }) {
                        result.append(Dot(id: "\(line.id)-\(index)", coordinate: coordinate))
                    }
                    index += 1
                    at += pitch
                }
                carry = at - length
            }
        }
        return result
    }
}
