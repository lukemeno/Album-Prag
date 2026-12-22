import SwiftUI

/// Ein geöffneter Einladungslink: wer eingeladen hat (wenn bekannt) und was beim Einlösen passiert.
/// `join` liefert nil bei Erfolg, sonst den Fehlertext.
struct InvitationRequest: Identifiable {
    let id = UUID()
    var sender: String?
    var join: @MainActor () async -> String?

    #if DEBUG
    /// Simulierter Beitritt für Tests (`ALBUM_DEMO_INVITE=ok|fail|failthenok`). Ruft nie Supabase auf.
    static func demo(_ mode: String, sender: String?) -> InvitationRequest {
        var attempts = 0
        return InvitationRequest(sender: sender) {
            attempts += 1
            try? await Task.sleep(for: .seconds(1.2))
            let fails = mode == "fail" || (mode == "failthenok" && attempts == 1)
            return fails ? "Das hat nicht geklappt. Dieser Einladungslink ist ungültig oder nicht mehr verfügbar." : nil
        }
    }
    #endif
}

/// Vollbild-Moment beim Einlösen: Eine Reisekarte wird nach oben in den Schlitz gezogen (oder der Knopf getippt).
/// Erst ab der Schwelle beginnt der Beitritt; danach druckt der Schlitz einen Zettel mit dem Ergebnis.
struct InvitationMoment: View {
    let request: InvitationRequest
    var onDone: () -> Void
    var summaryProvider: () -> String = { "Reise bereit" }
    @State private var busy = false
    @State private var showingDetails = false
    private let sharingSummary = "Ihr teilt Reisedaten über Supabase."

    var body: some View {
        SlotScene(labels: SlotLabels(flap: "Album", cardLabel: ticketLabel, cardHint: "Nach oben ziehen zum Einlösen",
                                     action: "Einlösen", cardID: "Einladungs-Karte", buttonID: "Einladungs-Knopf",
                                     idle: "Einladung einlösen", working: "Album wird geöffnet …", done: "Reise öffnen",
                                     announcement: "Einladung eingelöst. Album geöffnet. \(summaryProvider())"),
                  commit: {
                      busy = true
                      defer { busy = false }
                      return await request.join()
                  },
                  keepsCardWhenReduced: true, onFinished: onDone) {
            InvitationTicket(sender: request.sender)
        } receipt: {
            receipt
        }
        .background(ReiseStil.papier.ignoresSafeArea())
        .overlay(alignment: .top) {
            HStack(spacing: Stitch.Space.s) {
                Button { showingDetails = true } label: {
                    ViewThatFits {
                        Label(sharingSummary, systemImage: "info.circle")
                            .fixedSize(horizontal: false, vertical: true)
                        Label("Reisedaten", systemImage: "info.circle")
                        Image(systemName: "info.circle")
                    }
                    .font(.subheadline.weight(.semibold))
                    .multilineTextAlignment(.leading)
                    .foregroundStyle(ReiseStil.tinte)
                    .frame(minWidth: Stitch.Size.touch, minHeight: Stitch.Size.touch, maxHeight: Stitch.Size.button)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(sharingSummary)
                .accessibilityHint("Zeigt, was die Gruppe sieht und was bei einem Gerätewechsel passiert.")
                .accessibilityIdentifier("invitation-sharing-info")
                .accessibilitySortPriority(1)
                Spacer(minLength: 0)
                Button(action: onDone) { Image(systemName: "xmark") }
                    .buttonStyle(HeaderIconButton())
                    .accessibilityLabel("Schließen")
            }
            .padding(.horizontal, Stitch.Space.page)
            .padding(.top, Stitch.Space.xs)
            .disabled(busy)
            .opacity(busy ? 0 : 1)
        }
        .sheet(isPresented: $showingDetails) {
            NavigationStack {
                ScrollView {
                    VStack(alignment: .leading, spacing: Stitch.Space.l) {
                        Text("Beim Einlösen trittst du der Reise bei. Alle mit einem gültigen Link können ebenfalls beitreten.")
                        VStack(alignment: .leading, spacing: Stitch.Space.xs) {
                            Text("Was die Gruppe sieht")
                                .font(Stitch.Face.headline)
                                .accessibilityAddTraits(.isHeader)
                            Text(SharedTripNotice.data)
                                .accessibilityIdentifier("invitation-sharing-data")
                        }
                        VStack(alignment: .leading, spacing: Stitch.Space.xs) {
                            Text("Beim Gerätewechsel")
                                .font(Stitch.Face.headline)
                                .accessibilityAddTraits(.isHeader)
                            Text(SharedTripNotice.device)
                                .accessibilityIdentifier("invitation-sharing-device")
                        }
                    }
                    .font(Stitch.Face.body)
                    .foregroundStyle(ReiseStil.tinte)
                    .padding(Stitch.Space.page)
                }
                .background(ReiseStil.papier.ignoresSafeArea())
                .navigationTitle("Geteilte Daten")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Fertig") { showingDetails = false }
                            .accessibilityIdentifier("invitation-sharing-done")
                    }
                }
            }
        }
    }

    private var ticketLabel: String {
        ["Einladung für eure Reise", request.sender.map { "von \($0)" }].compactMap { $0 }.joined(separator: ", ")
    }

    private var receipt: some View {
        VStack(spacing: Stitch.Space.xxs) {
            Text("Album geöffnet").font(.title3.weight(.bold)).foregroundStyle(ReiseStil.tinte)
            Text(summaryProvider()).font(.subheadline.monospacedDigit()).foregroundStyle(ReiseStil.sekundaer)
        }
        .padding(.horizontal, Stitch.Space.l)
        .padding(.top, Stitch.Space.xl).padding(.bottom, Stitch.Space.m)
        .frame(width: 228)
        .background(ReiseStil.auswahl, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay(alignment: .topTrailing) { Postmark(bottom: "Album", size: 48).offset(x: 14, y: -18) }
        .accessibilityElement(children: .combine)
    }
}

/// Die Einladung als ruhige Reisekarte mit Poststempel und Perforation.
struct InvitationTicket: View {
    var sender: String?
    var body: some View {
        VStack(alignment: .leading, spacing: Stitch.Space.s) {
            HStack {
                Image(systemName: "airplane").font(.body.weight(.semibold)).foregroundStyle(ReiseStil.tinte)
                Spacer()
                Postmark(bottom: "Reise", size: 48)
            }
            .accessibilityHidden(true)
            Text("Eure Reise").font(ReiseStil.titel).tracking(-1.2).foregroundStyle(ReiseStil.tinte)
            PerforationLine()
            VStack(alignment: .leading, spacing: Stitch.Space.xxs) {
                Text(sender.map { "Einladung von \($0)" } ?? "Einladung").font(.footnote).foregroundStyle(ReiseStil.sekundaer)
            }
        }
        .padding(Stitch.Space.m)
        .frame(width: 240, alignment: .leading)
        .background(ReiseStil.auswahl, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
    }
}
