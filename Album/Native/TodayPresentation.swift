import SwiftUI
import CoreLocation

/// A single real instant drives the whole trip. Scrubbing never moves this clock.
struct TripClock {
    let calendar: TripCalendar
    let minute: Int
    let destination: CLLocationCoordinate2D?

    init(trip: TripInfo, destination: CLLocationCoordinate2D?, zone: TimeZone?, instant: Date) {
        let calendar = TripCalendar(trip: trip, fallbackTimeZone: zone, now: { instant })
        self.calendar = calendar
        self.destination = destination
        minute = calendar.minute(of: instant)
    }

    @MainActor func solar(on day: TripDay, store: AlbumStore) -> TripSolarTimes {
        TripSolarTimes.resolve(day: day, timeZone: calendar.resolvedTimeZone,
                               coordinate: store.solarCoordinate(for: day) ?? destination)
    }
}

extension EnvironmentValues {
    @Entry var tripClock: TripClock?
}

struct TripDaylightHost: ViewModifier {
    @Environment(\.isExampleTrip) private var isExampleTrip
    @Environment(TripLibrary.self) private var library
    @Environment(\.scenePhase) private var scenePhase
    @State private var instant = Date()
    @State private var location: (key: Target, match: TripDestinationLookup.Match)?

    private struct Target: Equatable {
        let trip: UUID?
        let destination: String?
    }

    private func clock(_ store: AlbumStore, target: Target) -> TripClock {
        let match = location?.key == target ? location?.match : nil
        let trip = store.data.trip
        var now = instant
        #if DEBUG
        if ProcessInfo.processInfo.environment["ALBUM_TODAY"] != nil {
            now = TripCalendar(trip: trip, fallbackTimeZone: match?.timeZone).currentDate
        }
        #endif
        return TripClock(trip: trip, destination: match?.coordinate, zone: match?.timeZone, instant: now)
    }

    func body(content: Content) -> some View {
        let store = library.activeStore
        let target = Target(trip: library.activeID, destination: store?.data.trip.destination)
        let clock = store.map { self.clock($0, target: target) }
        let palette = store.flatMap { store in
            clock.map { clock in
                let solar = clock.solar(on: clock.calendar.today, store: store)
                return TageslichtPalette(referenceMinute: solar.referenceMinute(for: clock.minute))
            }
        }
        content
            .environment(\.tripClock, clock)
            .tageslichtTheme(automatic: palette)
            .task(id: target) {
                location = nil
                guard !isExampleTrip, let store, let match = await TripDestinationLookup.shared.resolve(for: store),
                      !Task.isCancelled else { return }
                location = (target, match)
            }
            .task(id: scenePhase == .active ? library.activeID : nil) {
                guard scenePhase == .active, store != nil else { return }
                while !Task.isCancelled {
                    let now = Date()
                    instant = now
                    let delay = 60 - now.timeIntervalSince1970.truncatingRemainder(dividingBy: 60)
                    do { try await Task.sleep(for: .seconds(delay)) } catch { return }
                }
            }
    }
}

@Observable final class TodaySelection {
    static let dayMinutes = 0..<(24 * 60)
    var selectedDay: TripDay?
    private(set) var previewMinute: Int?
    private(set) var settledMinute: Int?
    /// Liegt der zuletzt gewählte Tag nach dem vorigen? Daraus ergibt sich, von welcher Seite er hereinkommt.
    private(set) var forward = true

    /// Wahl durch die Person: Richtung merken, heute bleibt „live“.
    func go(to day: TripDay, in calendar: TripCalendar) {
        if let current = self.day(in: calendar) { forward = day >= current }
        select(day == calendar.todayInTrip ? nil : day)
    }

    func select(_ day: TripDay?) {
        selectedDay = day
        resetTime()
    }

    func preview(_ minute: Int, dragging: Bool) {
        // Geplante Stopps können außerhalb des bedienbaren Sonnenbogens liegen.
        guard Self.dayMinutes.contains(minute) else { return }
        previewMinute = minute
        if !dragging { settledMinute = previewMinute }
    }

    private func resetTime() {
        previewMinute = nil
        settledMinute = nil
    }

    func day(in calendar: TripCalendar) -> TripDay? {
        if let selectedDay, calendar.contains(selectedDay) { return selectedDay }
        if calendar.phase == .after { return calendar.trip.endDate }
        guard calendar.isValidRange else { return nil }
        return calendar.todayInTrip ?? calendar.trip.startDate
    }

    func now(in calendar: TripCalendar) {
        if calendar.todayInTrip != nil { selectedDay = nil }
        resetTime()
    }
}

struct TodayPresentation {
    let day: TripDay
    let clock: TripClock
    let solar: TripSolarTimes
    let stops: [PlanStop]

    var isToday: Bool { day == clock.calendar.todayInTrip }
    var defaultMinute: Int {
        if isToday { return clock.minute }
        guard let arrival = stops.first?.arrivalMinute, TodaySelection.dayMinutes.contains(arrival) else { return 600 }
        return arrival
    }

    func focus(previewMinute: Int?) -> PlanStop? {
        guard let minute = previewMinute else {
            return isToday ? stops.nextOpen(at: clock.minute) : stops.first
        }
        return stops.first { stop in
            guard let start = stop.arrivalMinute else { return false }
            return start + (stop.durationMinutes ?? 1) > minute
        }
    }
}

extension [PlanStop] {
    /// Der nächste Halt, auch wenn unterwegs niemand „Besucht“ tippt: Hat ein späterer Halt schon begonnen,
    /// ist der frühere vorbei. Nach dem letzten Halt bleibt dieser stehen, bis er abgehakt ist.
    func nextOpen(at minute: Int?) -> PlanStop? {
        let open = filter { !$0.place.visited }
        guard let minute, let started = open.lastIndex(where: { ($0.arrivalMinute ?? .max) <= minute }) else { return open.first }
        let over = open[started].arrivalMinute.map { $0 + (open[started].durationMinutes ?? 0) <= minute } ?? false
        return over && open.indices.contains(started + 1) ? open[started + 1] : open[started]
    }
}
