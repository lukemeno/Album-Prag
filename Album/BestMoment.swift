import CoreLocation
import Foundation

/// Wann ein angesagter Ort am schönsten oder leersten ist. Abgeleitet nur aus Thema, Notiz und Sonnenstand.
/// Steht nichts davon in der Notiz, gibt es keinen Hinweis. Ausnahme: Aussichten nennen den Sonnenuntergang.
struct BestMoment: Equatable {
    let text: String
    let symbol: String
    /// Die Notiz selbst spricht vom Abend. Solche Orte stehen auch unter „Heute Abend“.
    let isEvening: Bool

    private enum Sun { case rise, set }

    private struct Rule {
        let phrases: [String]
        let text: String
        var sun: Sun? = nil
        var evening = false
    }

    /// Die erste passende Regel gilt, deshalb stehen die genaueren oben.
    private static let rules: [Rule] = [
        Rule(phrases: ["sonnenuntergang früh da sein"], text: "Früh da sein zum Sonnenuntergang", sun: .set, evening: true),
        Rule(phrases: ["zeitfenster zum sonnenuntergang"], text: "Früh buchen für den Sonnenuntergang", sun: .set, evening: true),
        Rule(phrases: ["kurz vor sonnenuntergang"], text: "Am schönsten kurz vor Sonnenuntergang", sun: .set, evening: true),
        Rule(phrases: ["nach sonnenuntergang"], text: "Nach Sonnenuntergang", sun: .set, evening: true),
        Rule(phrases: ["zum sonnenuntergang", "für den sonnenuntergang"], text: "Zum Sonnenuntergang", sun: .set, evening: true),
        Rule(phrases: ["zum sonnenaufgang fast leer"], text: "Fast leer zum Sonnenaufgang", sun: .rise),
        Rule(phrases: ["früh am morgen oder spät am abend"], text: "Leerer früh am Morgen oder spät am Abend", evening: true),
        Rule(phrases: ["früh am morgen ist am wenigsten los"], text: "Am leersten früh am Morgen"),
        Rule(phrases: ["vor acht uhr oder nach einbruch der dunkelheit"], text: "Ruhig vor 8 Uhr oder wenn es dunkel ist", evening: true),
        Rule(phrases: ["am besten gleich am morgen"], text: "Am besten am Morgen"),
        Rule(phrases: ["beste licht ist am morgen"], text: "Bestes Licht am Morgen"),
        Rule(phrases: ["am späten nachmittag am schönsten"], text: "Am schönsten am späten Nachmittag"),
        Rule(phrases: ["am nachmittag färbt die sonne"], text: "Buntes Licht am Nachmittag"),
        Rule(phrases: ["am ruhigsten im ersten zeitfenster"], text: "Am ruhigsten im ersten Zeitfenster"),
        Rule(phrases: ["früh da sein, dann ist die schlange kurz"], text: "Früh ist die Schlange kurz"),
        Rule(phrases: ["beim frühstück ist die schlange am kürzesten"], text: "Kürzeste Schlange beim Frühstück"),
        Rule(phrases: ["am wochenende ist es dort fast leer"], text: "Am Wochenende fast leer"),
        Rule(phrases: ["samstags sehr voll"], text: "Samstags sehr voll"),
        Rule(phrases: ["unter der woche ist die wartezeit kürzer"], text: "Unter der Woche kürzere Wartezeit"),
        Rule(phrases: ["abends besonders schön"], text: "Am schönsten am Abend", evening: true),
        Rule(phrases: ["für den frühen abend"], text: "Am schönsten am frühen Abend", evening: true),
        Rule(phrases: ["abends leuchtet", "abends mit vielen kleinen lichtern", "abends voller lichter"],
             text: "Abends beleuchtet", evening: true),
        Rule(phrases: ["abends vom anderen ufer"], text: "Abends vom anderen Ufer ansehen", evening: true),
        Rule(phrases: ["abends ein voller platz"], text: "Abends voll, mit Bars", evening: true),
        Rule(phrases: ["früh am abend kommt ihr noch ohne schlange"], text: "Früh am Abend ohne Schlange", evening: true),
        Rule(phrases: ["start in den abend"], text: "Gut zum Start in den Abend", evening: true),
        Rule(phrases: ["treffpunkt am abend"], text: "Treffpunkt am Abend", evening: true),
        Rule(phrases: ["nach mitternacht am vollsten"], text: "Nach Mitternacht am vollsten", evening: true),
        Rule(phrases: ["erst sehr spät voll"], text: "Voll wird es erst sehr spät", evening: true),
        Rule(phrases: ["abends kann alles weg sein"], text: "Besser mittags als abends"),
        Rule(phrases: ["gegen mittag schließen"], text: "Vor dem Mittag kommen"),
        Rule(phrases: ["vormittags kommen"], text: "Am besten vormittags"),
        Rule(phrases: ["vor der öffnung"], text: "Vor der Öffnung da sein"),
        Rule(phrases: ["früh kommen"], text: "Früh kommen lohnt sich")
    ]

