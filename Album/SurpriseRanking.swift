import Foundation

/// Stimmungen für alle, die noch kein Ziel haben. Jede steht für Themen aus dem Katalog.
enum SurpriseMood: String, CaseIterable, Identifiable {
    case city, food, nightlife, art, view

    var id: String { rawValue }

    var title: String {
        switch self {
        case .city: "Stadtmensch"
        case .food: "Essen"
        case .nightlife: "Nachtleben"
        case .art: "Kunst"
        case .view: "Aussicht"
        }
    }

    var hint: String {
        switch self {
        case .city: "Highlights und Shopping"
        case .food: "Restaurants und Cafés"
        case .nightlife: "Bars und Clubs"
        case .art: "Museen und Kultur"
        case .view: "Türme, Dächer und Hügel"
        }
    }

    var symbol: String {
        switch self {
        case .city: "building.2"
        case .food: "fork.knife"
        case .nightlife: "moon.stars"
        case .art: "paintpalette"
        case .view: "binoculars"
        }
    }

    var themes: Set<TrendTheme> {
        switch self {
        case .city: [.highlights, .shopping]
        case .food: [.food, .cafes]
        case .nightlife: [.nightlife]
        case .art: [.culture]
        case .view: [.view]
        }
    }
}

/// Eine Stadt als Vorschlag, mit den Orten, die zur Stimmung passen.
struct SurpriseSuggestion: Identifiable {
    let city: TrendCity
    /// Passende Orte, häufig gezeigte zuerst.
    let matching: [TrendPlace]

    var id: String { city.id }

    var reason: String {
        "\(matching.count) von \(city.places.count) Orten in unserer Liste \(matching.count == 1 ? "passt" : "passen") zu deiner Wahl."
    }

    var examples: String { matching.prefix(3).map(\.name).joined(separator: ", ") }
}

enum SurpriseRanking {
    /// Städte mit dem größten Anteil passender Orte zuerst. Bei gleichem Anteil zählt die Zahl der Orte,
    /// danach die Reihenfolge im Katalog. Städte ohne passenden Ort fehlen.
    static func suggestions(for moods: Set<SurpriseMood>, in cities: [TrendCity]) -> [SurpriseSuggestion] {
        let themes = moods.reduce(into: Set<TrendTheme>()) { $0.formUnion($1.themes) }
        let found: [(offset: Int, suggestion: SurpriseSuggestion)] = cities.enumerated().compactMap { offset, city in
            let matching = city.ranked().filter { themes.contains($0.theme) }
            guard !matching.isEmpty else { return nil }
            return (offset, SurpriseSuggestion(city: city, matching: matching))
        }
        return found.sorted { left, right in
            // Anteile als ganze Zahlen über Kreuz vergleichen, damit nichts gerundet wird.
            let leftShare = left.suggestion.matching.count * right.suggestion.city.places.count
            let rightShare = right.suggestion.matching.count * left.suggestion.city.places.count
            if leftShare != rightShare { return leftShare > rightShare }
            if left.suggestion.matching.count != right.suggestion.matching.count {
                return left.suggestion.matching.count > right.suggestion.matching.count
            }
            return left.offset < right.offset
        }.map(\.suggestion)
    }
}

/// Der Stapel der Wischkarten: Antworten der Reihe nach, die letzte lässt sich zurücknehmen.
struct SurpriseDeck {
    let cards: [SurpriseSuggestion]
    private(set) var answers: [Bool] = []

    init(cards: [SurpriseSuggestion]) { self.cards = cards }

    var position: Int { answers.count }
    var current: SurpriseSuggestion? { position < cards.count ? cards[position] : nil }
    var upcoming: SurpriseSuggestion? { position + 1 < cards.count ? cards[position + 1] : nil }
    var liked: [SurpriseSuggestion] { zip(cards, answers).filter { $0.1 }.map { $0.0 } }

    mutating func answer(_ yes: Bool) {
        guard current != nil else { return }
        answers.append(yes)
    }

    mutating func undo() {
        guard !answers.isEmpty else { return }
        answers.removeLast()
    }

    /// Das Ziel für „Los nach …“: die ausgewählte Stadt, sonst das letzte Ja.
    func destination(picked: String?) -> SurpriseSuggestion? {
        liked.first { $0.id == picked } ?? liked.last
    }
}

extension TripLibrary {
    /// Legt die Reise zum gewählten Ziel an und öffnet sie. Danach zeigt die App gleich die fertigen Reisen.
    @discardableResult
    func startSurpriseTrip(to city: TrendCity) -> Bool {
        guard let id = createBlankTrip(title: city.name, destination: city.name) else { return false }
        readyTripsID = id
        guard open(id) else {
            readyTripsID = nil
            return false
        }
        return true
    }

    /// Einmal wahr, wenn die offene Reise gleich ihre fertigen Reisen zeigen soll.
    func takeReadyTripsRequest() -> Bool {
        guard let id = readyTripsID, id == activeID else { return false }
        readyTripsID = nil
        return true
    }
}
