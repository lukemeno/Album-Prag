import SwiftUI

enum SharedTripNotice {
    static let data = "Die Gruppe sieht eure Namen, Ideen, Orte, Abstimmungen, Pläne, Fotos samt Aufnahmezeit und Aufnahmeort und Ausgaben. Auch Links, Kommentare, Beiträge in der Sammlung und Unterlagen samt Buchungscodes sind für alle Mitglieder sichtbar."
    static let device = "Album nutzt auf diesem Gerät eine anonyme Sitzung bei Supabase. Auf einem neuen iPhone kannst du mit einem gültigen Link als Mitglied beitreten. Du siehst dort nur bereits abgeglichene Daten. Eigentümerrechte werden dabei nicht übertragen."
}

/// Zeile, die eine Album-Seite im Browser öffnet.
struct WebZeile: View {
    let title: String
    let symbol: String
    let url: URL

    var body: some View {
        Link(destination: url) {
            HStack(spacing: Stitch.Space.s) {
                Label(title, systemImage: symbol)
                Spacer(minLength: 0)
                Image(systemName: "arrow.up.right")
                    .font(.caption.weight(.semibold))
                    .accessibilityHidden(true)
            }
            .schrift(.neben)
            .foregroundStyle(ReiseStil.tinte)
            .frame(maxWidth: .infinity, minHeight: Stitch.Size.touch, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Öffnet den Browser.")
    }
}

/// Der vollständige Text zu den geteilten Daten, beim Verschicken und beim Annehmen derselbe.
struct GeteilteDatenBlatt: View {
    let intro: String
    var introID: String?
    /// „sharing“ oder „invitation-sharing“.
    let idPrefix: String
    var dataSuffix = "-data"
    var deviceSuffix = "-device"
    let onClose: () -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Stitch.Space.l) {
                    if let introID {
                        Text(intro).accessibilityIdentifier(introID)
                    } else {
                        Text(intro)
                    }
                    VStack(alignment: .leading, spacing: Stitch.Space.xs) {
                        Text("Was die Gruppe sieht")
                            .schrift(.text.semibold)
                            .accessibilityAddTraits(.isHeader)
                        Text(SharedTripNotice.data)
                            .accessibilityIdentifier(idPrefix + dataSuffix)
                    }
                    VStack(alignment: .leading, spacing: Stitch.Space.xs) {
                        Text("Beim Gerätewechsel")
                            .schrift(.text.semibold)
                            .accessibilityAddTraits(.isHeader)
                        Text(SharedTripNotice.device)
                            .accessibilityIdentifier(idPrefix + deviceSuffix)
                    }
                    if let melden = AlbumWeb.melden, let datenschutz = AlbumWeb.datenschutz {
                        VStack(alignment: .leading, spacing: 0) {
                            WebZeile(title: "Inhalt oder Person melden", symbol: "exclamationmark.bubble", url: melden)
                                .accessibilityIdentifier(idPrefix + "-report")
                            Divider()
                            WebZeile(title: "Datenschutz", symbol: "hand.raised", url: datenschutz)
                                .accessibilityIdentifier(idPrefix + "-privacy")
                        }
                    }
                }
                .schrift(.text)
                .foregroundStyle(ReiseStil.tinte)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(Stitch.Space.page)
            }
            .background(ReiseStil.papier.ignoresSafeArea())
            .blattKopf("Geteilte Daten", closeLabel: "Fertig", closeIdentifier: idPrefix + "-done",
                       onClose: onClose)
        }
    }
}

