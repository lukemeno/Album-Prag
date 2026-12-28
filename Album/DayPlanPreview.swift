import SwiftUI

/// Vorschlag ansehen, bevor er übernommen wird: Tage mit Orten in Reihenfolge, ungefähre Tageszeit, Hinweise.
struct DayPlanPreview: View {
    @Environment(AlbumStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var type

    /// Worauf sich die Gruppe geeinigt hat; allein unterwegs die eigenen Favoriten.
    static func agreedIdeas(in store: AlbumStore) -> [Place] {
        store.places.filter {
            $0.category != "Unterkunft" && !$0.deferred && $0.passedBy.isEmpty
                && $0.approvals.contains(store.me) && (!store.isShared || store.isShared($0))
        }
    }

    private var including: Set<String> { Set(Self.agreedIdeas(in: store).map(\.id)) }

    private var hasStops: Bool {
        proposal?.days.values.contains { !$0.isEmpty } == true
    }

    private var unchanged: Bool {
        guard let proposal, hasStops else { return false }
        return proposal.days.allSatisfy { day, stops in
            guard !stops.isEmpty else { return true }
            let ids = stops.map(\.id)
            let proposed = Set(ids)
            return store.plan(for: day).map(\.id).filter { proposed.contains($0) } == ids
        }
    }

    @State private var keepAssigned = true
    @State private var proposal: DayPlanProposal?
    @State private var updatedProposal: DayPlanProposal?
    @State private var checkingHours = false
    @State private var loadingError: String?
    @State private var saveError: String?
    @State private var reloadToken = 0
    @State private var applied = 0

    private struct ProposalKey: Equatable {
        let calendar: TripCalendar.Snapshot
        let keepAssigned: Bool
        let including: Set<String>
        let reloadToken: Int
    }

    private var proposalKey: ProposalKey {
        ProposalKey(calendar: store.tripCalendar.snapshot, keepAssigned: keepAssigned,
                    including: including, reloadToken: reloadToken)
    }

    /// Vorschlag im ReiseStil: warmes Papier, ruhige Tageskarten, eine dunkle Hauptaktion unten.
    /// „Übernehmen“ steht fest unten.
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Stitch.Space.m) {
                    VStack(alignment: .leading, spacing: Stitch.Space.xxs) {
                        Text("Dieser Vorschlag gilt für alle Reisetage.")
                            .schrift(.text.semibold)
                            .foregroundStyle(ReiseStil.tinte)
                            .accessibilityIdentifier("day-plan-scope")
                        Text(keepAssigned
                             ? "Geplante Orte bleiben an ihrem Tag. Deine manuelle Reihenfolge bleibt erhalten."
                             : "Auch bereits geplante Orte können auf andere Tage wechseln. Erst „Übernehmen“ speichert die Änderungen.")
                            .schrift(.neben)
                            .foregroundStyle(ReiseStil.sekundaer)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Toggle("Schon geplante Orte behalten", isOn: $keepAssigned)
                        .schrift(.text.semibold)
                        .foregroundStyle(ReiseStil.tinte)
                        .tint(ReiseStil.link)
                        .padding(.horizontal, Stitch.Space.m)
                        .padding(.vertical, Stitch.Space.s)
                        .frame(minHeight: 55)
                        .background(ReiseStil.auswahl, in: RoundedRectangle(cornerRadius: Stitch.Radius.small, style: .continuous))
                    if let proposal {
                        if unchanged {
                            Text(keepAssigned
                                 ? "Dein Plan bleibt unverändert. Schalte „Schon geplante Orte behalten“ aus, um die Orte neu zu verteilen."
                                 : "Dein Plan bleibt auch nach der Neuverteilung unverändert.")
                                .schrift(.neben)
                                .foregroundStyle(ReiseStil.tinte)
                                .fixedSize(horizontal: false, vertical: true)
                                .accessibilityIdentifier("day-plan-unchanged")
                        } else if !hasStops {
                            Text(emptyMessage)
                                .schrift(.text)
                                .foregroundStyle(ReiseStil.tinte)
                                .fixedSize(horizontal: false, vertical: true)
                                .accessibilityIdentifier("day-plan-empty")
                        }
                        ForEach(hasStops ? store.tripCalendar.days : []) { day in
                            dayGroup(day, stops: proposal.days[day] ?? [])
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
                    }
                    Text("Fehlende Öffnungszeiten fragen wir bei OpenStreetMap ab und speichern sie am Ort.")
                        .schrift(.klein)
                        .foregroundStyle(ReiseStil.sekundaer)
                    if let loadingError {
                        VStack(alignment: .leading, spacing: Stitch.Space.xs) {
                            Label(loadingError, systemImage: "exclamationmark.circle")
                                .schrift(.klein)
                                .foregroundStyle(Stitch.action)
                            Button("Erneut versuchen") {
                                self.loadingError = nil
                                reloadToken += 1
                            }
                            .buttonStyle(TextActionButton())
                        }
                    }
                }
                .padding(.horizontal, Stitch.Space.page).padding(.top, Stitch.Space.xs).padding(.bottom, Stitch.Space.l)
            }
            .accessibilityIdentifier("day-plan-preview-list")
            .scrollIndicators(.hidden)
            .background(ReiseStil.papier.ignoresSafeArea())
            .blattKopf("Vorschlag", closeLabel: "Abbrechen", onClose: { dismiss() })
            .festeAktion {
                if let updatedProposal {
                    Button("Vorschlag mit neuen Öffnungszeiten anzeigen") {
                        proposal = updatedProposal
                        self.updatedProposal = nil
                        saveError = nil
                    }
                    .buttonStyle(TextActionButton(tint: ReiseStil.link))
                    .accessibilityIdentifier("day-plan-refresh")
                } else if checkingHours {
                    Label { Text("Öffnungszeiten werden geprüft …") } icon: { ProgressView() }
                        .schrift(.klein)
                        .foregroundStyle(ReiseStil.sekundaer)
                }
                if let saveError {
                    Label(saveError, systemImage: "exclamationmark.circle")
                        .schrift(.klein)
                        .foregroundStyle(Stitch.action)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Button(unchanged ? "Fertig" : "Übernehmen") {
                    if unchanged { dismiss() } else { applyProposal() }
                }
                    .buttonStyle(StitchButton(primary: true))
                    .disabled(!hasStops)
                    .accessibilityIdentifier("day-plan-apply")
            }
            .task(id: proposalKey) {
                let requestedKey = proposalKey
                let previousError = store.error
                let local = store.currentDayPlan(keepAssigned: requestedKey.keepAssigned, including: requestedKey.including)
                proposal = local
                updatedProposal = nil
                loadingError = nil
                saveError = nil
                checkingHours = true
                let checked = await store.proposeDayPlan(keepAssigned: requestedKey.keepAssigned, including: requestedKey.including)
                guard !Task.isCancelled, requestedKey == proposalKey else { return }
                checkingHours = false
                if let error = store.error, error != previousError {
                    loadingError = error
                }
                // Ein späteres Netzergebnis darf die gerade geprüfte Reihenfolge nicht ersetzen.
                if Self.previewChanged(from: local, to: checked) { updatedProposal = checked }
            }
            .sensoryFeedback(.success, trigger: applied)
        }
    }

