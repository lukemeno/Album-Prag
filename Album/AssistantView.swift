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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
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

    private var transitionAnimation: Animation? { reduceMotion ? nil : Stitch.Motion.panel }
    private var canSend: Bool { session.canSend && !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    /// The action closure is supplied by the root once the revision checked action layer is available.
    var onApplyPlan: (([AssistantDay], AlbumStore) throws -> Void)? = nil

    init(session: AssistantSession, onApplyPlan: (([AssistantDay], AlbumStore) throws -> Void)? = nil) {
        self.session = session
        self.onApplyPlan = onApplyPlan
    }

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: Stitch.Space.l) {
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
                    .padding(.top, Stitch.Space.m)
                    .foregroundStyle(GuideStyle.ink)
                }
                .scrollDismissesKeyboard(.interactively)
                .onChange(of: session.messages.count) { _, _ in
                    guard let message = session.messages.last else { return }
                    withAnimation(reduceMotion ? nil : .easeOut(duration: 0.24)) {
                        if message.role == "assistant" {
                            proxy.scrollTo(message.id, anchor: .top)
                        } else {
                            proxy.scrollTo("assistant-end", anchor: .bottom)
                        }
                    }
                }
                .onChange(of: session.lastError) { _, error in
                    if error != nil { proxy.scrollTo("assistant-end", anchor: .bottom) }
                }
            }
            .background(GuideBackdrop())
            .safeAreaInset(edge: .bottom, spacing: 0) { composer }
            .navigationTitle("Reise-Assistent")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Schließen", systemImage: "xmark") { dismiss() } }
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button("Vorlieben bearbeiten", systemImage: "heart") { showPreferences = true }
                        Button("Unterhaltung löschen", systemImage: "trash", role: .destructive) { showClearConfirmation = true }
                    } label: { Image(systemName: "ellipsis.circle") }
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
                Button("Löschen", role: .destructive) { session.clear() }
                Button("Abbrechen", role: .cancel) {}
            } message: { Text("Deine lokale Unterhaltung und deine persönlichen Vorlieben werden gelöscht.") }
        }
        .environment(store)
    }

    private var welcome: some View {
        VStack(alignment: .leading, spacing: 16) {
            GuideHero(title: store.tripName, caption: "Womit soll ich helfen?", places: [], map: nil)
                .padding(.horizontal, -Stitch.Space.page)
            Text("Ich kenne deine gespeicherten Orte und ausgewählte Unterlagen. Du entscheidest, ob du einen Tagesplan übernimmst.")
                .foregroundStyle(GuideStyle.muted)
                .fixedSize(horizontal: false, vertical: true)
            VStack(spacing: 0) {
                suggestion("Plane morgen", symbol: "calendar")
                rule.padding(.leading, 40)
                suggestion("Was passt jetzt?", symbol: "location")
                rule.padding(.leading, 40)
                suggestion("Fragen zu Unterlagen", symbol: "doc.text")
            }
            .padding(.horizontal, 16)
            .background(GuideStyle.surface, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .padding(.top, 8)
        }
    }

    private var rule: some View {
        Rectangle().fill(GuideStyle.rule).frame(height: 1).accessibilityHidden(true)
    }

    private func suggestion(_ text: String, symbol: String) -> some View {
        Button {
            draft = text
            send()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: symbol).frame(width: 28).foregroundStyle(GuideStyle.accent)
                Text(text).font(.system(.headline))
                Spacer(minLength: 0)
                Image(systemName: "arrow.up.right").font(.subheadline.weight(.semibold)).foregroundStyle(GuideStyle.muted)
            }
            .multilineTextAlignment(.leading)
            .padding(.vertical, 16)
            .frame(minHeight: 64)
            .contentShape(Rectangle())
        }
        .buttonStyle(JournalPress())
        .accessibilityLabel(text)
        .accessibilityIdentifier("assistant-suggestion-\(text.replacingOccurrences(of: " ", with: "-"))")
    }

    @ViewBuilder private func messageView(_ message: AssistantMessage) -> some View {
        if message.role == "user" {
            Text(message.text)
                .textSelection(.enabled)
                .foregroundStyle(.white)
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(GuideStyle.night, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .padding(.leading, typeSize.isAccessibilitySize ? 0 : 32)
                .frame(maxWidth: .infinity, alignment: .trailing)
        } else {
            VStack(alignment: .leading, spacing: 24) {
                Text(message.text)
                    .lineSpacing(3)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
                if let reply = message.reply, message.role == "assistant" {
                    if !reply.plan.isEmpty { planSection(reply.plan, messageID: message.id) }
                    if !reply.places.isEmpty { placeSection(reply.places, messageID: message.id) }
                    if !reply.preferences.isEmpty { preferenceSection(reply.preferences) }
                    if !reply.sources.isEmpty {
                        VStack(alignment: .leading, spacing: 12) {
                            sectionLabel("Quellen")
                            ForEach(reply.sources) { source in sourceButton(source) }
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func sectionLabel(_ title: String) -> some View {
        Text(title)
            .font(.system(.subheadline, weight: .bold))
            .foregroundStyle(GuideStyle.accent)
            .accessibilityAddTraits(.isHeader)
    }

    private func planSection(_ days: [AssistantDay], messageID: String) -> some View {
        let applied = session.canUndo(messageID: messageID)
        return VStack(alignment: .leading, spacing: 16) {
            sectionLabel("Planvorschlag")
            ForEach(days.indices, id: \.self) { index in
                if index > 0 { rule }
                dayRoute(days[index])
            }
            if applied {
                adaptiveRow {
                    Label("Plan übernommen", systemImage: "checkmark.circle.fill")
                        .font(.subheadline.weight(.semibold))
                    Button("Rückgängig") {
                        do { try session.undo(messageID: messageID) }
                        catch { session.lastError = error.localizedDescription }
                    }
                    .buttonStyle(TextActionButton(tint: GuideStyle.accent))
                }
            } else {
                Button("Plan prüfen und übernehmen") {
                    planMessageID = messageID
                    planToApply = days
                }
                .buttonStyle(StitchButton(primary: true))
            }
        }
        .animation(transitionAnimation, value: applied)
    }

    private func dayRoute(_ day: AssistantDay) -> some View {
        let title = day.date.map(store.tripCalendar.dayTitle) ?? day.day.map { "Alter Reisetag \($0)" } ?? "Reisetag"
        let places = store.places
        return VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(.title2, weight: .bold))
                .tracking(-0.5)
                .accessibilityAddTraits(.isHeader)
            if !day.note.isEmpty {
                Text(day.note).font(.subheadline).foregroundStyle(GuideStyle.muted)
            }
            VStack(spacing: 0) {
                ForEach(day.placeIDs.indices, id: \.self) { index in
                    let place = places.first { $0.id == day.placeIDs[index] }
                    routeStop(place, number: index + 1, last: index + 1 == day.placeIDs.count)
                }
            }
        }
    }

    private func routeStop(_ place: Place?, number: Int, last: Bool) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(number)")
                .font(.system(.subheadline, weight: .bold).monospacedDigit())
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .minimumScaleFactor(0.6)
                .lineLimit(1)
                .foregroundStyle(number == 1 ? GuideStyle.night : GuideStyle.ink)
                .frame(width: 32, height: 32)
                .background(number == 1 ? GuideStyle.sun : GuideStyle.tint, in: Circle())
                .padding(.top, 8)
            placeDescription(place?.title ?? "Ort nicht mehr verfügbar", detail: place?.address.nilIfEmpty ?? place?.category ?? "")
            if !typeSize.isAccessibilitySize { photo(place) }
        }
        .padding(.vertical, 8)
        .background(alignment: .topLeading) {
            if !last {
                Rectangle().fill(GuideStyle.accent.opacity(0.28))
                    .frame(width: 2)
                    .padding(.leading, 15)
                    .offset(y: 32)
            }
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private func photo(_ place: Place?) -> some View {
        if let asset = place?.displayImage {
            AssistantThumbnail(asset: asset, root: store.root)
        }
    }

    private func placeDescription(_ title: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.system(.headline, weight: .bold))
            if !detail.isEmpty { Text(detail).font(.footnote).foregroundStyle(GuideStyle.muted) }
        }
        .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func placeSection(_ places: [AssistantPlace], messageID: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionLabel("Orte zum Prüfen")
            VStack(spacing: 0) {
                ForEach(places.indices, id: \.self) { index in
                    if index > 0 { rule }
                    placeRow(places[index])
                }
            }
            Button {
                saveIdeas(places, messageID: messageID)
            } label: {
                Label("Alle als Ideen speichern", systemImage: "tray.and.arrow.down")
            }
            .buttonStyle(StitchButton(primary: true))
            .accessibilityIdentifier("assistant-save-all-ideas-\(messageID)")
            if let status = savedIdeaCounts[messageID] {
                Text(status)
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(status.hasPrefix("Speichern fehlgeschlagen") ? Stitch.warning : GuideStyle.accent)
                    .accessibilityIdentifier("assistant-save-ideas-status-\(messageID)")
            } else {
                Text("Gespeicherte Orte erscheinen im Ideenstapel.")
                    .font(.footnote)
                    .foregroundStyle(GuideStyle.muted)
            }
        }
        .animation(transitionAnimation, value: savedIdeaCounts[messageID])
    }

    private func placeRow(_ suggestion: AssistantPlace) -> some View {
        let place = suggestion.existingID.flatMap { id in store.places.first { $0.id == id } }
        return Button {
            prepare(suggestion)
        } label: {
            adaptiveRow {
                HStack(spacing: 12) {
                    if !typeSize.isAccessibilitySize { photo(place) }
                    placeDescription(suggestion.title, detail: suggestion.address)
                }
                Text("Prüfen")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(GuideStyle.accent)
                    .fixedSize(horizontal: true, vertical: false)
            }
            .padding(.vertical, 12)
            .multilineTextAlignment(.leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(JournalPress())
    }

    private func saveIdeas(_ places: [AssistantPlace], messageID: String) {
        let result = store.saveAssistantIdeas(places)
        if result.added + result.restored == 0 && result.existing == 0 {
            savedIdeaCounts[messageID] = "Speichern fehlgeschlagen. Bitte erneut versuchen."
        } else {
            var parts: [String] = []
            if result.added > 0 { parts.append("\(result.added) hinzugefügt") }
            if result.restored > 0 { parts.append("\(result.restored) wieder geöffnet") }
            if result.existing > 0 { parts.append("\(result.existing) schon vorhanden") }
            savedIdeaCounts[messageID] = parts.joined(separator: " · ")
        }
    }

    private func adaptiveRow<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(spacing: 12))
        return layout { content() }.frame(maxWidth: .infinity, alignment: .leading)
    }

    private func preferenceSection(_ preferences: [String]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionLabel("Als persönliche Vorliebe merken?")
            ForEach(preferences, id: \.self) { preference in
                adaptiveRow {
                    Text(preference).font(.subheadline).frame(maxWidth: .infinity, alignment: .leading)
                    if session.preferences.contains(preference) {
                        Label("Gemerkt", systemImage: "checkmark")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(GuideStyle.accent)
                    } else {
                        Button("Merken") { session.remember(preference) }
                            .buttonStyle(TextActionButton(tint: GuideStyle.accent))
                    }
                }
            }
        }
        .animation(transitionAnimation, value: session.preferences)
    }

    private func sourceButton(_ source: AssistantSource) -> some View {
        Button {
            if let documentID = source.documentID, let document = store.data.documents.first(where: { $0.id == documentID }) { selectedDocument = document }
            else if let url = source.url.flatMap(LinkValidation.url) { UIApplication.shared.open(url) }
        } label: {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: source.documentID != nil ? "doc.text" : "arrow.up.right.square")
                    .foregroundStyle(GuideStyle.accent)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(source.title).font(.subheadline.weight(.semibold))
                    if let quote = source.quote, !quote.isEmpty {
                        Text(quote).font(.footnote).foregroundStyle(GuideStyle.muted).lineLimit(3)
                    }
                }
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(JournalPress())
        .disabled(source.documentID != nil && !store.data.documents.contains { $0.id == source.documentID })
    }

    private var loading: some View {
        adaptiveRow {
            HStack(spacing: 12) {
                ProgressView().tint(GuideStyle.accent)
                Text("Ich sehe kurz nach …").font(.subheadline).foregroundStyle(GuideStyle.muted)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Button("Abbrechen") { session.cancel() }.buttonStyle(TextActionButton(tint: GuideStyle.accent))
        }
    }

    private func errorView(_ error: String) -> some View {
        HStack(alignment: .top, spacing: Stitch.Space.s) {
            Image(systemName: "wifi.exclamationmark").foregroundStyle(Stitch.warning)
            VStack(alignment: .leading, spacing: Stitch.Space.xs) {
                Text(error).font(.subheadline)
                Text("Verlauf bleibt offline verfügbar.").font(.footnote).foregroundStyle(GuideStyle.muted)
                Button("Erneut versuchen") { session.retry() }.buttonStyle(TextActionButton(tint: GuideStyle.accent))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var composer: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .bottom, spacing: 8) {
                TextField("Nachricht …", text: $draft, axis: .vertical)
                    .lineLimit(1...5)
                    .textInputAutocapitalization(.sentences)
                    .focused($inputFocused)
                    .submitLabel(.send)
                    .onSubmit(send)
                    .foregroundStyle(GuideStyle.ink)
                    .tint(GuideStyle.accent)
                    .padding(.leading, 16)
                    .padding(.vertical, 12)
                    .accessibilityIdentifier("assistant-input")
                Button { send() } label: {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(canSend ? .white : GuideStyle.muted)
                        .frame(width: 36, height: 36)
                        .background(canSend ? GuideStyle.night : GuideStyle.tint, in: Circle())
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(JournalPress())
                .disabled(!canSend)
                .animation(transitionAnimation, value: canSend)
                .accessibilityLabel("Senden")
                .accessibilityIdentifier("assistant-send")
            }
            .padding(.trailing, 4)
            .padding(.vertical, 4)
            .background(GuideStyle.surface, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .strokeBorder(inputFocused ? GuideStyle.accent : GuideStyle.ink.opacity(0.12))
            }
            .animation(transitionAnimation, value: inputFocused)
            Button {
                Task {
                    let coordinate = await session.useLocation()
                    let tripRegion = store.tripRegionContext.region
                    location = coordinate ?? tripRegion?.center
                    locationText = coordinate != nil ? "Aktueller Standort"
                        : tripRegion == nil ? "Kein Standort ausgewählt"
                        : "Reiseziel verwenden"
                }
            } label: {
                Label(locationText ?? "Standort verwenden", systemImage: location == nil ? "location" : "location.fill")
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(location == nil ? GuideStyle.muted : GuideStyle.accent)
                    .padding(.horizontal, 8)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(JournalPress())
            .animation(transitionAnimation, value: locationText)
        }
        .padding(.horizontal, Stitch.Space.page)
        .padding(.top, Stitch.Space.s)
        .background(GuideStyle.canvas)
    }

    private var preferencesSheet: some View {
        NavigationStack {
            List {
                if session.preferences.isEmpty { Text("Noch keine Vorlieben gemerkt.").foregroundStyle(Stitch.inkSoft) }
                ForEach(session.preferences, id: \.self) { preference in
                    HStack {
                        Text(preference)
                        Spacer()
                        Button("Löschen") { session.forget(preference) }.foregroundStyle(Stitch.warning)
                    }
                }
            }
            .navigationTitle("Meine Vorlieben")
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Schließen") { showPreferences = false } } }
        }
        .presentationDetents([.medium, .large])
    }

    private func send() {
        guard canSend else { return }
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

/// Der Verlauf zeigt nur vorhandene Fotos und löst keine Bildsuche aus.
private struct AssistantThumbnail: View {
    let asset: PlaceImageAsset
    let root: URL
    @State private var thumbnail: UIImage?

    var body: some View {
        ZStack {
            if let thumbnail {
                Image(uiImage: thumbnail)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 56, height: 48)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
        }
        .accessibilityHidden(true)
        .task(id: asset) {
            thumbnail = nil
            let image: UIImage?
            switch asset {
            case .bundled(let name):
                image = UIImage(named: name)
            case .uploaded(let file) where file.generatedSource == nil && file.hasSafeID:
                let url = PlaceImageStorage.localURL(for: file, root: root)
                image = UIImage(contentsOfFile: url.path)
            default:
                return
            }
            let preview = await image?.byPreparingThumbnail(ofSize: CGSize(width: 240, height: 240))
            if !Task.isCancelled { thumbnail = preview }
        }
    }
}
