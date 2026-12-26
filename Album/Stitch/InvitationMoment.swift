import SwiftUI

/// Ein geöffneter Einladungslink: wer eingeladen hat (wenn bekannt) und was beim Einlösen passiert.
/// `join` liefert nil bei Erfolg, sonst den Fehlertext.
struct InvitationRequest: Identifiable {
    let id = UUID()
    var sender: String?
    var destination: String?
    var join: @MainActor () async -> String?

    #if DEBUG
    /// Simulierter Beitritt für Tests (`ALBUM_DEMO_INVITE=ok|fail|failthenok`). Ruft nie Supabase auf.
    static func demo(_ mode: String, sender: String?, destination: String? = nil) -> InvitationRequest {
        var attempts = 0
        return InvitationRequest(sender: sender, destination: destination) {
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
    private let sharingSummary = "Du teilst Reisedaten über Supabase."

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
            InvitationTicket(sender: request.sender, destination: request.destination)
        } receipt: {
            receipt
        }
        .background(ReiseStil.papier.ignoresSafeArea())
        .overlay(alignment: .top) {
            HStack(spacing: Stitch.Space.s) {
                Button { showingDetails = true } label: {
                    ViewThatFits {
                        VStack(alignment: .leading, spacing: 0) {
                            Text(sharingSummary).foregroundStyle(ReiseStil.tinte)
                            Label("Mehr zu geteilten Daten", systemImage: "chevron.right")
                                .labelStyle(.titleAndIcon)
                                .foregroundStyle(ReiseStil.link)
                        }
                        .fixedSize(horizontal: false, vertical: true)
                        Label("Reisedaten", systemImage: "info.circle")
                        Image(systemName: "info.circle")
                    }
                    .schrift(.neben.semibold)
                    .multilineTextAlignment(.leading)
                    .foregroundStyle(ReiseStil.tinte)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(minWidth: Stitch.Size.touch, minHeight: Stitch.Size.touch, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(sharingSummary) Mehr zu geteilten Daten")
                .accessibilityHint("Zeigt, was die Gruppe sieht und was bei einem Gerätewechsel passiert.")
                .accessibilityIdentifier("invitation-sharing-info")
                .accessibilitySortPriority(1)
                Spacer(minLength: 0)
                Button(action: onDone) { Image(systemName: "xmark") }
                    .buttonStyle(HeaderIconButton())
                    .accessibilityLabel("Schließen")
                    .accessibilityHidden(busy)
            }
            .padding(.horizontal, Stitch.Space.page)
            .padding(.top, Stitch.Space.m)
            .disabled(busy)
            .opacity(busy ? 0 : 1)
            .accessibilityHidden(busy)
        }
        .sheet(isPresented: $showingDetails) {
            GeteilteDatenBlatt(intro: "Beim Einlösen trittst du der Reise bei. Alle mit einem gültigen Link können ebenfalls beitreten.",
                               idPrefix: "invitation-sharing") { showingDetails = false }
        }
    }

    private var ticketLabel: String {
        [request.destination.map { "Einladung nach \($0)" } ?? "Einladung für deine Reise", request.sender.map { "von \($0)" }].compactMap { $0 }.joined(separator: ", ")
    }

    private var receipt: some View {
        VStack(spacing: Stitch.Space.xxs) {
            Text("Album geöffnet").schrift(.abschnitt).foregroundStyle(ReiseStil.tinte)
            Text(summaryProvider()).schrift(.neben).monospacedDigit().foregroundStyle(ReiseStil.sekundaer)
        }
        .padding(.horizontal, Stitch.Space.l)
        .padding(.top, Stitch.Space.xl).padding(.bottom, Stitch.Space.m)
        .frame(minWidth: 200, maxWidth: 280)
        .background(ReiseStil.auswahl, in: RoundedRectangle(cornerRadius: Stitch.Radius.card, style: .continuous))
        .overlay(alignment: .topTrailing) { Postmark(bottom: "Album", size: 48).offset(x: 12, y: -16) }
        .accessibilityElement(children: .combine)
    }
}

/// Die Einladung als ruhige Reisekarte mit Poststempel und Perforation.
struct InvitationTicket: View {
    var sender: String?
    var destination: String?
    var body: some View {
        if let destination {
            postcard(destination)
        } else {
            plain
        }
    }

    /// Mit bekanntem Ziel: das Stadtmotiv, wer einlädt und wohin.
    private func postcard(_ destination: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ReiseMotiv(destination: destination)
                .frame(height: 132)
                .clipped()
                .overlay(alignment: .topTrailing) {
                    Postmark(bottom: "Reise", color: .white, size: 48).padding(Stitch.Space.s)
                }
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Stitch.Space.xxs) {
                Text(sender.map { "\($0) lädt dich ein" } ?? "Du bist eingeladen")
                    .schrift(.neben.semibold).foregroundStyle(ReiseStil.sekundaer)
                Text(destination).schrift(.ortGross).foregroundStyle(ReiseStil.tinte)
                    .lineLimit(2).minimumScaleFactor(0.6)
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(Stitch.Space.m)
        }
        .frame(minWidth: 200, maxWidth: 280, alignment: .leading)
        .background(Stitch.card)
        .clipShape(RoundedRectangle(cornerRadius: Stitch.Radius.card, style: .continuous))
        .stitchElevation(.object)
    }

    private var plain: some View {
        VStack(alignment: .leading, spacing: Stitch.Space.s) {
            HStack {
                Image(systemName: "airplane").font(.body.weight(.semibold)).foregroundStyle(ReiseStil.tinte)
                Spacer()
                Postmark(bottom: "Reise", size: 48)
            }
            .accessibilityHidden(true)
            Text("Deine Reise").schrift(.seitentitel).foregroundStyle(ReiseStil.tinte)
            PerforationLine()
            VStack(alignment: .leading, spacing: Stitch.Space.xxs) {
                Text(sender.map { "\($0) lädt dich ein" } ?? "Einladung").schrift(.klein).foregroundStyle(ReiseStil.sekundaer)
            }
        }
        .padding(Stitch.Space.m)
        .frame(minWidth: 200, maxWidth: 280, alignment: .leading)
        .background(ReiseStil.auswahl, in: RoundedRectangle(cornerRadius: Stitch.Radius.card, style: .continuous))
    }
}
