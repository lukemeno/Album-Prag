import SwiftUI
import UIKit

/// Federn und Haptik des Koffers. Stoff statt Gummi: weich, fast ohne Nachschwingen.
enum Feder {
    /// Deckel klappt auf oder zu.
    static let deckel = Animation.spring(response: 0.95, dampingFraction: 0.8)
    /// Ein Gegenstand fällt und legt sich.
    static let legen = Animation.spring(response: 0.62, dampingFraction: 0.74)
    /// Zurück an seinen Platz nach dem Loslassen.
    static let zurueck = Animation.spring(response: 0.42, dampingFraction: 0.78)
    /// Reißverschluss läuft allein weiter.
    static let zug = Animation.spring(response: 0.42, dampingFraction: 0.92)
    /// Packwürfel öffnet sich zum Tag.
    static let oeffnen = Animation.spring(response: 0.55, dampingFraction: 0.88)
    static let ruhig = Animation.easeInOut(duration: 0.22)
}

@MainActor enum Haptik {
    private static let auswahl = UISelectionFeedbackGenerator()
    private static let weich = UIImpactFeedbackGenerator(style: .soft)
    private static let fest = UIImpactFeedbackGenerator(style: .rigid)

    static func bereit() { auswahl.prepare(); weich.prepare() }
    /// Ein Zahn des Reißverschlusses.
    static func zahn() { auswahl.selectionChanged(); auswahl.prepare() }
    /// Etwas Weiches landet.
    static func plumps() { weich.impactOccurred(intensity: 0.85) }
    /// Schloss oder Schieber rastet ein.
    static func klick() { fest.impactOccurred(intensity: 0.7) }
}

/// Deckel auf dem Scharnier: 0 liegt zu, 1 steht offen. Die Rückseite zeigt sich, sobald er über die Mitte ist.
struct Klappe<Innen: View, Aussen: View>: View, Animatable {
    var offen: Double
    let innen: Innen
    let aussen: Aussen

    init(offen: Double, @ViewBuilder innen: () -> Innen, @ViewBuilder aussen: () -> Aussen) {
        self.offen = offen
        self.innen = innen()
        self.aussen = aussen()
    }

    nonisolated var animatableData: Double {
        get { offen }
        set { offen = newValue }
    }

    var body: some View {
        let winkel = (1 - offen) * 180
        ZStack {
            innen
                .opacity(winkel < 90 ? 1 : 0)
                .brightness(winkel < 90 ? -winkel / 700 : 0)
                .accessibilityHidden(winkel >= 90)
            aussen
                .rotation3DEffect(.degrees(180), axis: (x: 1, y: 0, z: 0))
                .opacity(winkel >= 90 ? 1 : 0)
                .brightness(winkel >= 90 ? -(180 - winkel) / 700 : 0)
                .accessibilityHidden(winkel < 90)
        }
        .rotation3DEffect(.degrees(-winkel), axis: (x: 1, y: 0, z: 0), anchor: .bottom, perspective: 0.45)
    }
}
