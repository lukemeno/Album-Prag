import Foundation

/// Nur lesende Antworten aus dem offenen Album. Leere Vorschlagslisten verhindern automatische Änderungen.
@MainActor
enum LocalTravelHelp {
    static func reply(to message: String, store: AlbumStore, calendar: TripCalendar? = nil) -> AssistantReply {
        let calendar = calendar ?? store.tripCalendar
        let question = message.lowercased()
        let places = store.places.filter { !$0.deferred && !$0.passedBy.contains(store.me) }

        func names(_ options: [Place]) -> String {
            var lines = options.prefix(6).map { "• " + $0.title }
            if options.count > 6 { lines.append("… und \(options.count - 6) weitere") }
            return lines.joined(separator: "\n")
        }

        let answer: String
        if question.contains("regen") || question.contains("regnet") {
            let indoors = ["museum", "kino", "theater", "galerie", "bibliothek", "café", "cafe"]
            let candidates = places.filter { place in
                place.category == "Essen & Trinken" || indoors.contains { place.title.localizedCaseInsensitiveContains($0) }
            }
            if candidates.isEmpty {
                answer = "Für einen Regentag fehlt noch eine passende Idee. Speichere zum Beispiel ein Museum oder ein Café."
            } else {
                answer = "Für einen Regentag kommen diese Orte infrage. Prüfe vorab, ob sie geöffnet sind und Plätze drinnen haben.\n\n" + names(candidates)
            }
        } else if ["essen", "restaurant", "café", "cafe"].contains(where: question.contains) {
            let food = places.filter { $0.category == "Essen & Trinken" }
            answer = food.isEmpty
                ? "Speichere zuerst ein Café oder Restaurant unter „Essen & Trinken“."
                : "Deine gespeicherten Orte für Essen und Trinken\n\n" + names(food)
        } else if ["plan", "heute", "jetzt"].contains(where: question.contains) {
            let day = calendar.todayInTrip ?? store.franked.compactMap(\.plannedDate).filter(calendar.contains).min()
            if let day, !store.plan(for: day).isEmpty {
                let stops = store.plan(for: day)
                let plan = stops.enumerated().map { index, place in
                    "\(index + 1). \(place.title)" + (place.visited ? " · besucht" : "")
                }
                answer = calendar.dayTitle(day) + "\n\n" + plan.joined(separator: "\n")
            } else {
                answer = "Für diesen Tag sind noch keine Stopps geplant. Ordne im Tagesplan einen gespeicherten Ort zu."
            }
        } else {
            answer = "Ich kann dir deinen Tagesplan, gespeicherte Essensideen oder einen Regenplan zeigen. Tippe dazu „Tagesplan“, „Essen“ oder „Regenplan“ ein."
        }
        return AssistantReply(answer: "Lokal aus deinem Album\n\n" + answer, sources: [], places: [],
                              plan: [], preferences: [], usage: nil)
    }
}
