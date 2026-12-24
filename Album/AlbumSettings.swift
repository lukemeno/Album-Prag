import SwiftUI

enum SharedTripNotice {
    static let data = "Die Gruppe sieht eure Namen, Ideen, Orte, Abstimmungen, Pläne, Fotos und Ausgaben. Auch Links, Kommentare, Beiträge in der Sammlung und Unterlagen samt Buchungscodes sind für alle Mitglieder sichtbar."
    static let device = "Album nutzt auf diesem Gerät eine anonyme Sitzung bei Supabase. Auf einem neuen iPhone kannst du mit einem gültigen Link als Mitglied beitreten. Du siehst dort nur bereits abgeglichene Daten. Eigentümerrechte werden dabei nicht übertragen."
}

struct AlbumSettings: View {
    @Environment(AlbumStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @State private var preparing = false
    @State private var localError: String?
    @State private var invitation: TripInvitationStatus?
    @State private var confirmation: TripInvitationStatus?
    @State private var checking = false
    @State private var checkMessage: String?
    @FocusState private var nameFocused: Bool
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Stitch.Space.l) {
                    Text(store.isShared ? "Reisegruppe" : "Gemeinsam planen")
                        .font(ReiseStil.titel).tracking(-1.2).foregroundStyle(ReiseStil.tinte)
                        .accessibilityAddTraits(.isHeader)

                    ReiseKontext(people: true)
                    VStack(alignment: .leading, spacing: Stitch.Space.xs) {
                        Text("Dein Name").font(.footnote.weight(.semibold)).foregroundStyle(ReiseStil.sekundaer)
                        StitchTextField(placeholder: "Vorname", text: Binding(get: { store.myName }, set: { store.myName = $0 }),
                                        focused: $nameFocused) { nameFocused = false }
                            .textContentType(.givenName)
                    }

                    VStack(alignment: .leading, spacing: Stitch.Space.m) {
                        Text("Einladung").font(Stitch.Face.section).foregroundStyle(ReiseStil.tinte)
                            .accessibilityAddTraits(.isHeader)
                        Text(store.isShared
                             ? "Supabase speichert diese Reise. Alle mit einem gültigen Link können beitreten. Teile ihn nur mit Menschen, denen du vertraust."
                             : "Wenn du eine Einladung erstellst, speichert Supabase diese Reise. Alle mit einem gültigen Link können beitreten.")
                            .font(.body).foregroundStyle(ReiseStil.tinte)
                            .accessibilityIdentifier("sharing-access-info")
                        Text(SharedTripNotice.data)
                            .font(Stitch.Face.subheadline)
                            .foregroundStyle(ReiseStil.sekundaer)
                            .accessibilityIdentifier("sharing-data-info")
                        Text(SharedTripNotice.device)
                            .font(.footnote).foregroundStyle(ReiseStil.sekundaer)
                            .accessibilityIdentifier("sharing-device-info")

                        if store.isShared {
                            invitationControls
                        } else {
                            Text("Mit „Einladung erstellen“ stimmst du zu, dass Supabase diese Reise speichert. Der Link gilt 30 Tage.")
                                .font(.footnote.weight(.medium)).foregroundStyle(ReiseStil.tinte)
                            Button {
                                preparing = true
                                Task {
                                    defer { preparing = false }
                                    do { _ = try await store.createSharedTrip() }
                                    catch { localError = error.localizedDescription }
                                }
                            } label: {
                                if preparing { ProgressView().tint(ReiseStil.papier) } else { Label("Einladung erstellen", systemImage: "link") }
                            }
                            .buttonStyle(StitchButton(primary: true)).disabled(preparing || store.syncing)
                        }
                        Label(store.syncStatus, systemImage: store.isShared ? "arrow.triangle.2.circlepath" : "iphone")
                            .font(.footnote).foregroundStyle(ReiseStil.sekundaer)
                    }
                    .stitchCard(.flat, padding: Stitch.Space.m)
                }
                .padding(Stitch.Space.page)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(ReiseStil.papier.ignoresSafeArea())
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
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Schließen", systemImage: "xmark") { dismiss() } } }
            .alert("Einladung hat nicht geklappt", isPresented: Binding(get: { localError != nil }, set: { if !$0 { localError = nil } })) { Button("OK") { localError = nil } } message: { Text(localError ?? "") }
        }
    }

    @ViewBuilder private var invitationControls: some View {
        if preparing || checking {
            ProgressView(preparing ? "Einladung wird erstellt …" : "Einladung wird geprüft …")
                .foregroundStyle(ReiseStil.sekundaer)
        } else if let invitation {
            TimelineView(.explicit([Date.now, invitation.expiresAt])) { context in
                if let url = store.inviteURL, let token = InvitationLink.token(from: url),
                   invitation.matches(token, now: context.date) {
                    ShareLink(item: url, subject: Text(store.tripName), message: Text("Komm in unser \(store.tripName)-Album")) {
                        Label("Einladung senden", systemImage: "paperplane")
                    }
                    .buttonStyle(StitchButton(primary: true))
                    Text("Gültig bis \(invitation.expiresAt.formatted(date: .abbreviated, time: .shortened))")
                        .font(.footnote).foregroundStyle(ReiseStil.sekundaer)
                } else {
                    Text("Auf diesem iPhone ist kein gültiger Einladungslink verfügbar.")
                        .foregroundStyle(ReiseStil.tinte)
                    if invitation.role == .member {
                        Text("Bitte die Person, die die Reise erstellt hat, um einen aktuellen Link.")
                            .foregroundStyle(ReiseStil.sekundaer)
                    }
                }
            }
            if invitation.role == .owner && invitation.supportsRenewal {
                Button("Link erneuern") { confirmation = invitation }
                    .buttonStyle(StitchButton())
                    .accessibilityIdentifier("sharing-renew")
            }
        } else if let checkMessage {
            Text(checkMessage).font(.footnote).foregroundStyle(ReiseStil.sekundaer)
            Button("Einladung erneut prüfen") { Task { await checkInvitation() } }
                .buttonStyle(StitchButton(primary: true))
        }
    }

    private func checkInvitation() async {
        guard store.isShared, !checking else { return }
        checking = true
        invitation = nil
        checkMessage = nil
        defer { checking = false }
        do {
            invitation = try await store.invitationStatus()
        } catch AlbumSyncError.membershipLost {
            checkMessage = AlbumSyncError.membershipLost.localizedDescription
        } catch {
            checkMessage = "Der Einladungslink konnte gerade nicht geprüft werden. Prüfe deine Internetverbindung."
        }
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
