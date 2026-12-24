import Foundation
import Observation

@Observable
@MainActor
final class TodayPresentation {
    private(set) var selectedDay: TripDay?
    private(set) var previewMinute: Int?
    private(set) var focusStopID: String?
    private(set) var updatedAt = Date.distantPast

    var isPreviewing: Bool { previewMinute != nil }
    func displayedMinute(liveMinute: Int) -> Int { previewMinute ?? liveMinute }

    func select(day: TripDay?, stops: [PlanStop], liveDay: TripDay?, liveMinute: Int) {
        selectedDay = day
        previewMinute = nil
        updateFocus(stops: stops, liveMinute: liveMinute, liveDay: liveDay)
    }

    func preview(minute: Int, stops: [PlanStop], liveDay: TripDay?) {
        let clamped = min(23 * 60, max(6 * 60, minute))
        previewMinute = clamped
        updateFocus(stops: stops, liveMinute: clamped, liveDay: liveDay)
    }

    func reset(stops: [PlanStop], liveMinute: Int, liveDay: TripDay?) {
        previewMinute = nil
        updateFocus(stops: stops, liveMinute: liveMinute, liveDay: liveDay)
    }

    @discardableResult
    func snap(minute: Int, stops: [PlanStop], previousStopID: String?) -> String? {
        if let previous = stops.first(where: { $0.id == previousStopID }),
           let arrival = previous.arrivalMinute,
           abs(arrival - minute) <= TageslichtMetrics.snapReleaseRadius {
            focusStopID = previous.id
            updatedAt = Date()
            return previous.id
        }
        let candidates = stops.compactMap { stop -> (String, Int, Int)? in
            guard let arrival = stop.arrivalMinute else { return nil }
            return (stop.id, arrival, abs(arrival - minute))
        }.filter { $0.2 <= TageslichtMetrics.snapRadius }
        let winner = candidates.sorted { lhs, rhs in lhs.2 == rhs.2 ? (lhs.1 == rhs.1 ? lhs.0 < rhs.0 : lhs.1 < rhs.1) : lhs.2 < rhs.2 }.first
        if let winner { focusStopID = winner.0 }
        else { updateFocus(stops: stops, liveMinute: minute, liveDay: selectedDay) }
        updatedAt = Date()
        return winner?.0
    }

    private func updateFocus(stops: [PlanStop], liveMinute: Int, liveDay: TripDay?) {
        if let stop = stops.first(where: { stop in
            let start = stop.arrivalMinute ?? 0
            return start + (stop.visitDurationMinutes ?? 60) > liveMinute
        }) {
            focusStopID = stop.id
        } else {
            focusStopID = stops.last?.id
        }
        updatedAt = Date()
    }
}