    /// `sunrise` und `sunset` sind Minuten ab Mitternacht in der Ortszeit, nil ohne sichere Sonnenzeit.
    static func derive(theme: TrendTheme, note: String, sunset: Int?, sunrise: Int? = nil) -> BestMoment? {
        let lowered = note.lowercased()
        if let rule = rules.first(where: { rule in rule.phrases.contains { lowered.contains($0) } }) {
            switch rule.sun {
            case .set: return BestMoment(text: timed(rule.text, sunset), symbol: "sunset", isEvening: rule.evening)
            case .rise: return BestMoment(text: timed(rule.text, sunrise), symbol: "sunrise", isEvening: rule.evening)
            case nil: return BestMoment(text: rule.text, symbol: "clock", isEvening: rule.evening)
            }
        }
        // Nennt die Notiz Öffnung oder Schließung, raten wir nicht, ob der Ort abends noch offen ist.
        guard theme == .view, let sunset, !lowered.contains("schließt"), !lowered.contains("geöffnet") else { return nil }
        return BestMoment(text: timed("Zum Sonnenuntergang", sunset), symbol: "sunset", isEvening: false)
    }

    private static func timed(_ text: String, _ minute: Int?) -> String {
        guard let minute else { return text }
        return "\(text) gegen \(String(format: "%02d:%02d", minute / 60, minute % 60))"
    }

    /// Für welchen Tag die Sonnenzeiten gelten: vor der Reise der erste Reisetag, sonst heute.
    static func referenceDay(today: TripDay, tripStart: TripDay?) -> TripDay {
        guard let tripStart, today < tripStart else { return today }
        return tripStart
    }
}

extension TrendCity {
    /// Uhr in der Ortszeit der Stadt, unabhängig vom Standort des Geräts.
    var localClock: TripCalendar {
        var info = TripInfo()
        info.timeZoneIdentifier = timeZoneIdentifier
        return TripCalendar(trip: info)
    }

    func bestMoment(for place: TrendPlace, on day: TripDay) -> BestMoment? {
        var sunrise: Int?, sunset: Int?
        let solar = TripSolarTimes.resolve(day: day, timeZone: TimeZone(identifier: timeZoneIdentifier),
                                           coordinate: CLLocationCoordinate2D(latitude: place.latitude,
                                                                              longitude: place.longitude))
        if case let .normal(rise, set) = solar {
            sunrise = rise
            sunset = set
        }
        return BestMoment.derive(theme: place.theme, note: place.note, sunset: sunset, sunrise: sunrise)
    }

    /// Bars und Clubs zuerst, danach Orte, deren Notiz vom Abend spricht.
    var eveningPlaces: [TrendPlace] {
        ranked(.nightlife) + ranked().filter { place in
            place.theme != .nightlife
                && BestMoment.derive(theme: place.theme, note: place.note, sunset: nil)?.isEvening == true
        }
    }

    /// Ab 17 Uhr Ortszeit.
    static func isEvening(minute: Int) -> Bool { minute >= 17 * 60 }

    func source(for place: TrendPlace) -> TrendSource? {
        sources.first { $0.id == place.sourceID }
    }

    /// Suche bei GetYourGuide mit Ortsname und Stadt. Ohne Partnerkennung.
    func toursURL(for place: TrendPlace) -> URL? {
        var components = URLComponents(string: "https://www.getyourguide.de/s/")
        components?.queryItems = [URLQueryItem(name: "q", value: "\(place.name) \(name)")]
        return components?.url
    }
}

extension TrendPlace {
    var mapsURL: URL? {
        var components = URLComponents(string: "https://maps.apple.com/")
        components?.queryItems = [URLQueryItem(name: "ll", value: "\(latitude),\(longitude)"),
                                  URLQueryItem(name: "q", value: name)]
        return components?.url
    }
}
