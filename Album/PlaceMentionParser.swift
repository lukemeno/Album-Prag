import Foundation

/// Ein im Beitrag genannter Ort, noch ohne Koordinate.
struct PlaceMention: Identifiable, Equatable {
    /// Anzeige und Suchbegriff für Apple Karten.
    let name: String
    /// Die Textstelle, in der der Ort steht.
    let evidence: String

    var id: String { PlaceMentionParser.normalized(name) }
}

/// Ein Treffer in der mitgelieferten Liste der Reisestadt.
struct PlaceMentionHit: Equatable {
    let place: TrendPlace
    let evidence: String
}

struct PlaceMentions: Equatable {
    var catalog: [PlaceMentionHit] = []
    var others: [PlaceMention] = []
    var count: Int { catalog.count + others.count }
}

/// Liest mehrere Orte aus Begleittext und Metadaten. Reine Textarbeit ohne Netz.
///
/// Als Ort gelten Einträge nach Stecknadel, Nummer, Aufzählungszeichen oder Emoji, Überschriften mit Doppelpunkt,
/// kurze Zeilen untereinander und Handles. Namen aus der Liste der Reisestadt werden auch im Fließtext gefunden.
enum PlaceMentionParser {
    static let limit = 40

    static func parse(_ texts: [String], city: TrendCity? = nil, destination: String? = nil) -> PlaceMentions {
        let cityWords = cityNames(city: city, destination: destination)
        let blocked = cityWords.union(countries)
        let variants = city.map(Self.variants) ?? []
        let harmless = cityWords.union(fillers)
        var result = PlaceMentions()
        var placeIDs = Set<String>()
        var names = Set<String>()

        func add(_ place: TrendPlace, _ evidence: String) {
            guard result.count < limit, placeIDs.insert(place.id).inserted else { return }
            result.catalog.append(PlaceMentionHit(place: place, evidence: evidence))
        }

        for text in texts {
            let lines = prepared(text).components(separatedBy: "\n")
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
            let segmented: [[Segment]] = lines.map { segments(of: $0) }
            var found: [[[Candidate]]] = segmented.map { line in line.map { candidates(in: $0, blocked: blocked, cityWords: cityWords) } }
            // Eine einzelne kurze Zeile ist noch keine Liste, erst zwei untereinander.
            let listLike: [Bool] = found.map { line in line.contains { !$0.isEmpty } }
            for line in found.indices {
                let neighbour = (line > 0 && listLike[line - 1]) || (line + 1 < listLike.count && listLike[line + 1])
                if !neighbour {
                    found[line] = found[line].map { $0.filter { !$0.plain } }
                }
            }

            for (line, parts) in segmented.enumerated() {
                for (index, segment) in parts.enumerated() {
                    let evidence = shortened(segment.text)
                    var rest = " " + normalized(segment.text) + " "
                    for candidate in found[line][index].flatMap({ separate($0, variants: variants, harmless: harmless) }) {
                        var listed = hits(in: words(candidate.name), variants: variants, wholeName: true)
                        if listed.isEmpty, let handle = candidate.handle {
                            listed = compactHit(handle, variants: variants, cityWords: cityWords)
                        }
                        if !listed.isEmpty && (candidate.handle != nil || standsAlone(candidate.name, listed, harmless: harmless)) {
                            for match in listed { add(match.place, evidence) }
                        } else {
                            let mention = PlaceMention(name: candidate.name, evidence: evidence)
                            if result.count < limit, names.insert(mention.id).inserted { result.others.append(mention) }
                            // Ein „Café Louvre“ darf im Fließtext nicht noch als „Louvre“ zählen.
                            rest = rest.replacingOccurrences(of: " " + mention.id + " ", with: " | ")
                        }
                    }
                    let tokens = rest.split(separator: " ").map(String.init)
                    for match in hits(in: tokens, variants: variants, wholeName: false) { add(match.place, evidence) }
                    for tag in occurrences(of: #"[#@][\p{L}\p{N}_.]{4,}"#, in: segment.text) {
                        for match in compactHit(tag, variants: variants, cityWords: cityWords) { add(match.place, evidence) }
                    }
                }
            }
        }
        return result
    }

