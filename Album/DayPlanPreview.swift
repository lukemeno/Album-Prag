import SwiftUI

/// Vorschlag ansehen, bevor er übernommen wird: Tage mit Orten in Reihenfolge, ungefähre Tageszeit, Hinweise.
struct DayPlanPreview: View {
    @Environment(AlbumStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    /// Ideen, die zusätzlich zu den beschlossenen Orten verteilt werden sollen.
    var including: Set<String> = []
    @State private var keepAssigned = true
    @State private var proposal: DayPlanProposal?
    @State private var applied = 0

    /// Vorschlag im ReiseStil: warmes Papier, ruhige Tageskarten, eine dunkle Hauptaktion unten.
    /// „Übernehmen“ steht fest unten.
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Stitch.Space.m) {
                    Text("Vorschlag · Änderungen werden erst nach Übernahme gespeichert. Nahe Orte landen am selben Tag, jeder Tag ist eine Runde ab dem Hotel. Öffnungszeiten stammen aus OpenStreetMap.")
                        .schrift(.neben)
                        .foregroundStyle(ReiseStil.sekundaer)
                        .fixedSize(horizontal: false, vertical: true)
                    Toggle("Schon geplante Orte behalten", isOn: $keepAssigned)
                        .schrift(.text.semibold)
                        .foregroundStyle(ReiseStil.tinte)
                        .tint(ReiseStil.link)
                        .padding(.horizontal, Stitch.Space.m).frame(minHeight: 55)
                        .background(ReiseStil.auswahl, in: RoundedRectangle(cornerRadius: Stitch.Radius.small, style: .continuous))
                    if let proposal {
                        ForEach(store.tripCalendar.days) { day in
                            let stops = proposal.days[day] ?? []
                            VStack(alignment: .leading, spacing: Stitch.Space.s) {
                                Text(store.tripCalendar.dayTitle(day))
                                    .schrift(.abschnitt)
                                    .foregroundStyle(ReiseStil.tinte)
                                    .accessibilityAddTraits(.isHeader)
                                if stops.isEmpty {
                                    Text("Frei")
                                        .schrift(.neben)
                                        .foregroundStyle(ReiseStil.sekundaer)
                                }
                                ForEach(stops) { stop in
                                    HStack(alignment: .center, spacing: Stitch.Space.s) {
                                        AlbumPhoto(asset: stop.place.displayImage, root: store.root, thumbnailWidth: 120)
                                            .frame(width: 60, height: 60).background(stop.place.mat)
                                            .clipShape(RoundedRectangle(cornerRadius: Stitch.Radius.small, style: .continuous))
                                            .accessibilityHidden(true)
                                        VStack(alignment: .leading, spacing: Stitch.Space.xxs) {
                                            Text(stop.place.title)
                                                .schrift(.ort)
                                                .foregroundStyle(ReiseStil.tinte)
                                                .fixedSize(horizontal: false, vertical: true)
                                            Text(stop.note.map { "\(stop.slot) · \($0)" } ?? stop.slot)
                                                .schrift(stop.note == nil ? .klein : .klein.semibold)
                                                .foregroundStyle(stop.note == nil ? ReiseStil.sekundaer : ReiseStil.link)
                                                .monospacedDigit()
                                        }
                                        Spacer(minLength: 0)
                                    }
                                    .padding(Stitch.Space.s)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(ReiseStil.auswahl, in: RoundedRectangle(cornerRadius: Stitch.Radius.small, style: .continuous))
                                    .accessibilityElement(children: .combine)
                                }
                            }
                        }
                        if !proposal.leftOver.isEmpty {
                            VStack(alignment: .leading, spacing: Stitch.Space.s) {
                                Text(store.unresolvedLegacyPlaces.isEmpty && store.outOfRangePlannedPlaces.isEmpty
                                     ? "Passt nicht mehr rein" : "Nicht eingeplant")
                                    .schrift(.abschnitt)
                                    .foregroundStyle(ReiseStil.tinte)
                                ForEach(proposal.leftOver) {
                                    Text($0.title)
                                        .schrift(.ort)
                                        .foregroundStyle(ReiseStil.tinte)
                                }
                            }
                        }
                    } else {
                        Label { Text("Öffnungszeiten werden geprüft …") } icon: { ProgressView() }
                            .schrift(.text)
                            .foregroundStyle(ReiseStil.sekundaer)
                    }
                }
                .padding(.horizontal, Stitch.Space.page).padding(.top, Stitch.Space.xs).padding(.bottom, Stitch.Space.l)
            }
            .accessibilityIdentifier("day-plan-preview-list")
            .scrollIndicators(.hidden)
            .background(ReiseStil.papier.ignoresSafeArea())
            .blattKopf("Vorschlag", closeLabel: "Abbrechen", onClose: { dismiss() })
            .festeAktion {
                Button("Übernehmen") { applyProposal() }
                    .buttonStyle(StitchButton(primary: true))
                    .disabled(proposal == nil)
                    .accessibilityIdentifier("day-plan-apply")
            }
            .task(id: keepAssigned) {
                let requestedKeepAssigned = keepAssigned
                proposal = nil
                let nextProposal = await store.proposeDayPlan(keepAssigned: requestedKeepAssigned, including: including)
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
