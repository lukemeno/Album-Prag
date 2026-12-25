import SwiftUI

/// Prüfliste für einen Beitrag: alle erkannten Orte mit Häkchen, unten eine Aktion.
struct PlaceImportView: View {
    @Environment(AlbumStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let postID: String

    @State private var rows: [PlaceImportRow] = []
    @State private var missing: [String] = []
    @State private var chosen = Set<String>()
    @State private var searching = true
    @State private var withoutDestination = false
    @State private var saved: Int?
    @State private var saveFailed = false

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: Stitch.Space.s) {
                    if let saved {
                        summary(saved)
                    } else {
                        list
                    }
                }
                .padding(Stitch.Space.page)
            }
            .background(PaperBackground())
            .navigationTitle("Orte prüfen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if saved == nil {
                    ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) { actions }
            .alert("Speichern fehlgeschlagen", isPresented: $saveFailed) {
                Button("OK") {}
            } message: { Text("Bitte versuche es noch einmal.") }
            .task { await load() }
        }
    }

    @ViewBuilder private var list: some View {
        if !rows.isEmpty {
            Text("Wähle aus, was in die Ideen soll.")
                .font(Stitch.Face.subheadline).foregroundStyle(ReiseStil.sekundaer)
                .fixedSize(horizontal: false, vertical: true)
        }
        ForEach(rows) { row in
            PlaceImportRowView(row: row, selected: chosen.contains(row.id)) {
                if chosen.remove(row.id) == nil { chosen.insert(row.id) }
            }
        }
        if searching {
            ProgressView("Orte werden gesucht …")
                .frame(maxWidth: .infinity, minHeight: Stitch.Size.touch)
        } else if rows.isEmpty {
            Text(withoutDestination
                 ? "Lege zuerst das Reiseziel fest. Dann können wir die Orte suchen."
                 : "Hier haben wir keinen Ort erkannt. Du kannst ihn im Beitrag selbst hinzufügen.")
                .font(Stitch.Face.body).foregroundStyle(Stitch.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("place-import-empty")
        }
        if !missing.isEmpty {
            Text("Nicht gefunden: \(missing.joined(separator: ", "))")
                .font(Stitch.Face.footnote).foregroundStyle(ReiseStil.sekundaer)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func summary(_ count: Int) -> some View {
        let title: String = switch count {
        case 0: "Diese Orte waren schon da."
        case 1: "1 Ort ist jetzt in den Ideen."
        default: "\(count) Orte sind jetzt in den Ideen."
        }
        return VStack(alignment: .leading, spacing: Stitch.Space.xs) {
            Text(title)
                .font(Stitch.Face.section).foregroundStyle(Stitch.ink)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("place-import-summary")
            if count > 0 {
                Text("Beim Wischen entscheidet sich, was mitkommt.")
                    .font(Stitch.Face.subheadline).foregroundStyle(ReiseStil.sekundaer)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .stitchCard()
    }

    private var actions: some View {
        VStack(spacing: Stitch.Space.xs) {
            if saved != nil {
                Button("Fertig") { dismiss() }
                    .buttonStyle(StitchButton(primary: true))
                    .accessibilityIdentifier("place-import-done")
            } else {
                Text("\(chosen.count) ausgewählt")
                    .font(Stitch.Face.footnote).foregroundStyle(ReiseStil.sekundaer)
                Button("Ausgewählte übernehmen") { save() }
                    .buttonStyle(StitchButton(primary: true))
                    .disabled(chosen.isEmpty)
                    .accessibilityIdentifier("place-import-save")
            }
        }
        .padding(.horizontal, Stitch.Space.page)
        .padding(.top, Stitch.Space.s)
        .padding(.bottom, Stitch.Space.xs)
        .frame(maxWidth: .infinity)
        .background(ReiseStil.papier.ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .top) { Rectangle().fill(Stitch.line).frame(height: 1).accessibilityHidden(true) }
    }

    private func load() async {
        guard searching else { return }
        // Ohne Begleittext zuerst die Vorschau holen; läuft sie schon, kurz darauf warten.
        if let post = store.data.collectionEntries.first(where: { $0.id == postID }), post.url != nil, post.caption?.isEmpty ?? true {
            await store.refreshCollectionMetadata(for: postID)
            var waited = 0
            while store.collectionMetadataRefreshIDs.contains(postID), waited < 75, !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(200))
                waited += 1
            }
        }
        guard !Task.isCancelled else { return }
        let scan = store.scanPlaces(inPost: postID)
        withoutDestination = scan.context.source == .none
        rows = scan.rows
        chosen = Set(scan.rows.filter(\.preselected).map(\.id))
        let result = await store.resolvePlaces(scan, postID: postID)
        guard !Task.isCancelled else { return }
        chosen.formUnion(result.rows.dropFirst(scan.rows.count).filter(\.preselected).map(\.id))
        rows = result.rows
        missing = result.missing
        searching = false
    }

    private func save() {
        let places = rows.filter { chosen.contains($0.id) }.map(\.place)
        if let count = store.importPlaces(places, from: postID) {
            saved = count
        } else {
            saveFailed = true
        }
    }
}

private struct PlaceImportRowView: View {
    let row: PlaceImportRow
    let selected: Bool
    let toggle: () -> Void

    var body: some View {
        Button(action: toggle) {
            HStack(alignment: .top, spacing: Stitch.Space.s) {
                Image(systemName: row.status == .existing ? "checkmark.circle" : selected ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .foregroundStyle(row.status == .existing ? ReiseStil.sekundaer : Stitch.ink)
                    .frame(width: Stitch.Size.touch, height: Stitch.Size.touch)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: Stitch.Space.xxs) {
                    Text(row.place.title).font(Stitch.Face.headline).foregroundStyle(Stitch.ink)
                    if !row.detail.isEmpty {
                        Text(row.detail).font(Stitch.Face.footnote).foregroundStyle(ReiseStil.sekundaer)
                    }
                    Text("Im Beitrag: \(row.evidence)")
                        .font(Stitch.Face.footnote).foregroundStyle(ReiseStil.sekundaer)
                        .lineLimit(2)
                    if let hint {
                        Text(hint).font(Stitch.Face.footnote.weight(.semibold)).foregroundStyle(Stitch.action)
                    }
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .stitchCard(.flat, padding: Stitch.Space.s)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(row.status == .existing)
        .accessibilityValue(row.status == .existing ? "" : selected ? "Ausgewählt" : "Nicht ausgewählt")
        .accessibilityIdentifier("place-import-row-\(row.place.title)")
    }

    private var hint: String? {
        switch row.status {
        case .existing: "Schon in den Ideen"
        case .removed: "Früher entfernt"
        case .new: nil
        }
    }
}
