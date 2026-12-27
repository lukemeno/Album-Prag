import SwiftUI

/// Kleiner Teilen-Knopf für die Leiste eines Reiseplans oder einer fertigen Reise.
struct TripShareButton: View {
    let share: TripShare

    var body: some View {
        ShareLink(item: share.text, subject: Text(share.title)) {
            Label("Plan teilen", systemImage: "square.and.arrow.up")
        }
        .accessibilityHint("Teilt Tage und Orte als Text. Namen, Unterkunft, Flüge und Notizen bleiben bei dir.")
        .accessibilityIdentifier("trip-share")
    }
}

/// Ein geöffneter Orte-Link, der noch auf die Bestätigung wartet.
struct SharedPlacesRequest: Identifiable {
    let id = UUID()
    let places: [SharedPlace]
}

/// Zeigt die Orte aus einem Link. Erst der Knopf unten übernimmt sie als Ideen.
struct SharedPlacesImportView: View {
    let request: SharedPlacesRequest
    let library: TripLibrary
    let onClose: () -> Void
    @State private var result: SharedImportResult?
    @State private var failure: String?

    var body: some View {
        VStack(spacing: 0) {
            PlaceSheetHeader(title: "Orte übernehmen", onClose: onClose)
            ScrollView {
                VStack(alignment: .leading, spacing: Stitch.Space.m) {
                    Text(introduction)
                        .font(Stitch.Face.subheadline).foregroundStyle(Stitch.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                    ForEach(Array(request.places.enumerated()), id: \.offset) { _, item in
                        row(item)
                    }
                }
                .padding(.horizontal, Stitch.Space.page)
                .padding(.bottom, Stitch.Space.m)
            }
        }
        .background(PaperBackground())
        .safeAreaInset(edge: .bottom, spacing: 0) { actions }
        .alert("Das hat nicht geklappt", isPresented: Binding(get: { failure != nil }, set: { if !$0 { failure = nil } })) {
            Button("OK") { failure = nil }
        } message: { Text(failure ?? "") }
    }

    private var introduction: String {
        let count = request.places.count
        let start = count == 1 ? "Dieser Link enthält 1 Ort." : "Dieser Link enthält \(count) Orte."
        return "\(start) Übernimm nur Links von Menschen, die du kennst."
    }

    /// Name der Reise, in der die Orte landen.
    private var targetName: String? {
        if let store = library.activeStore { return store.tripName }
        return library.entries.first { $0.id == library.lastOpenedID && $0.unavailableReason == nil }?.title
    }

    private func row(_ item: SharedPlace) -> some View {
        let place = Place(title: item.name, category: item.category)
        return HStack(spacing: Stitch.Space.s) {
            Image(systemName: place.symbol)
                .font(.body.weight(.semibold)).foregroundStyle(Stitch.Stamp.ink)
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .frame(width: Stitch.Size.touch, height: Stitch.Size.touch)
                .background(place.mat, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.name).font(Stitch.Face.place(20, relativeTo: .title3)).foregroundStyle(Stitch.ink)
                Text(item.latitude == nil ? "\(item.category), ohne Standort" : item.category)
                    .font(Stitch.Face.footnote).foregroundStyle(Stitch.inkSoft)
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .stitchCard()
        .accessibilityElement(children: .combine)
    }

    private var actions: some View {
        VStack(spacing: Stitch.Space.xs) {
            if let result {
                Text(result.summary)
                    .font(Stitch.Face.subheadline.weight(.semibold)).foregroundStyle(Stitch.ink)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("shared-places-result")
                Button("Fertig", action: onClose)
                    .buttonStyle(StitchButton(primary: true))
                    .accessibilityIdentifier("shared-places-done")
            } else {
                if let targetName {
                    Text("Kommt in die Reise „\(targetName)“")
                        .font(Stitch.Face.footnote).foregroundStyle(Stitch.inkSoft)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    Text("Dafür legen wir eine neue Reise an.")
                        .font(Stitch.Face.footnote).foregroundStyle(Stitch.inkSoft)
                }
                Button("Als Ideen übernehmen", action: adopt)
                    .buttonStyle(StitchButton(primary: true))
                    .accessibilityIdentifier("shared-places-adopt")
                Button("Abbrechen", action: onClose)
                    .buttonStyle(TextActionButton())
                    .accessibilityIdentifier("shared-places-cancel")
            }
        }
        .padding(.horizontal, Stitch.Space.page)
        .padding(.top, Stitch.Space.s)
        .padding(.bottom, Stitch.Space.xs)
        .frame(maxWidth: .infinity)
        .background(Stitch.paper.ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .top) { Rectangle().fill(Stitch.line).frame(height: 1).accessibilityHidden(true) }
    }

    private func adopt() {
        guard let adopted = library.adoptSharedPlaces(request.places) else {
            failure = library.takeError() ?? "Die Orte konnten nicht gespeichert werden. Bitte versuche es noch einmal."
            return
        }
        result = adopted
        AccessibilityNotification.Announcement(adopted.summary).post()
    }
}