    /// Vergleichsform: ohne Akzente, Apostrophe und Satzzeichen, Wörter durch ein Leerzeichen getrennt.
    static func normalized(_ value: String) -> String {
        var folded = value.replacingOccurrences(of: "['’‘`´]", with: "", options: .regularExpression)
            .folding(options: [.diacriticInsensitive, .caseInsensitive, .widthInsensitive], locale: Locale(identifier: "en_US_POSIX"))
        for (from, to) in [("ß", "ss"), ("œ", "oe"), ("æ", "ae"), ("ø", "o"), ("ł", "l")] {
            folded = folded.replacingOccurrences(of: from, with: to)
        }
        return folded.split(whereSeparator: { !$0.isLetter && !$0.isNumber }).joined(separator: " ")
    }

    // MARK: Text in Stücke teilen

    private enum Marker { case text, emoji, bullet, number, pin }

    private struct Segment {
        let text: String
        let marker: Marker
        /// Zeigt nach Kamera-Emoji auf Bildrechte, nicht auf einen Ort.
        let credit: Bool
    }

    private static func prepared(_ text: String) -> String {
        var value = text.replacingOccurrences(of: "\r", with: "\n")
        // Instagram stellt dem Begleittext „12 likes, 3 comments - name on …: "“ voran.
        let preamble = #"^\s*[\d.,]+[KkMm]?\s+(?:[Ll]ikes?|„?Gefällt)[^\n]*?:\s*["“]"#
        if let range = value.range(of: preamble, options: .regularExpression) {
            value.removeSubrange(range)
            value = value.replacingOccurrences(of: #"["”]\s*\.?\s*$"#, with: "", options: .regularExpression)
        }
        value = value.replacingOccurrences(of: #"(?:https?://|www\.)\S+"#, with: " ", options: .regularExpression)
            .replacingOccurrences(of: #"([0-9])\x{FE0F}?\x{20E3}"#, with: "\n$1. ", options: .regularExpression)
            .replacingOccurrences(of: #"#(\d{1,2})(?![\p{L}\p{N}])[.)]?"#, with: "\n$1. ", options: .regularExpression)
        // „1. Eins 2. Zwei“ in einer Zeile. Nur bei echter Zählung, damit „am 3. Mai“ stehen bleibt.
        let first = value.range(of: #"(?:^|\s)1[.)]\s"#, options: .regularExpression)
        let second = value.range(of: #"(?:^|\s)2[.)]\s"#, options: .regularExpression)
        if first != nil && second != nil {
            value = value.replacingOccurrences(of: #"[ \t]+(?=\d{1,2}[.)]\s+\S)"#, with: "\n", options: .regularExpression)
        }
        return value
    }

    private static func segments(of line: String) -> [Segment] {
        var result: [Segment] = []
        var current = ""
        var marker = Marker.text
        var credit = false

        func close() {
            var text = current.trimmingCharacters(in: .whitespacesAndNewlines)
            var kind = marker
            if let range = text.range(of: #"^\d{1,2}\s*[.):](?!\d)\s*"#, options: .regularExpression) {
                text.removeSubrange(range)
                if kind != .pin { kind = .number }
            } else if let range = text.range(of: #"^[-–—*>+]\s+"#, options: .regularExpression) {
                text.removeSubrange(range)
                if kind == .text { kind = .bullet }
            }
            guard !text.isEmpty else { return }
            result.append(Segment(text: text, marker: kind, credit: credit))
            current = ""
            marker = .text
            credit = false
        }

        for character in line {
            guard let next = Self.marker(for: character) else {
                current.append(character)
                continue
            }
            if !current.trimmingCharacters(in: .whitespaces).isEmpty { close() }
            current = ""
            if marker != .pin { marker = next }
            if "📸📷🎥".contains(character) { credit = true }
        }
        close()
        return result
    }

    private static func marker(for character: Character) -> Marker? {
        guard let scalar = character.unicodeScalars.first else { return nil }
        switch scalar.value {
        case 0x1F4CD, 0x1F4CC: return .pin
        case 0x2022, 0x25AA, 0x25AB, 0x25CF, 0x25CB, 0x25E6, 0x2023, 0x2043, 0x00B7, 0x2192, 0x27A1, 0x003B, 0x007C: return .bullet
        case 0x00A9, 0x00AE, 0x00B0: return nil
        default: break
        }
        return scalar.properties.isEmojiPresentation || scalar.properties.generalCategory == .otherSymbol ? .emoji : nil
    }

    // MARK: Namen aus einem Stück

    private struct Candidate {
        let name: String
        /// Zeile ohne Zeichen davor; zählt nur als Teil einer Liste.
        var plain = false
        var handle: String? = nil
    }

    private static func candidates(in segment: Segment, blocked: Set<String>, cityWords: Set<String>) -> [Candidate] {
        var result: [Candidate] = []
        let handles = occurrences(of: #"(?<![\p{L}\p{N}_])@[A-Za-z0-9_.]{3,30}"#, in: segment.text)
        let creditLine = segment.credit || normalized(segment.text).split(separator: " ").first.map { creditWords.contains(String($0)) } == true
        if !creditLine {
            for raw in handles {
                let handle = raw.trimmingCharacters(in: CharacterSet(charactersIn: "@."))
                guard !services.contains(handle.lowercased()) else { continue }
                let isEntry = segment.marker == .pin || segment.marker == .number || segment.marker == .bullet || segment.text.hasPrefix("@")
                let lower = handle.lowercased()
                guard isEntry || venueWords.contains(where: { lower.contains($0) }) else { continue }
                let name = query(forHandle: handle, cityWords: cityWords)
                if isPlausible(name, pinned: true, blocked: blocked) { result.append(Candidate(name: name, handle: handle)) }
            }
        }

        let labelled = segment.text.range(of: #":(?!\d)"#, options: .regularExpression) != nil
        let plain = segment.marker == .text && !labelled
        // Ein Satz ohne Zeichen davor ist kein Listeneintrag.
        if plain && segment.text.range(of: #"[.!?](?:\s|$)"#, options: .regularExpression) != nil
            && segment.text.range(of: #"\b(?:St|Dr)\.\s"#, options: .regularExpression) == nil { return result }
        guard let name = entryName(in: segment.text), isPlausible(name, pinned: segment.marker == .pin, blocked: blocked) else { return result }
        if plain && name.split(separator: " ").count > 5 { return result }
        result.append(Candidate(name: name, plain: plain))
        return result
    }

    private static func entryName(in segment: String) -> String? {
        let edges = CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "-–—:.,!?\"“”„'()[]*_"))
        var value = segment.replacingOccurrences(of: #"#[\p{L}\p{N}_]+"#, with: " ", options: .regularExpression)
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: edges)
        // „Frühstück: Café Savoy“ meint das Café, „Karlsbrücke: morgens“ die Brücke.
        if let colon = value.range(of: #":(?!\d)"#, options: .regularExpression) {
            let head = String(value[..<colon.lowerBound]).trimmingCharacters(in: edges)
            let tail = String(value[colon.upperBound...]).trimmingCharacters(in: edges)
            value = head.isEmpty || isLabel(head) ? tail : head
        }
        if let dash = value.range(of: #"\s+[-–—~/]\s+"#, options: .regularExpression) {
            let head = String(value[..<dash.lowerBound])
            value = isLabel(head) ? String(value[dash.upperBound...]) : head
        }
        if let preposition = value.range(of: #"\s+(?:at|im|in|bei)\s+(?=\p{Lu})"#, options: .regularExpression),
           isLabel(String(value[..<preposition.lowerBound])) {
            value = String(value[preposition.upperBound...])
        }
        value = value.trimmingCharacters(in: edges)
        let cut = #"[|(\[{!?"“”„=<>~]|,(?:\s|$)|(?<!\bSt)(?<!\bDr)(?<!\bS)\.(?:\s|$)|\s@|\s[-–—]\s|\s+(?:at|in|im|for|with|on|is|bei|für|mit|zum|zur)\s+(?=\p{Ll})"#
        if let range = value.range(of: cut, options: .regularExpression) { value = String(value[..<range.lowerBound]) }
        value = value.replacingOccurrences(of: #"^(?i:visit|besuche?|besucht|go to|try|probiert?|climb|explore|see)\s+(?=\p{Lu})"#, with: "", options: .regularExpression)
            .trimmingCharacters(in: edges)
        return value.isEmpty || value.hasPrefix("@") ? nil : value
    }

    private static func isLabel(_ value: String) -> Bool {
        let key = normalized(value)
        if labels.contains(key) { return true }
        return key.range(of: #"^(?:(?:day|tag|stop|spot|teil) ?\d+$|(?:best|beste|bester|bestes|top) )"#, options: .regularExpression) != nil
    }

    private static func isPlausible(_ name: String, pinned: Bool, blocked: Set<String>) -> Bool {
        let key = normalized(name)
        let tokens = key.split(separator: " ").map(String.init)
        guard key.count >= 3, name.count <= 60, tokens.count <= 7, name.contains(where: \.isLetter),
              let initial = name.first, pinned || initial.isUppercase || initial.isNumber,
              let head = tokens.first, !starters.contains(head) else { return false }
        guard !blocked.contains(key), !generic.contains(key), !isLabel(key) else { return false }
        guard !tokens.contains(where: { verbs.contains($0) || listWords.contains($0) }) else { return false }
        if name.contains(where: { "€$£".contains($0) }) { return false }
        return key.range(of: #"\b\d+ ?(?:things|tage|tagen|days?|stunden|hours|orte|spots|places|cafes|min|minuten|uhr|h)\b"#, options: .regularExpression) == nil
    }

    /// „cafe_savoy“ oder „cafesavoyprague“ wird zu „Cafe Savoy“.
    static func query(forHandle handle: String, cityWords: Set<String>) -> String {
        let dropped = cityWords.union(["official", "cz", "de", "com"])
        var tokens: [String] = []
        for piece in handle.lowercased().split(whereSeparator: { $0 == "_" || $0 == "." }).map(String.init) {
            var rest = piece
            if dropped.contains(rest) { continue }
            if let suffix = dropped.first(where: { $0.count >= 4 && rest.count > $0.count + 2 && rest.hasSuffix($0) }) {
                rest.removeLast(suffix.count)
            }
            if let word = venueWords.first(where: { rest.count > $0.count + 2 && rest.hasPrefix($0) }) {
                tokens += [word, String(rest.dropFirst(word.count))]
            } else if let word = venueWords.first(where: { rest.count > $0.count + 2 && rest.hasSuffix($0) }) {
                tokens += [String(rest.dropLast(word.count)), word]
            } else {
                tokens.append(rest)
            }
        }
        return tokens.map { $0.prefix(1).uppercased() + String($0.dropFirst()) }.joined(separator: " ")
    }

    // MARK: Liste der Reisestadt

    /// Gehört ein großgeschriebenes Nachbarwort dazu, ist es ein anderer Ort („Café Louvre“).
    /// Kleingeschriebenes dahinter ist Beschreibung („Karlsbrücke früh am Morgen“).
    private static func standsAlone(_ name: String, _ matches: [Match], harmless: Set<String>) -> Bool {
        let original = name.replacingOccurrences(of: "['’‘`´]", with: "", options: .regularExpression)
            .split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init)
        let covered = Set(matches.flatMap { $0.range })
        let neighbours = matches.flatMap { [$0.range.lowerBound - 1, $0.range.upperBound] }
        return !neighbours.contains { index in
            original.indices.contains(index) && !covered.contains(index)
                && original[index].first?.isUppercase == true && !harmless.contains(normalized(original[index]))
        }
    }

    /// „Karlsbrücke und Kampa“ sind zwei Orte, „Fortnum & Mason“ aus der Liste bleibt einer.
    private static func separate(_ candidate: Candidate, variants: [Variant], harmless: Set<String>) -> [Candidate] {
        guard candidate.handle == nil else { return [candidate] }
        let parts = candidate.name.replacingOccurrences(of: #"\s+(?:und|and|&|\+)\s+"#, with: "\n", options: .regularExpression)
            .components(separatedBy: "\n")
        guard parts.count > 1 else { return [candidate] }
        let tokens = words(candidate.name)
        let whole = hits(in: tokens, variants: variants, wholeName: true)
        if whole.contains(where: { $0.range.count == tokens.count }) { return [candidate] }
        guard parts.contains(where: { !hits(in: words($0), variants: variants, wholeName: true).isEmpty }) else { return [candidate] }
        return parts.map { Candidate(name: $0, plain: candidate.plain) }
    }

    private struct Variant {
        let tokens: [String]
        let place: TrendPlace
    }

    private struct Match {
        let range: Range<Int>
        let place: TrendPlace
    }

    private static func variants(of city: TrendCity) -> [Variant] {
        var result: [Variant] = []
        for place in city.places {
            var names = [place.name]
            // „Prager Burg und Goldenes Gässchen“ zählt auch mit einer Hälfte aus mindestens zwei Wörtern.
            names += place.name.components(separatedBy: " und ").filter { $0.contains(" ") }
            if place.name.contains("-") { names.append(place.name.replacingOccurrences(of: "-", with: "")) }
            for name in Set(names) {
                let tokens = words(name)
                if !tokens.isEmpty { result.append(Variant(tokens: tokens, place: place)) }
            }
        }
        // Längere Namen zuerst, damit „Park Güell“ vor „Park“ greift.
        return result.sorted {
            ($0.tokens.count, $0.tokens.joined(separator: "").count, $1.place.id) > ($1.tokens.count, $1.tokens.joined(separator: "").count, $0.place.id)
        }
    }

    /// `wholeName`: Namen, die auch gewöhnliche Wörter sind („Park“), gelten nur als ganzer Eintrag.
    private static func hits(in tokens: [String], variants: [Variant], wholeName: Bool) -> [Match] {
        var used = Set<Int>()
        var result: [Match] = []
        for variant in variants {
            let length = variant.tokens.count
            guard length <= tokens.count else { continue }
            if ambiguous.contains(variant.tokens.joined(separator: " ")) && !(wholeName && tokens == variant.tokens) { continue }
            for start in 0...(tokens.count - length) {
                let range = start..<(start + length)
                guard Array(tokens[range]) == variant.tokens, !range.contains(where: used.contains) else { continue }
                used.formUnion(range)
                result.append(Match(range: range, place: variant.place))
            }
        }
        return result.sorted { $0.range.lowerBound < $1.range.lowerBound }
    }

    /// Hashtags und Handles schreiben Namen zusammen: „#cafesavoy“, „@cafesavoy.prague“.
    private static func compactHit(_ tag: String, variants: [Variant], cityWords: Set<String>) -> [Match] {
        var value = words(tag).joined(separator: "")
        if let suffix = cityWords.union(["official"]).first(where: { value.count > $0.count + 4 && value.hasSuffix($0) }) {
            value.removeLast(suffix.count)
        }
        guard value.count >= 5, !ambiguous.contains(value),
              let variant = variants.first(where: { $0.tokens.joined(separator: "") == value }) else { return [] }
        return [Match(range: 0..<words(tag).count, place: variant.place)]
    }

    // MARK: Hilfen und Wortlisten

    private static func words(_ value: String) -> [String] {
        normalized(value).split(separator: " ").map(String.init)
    }

    private static func cityNames(city: TrendCity?, destination: String?) -> Set<String> {
        var names = city.map { [$0.name, $0.country] + $0.aliases } ?? []
        names += (destination ?? "").components(separatedBy: ",")
        return Set(names.map(normalized).filter { !$0.isEmpty })
    }

    private static func shortened(_ value: String) -> String {
        let text = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.count <= 120 ? text : String(text.prefix(119)) + "…"
    }

    private static func occurrences(of pattern: String, in text: String) -> [String] {
        guard let expression = try? NSRegularExpression(pattern: pattern) else { return [] }
        return expression.matches(in: text, range: NSRange(text.startIndex..<text.endIndex, in: text))
            .compactMap { Range($0.range, in: text).map { String(text[$0]) } }
    }

    private static let ambiguous: Set<String> = ["park", "escape", "shelter", "sketch", "fabric", "pluk", "kuchyn", "lourens", "duplex"]

    private static let fillers: Set<String> = [
        "the", "der", "die", "das", "in", "of", "und", "and", "dann", "then", "museum", "park", "bibliothek", "library",
        "garten", "garden", "platz", "square", "viewpoint", "aussichtspunkt", "morgens", "mittags", "abends", "sunset",
        "sunrise", "sonnenuntergang", "sonnenaufgang"
    ]

    private static let labels: Set<String> = [
        "adresse", "address", "location", "ort", "wo", "where", "fruhstuck", "breakfast", "brunch", "lunch", "dinner",
        "abendessen", "mittagessen", "essen", "food", "kaffee", "coffee", "drinks", "bar", "morgens", "mittags",
        "nachmittags", "abends", "nachts", "morgen", "mittag", "abend", "tipp", "tip", "pro tip", "geheimtipp",
        "hinweis", "achtung", "info", "note", "fazit", "preis", "price", "eintritt", "kosten", "anfahrt",
        "offnungszeiten", "hours", "aussicht", "view", "sunset", "sightseeing", "shopping", "unterkunft", "hotel",
        "day", "tag", "spot", "stop", "highlight", "hidden gem"
    ]

    private static let generic: Set<String> = [
        "cafe", "restaurant", "museum", "park", "altstadt", "old town", "city center", "zentrum", "reisetipps",
        "must see", "must do", "hidden gems", "urlaub", "reise", "travel", "trip", "weekend", "city trip", "citytrip",
        "kirche", "church", "markt", "market", "brucke", "bridge", "instagram", "tiktok", "google maps", "maps",
        "social media", "mehr anzeigen"
    ]

    private static let starters: Set<String> = [
        "wir", "ich", "es", "du", "ihr", "man", "we", "i", "it", "this", "that", "you", "my", "mein", "meine", "unser",
        "unsere", "our", "your", "dein", "deine", "euer", "eure", "so", "sehr", "super", "und", "and", "aber", "but",
        "oder", "or", "also", "auch", "follow", "folge", "folgt", "save", "speichern", "speichert", "speichere",
        "like", "check", "link", "more", "mehr", "dont", "nicht", "kein", "keine", "definitiv", "definitely",
        "trotzdem", "totally", "perfect", "perfekt", "must", "here", "hier", "what", "was", "wo", "where", "how",
        "wie", "einfach", "just", "wann", "when", "for", "fur", "mit", "with", "in", "im", "am", "at", "bei", "nach",
        "von", "zu", "um", "ein", "eine", "a", "an", "if", "wenn", "dann", "then", "offis", "ps", "pov", "gunstig",
        "free", "kostenlos", "all", "alle", "danke", "thanks", "typisch"
    ]

    /// Wörter, die einen Satz verraten.
    private static let verbs: Set<String> = [
        "ist", "sind", "war", "waren", "is", "are", "gibt", "haben", "hat", "has", "kann", "wird", "werden", "can",
        "aber", "but", "probieren", "besuchen", "anschauen"
    ]

    private static let listWords: Set<String> = ["tipps", "tips", "guide", "spots", "reisetipps", "liste"]

    private static let creditWords: Set<String> = ["credit", "credits", "via", "by", "foto", "photo", "video", "danke", "thanks"]

    private static let services: Set<String> = [
        "getyourguide", "tiktok", "instagram", "booking", "bookingcom", "airbnb", "ryanair", "easyjet", "tripadvisor",
        "google", "googlemaps", "youtube", "flixbus", "hostelworld"
    ]

    private static let venueWords = ["restaurant", "rooftop", "bakery", "coffee", "bistro", "museum", "market", "hotel", "cafe", "club", "bar"]

    private static let countries: Set<String> = [
        "deutschland", "germany", "osterreich", "austria", "schweiz", "switzerland", "tschechien", "czech republic",
        "czechia", "frankreich", "france", "italien", "italy", "italia", "spanien", "spain", "portugal",
        "grossbritannien", "england", "uk", "niederlande", "netherlands", "danemark", "denmark", "ungarn", "hungary",
        "japan", "europa", "europe"
    ]
}
