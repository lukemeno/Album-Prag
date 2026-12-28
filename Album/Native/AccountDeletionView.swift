import SwiftUI

struct AccountDeletionView: View {
    @Environment(TripLibrary.self) private var library
    @Environment(\.dismiss) private var dismiss
    @State private var service: AccountDeletionService?
    @State private var phase: Phase = .loading
    @State private var confirmation: AccountDeletionPlan?

    private enum Phase {
        case loading, review(AccountDeletionPlan), deleting, changed
        case failed(String, submitted: Bool)
        case deleted(sessionCleared: Bool, invitationsCleared: Bool)
    }

    private var deleting: Bool {
        if case .deleting = phase { return true }
        return false
    }

    var body: some View {
        NavigationStack {
            Group {
                switch phase {
                case .loading, .deleting:
                    scrollContent
                case .review, .changed, .failed, .deleted:
                    scrollContent.festeAktion { bottomAction }
                }
            }
            .background(ReiseStil.papier.ignoresSafeArea())
            .blattKopf("Konto löschen", closeLabel: "Schließen", onClose: { if !deleting { dismiss() } })
        }
        .interactiveDismissDisabled(deleting)
        .task {
            guard case .loading = phase else { return }
            await loadPreview()
        }
        .alert("Konto endgültig löschen?", isPresented: Binding(
            get: { confirmation != nil },
            set: { if !$0 { confirmation = nil } }
        ), presenting: confirmation) { plan in
            Button("Endgültig löschen", role: .destructive) {
                guard case .review = phase else { return }
                phase = .deleting
                Task { await delete(plan) }
            }
            Button("Abbrechen", role: .cancel) {}
        } message: { plan in
            switch plan {
            case .preview(_, let owned, let joined):
                Text("Eigene Gruppenreisen werden für alle gelöscht (\(owned.count)). Andere Gruppenreisen verlässt du (\(joined.count)). Das lässt sich nicht rückgängig machen.")
            case .pending:
                Text("Die bereits bestätigte Löschung wird fortgesetzt. Eigene Gruppenreisen werden für alle gelöscht, andere verlässt du. Das lässt sich nicht rückgängig machen.")
            }
        }
    }

