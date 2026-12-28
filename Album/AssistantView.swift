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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.dismiss) private var dismiss
    @Bindable var session: AssistantSession
    @State private var draft = ""
    @State private var showClearConfirmation = false
    @State private var showPreferences = false
    @State private var showDayPlan = false
    @State private var showMissingDates = false
    @State private var selectedDocument: TravelDocument?
    @State private var selectedPlaceID: String?
    @State private var preparedPlace: Place?
    @State private var planToApply: [AssistantDay]?
    @State private var planMessageID: String?
    @State private var location: CLLocationCoordinate2D?
    @State private var locationText: String?
    @State private var locationRequestID: UUID?
    @State private var locating = false
    @State private var applyingPlan = false
    @State private var lastErrorFromAction: String?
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
                    scrollToEnd(proxy)
                }
                .onChange(of: session.isLoading) { _, loading in
                    if loading {
                        lastErrorFromAction = nil
                        scrollToEnd(proxy)
                    }
                }
                .onChange(of: session.lastError) { _, error in
                    if error == nil { lastErrorFromAction = nil }
                    else { scrollToEnd(proxy) }
                }
            }
            .background(PaperBackground())
            .safeAreaInset(edge: .bottom, spacing: 0) { composer }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button("Vorlieben bearbeiten", systemImage: "heart") { showPreferences = true }
                        Button("Unterhaltung löschen", systemImage: "trash", role: .destructive) { showClearConfirmation = true }
                    } label: { Image(systemName: "ellipsis.circle").frame(width: Stitch.Size.touch, height: Stitch.Size.touch).contentShape(Rectangle()) }
                    .accessibilityLabel("Reisehilfe-Einstellungen")
                }
            }
            .blattKopf("Reisehilfe", onClose: { dismiss() })
            .sheet(isPresented: $showDayPlan) { DayPlanPreview().environment(store) }
            .alert("Reisezeitraum fehlt", isPresented: $showMissingDates) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Lege in deiner Reise zuerst Anreise und Abreise fest. Danach kannst du deine Orte auf die Reisetage verteilen.")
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
                Button(session.preferences.isEmpty ? "Unterhaltung löschen" : "Nur Unterhaltung löschen", role: .destructive) {
                    savedIdeaCounts.removeAll()
                    lastErrorFromAction = nil
                    session.clear(keepingPreferences: true)
                }
                    .accessibilityIdentifier("assistant-clear-keep-preferences")
                if !session.preferences.isEmpty {
                    Button("Unterhaltung und Vorlieben löschen", role: .destructive) {
                        savedIdeaCounts.removeAll()
                        lastErrorFromAction = nil
                        session.clear()
                    }
                        .accessibilityIdentifier("assistant-clear-all")
                }
                Button("Abbrechen", role: .cancel) {}
            } message: { Text(clearMessage) }
            .task(id: locationRequestID) {
                guard locationRequestID != nil else { return }
                defer {
                    locating = false
                    locationRequestID = nil
                }
                let coordinate = await session.useLocation()
                guard !Task.isCancelled else { return }
                let tripRegion = store.tripRegionContext.region
                location = coordinate ?? tripRegion?.center
                locationText = coordinate != nil ? "Aktueller Standort"
                    : tripRegion == nil ? "Kein Standort ausgewählt"
                    : "Standort: Reiseziel"
            }
        }
        .environment(store)
    }

    private var welcome: some View {
        VStack(alignment: .leading, spacing: Stitch.Space.s) {
            Text("Womit soll ich helfen?").schrift(.abschnitt).foregroundStyle(Stitch.ink)
            if AssistantService.isLocal {
                Text("Die Reisehilfe nutzt deinen Tagesplan und deine gespeicherten Orte auf diesem iPhone. Sie ruft weder Wetterdaten noch deinen Standort ab.")
                    .schrift(.text)
                    .foregroundStyle(Stitch.inkSoft)
                VStack(spacing: Stitch.Space.xs) {
                    suggestion("Tagesplan", title: "Tagesplan ansehen")
                    suggestion("Essen")
                    suggestion("Regenplan")
                }
            } else {
                Text("Ich kenne deine Reise, gespeicherte Orte und ausgewählte Unterlagen. Änderungen zeige ich zuerst als Vorschlag.")
                    .schrift(.text).foregroundStyle(Stitch.inkSoft)
                VStack(alignment: .leading, spacing: Stitch.Space.xs) {
                    suggestion("Plane morgen")
                    suggestion("Was passt jetzt?")
                    suggestion("Fragen zu Unterlagen")
                }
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

    private func suggestion(_ text: String, title: String? = nil) -> some View {
        Button(title ?? text) { draft = text; send() }
            .buttonStyle(StitchButton(primary: false))
            .disabled(session.isLoading)
            .accessibilityIdentifier("assistant-suggestion-\(text.replacingOccurrences(of: " ", with: "-"))")
    }

    @ViewBuilder private func messageView(_ message: AssistantMessage) -> some View {
        VStack(alignment: message.role == "user" ? .trailing : .leading, spacing: Stitch.Space.xs) {
            Text(message.text)
                .schrift(.text)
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
                Text("Quellen").schrift(.klein.semibold).foregroundStyle(Stitch.inkSoft)
                ForEach(reply.sources) { source in
                    sourceButton(source)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        if !reply.places.isEmpty {
            VStack(alignment: .leading, spacing: Stitch.Space.xs) {
                Text("Orte zum Prüfen").schrift(.klein.semibold).foregroundStyle(Stitch.inkSoft)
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
                }
                .buttonStyle(StitchButton(primary: false))
                .accessibilityIdentifier("assistant-save-all-ideas-\(messageID)")
                if let status = savedIdeaCounts[messageID] {
                    Text(status)
                        .schrift(.klein)
                        .foregroundStyle(status.hasPrefix("Speichern fehlgeschlagen") ? Stitch.action : Stitch.inkSoft)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityIdentifier("assistant-save-ideas-status-\(messageID)")
                }
                Text("Gespeicherte Orte erscheinen im Ideenstapel.")
                    .schrift(.klein)
                    .foregroundStyle(Stitch.inkSoft)
            }
        }
        if !reply.plan.isEmpty {
            VStack(alignment: .leading, spacing: Stitch.Space.xs) {
                Text("Planvorschlag").schrift(.klein.semibold).foregroundStyle(Stitch.inkSoft)
                ForEach(reply.plan) { day in planCard(day) }
                Button("Plan prüfen und übernehmen") {
                    planMessageID = messageID
                    planToApply = reply.plan
                }
                .buttonStyle(StitchButton(primary: false))
                .disabled(applyingPlan)
                if session.canUndo(messageID: messageID) {
                    Button("Rückgängig") {
                        do {
                            try session.undo(messageID: messageID)
                            lastErrorFromAction = nil
                            session.lastError = nil
                        } catch {
                            let message = error.localizedDescription
                            lastErrorFromAction = message
                            session.lastError = message
                        }
                    }.buttonStyle(TextActionButton())
                }
            }
        }
        if !reply.preferences.isEmpty {
            VStack(alignment: .leading, spacing: Stitch.Space.xs) {
                Text("Als persönliche Vorliebe merken?").schrift(.klein.semibold).foregroundStyle(Stitch.inkSoft)
                ForEach(reply.preferences, id: \.self) { preference in
                    let layout = dynamicTypeSize.isAccessibilitySize
                        ? AnyLayout(VStackLayout(alignment: .leading, spacing: Stitch.Space.xxs))
                        : AnyLayout(HStackLayout(spacing: Stitch.Space.s))
                    layout {
                        Text(preference)
                            .schrift(.neben)
                            .foregroundStyle(Stitch.ink)
                            .fixedSize(horizontal: false, vertical: true)
                        if !dynamicTypeSize.isAccessibilitySize { Spacer(minLength: 0) }
                        Button("Merken") { session.remember(preference) }
                            .buttonStyle(TextActionButton())
                            .frame(maxWidth: dynamicTypeSize.isAccessibilitySize ? .infinity : nil, alignment: .leading)
                    }
                    .stitchCard()
                }
            }
        }
    }

    private func sourceButton(_ source: AssistantSource) -> some View {
        let missingDocument = source.documentID != nil && !store.data.documents.contains { $0.id == source.documentID }
        let validURL = source.documentID == nil ? source.url.flatMap(LinkValidation.url) : nil
        let canOpen = (source.documentID != nil && !missingDocument) || validURL != nil
        return Button {
            if let documentID = source.documentID, let document = store.data.documents.first(where: { $0.id == documentID }) { selectedDocument = document }
            else if let url = validURL { UIApplication.shared.open(url) }
        } label: {
            HStack(alignment: .top, spacing: Stitch.Space.s) {
                Image(systemName: source.documentID != nil ? "doc.text" : "arrow.up.right.square").foregroundStyle(Stitch.action)
                VStack(alignment: .leading, spacing: Stitch.Space.xxs) {
                    Text(source.title).schrift(.neben.semibold).foregroundStyle(Stitch.ink)
                    if let quote = source.quote, !quote.isEmpty { Text(quote).schrift(.klein).foregroundStyle(Stitch.inkSoft).lineLimit(3) }
                }
                Spacer(minLength: 0)
            }
            .stitchCard()
        }
        .buttonStyle(.plain)
        .disabled(!canOpen)
        .accessibilityHint(missingDocument ? "Das zugehörige Dokument ist nicht mehr vorhanden." : (canOpen ? "" : "Diese Quelle lässt sich nicht öffnen."))
    }

    private func placeCard(_ place: AssistantPlace) -> some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Stitch.Space.s))
            : AnyLayout(HStackLayout(spacing: Stitch.Space.s))
        return layout {
            HStack(alignment: .top, spacing: Stitch.Space.s) {
                Image(systemName: "mappin.and.ellipse")
                    .foregroundStyle(Stitch.action)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: Stitch.Space.xxs) {
                    Text(place.title).schrift(.ort).foregroundStyle(Stitch.ink)
                    if !place.address.isEmpty { Text(place.address).schrift(.klein).foregroundStyle(Stitch.inkSoft) }
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            if !dynamicTypeSize.isAccessibilitySize { Spacer(minLength: 0) }
            Button("Prüfen") { prepare(place) }
                .buttonStyle(TextActionButton())
                .frame(maxWidth: dynamicTypeSize.isAccessibilitySize ? .infinity : nil, alignment: .leading)
        }
        .stitchCard()
    }

    private func planCard(_ day: AssistantDay) -> some View {
        let names = day.placeIDs.compactMap { id in store.places.first(where: { $0.id == id })?.title }
        let fallbackText = day.note.isEmpty && !day.placeIDs.isEmpty ? "Zugeordnete Orte nicht mehr vorhanden." : day.note
        return VStack(alignment: .leading, spacing: Stitch.Space.xs) {
            Text(day.date.map(store.tripCalendar.dayTitle) ?? day.day.map { "Tag \($0)" } ?? "Reisetag").schrift(.text.semibold).foregroundStyle(Stitch.ink)
            if !names.isEmpty || !fallbackText.isEmpty {
                Text(names.isEmpty ? fallbackText : names.joined(separator: " · ")).schrift(.neben).foregroundStyle(Stitch.ink)
            }
            if !day.note.isEmpty && !names.isEmpty { Text(day.note).schrift(.klein).foregroundStyle(Stitch.inkSoft) }
        }
        .stitchCard()
    }

    private var loading: some View {
        HStack(spacing: Stitch.Space.s) {
            ProgressView().tint(Stitch.action)
            Text("Ich sehe kurz nach …").schrift(.neben).foregroundStyle(Stitch.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
            Spacer()
            Button("Abbrechen") { session.cancel() }.buttonStyle(TextActionButton())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func isNetworkError(_ error: String) -> Bool {
        let lower = error.lowercased()
        return ["verbindung", "erreichbar", "internet", "zeitüberschreitung", "zu lange gedauert", "timeout"].contains { lower.contains($0) }
    }

    private func errorView(_ error: String) -> some View {
        let fromAction = (error == lastErrorFromAction)
        let fromSuggestionSave = error.contains("Ortsvorschläge konnten nicht")
        let networkError = !AssistantService.isLocal && !fromAction && !fromSuggestionSave && isNetworkError(error)
        let canRetry = !fromAction && !fromSuggestionSave && !session.lastUserText.isEmpty && !session.isLoading
        return HStack(alignment: .top, spacing: Stitch.Space.s) {
            Image(systemName: networkError ? "wifi.exclamationmark" : "exclamationmark.circle")
                .foregroundStyle(Stitch.action)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Stitch.Space.xs) {
                Text(error).schrift(.neben).foregroundStyle(Stitch.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if canRetry {
                    Button("Erneut versuchen") { session.retry() }
                        .buttonStyle(TextActionButton())
                }
                Text(AssistantService.isLocal ? "Verlauf bleibt auf diesem iPhone." : "Verlauf bleibt offline verfügbar.")
                    .schrift(.klein)
                    .foregroundStyle(Stitch.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .stitchCard()
    }

    private var composer: some View {
        VStack(spacing: Stitch.Space.xs) {
            if AssistantService.isLocal {
                Button("Tage planen", systemImage: "wand.and.stars", action: openDayPlan)
                    .buttonStyle(StitchButton(primary: false))
                    .accessibilityHint("Zeigt einen Vorschlag für alle Reisetage.")
                    .accessibilityIdentifier("assistant-plan-day")
            }
            let composerLayout = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: Stitch.Space.xs))
                : AnyLayout(HStackLayout(spacing: Stitch.Space.s))
            composerLayout {
                TextField("Nachricht …", text: $draft, axis: .vertical)
                    .schrift(.text)
                    .foregroundStyle(Stitch.ink)
                    .lineLimit(1...5)
                    .textInputAutocapitalization(.sentences)
                    .focused($inputFocused)
                    .submitLabel(.send)
                    .onSubmit(send)
                    .padding(.horizontal, Stitch.Space.s)
                    .padding(.vertical, Stitch.Space.xs)
                    .background(Stitch.card, in: RoundedRectangle(cornerRadius: Stitch.Radius.card, style: .continuous))
                    .overlay { RoundedRectangle(cornerRadius: Stitch.Radius.card, style: .continuous).strokeBorder(Stitch.line) }
                    .accessibilityLabel("Nachricht an die Reisehilfe")
                    .accessibilityIdentifier("assistant-input")
                Button { send() } label: {
                    if dynamicTypeSize.isAccessibilitySize {
                        Label("Senden", systemImage: "arrow.up.circle.fill")
                            .schrift(.text.semibold)
                            .foregroundStyle(Stitch.ink)
                            .frame(maxWidth: .infinity, minHeight: Stitch.Size.touch)
                            .contentShape(Rectangle())
                    } else {
                        Image(systemName: "arrow.up.circle.fill").font(.title).foregroundStyle(Stitch.action)
                            .frame(width: Stitch.Size.touch, height: Stitch.Size.touch)
                            .contentShape(Rectangle())
                    }
                }
                    .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || session.isLoading)
                    .accessibilityLabel("Senden")
                    .accessibilityIdentifier("assistant-send")
            }
            if AssistantService.allowsLocation {
                Button {
                    guard !locating else { return }
                    locating = true
                    locationRequestID = UUID()
                } label: {
                    Label(locating ? "Standort wird bestimmt …" : (locationText ?? "Standort verwenden"), systemImage: "location")
                }
                    .schrift(.klein)
                    .foregroundStyle(Stitch.inkSoft)
                    .frame(maxWidth: .infinity, minHeight: Stitch.Size.touch, alignment: .leading)
                    .contentShape(Rectangle())
                    .disabled(locating)
            }
        }
        .padding(.horizontal, Stitch.Space.page)
        .padding(.top, Stitch.Space.s)
        .padding(.bottom, Stitch.Space.xs)
        .background(Stitch.card)
        .overlay(alignment: .top) { Rectangle().fill(Stitch.line).frame(height: 1) }
    }

    private var preferencesSheet: some View {
        NavigationStack {
            List {
                Section {
                    if session.preferences.isEmpty {
                        Text("Noch keine Vorlieben gemerkt. Die Reisehilfe fragt, bevor sie etwas merkt.")
                            .schrift(.text)
                            .foregroundStyle(Stitch.inkSoft)
                            .listRowBackground(Stitch.card)
                    }
                    ForEach(session.preferences, id: \.self) { preference in
                        HStack {
                            Text(preference).schrift(.text).foregroundStyle(Stitch.ink)
                            Spacer()
                            Button("Entfernen") { session.forget(preference) }
                                .buttonStyle(TextActionButton())
                                .accessibilityLabel("Vorliebe „\(preference)“ entfernen")
                        }
                        .listRowBackground(Stitch.card)
                    }
                } footer: {
                    Text(AssistantService.isLocal
                         ? "Im lokalen Modus nutzt die Reisehilfe nur deinen Tagesplan und deine Orte. Gemerkte Vorlieben werden erst mit Online-Unterstützung berücksichtigt."
                         : "Gemerkte Vorlieben fließen in neue Antworten ein.")
                        .schrift(.klein)
                }
            }
            .scrollContentBackground(.hidden)
            .background(PaperBackground())
            .blattKopf("Meine Vorlieben", onClose: { showPreferences = false })
        }
        .presentationDetents([.medium, .large])
    }

    private func scrollToEnd(_ proxy: ScrollViewProxy) {
        if reduceMotion { proxy.scrollTo("assistant-end", anchor: .bottom) }
        else { withAnimation(.easeOut(duration: 0.2)) { proxy.scrollTo("assistant-end", anchor: .bottom) } }
    }

    private func openDayPlan() {
        inputFocused = false
        if store.tripCalendar.days.isEmpty {
            showMissingDates = true
        } else {
            showDayPlan = true
        }
    }

    private func send() {
        let trimmed = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !session.isLoading else { return }
        draft = ""
        inputFocused = false
        if AssistantService.isLocal {
            let words = trimmed.lowercased().split { !$0.isLetter }.filter { $0 != "bitte" }
            switch words.joined(separator: " ") {
            case "tag planen", "tage planen", "tag planen lassen", "tage planen lassen", "plane meinen tag", "plane den tag",
                 "plane morgen", "tagesplan erstellen", "tagesplan vorschlagen", "tagesplan planen":
                openDayPlan()
                return
            default: break
            }
        }
        session.send(trimmed, location: location)
    }

    private func prepare(_ place: AssistantPlace) {
        if let existingID = place.existingID, store.places.contains(where: { $0.id == existingID }) { selectedPlaceID = existingID; return }
        var prepared = Place(title: place.title, note: "Vom Assistenten vorgeschlagen", sourceURL: place.sourceURL ?? "", category: "Idee", author: store.me)
        prepared.address = place.address
        preparedPlace = prepared
    }

    private func applyPlan() {
        guard !applyingPlan, let plan = planToApply else { return }
        let messageID = planMessageID
        planToApply = nil; planMessageID = nil
        guard let messageID else { return }
        applyingPlan = true
        Task { @MainActor in
            defer { applyingPlan = false }
            do {
                if let onApplyPlan { try onApplyPlan(plan, store) }
                else { try await session.applyPlan(plan, messageID: messageID) }
                lastErrorFromAction = nil
                session.lastError = nil
            } catch {
                let message = error.localizedDescription
                lastErrorFromAction = message
                session.lastError = message
            }
        }
    }
}
