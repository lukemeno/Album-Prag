import SwiftUI
import MapKit

struct CollectionHomeView: View {
    @Environment(AlbumStore.self) private var store
    var add: () -> Void = {}
    @State private var composing = false
    @State private var selected: CollectionEntry?

    var body: some View {
        VStack(spacing: Stitch.Space.s) {
            if store.collectionPosts.isEmpty {
                Spacer()
                Text("Noch nichts gesammelt")
                    .font(Stitch.Face.title(28, relativeTo: .title)).foregroundStyle(Stitch.ink)
                Text("Links und Nachrichten bleiben hier, auch wenn du gerade offline bist.")
                    .font(.body).multilineTextAlignment(.center).foregroundStyle(Stitch.inkSoft)
                    .padding(.horizontal, Stitch.Space.l)
                Button { composing = true } label: { Label("In Sammlung", systemImage: "plus") }
                    .buttonStyle(StitchButton(primary: true))
                Spacer()
            } else {
                List(store.collectionPosts) { post in
                    Button { selected = post } label: { CollectionRow(post: post) }
                        .buttonStyle(.plain)
                        .listRowBackground(Stitch.card)
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .refreshable { await store.refreshCollectionMetadataIfNeeded(limit: 12, force: true) }
            }
        }
        .background(PaperBackground())
        .navigationTitle("Sammlung")
        .toolbar { ToolbarItem(placement: .primaryAction) { Button("Sammeln", systemImage: "plus") { composing = true } } }
        .sheet(isPresented: $composing) { CollectionComposer() }
        .sheet(item: $selected) { CollectionDetailView(post: $0) }
        .overlay(alignment: .bottom) { FailedShareQueueView() }
        .task { await store.refreshCollectionMetadataIfNeeded(limit: 12) }
    }
}

/// Sammlung als Reiter im Ideen-Tab: dieselben Einträge wie `CollectionHomeView`, aber ohne eigene
/// Scrollfläche und Navigationsleiste, weil der Ideen-Tab schon scrollt.
struct CollectionFeed: View {
    @Environment(AlbumStore.self) private var store
    let compose: () -> Void
    @State private var selected: CollectionEntry?

