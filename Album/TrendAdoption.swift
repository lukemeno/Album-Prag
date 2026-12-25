import CoreLocation
import Foundation

/// Wo ein angesagter Ort in dieser Reise steht.
enum TrendPlaceStatus: Equatable {
    case idea, planned, removed
}

/// Ergebnis einer übernommenen Reise. Enthält alles, was zum Rückgängigmachen nötig ist.
struct TrendTripAdoption: Equatable {
    /// Neu im Tagesplan.
    let planned: Int
    /// Neu in den Ideen.
    let ideas: Int
    /// Stand vorher schon in der Reise und blieb unverändert.
    let unchanged: Int
    let addedIDs: [String]
    let previous: [Place]
}

extension AlbumStore {
    func trendStatus(_ item: TrendPlace) -> TrendPlaceStatus? {
        guard let place = trendMatch(item) else { return nil }
        if place.deleted { return .removed }
        return place.plannedDate != nil || place.day != nil ? .planned : .idea
    }

    /// Übernimmt einen Ort als offene Idee. Ein früher entfernter Ort kommt zurück.
    @discardableResult func adoptTrendPlace(_ item: TrendPlace, in city: TrendCity) -> Bool {
        switch trendMatch(item) {
        case nil: return saveTogether([trendIdea(item, in: city)])
        case let place? where place.deleted: return saveTogether([Self.reopened(place)])
        case .some: return true
        }
    }

    /// Übernimmt eine fertige Reise in einem Schritt. Mit Tagesplan füllt sie die Reisetage der Reihe nach,
    /// überzählige Tage der Vorlage werden zu Ideen. Schon geplante Orte behalten ihren Tag.
    func adoptTrendTrip(_ trip: TrendTrip, in city: TrendCity, withPlan: Bool) -> TrendTripAdoption? {
        let days = withPlan ? tripCalendar.days : []
        var changes: [Place] = []
        var previous: [Place] = []
        var addedIDs: [String] = []
        var planned = 0, ideas = 0, unchanged = 0

        for (index, templateDay) in trip.days.enumerated() {
            let date = index < days.count ? days[index] : nil
            var order = date.map { (plan(for: $0).compactMap(\.dayOrder).max() ?? -1) + 1 } ?? 0
            for item in city.stops(on: templateDay) {
                let existing = trendMatch(item)
                var place = existing.map { $0.deleted ? Self.reopened($0) : $0 } ?? trendIdea(item, in: city)
                let isActive = existing.map { !$0.deleted } ?? false
                if isActive && (date == nil || place.plannedDate != nil) {
                    unchanged += 1
                    continue
                }
                if let date {
                    place.franked = true
                    place.deferred = false
                    place.passedBy.removeAll { $0 == me }
                    place.plannedDate = date
                    place.planningSchemaVersion = 2
                    place.day = nil
                    place.dayOrder = order
                    order += 1
                    planned += 1
                } else {
                    ideas += 1
                }
                if let existing { previous.append(existing) } else { addedIDs.append(place.id) }
                changes.append(place)
            }
        }
        guard changes.isEmpty || saveTogether(changes) else { return nil }
        return TrendTripAdoption(planned: planned, ideas: ideas, unchanged: unchanged, addedIDs: addedIDs, previous: previous)
    }

    /// Nimmt eine übernommene Reise zurück: neue Orte weg, vorher vorhandene wieder wie zuvor.
    @discardableResult func undoTrendTrip(_ adoption: TrendTripAdoption) -> Bool {
        var succeeded = true
        for id in adoption.addedIDs {
            guard var place = data.places.first(where: { $0.id == id }), !place.deleted else { continue }
            place.deleted = true
            succeeded = upsert(place) && succeeded
        }
        for old in adoption.previous {
            guard var place = data.places.first(where: { $0.id == old.id }) else { continue }
            place.deleted = old.deleted
            place.franked = old.franked
            place.deferred = old.deferred
            place.passedBy = old.passedBy
            place.plannedDate = old.plannedDate
            place.planningSchemaVersion = old.planningSchemaVersion
            place.day = old.day
            place.dayOrder = old.dayOrder
            succeeded = upsert(place) && succeeded
        }
        return succeeded
    }

    /// Setzt für eine Reise ohne Datum den Zeitraum passend zur fertigen Reise.
    @discardableResult func setTrendTripDates(start: TripDay, dayCount: Int, in city: TrendCity) -> Bool {
        guard tripCalendar.days.isEmpty, dayCount > 0 else { return false }
        var info = data.trip
        if info.timeZoneIdentifier == nil { info.timeZoneIdentifier = city.timeZoneIdentifier }
        let tripCalendar = TripCalendar(trip: info)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = tripCalendar.timeZone
        guard let first = tripCalendar.date(for: start),
              let last = calendar.date(byAdding: .day, value: dayCount - 1, to: first) else { return false }
        info.startDate = start
        info.endDate = tripCalendar.day(from: last)
        return updateTrip(info)
    }

    /// Derselbe Ort über Kennung oder über gleichen Namen in der Nähe. Vorhandene Orte haben Vorrang vor entfernten.
    private func trendMatch(_ item: TrendPlace) -> Place? {
        if let place = data.places.first(where: { $0.id == item.placeID && !$0.deleted }) { return place }
        let title = Self.normalizedDiscoveryTitle(item.name)
        let location = CLLocation(latitude: item.latitude, longitude: item.longitude)
        let sameName = data.places.first { place in
            guard !place.deleted, let coordinate = place.coordinate,
                  Self.normalizedDiscoveryTitle(place.title) == title else { return false }
            return CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude).distance(from: location) <= 250
        }
        return sameName ?? data.places.first { $0.id == item.placeID }
    }

    private func trendIdea(_ item: TrendPlace, in city: TrendCity) -> Place {
        let note = [item.note, city.reason(for: item)].compactMap { $0 }.joined(separator: "\n")
        return Place(id: item.placeID, title: item.name, note: note, category: item.theme.category,
                     author: me, lat: item.latitude, lng: item.longitude)
    }

    private static func reopened(_ place: Place) -> Place {
        var place = place
        place.deleted = false
        place.franked = false
        place.deferred = false
        place.visited = false
        place.plannedDate = nil
        place.day = nil
        place.dayOrder = nil
        place.approvals = []
        place.passedBy = []
        return place
    }
}
