import SwiftUI
import MapKit
import CoreLocation
import UIKit

struct AssistantBottomClearanceKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

struct AssistantView: View {
    @Environment(AlbumStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Bindable var session: AssistantSession
    @State private var draft = ""
    @State private var showClearConfirmation = false
    @State private var showPreferences = false
    @State private var selectedDocument: TravelDocument?
    @State private var selectedPlaceID: String?
    @State private var preparedPlace: Place?
    @State private var planToApply: [AssistantDay]?
    @State private var planMessageID: String?
    @State private var location: CLLocationCoordinate2D?
    @State private var locationText: String?
    @State private var savedIdeaCounts: [String: String] = [:]
    @FocusState private var inputFocused: Bool

    /// The action closure is supplied by the root once the revision checked action layer is available.
    var onApplyPlan: (([AssistantDay], AlbumStore) throws -> Void)? = nil

    init(session: AssistantSession, initialDraft: String = "", onApplyPlan: (([AssistantDay], AlbumStore) throws -> Void)? = nil) {
        self.session = session
        _draft = State(initialValue: initialDraft)
        self.onApplyPlan = onApplyPlan
    }

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: Stitch.Space.m) {
                        if session.messages.isEmpty { welcome }
                        ForEach(session.messages) { message in
                            messageView(message)
                                .id(message.id)
                        }
                        if session.isLoading { loading }
                        if let error = session.lastError, !session.isLoading { errorView(error) }
                        Color.clear.frame(height: 4).id("assistant-end")
                    }
                    .padding(.horizontal, Stitch.Space.page)
                    .padding(.top, Stitch.Space.s)
                    .padding(.bottom, Stitch.Space.s)
                }
                .scrollDismissesKeyboard(.interactively)
                .onChange(of: session.messages.count) { _, _ in
                    withAnimation(.easeOut(duration: 0.2)) { proxy.scrollTo("assistant-end", anchor: .bottom) }
                }
                .onChange(of: session.isLoading) { _, loading in
                    if loading { withAnimation(.easeOut(duration: 0.2)) { proxy.scrollTo("assistant-end", anchor: .bottom) } }
                }
            }
            .background(PaperBackground())
            .safeAreaInset(edge: .bottom, spacing: 0) { composer }
            .navigationTitle(AssistantService.isLocal ? "Lokale Reisehilfe" : "Reise-Assistent")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Schließen", systemImage: "xmark") { dismiss() } }
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button("Vorlieben bearbeiten", systemImage: "heart") { showPreferences = true }
                        Button("Unterhaltung löschen", systemImage: "trash", role: .destructive) { showClearConfirmation = true }
                    } label: { Image(systemName: "ellipsis.circle").frame(width: Stitch.Size.touch, height: Stitch.Size.touch).contentShape(Rectangle()) }
                    .accessibilityLabel("Assistant-Einstellungen")
                }
            }
            .sheet(isPresented: $showPreferences) { preferencesSheet }
            .sheet(item: $selectedDocument) { DocumentDetail(document: $0).environment(store) }
            .sheet(isPresented: Binding(get: { selectedPlaceID != nil }, set: { if !$0 { selectedPlaceID = nil } })) {
                if let selectedPlaceID { PlaceDetail(placeID: selectedPlaceID).environment(store) }
            }
            .sheet(item: $preparedPlace) { PlaceEditor(place: $0).environment(store) }
            .alert("Plan übernehmen?", isPresented: Binding(get: { planToApply != nil }, set: { if !$0 { planToApply = nil; planMessageID = nil } })) {
                Button("Übernehmen") { applyPlan() }
                Button("Abbrechen", role: .cancel) { planToApply = nil; planMessageID = nil }
            } message: { Text("Der Plan wird gegen die aktuelle Reise geprüft und erst jetzt gespeichert.") }
            .confirmationDialog("Unterhaltung löschen?", isPresented: $showClearConfirmation, titleVisibility: .visible) {
                Button(session.preferences.isEmpty ? "Unterhaltung löschen" : "Nur Unterhaltung löschen", role: .destructive) { session.clear(keepingPreferences: true) }
                    .accessibilityIdentifier("assistant-clear-keep-preferences")
                if !session.preferences.isEmpty {
                    Button("Unterhaltung und Vorlieben löschen", role: .destructive) { session.clear() }
                        .accessibilityIdentifier("assistant-clear-all")
                }
                Button("Abbrechen", role: .cancel) {}
            } message: { Text(clearMessage) }
        }
        .environment(store)
    }

    private var welcome: some View {
        VStack(alignment: .leading, spacing: Stitch.Space.s) {
            Text("Womit soll ich helfen?").font(ReiseStil.titel).tracking(-1.5).foregroundStyle(Stitch.ink)
            if AssistantService.isLocal {
                Text("Die Reisehilfe nutzt deinen Tagesplan und deine gespeicherten Orte auf diesem iPhone. Sie ruft weder Wetterdaten noch deinen Standort ab.")
                    .foregroundStyle(Stitch.inkSoft)
                suggestion("Tagesplan")
                suggestion("Essen")
                suggestion("Regenplan")
            } else {
                Text("Ich kenne deine Reise, gespeicherte Orte und ausgewählte Unterlagen. Änderungen zeige ich zuerst als Vorschlag.")
                    .font(.body).foregroundStyle(Stitch.inkSoft)
                VStack(alignment: .leading, spacing: Stitch.Space.xs) {
                    suggestion("Plane morgen")
                    suggestion("Was passt jetzt?")
                }
                suggestion("Fragen zu Unterlagen")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .stitchCard()
    }

    private var clearMessage: String {
        let count = session.preferences.count
        guard count > 0 else { return "Die Unterhaltung verschwindet von diesem iPhone. Das lässt sich nicht rückgängig machen." }
        return "Die Unterhaltung wird auf diesem iPhone gelöscht. Du kannst deine gespeicherten Vorlieben behalten oder ebenfalls löschen."
    }

    private func suggestion(_ text: String) -> some View {
        Button(text) { draft = text; send() }
            .buttonStyle(StitchButton(primary: false))
            .accessibilityIdentifier("assistant-suggestion-\(text.replacingOccurrences(of: " ", with: "-"))")
    }

    @ViewBuilder private func messageView(_ message: AssistantMessage) -> some View {
        VStack(alignment: message.role == "user" ? .trailing : .leading, spacing: Stitch.Space.xs) {
            Text(message.text)
                .font(.body)
                .foregroundStyle(message.role == "user" ? .white : Stitch.ink)
                .textSelection(.enabled)
                .padding(.horizontal, Stitch.Space.m)
                .padding(.vertical, Stitch.Space.s)
                .background(message.role == "user" ? Stitch.actionFill : Stitch.card, in: RoundedRectangle(cornerRadius: Stitch.Radius.card, style: .continuous))
                .overlay { if message.role != "user" { RoundedRectangle(cornerRadius: Stitch.Radius.card, style: .continuous).strokeBorder(Stitch.line) } }
                .frame(maxWidth: .infinity, alignment: message.role == "user" ? .trailing : .leading)
            if let reply = message.reply, message.role == "assistant" { replyCards(reply, messageID: message.id) }
        }
        .frame(maxWidth: .infinity, alignment: message.role == "user" ? .trailing : .leading)
    }

    @ViewBuilder private func replyCards(_ reply: AssistantReply, messageID: String) -> some View {
        if !reply.sources.isEmpty {
            VStack(alignment: .leading, spacing: Stitch.Space.xs) {
                Text("Quellen").font(.caption.weight(.semibold)).foregroundStyle(Stitch.inkSoft)
                ForEach(reply.sources) { source in
                    sourceButton(source)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        if !reply.places.isEmpty {
            VStack(alignment: .leading, spacing: Stitch.Space.xs) {
                Text("Orte zum Prüfen").font(.caption.weight(.semibold)).foregroundStyle(Stitch.inkSoft)
                ForEach(reply.places) { place in placeCard(place) }
                Button {
                    let result = store.saveAssistantIdeas(reply.places)
                    if result.added + result.restored == 0 && result.existing == 0 {
                        savedIdeaCounts[messageID] = "Speichern fehlgeschlagen. Bitte erneut versuchen."
                    } else {
                        var parts: [String] = []
                        if result.added > 0 { parts.append("\(result.added) hinzugefügt") }
                        if result.restored > 0 { parts.append("\(result.restored) wieder geöffnet") }
                        if result.existing > 0 { parts.append("\(result.existing) schon vorhanden") }
                        savedIdeaCounts[messageID] = parts.joined(separator: " · ")
                    }
                } label: {
                    Label("Alle als Ideen speichern", systemImage: "tray.and.arrow.down")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: Stitch.Size.touch)
                        .contentShape(Rectangle())
                }
                .buttonStyle(StitchButton(primary: true))
                .accessibilityIdentifier("assistant-save-all-ideas-\(messageID)")
                if let status = savedIdeaCounts[messageID] {
                    Text(status)
                        .font(.caption)
                        .foregroundStyle(status.hasPrefix("Speichern fehlgeschlagen") ? Stitch.action : Stitch.inkSoft)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityIdentifier("assistant-save-ideas-status-\(messageID)")
                }
                Text("Gespeicherte Orte erscheinen im Ideenstapel.")
                    .font(.caption)
                    .foregroundStyle(Stitch.inkSoft)
            }
        }
        if !reply.plan.isEmpty {
            VStack(alignment: .leading, spacing: Stitch.Space.xs) {
                Text("Planvorschlag").font(.caption.weight(.semibold)).foregroundStyle(Stitch.inkSoft)
                ForEach(reply.plan) { day in planCard(day) }
                Button("Plan prüfen und übernehmen") {
                    planMessageID = messageID
                    planToApply = reply.plan
                }.buttonStyle(StitchButton(primary: true))
                if session.canUndo(messageID: messageID) {
                    Button("Rückgängig") {
                        do { try session.undo(messageID: messageID) }
                        catch { session.lastError = error.localizedDescription }
                    }.buttonStyle(TextActionButton())
                }
            }
        }
        if !reply.preferences.isEmpty {
            VStack(alignment: .leading, spacing: Stitch.Space.xs) {
                Text("Als persönliche Vorliebe merken?").font(.caption.weight(.semibold)).foregroundStyle(Stitch.inkSoft)
                ForEach(reply.preferences, id: \.self) { preference in
                    HStack {
                        Text(preference).font(.subheadline).foregroundStyle(Stitch.ink)
                        Spacer()
                        Button("Merken") { session.remember(preference) }.buttonStyle(TextActionButton())
                    }
                    .stitchCard()
                }
            }
        }
    }

    private func sourceButton(_ source: AssistantSource) -> some View {
        Button {
            if let documentID = source.documentID, let document = store.data.documents.first(where: { $0.id == documentID }) { selectedDocument = document }
            else if let url = source.url.flatMap(LinkValidation.url) { UIApplication.shared.open(url) }
        } label: {
            HStack(alignment: .top, spacing: Stitch.Space.s) {
                Image(systemName: source.documentID != nil ? "doc.text" : "arrow.up.right.square").foregroundStyle(Stitch.action)
                VStack(alignment: .leading, spacing: Stitch.Space.xxs) {
                    Text(source.title).font(.subheadline.weight(.semibold)).foregroundStyle(Stitch.ink)
                    if let quote = source.quote, !quote.isEmpty { Text(quote).font(.footnote).foregroundStyle(Stitch.inkSoft).lineLimit(3) }
                }
                Spacer(minLength: 0)
            }
            .stitchCard()
        }
        .buttonStyle(.plain)
        .disabled(source.documentID != nil && !store.data.documents.contains { $0.id == source.documentID })
    }

    private func placeCard(_ place: AssistantPlace) -> some View {
        HStack(spacing: Stitch.Space.s) {
            Image(systemName: "mappin.and.ellipse").foregroundStyle(Stitch.action)
            VStack(alignment: .leading, spacing: Stitch.Space.xxs) {
                Text(place.title).font(Stitch.Face.place(20, relativeTo: .title3)).foregroundStyle(Stitch.ink)
                if !place.address.isEmpty { Text(place.address).font(.footnote).foregroundStyle(Stitch.inkSoft) }
            }
            Spacer(minLength: 0)
            Button("Prüfen") { prepare(place) }.buttonStyle(TextActionButton())
        }
        .stitchCard()
    }

    private func planCard(_ day: AssistantDay) -> some View {
        let names = day.placeIDs.compactMap { id in store.places.first(where: { $0.id == id })?.title }
        return VStack(alignment: .leading, spacing: Stitch.Space.xs) {
            Text(day.date.map(store.tripCalendar.dayTitle) ?? day.day.map { "Alter Reisetag \($0)" } ?? "Reisetag").font(.headline).foregroundStyle(Stitch.ink)
            Text(names.isEmpty ? day.note : names.joined(separator: " · ")).font(.subheadline).foregroundStyle(Stitch.ink)
            if !day.note.isEmpty && !names.isEmpty { Text(day.note).font(.footnote).foregroundStyle(Stitch.inkSoft) }
        }
        .stitchCard()
    }

    private var loading: some View {
        HStack(spacing: Stitch.Space.s) {
            ProgressView().tint(Stitch.action)
            Text("Ich sehe kurz nach …").font(.subheadline).foregroundStyle(Stitch.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
            Spacer()
            Button("Abbrechen") { session.cancel() }.buttonStyle(TextActionButton())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func errorView(_ error: String) -> some View {
        HStack(alignment: .top, spacing: Stitch.Space.s) {
            Image(systemName: "wifi.exclamationmark").foregroundStyle(Stitch.action)
            VStack(alignment: .leading, spacing: Stitch.Space.xs) {
                Text(error).font(.subheadline).foregroundStyle(Stitch.ink)
                HStack(spacing: Stitch.Space.s) {
                    Button("Erneut versuchen") { session.retry() }.buttonStyle(TextActionButton())
                    Text("Verlauf bleibt offline verfügbar.").font(.caption).foregroundStyle(Stitch.inkSoft)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .stitchCard()
    }

    private var composer: some View {
        VStack(spacing: Stitch.Space.xs) {
            HStack(spacing: Stitch.Space.s) {
                TextField("Nachricht …", text: $draft, axis: .vertical)
                    .lineLimit(1...5)
                    .textInputAutocapitalization(.sentences)
                    .focused($inputFocused)
                    .submitLabel(.send)
                    .onSubmit(send)
                    .padding(.horizontal, Stitch.Space.s)
                    .padding(.vertical, Stitch.Space.xs)
                    .background(Stitch.card, in: RoundedRectangle(cornerRadius: Stitch.Radius.card, style: .continuous))
                    .overlay { RoundedRectangle(cornerRadius: Stitch.Radius.card, style: .continuous).strokeBorder(Stitch.line) }
                    .accessibilityIdentifier("assistant-input")
                Button { send() } label: {
                    Image(systemName: "arrow.up.circle.fill").font(.title).foregroundStyle(Stitch.action)
                        .frame(width: Stitch.Size.touch, height: Stitch.Size.touch)
                        .contentShape(Rectangle())
                }
                    .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || session.isLoading)
                    .accessibilityLabel("Senden")
                    .accessibilityIdentifier("assistant-send")
            }
            if AssistantService.allowsLocation {
                Button {
                    Task {
                        let coordinate = await session.useLocation()
                        await MainActor.run {
                            let tripRegion = store.tripRegionContext.region
                            location = coordinate ?? tripRegion?.center
                            locationText = coordinate != nil ? "Aktueller Standort"
                                : tripRegion == nil ? "Kein Standort ausgewählt"
                                : "Reiseziel verwenden"
                        }
                    }
                } label: { Label(locationText ?? "Standort verwenden", systemImage: "location") }
                    .font(.caption)
                    .foregroundStyle(Stitch.inkSoft)
                    .frame(maxWidth: .infinity, minHeight: Stitch.Size.touch, alignment: .leading)
                    .contentShape(Rectangle())
            }
        }
        .padding(.horizontal, Stitch.Space.page)
        .padding(.top, Stitch.Space.s)
        .padding(.bottom, Stitch.Space.xs)
        .background(.ultraThinMaterial)
    }

    private var preferencesSheet: some View {
        NavigationStack {
            List {
                Section {
                    if session.preferences.isEmpty {
                        Text("Noch keine Vorlieben gemerkt. Der Assistent fragt, bevor er etwas merkt.")
                            .foregroundStyle(Stitch.inkSoft)
                            .listRowBackground(Stitch.card)
                    }
                    ForEach(session.preferences, id: \.self) { preference in
                        HStack {
                            Text(preference).font(Stitch.Face.body).foregroundStyle(Stitch.ink)
                            Spacer()
                            Button("Entfernen") { session.forget(preference) }
                                .buttonStyle(TextActionButton())
                                .accessibilityLabel("Vorliebe „\(preference)“ entfernen")
                        }
                        .listRowBackground(Stitch.card)
                    }
                } footer: {
                    Text("Gemerkte Vorlieben fließen in neue Antworten ein.")
                }
            }
            .scrollContentBackground(.hidden)
            .background(PaperBackground())
            .navigationTitle("Meine Vorlieben")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Schließen") { showPreferences = false } } }
        }
        .presentationDetents([.medium, .large])
    }

    private func send() {
        let text = draft
        draft = ""
        inputFocused = false
        session.send(text, location: location)
    }

    private func prepare(_ place: AssistantPlace) {
        if let existingID = place.existingID, store.places.contains(where: { $0.id == existingID }) { selectedPlaceID = existingID; return }
        var prepared = Place(title: place.title, note: "Vom Assistenten vorgeschlagen", sourceURL: place.sourceURL ?? "", category: "Idee", author: store.me)
        prepared.address = place.address
        preparedPlace = prepared
    }

    private func applyPlan() {
        guard let plan = planToApply else { return }
        let messageID = planMessageID
        planToApply = nil; planMessageID = nil
        guard let messageID else { return }
        Task { @MainActor in
            do {
                if let onApplyPlan { try onApplyPlan(plan, store) }
                else { try await session.applyPlan(plan, messageID: messageID) }
            } catch { session.lastError = error.localizedDescription }
        }
    }
}