    private func dayGroup(_ day: TripDay, stops: [PlanStop]) -> some View {
        VStack(alignment: .leading, spacing: Stitch.Space.xs) {
            let layout = type.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: Stitch.Space.xxs))
                : AnyLayout(HStackLayout(spacing: Stitch.Space.s))
            layout {
                Text(store.tripCalendar.dayTitle(day))
                    .schrift(.abschnitt)
                    .foregroundStyle(ReiseStil.tinte)
                    .accessibilityAddTraits(.isHeader)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if stops.isEmpty {
                    Text("Frei")
                        .schrift(.neben)
                        .foregroundStyle(ReiseStil.sekundaer)
                        .fixedSize()
                }
            }
            if !stops.isEmpty {
                VStack(spacing: 0) {
                    ForEach(stops) { stop in
                        if stop.id != stops.first?.id {
                            Rectangle().fill(Stitch.line).frame(height: 1)
                                .accessibilityHidden(true)
                        }
                        stopRow(stop)
                    }
                }
                .padding(.horizontal, Stitch.Space.m)
                .background(Stitch.card, in: RoundedRectangle(cornerRadius: Stitch.Radius.card, style: .continuous))
            }
        }
        .padding(.top, stops.isEmpty ? 0 : Stitch.Space.xs)
    }

    private func stopRow(_ stop: PlanStop) -> some View {
        HStack(spacing: Stitch.Space.s) {
            VStack(alignment: .leading, spacing: 2) {
                Text(stop.place.title)
                    .schrift(.ort)
                    .foregroundStyle(ReiseStil.tinte)
                    .fixedSize(horizontal: false, vertical: true)
                Text(stop.note.map { "\(stop.slot) · \($0)" } ?? stop.slot)
                    .schrift(stop.note == nil ? .klein : .klein.semibold)
                    .foregroundStyle(stop.note == nil ? ReiseStil.sekundaer : ReiseStil.link)
                    .monospacedDigit()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if !type.isAccessibilitySize {
                ReiseOrtsbild(place: stop.place, root: store.root, width: 120)
                    .frame(width: Stitch.Size.thumb, height: Stitch.Size.thumb)
                    .background(stop.place.mat)
                    .clipShape(RoundedRectangle(cornerRadius: Stitch.Radius.small, style: .continuous))
                    .accessibilityHidden(true)
            }
        }
        .padding(.vertical, Stitch.Space.s)
        .accessibilityElement(children: .combine)
    }

    static func previewChanged(from local: DayPlanProposal, to checked: DayPlanProposal) -> Bool {
        guard local.leftOver.map(\.id) == checked.leftOver.map(\.id),
              local.days.keys == checked.days.keys else { return true }
        return local.days.contains { day, stops in
            !stops.elementsEqual(checked.days[day] ?? []) { old, new in
                old.id == new.id && old.slot == new.slot && old.note == new.note
            }
        }
    }

    private var emptyMessage: String {
        if store.tripCalendar.days.isEmpty {
            return "Lege zuerst den Reisezeitraum fest."
        }
        if proposal?.leftOver.isEmpty == false {
            return "Keiner der Orte passt in die verfügbaren Zeiten. Prüfe die Reisedaten oder ordne die Orte einzeln einem Tag zu."
        }
        return "Für einen Vorschlag brauchen wir mindestens einen Ort mit Kartenposition. Wähle unter „Ideen“ einen Favoriten und prüfe seine Adresse."
    }

    private func applyProposal() {
        saveError = nil
        guard let proposal else { return }
        guard store.apply(proposal) else {
            saveError = store.error ?? "Der Vorschlag konnte nicht gespeichert werden. Bitte erneut versuchen."
            return
        }
        applied += 1
        dismiss()
    }
}