    var body: some View {
        VStack(alignment: .leading, spacing: Stitch.Space.s) {
            if store.collectionPosts.isEmpty {
                VStack(alignment: .leading, spacing: Stitch.Space.m) {
                    ReiseMotiv(destination: store.data.trip.destination?.nilIfEmpty ?? store.tripName, thumbnail: true)
                        .frame(width: 56, height: 60)
                        .clipShape(RoundedRectangle(cornerRadius: Stitch.Radius.small))
                    Text("Noch nichts gesammelt").schrift(.abschnitt)
                        .accessibilityAddTraits(.isHeader)
                    Text("Speichere Links und Nachrichten für deine Reise. Du kannst sie auch offline lesen.")
                        .schrift(.neben).foregroundStyle(ReiseStil.sekundaer)
                        .fixedSize(horizontal: false, vertical: true)
                    Button(action: compose) { Label("In Sammlung", systemImage: "plus") }
                        .buttonStyle(StitchButton(primary: true))
                }
                .stitchCard(.flat, padding: Stitch.Space.page)
            } else {
                LazyVStack(spacing: Stitch.Space.xs) {
                    ForEach(store.collectionPosts) { post in
                        Button { selected = post } label: { CollectionRow(post: post) }
                            .buttonStyle(.plain)
                            .padding(.horizontal, Stitch.Space.s)
                            .background(Stitch.card, in: RoundedRectangle(cornerRadius: Stitch.Radius.card, style: .continuous))
                    }
                }
            }
            FailedShareQueueView()
        }
        .sheet(item: $selected) { CollectionDetailView(post: $0) }
        .task { await store.refreshCollectionMetadataIfNeeded(limit: 12) }
    }
}

private struct CollectionRow: View {
    @Environment(AlbumStore.self) private var store
    let post: CollectionEntry
    var body: some View {
        HStack(alignment: .top, spacing: Stitch.Space.s) {
            CollectionPreviewImage(url: post.thumbnailURL.flatMap(URL.init), fallback: post.url == nil ? "text.quote" : "link")
                .frame(width: 64, height: 64)
                .clipShape(RoundedRectangle(cornerRadius: Stitch.Radius.small, style: .continuous))
            VStack(alignment: .leading, spacing: Stitch.Space.xxs) {
                Text(post.displayTitle ?? post.text ?? "Gesammelter Beitrag")
                    .schrift(.text.semibold).foregroundStyle(Stitch.ink).lineLimit(2)
                if let caption = post.caption, !caption.isEmpty { Text(caption).schrift(.neben).foregroundStyle(Stitch.inkSoft).lineLimit(2) }
                Text("Von \(post.authorName) · \(post.createdAt.formatted(date: .abbreviated, time: .omitted))")
                    .schrift(.klein).foregroundStyle(Stitch.inkSoft)
                let count = store.collectionHeartCount(for: post.id)
                if count > 0 { Label("\(count)", systemImage: "heart.fill").schrift(.klein).foregroundStyle(Stitch.action) }
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, Stitch.Space.xs)
        .accessibilityIdentifier("Collection-Post-\(post.id)")
    }
}

struct CollectionComposer: View {
    @Environment(AlbumStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var url = ""
    @State private var error: String?
    @State private var showDiscard = false

    private var hasChanges: Bool {
        !url.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
        !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section { ReiseKontext() }
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                Section("Link oder Nachricht") {
                    VStack(alignment: .leading, spacing: Stitch.Space.xxs) {
                        Text("Link").schrift(.klein.semibold).foregroundStyle(Stitch.inkSoft)
                        TextField("https://…", text: $url)
                            .schrift(.text)
                            .keyboardType(.URL)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .accessibilityLabel("Link")
                            .accessibilityIdentifier("Collection-URL")
                    }
                    VStack(alignment: .leading, spacing: Stitch.Space.xxs) {
                        Text("Nachricht").schrift(.klein.semibold).foregroundStyle(Stitch.inkSoft)
                        TextField("Eigene Notiz", text: $text, axis: .vertical)
                            .schrift(.text)
                            .lineLimit(3...8)
                            .accessibilityLabel("Nachricht")
                            .accessibilityIdentifier("Collection-Message")
                    }
                }
                .listRowBackground(Stitch.card)
                if let error { Text(error).foregroundStyle(Stitch.action).schrift(.klein) }
            }
            .scrollContentBackground(.hidden).background(PaperBackground())
            .scrollDismissesKeyboard(.interactively)
            .blattKopf("Sammeln", closeLabel: "Abbrechen", onClose: { if hasChanges { showDiscard = true } else { dismiss() } })
            .discardGuard(hasChanges: hasChanges, isPresented: $showDiscard, onDiscard: { dismiss() })
            .festeAktion {
                Button("Speichern") { save() }
                    .buttonStyle(StitchButton(primary: true))
                    .accessibilityIdentifier("Collection-Save")
                    .disabled(!hasChanges)
            }
        }
    }

