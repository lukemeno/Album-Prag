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
