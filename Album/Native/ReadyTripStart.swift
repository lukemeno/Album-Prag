import SwiftUI

/// „Reise beginnt fertig“: Städte mit fertigen Reisen beim Anlegen antippen und die Reisen danach gleich sehen.
extension EnvironmentValues {
    /// Merkt die neu angelegte Reise vor, damit sich nach dem Öffnen ihre fertigen Reisen zeigen.
    @Entry var showReadyTrips: (UUID) -> Void = { _ in }
}

/// Städte, für die es fertige Reisen gibt, zum Antippen unter dem Zielfeld.
struct ReadyCityChips: View {
    /// Kennung der Stadt, die gerade als Ziel eingetragen ist.
    let selected: String?
    let pick: (TrendCity) -> Void

    var body: some View {
        let cities = (TrendCatalog.current?.cities ?? []).filter { !$0.trips.isEmpty }
        if !cities.isEmpty {
            VStack(alignment: .leading, spacing: Stitch.Space.xs) {
                Text("Hier gibt es schon fertige Reisen")
                    .font(Stitch.Face.footnote).foregroundStyle(ReiseStil.sekundaer)
                    .fixedSize(horizontal: false, vertical: true)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: Stitch.Space.xs) {
                        ForEach(cities) { city in
                            FilterChip(title: city.name, selected: selected == city.id) { pick(city) }
                                .accessibilityHint("Trägt die Stadt als Reiseziel ein")
                                .accessibilityIdentifier("trip-create-city-\(city.id)")
                        }
                    }
                }
            }
        }
    }
}

extension View {
    /// Öffnet die fertigen Reisen, sobald die vorgemerkte Reise offen und kein anderes Blatt zu sehen ist.
    func readyTripsAfterCreate(_ pending: Binding<UUID?>, sheet: Binding<NativeSheet?>, activeID: UUID?) -> some View {
        modifier(ReadyTripsAfterCreate(pending: pending, sheet: sheet, activeID: activeID))
    }
}

private struct ReadyTripsAfterCreate: ViewModifier {
    @Binding var pending: UUID?
    @Binding var sheet: NativeSheet?
    let activeID: UUID?

    private struct Step: Equatable {
        let pending: UUID?
        let activeID: UUID?
        let sheet: String?
    }

    func body(content: Content) -> some View {
        content
            .onChange(of: activeID) { previous, _ in
                if previous != nil { pending = nil }
            }
            .task(id: Step(pending: pending, activeID: activeID, sheet: sheet?.id)) {
                guard pending != nil, pending == activeID, sheet == nil else { return }
                // Erst das Anlegen oder die Namensfrage ganz schließen lassen. Kommt ein anderes Blatt, bricht das ab.
                do { try await Task.sleep(for: .milliseconds(700)) } catch { return }
                guard sheet == nil else { return }
                pending = nil
                sheet = .readyTrips
            }
    }
}