    private func save() {
        do {
            let post = try store.addCollectionPost(text: text, url: url.isEmpty ? nil : url)
            dismiss()
            if post.url != nil { Task { await store.refreshCollectionMetadata(for: post.id) } }
        } catch { self.error = error.localizedDescription }
    }
}

struct CollectionDetailView: View {
    @Environment(AlbumStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let post: CollectionEntry
    @State private var comment = ""
    @State private var addingPlace: Place?
    @State private var selectedPlace: Place?
    @State private var error: String?
    @State private var confirmDelete = false
    @State private var placeCandidates: [CollectionPlaceSuggestion] = []
    @State private var findingPlaces = false
    @State private var placeSearchTask: Task<Void, Never>?
    @State private var placesSearched = false
    @State private var refreshingPreview = false
    @State private var previewError: String?
    @State private var captionExpanded = false
    private var livePost: CollectionEntry { store.data.collectionEntries.first(where: { $0.id == post.id }) ?? post
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Stitch.Space.m) {
                    Text(livePost.displayTitle ?? (livePost.url == nil ? "Gesammelte Nachricht" : "Gesammelter Beitrag")).schrift(.seitentitel).foregroundStyle(Stitch.ink)
                    if let thumbnail = livePost.thumbnailURL.flatMap(URL.init) {
                        CollectionPreviewImage(url: thumbnail, fallback: "link")
                            .frame(maxWidth: .infinity).frame(height: 190)
                            .clipShape(RoundedRectangle(cornerRadius: Stitch.Radius.card))
                            .accessibilityLabel("Link-Vorschau")
                    }
                    if let caption = livePost.caption, !caption.isEmpty {
                        Text(caption).schrift(.text).foregroundStyle(Stitch.ink).lineLimit(captionExpanded ? nil : 6)
                        if caption.count > 420 {
                            Button(captionExpanded ? "Weniger anzeigen" : "Mehr anzeigen") { captionExpanded.toggle() }
                                .buttonStyle(TextActionButton())
                        }
                    }
                    if livePost.url != nil {
                        VStack(alignment: .leading, spacing: Stitch.Space.xxs) {
                            Button(refreshingPreview ? "Vorschau wird geladen …" : "Vorschau aktualisieren") { refreshPreview() }
                                .buttonStyle(TextActionButton())
                                .disabled(refreshingPreview)
                                .accessibilityIdentifier("Collection-Refresh-Preview")
                            if let previewError {
                                Label(previewError, systemImage: "exclamationmark.circle")
                                    .schrift(.klein)
                                    .foregroundStyle(Stitch.action)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    if let text = livePost.text, !text.isEmpty { Text(text).schrift(.text).foregroundStyle(Stitch.inkSoft) }
                    if let rawURL = livePost.url ?? livePost.canonicalURL, let url = LinkValidation.url(rawURL) {
                        Link(destination: url) { Label("Quelle öffnen", systemImage: "arrow.up.right.square") }
                            .schrift(.text.semibold)
                            .foregroundStyle(Stitch.action)
                            .frame(minWidth: Stitch.Size.touch, minHeight: Stitch.Size.touch, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    heartButton
                    if !store.collectionPlaces(for: livePost.id).isEmpty {
                        VStack(alignment: .leading, spacing: Stitch.Space.xs) {
                            Text("Orte").schrift(.abschnitt).foregroundStyle(Stitch.ink)
                            ForEach(store.collectionPlaces(for: livePost.id)) { place in
                                HStack {
                                    Button(place.title) { selectedPlace = place }
                                        .schrift(.text)
                                        .foregroundStyle(Stitch.ink)
                                        .frame(maxWidth: .infinity, minHeight: Stitch.Size.touch, alignment: .leading)
                                        .contentShape(Rectangle())
                                    Spacer(minLength: Stitch.Space.xs)
                                    Button("Verknüpfung lösen") { unlink(place) }
                                        .buttonStyle(TextActionButton())
                                }
                            }
                        }
                    }
                    placeSuggestionSection
                    VStack(alignment: .leading, spacing: Stitch.Space.xs) {
                        Text("Kommentare").schrift(.abschnitt).foregroundStyle(Stitch.ink)
                        ForEach(store.collectionComments(for: livePost.id)) { item in
                            HStack(alignment: .top) {
                                VStack(alignment: .leading, spacing: 2) { Text(item.authorName).schrift(.klein.semibold); Text(item.text ?? "").schrift(.text) }
                                Spacer()
                                Menu {
                                    Button("Kommentar löschen", role: .destructive) { deleteComment(item) }
                                } label: {
                                    Image(systemName: "ellipsis.circle")
                                        .frame(width: Stitch.Size.touch, height: Stitch.Size.touch)
                                        .contentShape(Rectangle())
                                        .accessibilityLabel("Kommentaroptionen")
                                }
                            }
                            .padding(.vertical, Stitch.Space.xxs)
                        }
                        VStack(alignment: .leading, spacing: Stitch.Space.xxs) {
                            Text("Kommentar").schrift(.klein.semibold).foregroundStyle(Stitch.inkSoft)
                            HStack(alignment: .bottom, spacing: Stitch.Space.xs) {
                                TextField("Schreibe einen Kommentar", text: $comment, axis: .vertical)
                                    .schrift(.text)
                                    .lineLimit(1...4)
                                    .submitLabel(.send)
                                    .onSubmit { if canSendComment { addComment() } }
                                    .accessibilityLabel("Kommentar")
                                    .accessibilityIdentifier("Collection-Comment")
                                Button(action: addComment) {
                                    Image(systemName: "arrow.up.circle.fill")
                                        .font(.title2)
                                        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                                        .frame(width: Stitch.Size.touch, height: Stitch.Size.touch)
                                        .contentShape(Rectangle())
                                }
                                .accessibilityLabel("Senden")
                                .accessibilityIdentifier("Collection-Comment-Send")
                                .disabled(!canSendComment)
                            }
                        }
                    }
                    if let error { Text(error).foregroundStyle(Stitch.action).schrift(.klein) }
                }
                .padding(Stitch.Space.page)
            }
            .background(PaperBackground())
            .blattKopf("Beitrag", closeLabel: "Fertig", onClose: { dismiss() })
            .festeAktion { placeButton }
            .toolbar { ToolbarItem(placement: .primaryAction) { Button("Beitrag löschen", systemImage: "trash", role: .destructive) { confirmDelete = true } } }
            .confirmationDialog("Diesen Beitrag löschen?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Löschen", role: .destructive) { deletePost() }
            }
            .sheet(item: $addingPlace) { draft in
                PlaceEditor(place: draft, autoSourceEnrichment: false) { saved in
                    do { _ = try store.linkCollectionPlace(postID: livePost.id, placeID: saved.id) } catch { self.error = error.localizedDescription }
                }
            }
            .sheet(item: $selectedPlace) { place in PlaceDetail(placeID: place.id) }
            .onDisappear { placeSearchTask?.cancel() }
            .onChange(of: livePost.id) { _, _ in
                placeSearchTask?.cancel(); placeCandidates = []; placesSearched = false
            }
        }
    }

    @ViewBuilder private var placeSuggestionSection: some View {
        VStack(alignment: .leading, spacing: Stitch.Space.xs) {
            // Bei großer Schrift steht der Knopf unter der Überschrift, sonst wären beide nebeneinander zu eng.
            let stacked = dynamicTypeSize.isAccessibilitySize
            let header = stacked
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: Stitch.Space.xxs))
                : AnyLayout(HStackLayout(spacing: Stitch.Space.xs))
            header {
                Text("Orte aus dem Beitrag").schrift(.abschnitt).foregroundStyle(Stitch.ink)
                if !stacked { Spacer(minLength: 0) }
                Button(findingPlaces ? "Suche …" : "Orte erkennen") { findPlaces() }
                    .schrift(.klein.semibold).disabled(findingPlaces)
                    .frame(minHeight: Stitch.Size.touch, alignment: .leading)
            }
            if findingPlaces { ProgressView().controlSize(.small) }
            if placesSearched && placeCandidates.isEmpty {
                Text("Kein Ort erkannt").schrift(.neben).foregroundStyle(Stitch.inkSoft)
            }
            ForEach(placeCandidates) { suggestion in
                Button {
                    let draft = Place(title: suggestion.name, note: "Aus dem Beitrag erkannt: \(suggestion.candidate.query)", sourceURL: livePost.url ?? "", author: store.me, address: suggestion.address, lat: suggestion.coordinate.latitude, lng: suggestion.coordinate.longitude)
                    addingPlace = draft
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(suggestion.name).schrift(.text).foregroundStyle(Stitch.ink)
                        if !suggestion.address.isEmpty { Text(suggestion.address).schrift(.klein).foregroundStyle(Stitch.inkSoft) }
                        Text("Als Ort speichern").schrift(.klein.semibold).foregroundStyle(Stitch.action)
                    }
                    .frame(maxWidth: .infinity, minHeight: Stitch.Size.touch, alignment: .leading)
                    .padding(.vertical, Stitch.Space.xxs)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var heartButton: some View {
        Button { toggleHeart() } label: { Label(store.collectionIsHearted(livePost.id) ? "Herz entfernen" : "Herz geben", systemImage: store.collectionIsHearted(livePost.id) ? "heart.fill" : "heart") }.buttonStyle(StitchButton(primary: false))
            .accessibilityValue("\(store.collectionHeartCount(for: livePost.id)) Herzen")
            .accessibilityIdentifier("Collection-Heart")
    }

    private var placeButton: some View {
        Button { addingPlace = Place(title: "", sourceURL: livePost.url ?? "", author: store.me) } label: { Label("Ort hinzufügen", systemImage: "mappin.and.ellipse") }.buttonStyle(StitchButton(primary: true))
            .accessibilityIdentifier("Collection-Add-Place")
    }

    private func toggleHeart() { do { _ = try store.setCollectionHeart(postID: livePost.id, active: !store.collectionIsHearted(livePost.id)) } catch { self.error = error.localizedDescription } }
    private var canSendComment: Bool { !comment.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    private func addComment() { do { _ = try store.addCollectionComment(postID: livePost.id, text: comment); comment = "" } catch { self.error = error.localizedDescription } }
    private func unlink(_ place: Place) { do { _ = try store.unlinkCollectionPlace(postID: livePost.id, placeID: place.id) } catch { self.error = error.localizedDescription } }
    private func deleteComment(_ item: CollectionEntry) { do { _ = try store.tombstoneCollectionEntry(id: item.id) } catch { self.error = error.localizedDescription } }
    private func deletePost() { do { _ = try store.tombstoneCollectionEntry(id: livePost.id); dismiss() } catch { self.error = error.localizedDescription } }

    private func findPlaces() {
        placeSearchTask?.cancel()
        let id = livePost.id
        let sharedText = [livePost.text] + store.collectionComments(for: id).compactMap(\.text)
        let candidates = CollectionPlaceExtractor.candidates(title: livePost.displayTitle, caption: livePost.caption, comments: sharedText.compactMap { $0 })
        let context = store.tripRegionContext
        findingPlaces = true; placesSearched = true; placeCandidates = []
        #if DEBUG
        guard ProcessInfo.processInfo.environment["ALBUM_TEST_STORE"] == nil else {
            findingPlaces = false
            return
        }
        #endif
        placeSearchTask = Task { @MainActor in
            let resolved = await CollectionPlaceResolver.resolve(candidates, context: context, limit: 6)
            guard !Task.isCancelled, livePost.id == id, store.tripRegionContext == context else { return }
            placeCandidates = resolved; findingPlaces = false
        }
    }

    private func refreshPreview() {
        previewError = nil
        refreshingPreview = true
        Task { @MainActor in
            await store.refreshCollectionMetadata(for: livePost.id, force: true)
            guard !Task.isCancelled else { return }
            refreshingPreview = false
            if store.data.collectionEntries.first(where: { $0.id == livePost.id })?.metadataState == .unavailable {
                previewError = "Die Vorschau konnte nicht aktualisiert werden."
            }
        }
    }
}

private struct CollectionPreviewImage: View {
    let url: URL?
    let fallback: String
    var body: some View {
        Group {
            if let url = SyncedImageAddress.imageURL(url?.absoluteString) {
                RemoteImage(url: url) { phase in
                    if let image = phase.image { image.resizable().scaledToFill() }
                    else { fallbackView }
                }
            } else { fallbackView }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Stitch.paper)
    }
    private var fallbackView: some View {
        Image(systemName: fallback).font(.title2).foregroundStyle(Stitch.inkSoft.opacity(0.7))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Stitch.paper)
    }
}

private struct FailedShareQueueView: View {
    @Environment(AlbumStore.self) private var store
    @State private var item: ShareQueueItem?
    @State private var confirmDiscard = false
    var body: some View {
        Group {
            if let item {
                VStack(alignment: .leading, spacing: Stitch.Space.xxs) {
                    Text("Der Beitrag konnte nicht importiert werden.").schrift(.neben).foregroundStyle(Stitch.ink)
                    HStack(spacing: Stitch.Space.s) {
                        Button("Erneut versuchen") {
                            var retry = item
                            retry.state = .pending; retry.lastErrorCode = nil
                            do { try store.shareInbox.update(retry); self.item = nil; store.drainShareQueue() }
                            catch { store.shareQueueError = error.localizedDescription }
                        }.buttonStyle(TextActionButton())
                        Button("Verwerfen", role: .destructive) { confirmDiscard = true }
                            .buttonStyle(TextActionButton(tint: Stitch.action))
                    }
                }
                .padding(Stitch.Space.s)
                .background(Stitch.card, in: RoundedRectangle(cornerRadius: Stitch.Radius.small, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: Stitch.Radius.small, style: .continuous).strokeBorder(Stitch.line, lineWidth: 1))
                .stitchElevation(.pinned)
                .padding(Stitch.Space.s)
                .confirmationDialog("Fehlgeschlagenen Beitrag verwerfen?", isPresented: $confirmDiscard, titleVisibility: .visible) {
                    Button("Verwerfen", role: .destructive) {
                        do { try store.shareInbox.remove(item); self.item = nil; store.shareQueueRevision += 1 }
                        catch { store.shareQueueError = error.localizedDescription }
                    }
                    Button("Behalten", role: .cancel) {}
                }
            } else if let error = store.shareQueueError {
                Text(error)
                    .schrift(.klein)
                    .foregroundStyle(Stitch.ink)
                    .padding(Stitch.Space.s)
                    .background(Stitch.card, in: RoundedRectangle(cornerRadius: Stitch.Radius.small, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: Stitch.Radius.small, style: .continuous).strokeBorder(Stitch.line, lineWidth: 1))
                    .stitchElevation(.pinned)
                    .padding(Stitch.Space.s)
            }
        }
        .task { reload() }
        .onChange(of: store.shareQueueRevision) { _, _ in reload() }
    }

    private func reload() { item = store.shareInbox.items().first(where: { $0.state == .failed }) }
}