struct AlbumSettings: View {
    @Environment(AlbumStore.self) private var store
    @Environment(TripLibrary.self) private var library
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var type
    @State private var showingDetails = false
    @State private var preparing = false
    @State private var localError: String?
    @State private var invitation: TripInvitationStatus?
    @State private var confirmation: TripInvitationStatus?
    @State private var checking = false
    @State private var checkMessage: String?
    @State private var accessLost = false
    @State private var confirmingOwnTrip = false
    @FocusState private var nameFocused: Bool
    /// Erst der fertige Name gilt. Beim Tippen hieße die Person sonst nacheinander „L“, „Lu“, „Luk“.
    @State private var nameDraft: String?
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Stitch.Space.m) {
                    preview
                    if store.isShared {
                        let names = ReiseInitialen.companions(store.data.trip.travelers ?? [], me: store.me)
                        Text("Dabei: " + (names + ["Du"]).joined(separator: ", "))
                            .schrift(.neben).foregroundStyle(ReiseStil.sekundaer)
                        MitgliederVerwalten { await checkInvitation() }
                    }
                    VStack(alignment: .leading, spacing: Stitch.Space.xs) {
                        Text("Dein Name").schrift(.neben.semibold).foregroundStyle(ReiseStil.tinte)
                            .accessibilityAddTraits(.isHeader)
                        StitchTextField(placeholder: "Vorname", text: Binding(get: { nameDraft ?? store.myName }, set: { nameDraft = $0 }),
                                        focused: $nameFocused) { nameFocused = false }
                            .onChange(of: nameFocused) { _, focused in if !focused { commitName() } }
                            .textContentType(.givenName)
                            .accessibilityLabel("Dein Name")
                    }

                    VStack(alignment: .leading, spacing: Stitch.Space.s) {
                        if store.isShared {
                            fact("eye", "Supabase speichert diese Reise. Alle mit einem gültigen Link können beitreten. Teile ihn nur mit Menschen, denen du vertraust.")
                                .accessibilityIdentifier("sharing-access-info")
                        } else {
                            fact("eye", "Alle mit dem Link sehen eure Ideen, Pläne, Fotos und Ausgaben, auch Unterlagen und Buchungscodes.")
                            fact("clock", "Der Link gilt 30 Tage.")
                            fact("nosign", "Du kannst ihn jederzeit durch einen neuen ersetzen.")
                        }
                        Button { showingDetails = true } label: {
                            HStack(spacing: Stitch.Space.xs) {
                                Text("Mehr zu geteilten Daten")
                                Spacer(minLength: 0)
                                Image(systemName: "chevron.right")
                                    .font(.caption.weight(.semibold))
                                    .accessibilityHidden(true)
                            }
                            .frame(maxWidth: .infinity, minHeight: Stitch.Size.touch, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .schrift(.neben.semibold)
                        .foregroundStyle(ReiseStil.link)
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("sharing-more")
                    }
                    Label(store.syncStatus, systemImage: store.isShared ? "arrow.triangle.2.circlepath" : "iphone")
                        .schrift(.klein).foregroundStyle(ReiseStil.sekundaer)
                    // Bei Bedienhilfe-Größen scrollt die Aktion mit, sonst bliebe für den Inhalt kein Platz.
                    if type.isAccessibilitySize { actions }
                }
                .padding(.horizontal, Stitch.Space.page)
                .padding(.vertical, Stitch.Space.xs)
            }
            .festeAktion { if !type.isAccessibilitySize { actions } }
            .scrollDismissesKeyboard(.interactively)
            .background(ReiseStil.papier.ignoresSafeArea())
            .onDisappear { commitName() }
            .task(id: store.data.collaboration?.tripID) { await checkInvitation() }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active, !preparing { Task { await checkInvitation() } }
            }
            .confirmationDialog("Einladungslink ersetzen?", isPresented: Binding(
                get: { confirmation != nil },
                set: { if !$0 { confirmation = nil } }
            ), titleVisibility: .visible, presenting: confirmation) { current in
                Button("Neuen Link erstellen", role: .destructive) {
                    preparing = true
                    Task { await renew(current) }
                }
                Button("Abbrechen", role: .cancel) {}
            } message: { _ in
                Text("Der bisherige Link wird sofort ungültig. Alle bisherigen Mitglieder behalten ihren Zugang. Der neue Link gilt 30 Tage.")
            }
            .confirmationDialog("Als eigene Reise weiterführen?", isPresented: $confirmingOwnTrip, titleVisibility: .visible) {
                Button("Weiterführen") { Task { await continueAsOwnTrip() } }
                Button("Abbrechen", role: .cancel) {}
            } message: {
                Text("Alles auf diesem iPhone bleibt und gehört ab jetzt zu deiner eigenen Reise. Du kannst sie wieder teilen. Änderungen der bisherigen Gruppe kommen hier nicht mehr an.")
            }
            .blattKopf(store.isShared ? "Reisegruppe" : "Gemeinsam planen", onClose: { dismiss() })
            .sheet(isPresented: $showingDetails) {
                GeteilteDatenBlatt(intro: store.isShared
                                   ? "Supabase speichert diese Reise. Alle mit einem gültigen Link können beitreten. Teile ihn nur mit Menschen, denen du vertraust."
                                   : "Wenn du eine Einladung erstellst, speichert Supabase diese Reise. Alle mit einem gültigen Link können beitreten.",
                                   introID: store.isShared ? nil : "sharing-access-info",
                                   idPrefix: "sharing", dataSuffix: "-data-info", deviceSuffix: "-device-info") { showingDetails = false }
            }
            .alert("Einladung hat nicht geklappt", isPresented: Binding(get: { localError != nil }, set: { if !$0 { localError = nil } })) { Button("OK") { localError = nil } } message: { Text(localError ?? "") }
        }
    }

    private func commitName() {
        guard let nameDraft else { return }
        library.renameMe(to: nameDraft)
        self.nameDraft = nil
    }

    /// So sieht die eingeladene Person die Reise: wer, wohin, wann.
    private var preview: some View {
        let name = (nameDraft ?? store.myName).trimmingCharacters(in: .whitespacesAndNewlines)
        let destination = store.data.trip.destination?.nilIfEmpty ?? store.tripName
        return VStack(alignment: .leading, spacing: 0) {
            Text(name.isEmpty ? "Einladung" : "\(name) lädt dich ein").schrift(.neben.semibold)
            Text(destination).schrift(.ortGross)
            if let dates = ReiseStil.zeitraum(store.data.trip) {
                Text(dates).schrift(.neben.semibold)
            }
        }
        .foregroundStyle(.white)
        .shadow(color: .black.opacity(0.28), radius: 4, y: 1)
        .fixedSize(horizontal: false, vertical: true)
        .padding(Stitch.Space.page)
        .frame(maxWidth: .infinity, minHeight: 216, alignment: .bottomLeading)
        .background {
            ReiseMotiv(destination: destination)
                .overlay {
                    LinearGradient(stops: [
                        .init(color: .clear, location: 0.3),
                        .init(color: .black.opacity(0.45), location: 1)
                    ], startPoint: .top, endPoint: .bottom)
                }
        }
        .clipShape(RoundedRectangle(cornerRadius: Stitch.Radius.stage, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private func fact(_ symbol: String, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Stitch.Space.m) {
            Image(systemName: symbol).schrift(.neben.semibold).foregroundStyle(ReiseStil.link)
                .frame(width: Stitch.Space.l)
                .accessibilityHidden(true)
            Text(text).schrift(.neben).foregroundStyle(ReiseStil.tinte)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var actions: some View {
        if store.isShared {
            invitationControls
        } else {
            Text("Mit „Einladung erstellen“ stimmst du zu, dass Supabase diese Reise speichert.")
                .schrift(.klein).foregroundStyle(ReiseStil.sekundaer)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Button {
                commitName()
                preparing = true
                Task {
                    defer { preparing = false }
                    do { _ = try await store.createSharedTrip() }
                    catch { localError = error.localizedDescription }
                }
            } label: {
                if preparing { ProgressView().tint(ReiseStil.papier) } else { Label("Einladung erstellen", systemImage: "square.and.arrow.up") }
            }
            .buttonStyle(StitchButton(primary: true)).disabled(preparing || store.syncing)
        }
    }

    @ViewBuilder private var invitationControls: some View {
        if preparing || checking {
            ProgressView(preparing ? "Einladung wird erstellt …" : "Einladung wird geprüft …")
                .foregroundStyle(ReiseStil.sekundaer)
        } else if let invitation {
            TimelineView(.explicit([Date.now, invitation.expiresAt])) { context in
                if let url = store.inviteURL, let token = InvitationLink.token(from: url),
                   invitation.matches(token, now: context.date), let message = invitationText(token: token) {
                    ShareLink(item: message, subject: Text(store.tripName)) {
                        Label("Einladung senden", systemImage: "paperplane")
                    }
                    .buttonStyle(StitchButton(primary: true))
                    Text("Gültig bis \(invitation.expiresAt.formatted(date: .abbreviated, time: .shortened))")
                        .schrift(.klein).foregroundStyle(ReiseStil.sekundaer)
                } else {
                    Text("Auf diesem iPhone ist kein gültiger Einladungslink verfügbar.")
                        .schrift(.neben).foregroundStyle(ReiseStil.tinte)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                    if invitation.role == .member {
                        Text("Bitte die Person, die die Reise erstellt hat, um einen aktuellen Link.")
                            .schrift(.klein).foregroundStyle(ReiseStil.sekundaer)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            if invitation.role == .owner && invitation.supportsRenewal {
                Button("Link erneuern") { confirmation = invitation }
                    .buttonStyle(StitchButton())
                    .accessibilityIdentifier("sharing-renew")
            }
        } else if accessLost {
            Text("Du hast keinen Zugang mehr zu dieser Gruppenreise. Mit einem gültigen Einladungslink kommst du wieder dazu.")
                .schrift(.klein).foregroundStyle(ReiseStil.sekundaer)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Button("Als eigene Reise weiterführen") { confirmingOwnTrip = true }
                .buttonStyle(StitchButton(primary: true))
                .accessibilityIdentifier("sharing-continue-own")
            Button("Zugang erneut prüfen") { Task { await checkInvitation() } }
                .buttonStyle(StitchButton())
        } else if let checkMessage {
            Text(checkMessage).schrift(.klein).foregroundStyle(ReiseStil.sekundaer)
            Button("Einladung erneut prüfen") { Task { await checkInvitation() } }
                .buttonStyle(StitchButton(primary: true))
        }
    }

    private func invitationText(token: String) -> String? {
        InvitationLink.message(token: token,
                               greeting: .init(sender: store.myName, destination: store.data.trip.destination?.nilIfEmpty ?? store.tripName),
                               dates: ReiseStil.zeitraum(store.data.trip))
    }

    private func checkInvitation() async {
        guard store.isShared, !checking else { return }
        checking = true
        invitation = nil
        checkMessage = nil
        accessLost = false
        defer { checking = false }
        do {
            invitation = try await store.invitationStatus()
        } catch AlbumSyncError.membershipLost {
            accessLost = true
        } catch {
            checkMessage = "Der Einladungslink konnte gerade nicht geprüft werden. Prüfe deine Internetverbindung."
        }
    }

    private func continueAsOwnTrip() async {
        guard await store.continueAsOwnTrip() else {
            localError = store.takeError() ?? "Die Reise wird gerade abgeglichen. Bitte versuche es gleich noch einmal."
            return
        }
        accessLost = false
        library.refreshActiveEntry()
    }

    private func renew(_ confirmed: TripInvitationStatus) async {
        defer { preparing = false }
        do {
            try await store.renewInvitation(confirmed: confirmed)
        } catch let error as AlbumSyncError {
            localError = error.localizedDescription
        } catch {
            localError = "Der neue Link konnte nicht bestätigt werden. Prüfe die Einladung, bevor du sie erneut versendest."
        }
        await checkInvitation()
    }
}

/// Wer die Reise erstellt hat, kann hier Personen entfernen und wieder zulassen. Für alle anderen bleibt der Bereich leer.
private struct MitgliederVerwalten: View {
    @Environment(AlbumStore.self) private var store
    /// Nach dem Entfernen gilt ein neuer Einladungslink.
    let onRemoved: () async -> Void
    @State private var group: TripGroup?
    @State private var candidate: TripGroup.Person?
    @State private var working = false
    @State private var failure: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let group {
                if !group.members.isEmpty {
                    heading("Mitglieder")
                    ForEach(group.members) { person in
                        row(person, action: "Entfernen", tint: Stitch.action) { candidate = person }
                            .accessibilityIdentifier("group-remove")
                    }
                }
                if !group.blocked.isEmpty {
                    heading("Gesperrt").padding(.top, group.members.isEmpty ? 0 : Stitch.Space.m)
                    ForEach(group.blocked) { person in
                        row(person, action: "Zulassen", tint: ReiseStil.link) { Task { await readmit(person) } }
                            .accessibilityIdentifier("group-readmit")
                    }
                }
            }
        }
        .disabled(working)
        .task(id: store.data.collaboration?.tripID) { await load() }
        .confirmationDialog("\(candidate?.displayName ?? "Person") entfernen?", isPresented: Binding(
            get: { candidate != nil },
            set: { if !$0 { candidate = nil } }
        ), titleVisibility: .visible, presenting: candidate) { person in
            Button("Entfernen und sperren", role: .destructive) { Task { await remove(person) } }
            Button("Abbrechen", role: .cancel) {}
        } message: { _ in
            Text("Die Person sieht keine neuen Inhalte mehr und kann nicht wieder beitreten. Was schon auf ihrem iPhone liegt, bleibt dort. Ihre Beiträge bleiben in der Reise. Bisherige Einladungslinks werden ungültig.")
        }
        .alert("Das hat nicht geklappt", isPresented: Binding(get: { failure != nil }, set: { if !$0 { failure = nil } })) {
            Button("OK") { failure = nil }
        } message: { Text(failure ?? "") }
    }

    private func heading(_ text: String) -> some View {
        Text(text).schrift(.neben.semibold).foregroundStyle(ReiseStil.tinte)
            .accessibilityAddTraits(.isHeader)
    }

    private func row(_ person: TripGroup.Person, action: String, tint: Color, perform: @escaping () -> Void) -> some View {
        HStack(spacing: Stitch.Space.s) {
            Text(person.displayName).schrift(.text).foregroundStyle(ReiseStil.tinte)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: perform) {
                Text(action).schrift(.neben.semibold).foregroundStyle(tint)
                    .frame(minWidth: Stitch.Size.touch, minHeight: Stitch.Size.touch)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(person.displayName): \(action)")
        }
    }

    /// Ohne Netz oder auf einem älteren Server fehlt der Bereich, der Rest des Blatts bleibt nutzbar.
    private func load() async { group = try? await store.tripGroup() }

    private func remove(_ person: TripGroup.Person) async {
        working = true
        defer { working = false }
        do { try await store.removeMember(person) } catch { failure = error.localizedDescription }
        await load()
        await onRemoved()
    }

    private func readmit(_ person: TripGroup.Person) async {
        working = true
        defer { working = false }
        do { try await store.readmitMember(person) } catch { failure = "Die Sperre konnte nicht aufgehoben werden. Prüfe deine Internetverbindung." }
        await load()
    }
}
