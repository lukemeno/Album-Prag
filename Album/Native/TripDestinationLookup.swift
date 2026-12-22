import MapKit

extension AlbumStore {
    func solarCoordinate(for day: TripDay) -> CLLocationCoordinate2D? {
        let stop = places.first { $0.plannedDate == day }
        return tripRegionContext(for: stop).region?.center
    }
}

/// Karte und Heute teilen die Zielsuche. Die Zuordnung lebt nur während der App-Sitzung.
@MainActor
final class TripDestinationLookup {
    static let shared = TripDestinationLookup()

    struct Match {
        let coordinate: CLLocationCoordinate2D
        let timeZone: TimeZone?
    }

    private struct Key: Hashable {
        let albumID: String
        let destination: String
    }

    private struct Pending {
        let search: MKLocalSearch
        let task: Task<Match?, Never>
        var callers: Set<UUID>
    }

    private var saved: [Key: Match] = [:]
    private var pending: [Key: Pending] = [:]

    func resolve(for store: AlbumStore, allowTitle: Bool = false) async -> Match? {
        let environment = ProcessInfo.processInfo.environment
        guard !Task.isCancelled,
              environment["XCTestConfigurationFilePath"] == nil,
              environment["ALBUM_TEST_STORE"] == nil || environment["ALBUM_LIVE_SEARCH_QA"] == "1",
              let name = destination(for: store, allowTitle: allowTitle),
              !name.isEmpty else { return nil }

        let key = Key(albumID: store.data.albumID, destination: name.lowercased())
        if let match = saved[key] { return match }
        guard store.tripRegionContext.region == nil || store.tripCalendar.resolvedTimeZone == nil else { return nil }

        let caller = UUID()
        let task: Task<Match?, Never>
        if let existing = pending[key] {
            pending[key]?.callers.insert(caller)
            task = existing.task
        } else {
            let request = MKLocalSearch.Request()
            request.naturalLanguageQuery = name
            request.resultTypes = .address
            let search = MKLocalSearch(request: request)
            task = Task {
                guard !Task.isCancelled, let items = try? await search.start().mapItems,
                      !Task.isCancelled, let first = items.first else { return nil }
                let coordinate: CLLocationCoordinate2D
                if #available(iOS 26.0, *) { coordinate = first.location.coordinate }
                else { coordinate = first.placemark.coordinate }
                guard CLLocationCoordinate2DIsValid(coordinate) else { return nil }
                let zone = first.timeZone
                return Match(coordinate: coordinate, timeZone: items.allSatisfy { $0.timeZone == zone } ? zone : nil)
            }
            pending[key] = Pending(search: search, task: task, callers: [caller])
        }

        return await withTaskCancellationHandler {
            let match = await task.value
            defer { release(key, caller: caller) }
            guard !Task.isCancelled, store.data.albumID == key.albumID,
                  destination(for: store, allowTitle: allowTitle)?.lowercased() == key.destination
            else { return nil }
            saved[key] = match
            return match
        } onCancel: {
            Task { @MainActor in self.release(key, caller: caller) }
        }
    }

    private func destination(for store: AlbumStore, allowTitle: Bool) -> String? {
        let value = allowTitle ? store.tripRegionContext.name : store.data.trip.destination
        return value?.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func release(_ key: Key, caller: UUID) {
        guard pending[key]?.callers.remove(caller) != nil,
              pending[key]?.callers.isEmpty == true, let request = pending.removeValue(forKey: key) else { return }
        request.task.cancel()
        if request.search.isSearching { request.search.cancel() }
    }
}