    private var scrollContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Stitch.Space.l) {
                switch phase {
                case .loading:
                    ProgressView("Gruppenreisen werden geprüft …")
                        .schrift(.text)
                        .foregroundStyle(ReiseStil.sekundaer)
                case .review(let plan):
                    review(plan)
                case .deleting:
                    ProgressView("Konto wird gelöscht …")
                        .schrift(.text)
                        .foregroundStyle(ReiseStil.sekundaer)
                case .changed:
                    Text("Die Gruppenreisen haben sich geändert. Prüfe die neue Liste, bevor du die Löschung noch einmal bestätigst.")
                case .failed(let message, let submitted):
                    Text(message)
                        .accessibilityIdentifier("account-deletion-error")
                    if submitted {
                        Text("Album hat keine Bestätigung erhalten. Das Konto kann bereits gelöscht sein. Wenn deine Sitzung noch gültig ist, kannst du den Stand über die Vorschau prüfen.")
                    }
                case .deleted(let sessionCleared, let invitationsCleared):
                    Label("Anonymes Konto gelöscht", systemImage: "checkmark.circle.fill")
                        .schrift(.titel)
                        .accessibilityIdentifier("account-deletion-success")
                    if !sessionCleared {
                        Text("Die Sitzung auf diesem iPhone konnte nicht beendet werden.")
                            .schrift(.text.semibold)
                    }
                    if !invitationsCleared {
                        Text("Einige lokale Reisekopien konnten nicht aktualisiert werden. Bisherige Einladungslinks können ungültig sein.")
                            .schrift(.text.semibold)
                    }
                    localNotice
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Stitch.Space.page)
            .schrift(.text)
            .foregroundStyle(ReiseStil.tinte)
        }
    }

    @ViewBuilder private var bottomAction: some View {
        switch phase {
        case .review(let plan):
            let shape = RoundedRectangle(cornerRadius: Stitch.Size.button / 2, style: .continuous)
            Button(role: .destructive) { confirmation = plan } label: {
                Label(deleteLabel(for: plan), systemImage: "trash")
                    .schrift(.text.semibold)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, Stitch.Space.m)
                    .padding(.vertical, Stitch.Space.s)
                    .frame(maxWidth: .infinity, minHeight: Stitch.Size.button, alignment: .center)
                    .foregroundStyle(Stitch.action)
                    .background(Stitch.card, in: shape)
                    .overlay(shape.strokeBorder(Stitch.action, lineWidth: 1.5))
                    .contentShape(shape)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("account-deletion-review")
        case .changed, .failed:
            reloadButton
        case .deleted:
            Button("Fertig") { dismiss() }.buttonStyle(StitchButton(primary: true))
        case .loading, .deleting:
            EmptyView()
        }
    }

    @ViewBuilder private func review(_ plan: AccountDeletionPlan) -> some View {
        switch plan {
        case .preview(_, let owned, let joined):
            Text("Du löschst dein anonymes Album-Konto bei Supabase. Das betrifft die folgenden Gruppenreisen.")
            let duplicates = plan.duplicateTitles
            trips(owned, heading: "Für alle löschen", duplicates: duplicates)
            trips(joined, heading: "Nur verlassen", duplicates: duplicates)
        case .pending:
            Text("Löschung noch offen").schrift(.titel)
            Text("Du hast die Löschung bereits bestätigt. Beim Fortsetzen werden deine eigenen Gruppenreisen für alle gelöscht. Andere Gruppenreisen verlässt du.")
        }
        Text("In Reisen, die du verlässt, können geteilte Beiträge für andere erhalten bleiben.")
            .foregroundStyle(ReiseStil.sekundaer)
        localNotice
    }

    private func trips(_ items: [AccountDeletionTrip], heading: String, duplicates: Set<String>) -> some View {
        VStack(alignment: .leading, spacing: Stitch.Space.s) {
            Text("\(heading) (\(items.count))")
                .schrift(.abschnitt)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if items.isEmpty { Text("Keine Reisen").foregroundStyle(ReiseStil.sekundaer) }
            ForEach(items) { item in
                Divider()
                VStack(alignment: .leading, spacing: Stitch.Space.xxs) {
                    Text(item.displayTitle)
                        .fixedSize(horizontal: false, vertical: true)
                    if duplicates.contains(item.displayTitle.lowercased()) {
                        Text(item.id.uuidString).schrift(.klein).monospaced().foregroundStyle(ReiseStil.sekundaer)
                            .fixedSize(horizontal: false, vertical: true)
                            .textSelection(.enabled)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Stitch.Space.m)
        .background(ReiseStil.auswahl, in: RoundedRectangle(cornerRadius: Stitch.Radius.card, style: .continuous))
    }

    private var localNotice: some View {
        Text("Lokale Alben und vorhandene Reisekopien bleiben auf diesem iPhone. Du kannst sie in der Reiseübersicht löschen und den Papierkorb separat leeren.")
            .foregroundStyle(ReiseStil.sekundaer)
    }

    private var reloadButton: some View {
        Button("Vorschau neu laden") {
            phase = .loading
            Task { await loadPreview() }
        }
        .buttonStyle(StitchButton(primary: true))
        .accessibilityIdentifier("account-deletion-refresh")
    }

    private func deleteLabel(for plan: AccountDeletionPlan) -> String {
        if case .pending = plan { return "Löschung fortsetzen" }
        return "Konto löschen"
    }

    private func loadPreview() async {
        #if DEBUG
        let env = ProcessInfo.processInfo.environment
        if env["ALBUM_TEST_STORE"] != nil, env["ALBUM_DELETION_PREVIEW"] == "1" {
            // A read-only preview for the simulator. No service is created.
            phase = .review(.preview(accountID: UUID(),
                                     owned: [.init(id: UUID(), title: "Berlin")],
                                     joined: [.init(id: UUID(), title: "Prag")]))
            return
        }
        #endif
        do {
            let service = try AccountDeletionService.configured()
            self.service = service
            phase = .review(try await service.preview())
        } catch {
            phase = .failed(error.localizedDescription, submitted: false)
        }
    }

    private func delete(_ plan: AccountDeletionPlan) async {
        do {
            guard let service else { throw AccountDeletionError.noAccount }
            switch try await service.confirm(plan) {
            case .changed: phase = .changed
            case .pending: phase = .review(.pending(accountID: plan.accountID))
            case .deleted(let cleared):
                let current = service.currentAccountID
                let sameAccount = current == nil || current == plan.accountID
                phase = .deleted(sessionCleared: cleared,
                                 invitationsCleared: sameAccount && library.invalidateSharedInvitations())
            }
        } catch AccountDeletionError.sessionChanged {
            phase = .failed(AccountDeletionError.sessionChanged.localizedDescription, submitted: false)
        } catch {
            phase = .failed(error.localizedDescription, submitted: true)
        }
    }
}
