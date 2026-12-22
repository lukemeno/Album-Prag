import SwiftUI

/// Was ein Abgleich von der anderen Person gebracht hat: neue Ideen und neue Ja-Stimmen.
struct SyncChange: Equatable, Identifiable {
    let id = UUID()
    var who: String?
    var ideas: Int
    var votes: Int

    /// Vergleicht den Stand vor und nach dem Abgleich. Eigene Ideen und Stimmen zählen nicht;
    /// Stimmen auf neuen Ideen auch nicht, die gehören schon zur Idee.
    static func between(before: [Place], after: [Place], me: String) -> SyncChange? {
        let known = Dictionary(before.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        func isOther(_ name: String) -> Bool {
            !name.isEmpty && name.localizedCaseInsensitiveCompare(me) != .orderedSame && name.localizedCaseInsensitiveCompare("Wir") != .orderedSame
        }
        var ideas = 0, votes = 0
        var names = Set<String>()
        for place in after where !place.deleted {
            if let old = known[place.id], !old.deleted {
                let added = Set(place.approvals).subtracting(old.approvals).filter(isOther)
                votes += added.count; names.formUnion(added)
            } else if isOther(place.author) {
                ideas += 1; names.insert(place.author)
            }
        }
        guard ideas + votes > 0 else { return nil }
        return SyncChange(who: names.count == 1 ? names.first : nil, ideas: ideas, votes: votes)
    }

    var message: String {
        let name = who ?? "Die anderen"
        let idea = ideas == 1 ? "1 Idee" : "\(ideas) Ideen"
        switch (ideas > 0, votes > 0) {
        case (true, true): return "\(name) hat \(idea) eingeworfen · \(votes)× Ja"
        case (true, false): return "\(name) hat \(idea) eingeworfen"
        default: return "\(name) hat \(votes)× Ja gesagt"
        }
    }
}

/// Der ältere Reisebildschirm nutzt dieselben Meldungen wie die aktive Reiseansicht.
struct SyncIsland: View {
    var suppressed = false
    @State private var state = TageslichtIslandState()

    var body: some View {
        TageslichtIsland(state: state, suppressed: suppressed)
    }
}
