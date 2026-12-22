import SwiftUI

/// Vorschlag ansehen, bevor er übernommen wird: Tage mit Orten in Reihenfolge, ungefähre Tageszeit, Hinweise.
struct DayPlanPreview: View {
    @Environment(AlbumStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var keepAssigned = true
    @State private var proposal: DayPlanProposal?
    @State private var applied = 0

    /// Vorschlag im ReiseStil: warmes Papier, ruhige Tageskarten, eine dunkle Hauptaktion unten.
    /// Die Navigationsleiste heißt weiter „Vorschlag“, „Übernehmen“ bleibt in der Leiste erreichbar.
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("Vorschlag · Änderungen werden erst nach Übernahme gespeichert. Nahe Orte landen am selben Tag, jeder Tag ist eine Runde ab dem Hotel. Öffnungszeiten stammen aus OpenStreetMap.")
                        .font(.custom("Inter", size: 15, relativeTo: .subheadline))
                        .foregroundStyle(ReiseStil.sekundaer)
                        .fixedSize(horizontal: false, vertical: true)
                    Toggle("Schon geplante Orte behalten", isOn: $keepAssigned)
                        .font(.custom("Inter", size: 16, relativeTo: .body).weight(.semibold))
                        .foregroundStyle(ReiseStil.tinte)
                        .tint(ReiseStil.link)
                        .padding(.horizontal, 16).frame(minHeight: 55)
                        .background(ReiseStil.auswahl, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    if let proposal {
                        ForEach(store.tripCalendar.days) { day in
                            let stops = proposal.days[day] ?? []
                            VStack(alignment: .leading, spacing: 10) {
                                Text(store.tripCalendar.dayTitle(day))
                                    .font(.custom("Inter", size: 20, relativeTo: .title3).weight(.bold))
                                    .foregroundStyle(ReiseStil.tinte)
                                    .accessibilityAddTraits(.isHeader)
                                if stops.isEmpty {
                                    Text("Frei")
                                        .font(.custom("Inter", size: 15, relativeTo: .subheadline))
                                        .foregroundStyle(ReiseStil.sekundaer)
                                }
                                ForEach(stops) { stop in
                                    HStack(alignment: .center, spacing: 12) {
                                        AlbumPhoto(asset: stop.place.displayImage, root: store.root, thumbnailWidth: 120)
                                            .frame(width: 60, height: 60).background(stop.place.mat)
                                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                            .accessibilityHidden(true)
                                        VStack(alignment: .leading, spacing: 4) {
                                            Text(stop.place.title)
                                                .font(.custom("TimesNewRomanPSMT", size: 21, relativeTo: .title3))
                                                .foregroundStyle(ReiseStil.tinte)
                                                .fixedSize(horizontal: false, vertical: true)
                                            Text(stop.note.map { "\(stop.slot) · \($0)" } ?? stop.slot)
                                                .font(.custom("Inter", size: 13, relativeTo: .footnote).weight(stop.note == nil ? .regular : .semibold))
                                                .foregroundStyle(stop.note == nil ? ReiseStil.sekundaer : ReiseStil.link)
                                                .monospacedDigit()
                                        }
                                        Spacer(minLength: 0)
                                    }
                                    .padding(12)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(ReiseStil.auswahl, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                                    .accessibilityElement(children: .combine)
                                }
                            }
                        }
                        if !proposal.leftOver.isEmpty {
                            VStack(alignment: .leading, spacing: 10) {
                                Text(store.unresolvedLegacyPlaces.isEmpty && store.outOfRangePlannedPlaces.isEmpty
                                     ? "Passt nicht mehr rein" : "Nicht eingeplant")
                                    .font(.custom("Inter", size: 20, relativeTo: .title3).weight(.bold))
                                    .foregroundStyle(ReiseStil.tinte)
                                ForEach(proposal.leftOver) {
                                    Text($0.title)
                                        .font(.custom("TimesNewRomanPSMT", size: 19, relativeTo: .body))
                                        .foregroundStyle(ReiseStil.tinte)
                                }
                            }
                        }
                    } else {
                        Label { Text("Öffnungszeiten werden geprüft …") } icon: { ProgressView() }
                            .font(.custom("Inter", size: 16, relativeTo: .body))
                            .foregroundStyle(ReiseStil.sekundaer)
                    }
                }
                .padding(.horizontal, 20).padding(.top, 8).padding(.bottom, 28)
            }
            .accessibilityIdentifier("day-plan-preview-list")
            .scrollIndicators(.hidden)
            .background(ReiseStil.papier.ignoresSafeArea())
            .safeAreaInset(edge: .bottom, spacing: 0) {
                Button("Vorschlag übernehmen") { applyProposal() }
                    .buttonStyle(StitchButton(primary: true))
                    .disabled(proposal == nil)
                    .accessibilityIdentifier("day-plan-apply")
                    .padding(.horizontal, 20).padding(.vertical, 8)
                    .background { ReiseStil.papier.ignoresSafeArea() }
            }
            .navigationTitle("Vorschlag").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Übernehmen") { applyProposal() }
                        .disabled(proposal == nil)
                }
            }
            .task(id: keepAssigned) {
                let requestedKeepAssigned = keepAssigned
                proposal = nil
                let nextProposal = await store.proposeDayPlan(keepAssigned: requestedKeepAssigned)
                guard !Task.isCancelled, requestedKeepAssigned == keepAssigned else { return }
                proposal = nextProposal
            }
            .sensoryFeedback(.success, trigger: applied)
        }
    }

    private func applyProposal() {
        guard let proposal, store.apply(proposal) else { return }
        applied += 1
        dismiss()
    }
}
