import SwiftUI
import CoreLocation
import PhotosUI

/// Ordnet besuchte Orte und eigene Fotos den Reisetagen zu. „Besucht“ wird hier abgeleitet, nicht
/// gespeichert: abgehakt, ein Foto direkt am Ort oder ein Foto am geplanten Tag in dessen Nähe.
struct AlbumRecap {
    struct Day: Identifiable {
        let day: TripDay?
        let places: [Place]
        let photos: [TripMemoryPhoto]
        var id: String { day?.rawValue ?? "ohne-reisetag" }
    }

    static let nearbyMeters: CLLocationDistance = 300

    static func isNearby(_ photo: TripMemoryPhoto, place: Place) -> Bool {
        guard let a = place.coordinate, let b = photo.coordinate else { return false }
        return CLLocation(latitude: a.latitude, longitude: a.longitude)
            .distance(from: CLLocation(latitude: b.latitude, longitude: b.longitude)) <= nearbyMeters
    }

    let days: [Day]
    /// Fotos, deren Tag außerhalb der Reisedaten liegt.
    let otherPhotos: [TripMemoryPhoto]

    init(places: [Place], photos: [TripMemoryPhoto], calendar: TripCalendar) {
        let photos = photos.filter { !$0.deleted }.sorted {
            ($0.takenAt ?? $0.createdAt, $0.id) < ($1.takenAt ?? $1.createdAt, $1.id)
        }
        let photoDay = Dictionary(uniqueKeysWithValues: photos.map { ($0.id, calendar.day(from: $0.takenAt ?? $0.createdAt)) })
        let tripHasDates = !calendar.days.isEmpty

        func isVisited(_ place: Place) -> Bool {
            if place.visited { return true }
            return photos.contains { photo in
                if photo.placeID == place.id { return true }
                guard let day = place.plannedDate, photoDay[photo.id] == day else { return false }
                return Self.isNearby(photo, place: place)
            }
        }

        let visited = places.filter { !$0.deleted && isVisited($0) }
        var placesByDay = Dictionary(grouping: visited, by: \.plannedDate)
        var photosByDay: [TripDay: [TripMemoryPhoto]] = [:]
        var other: [TripMemoryPhoto] = []
        // Ein Foto, das jemand einem Ort zugeordnet hat, steht bei diesem Ort, egal wann es entstanden ist.
        let visitedDay = Dictionary(visited.map { ($0.id, $0.plannedDate) }, uniquingKeysWith: { first, _ in first })
        var undatedPhotos: [TripMemoryPhoto] = []
        for photo in photos {
            if let placeID = photo.placeID, let placeDay = visitedDay[placeID] {
                if let placeDay { photosByDay[placeDay, default: []].append(photo) } else { undatedPhotos.append(photo) }
                continue
            }
            guard let day = photoDay[photo.id] else { continue }
            if !tripHasDates || calendar.contains(day) { photosByDay[day, default: []].append(photo) } else { other.append(photo) }
        }
        let undated = placesByDay.removeValue(forKey: nil) ?? []
        let dated = Set(placesByDay.keys.compactMap { $0 }).union(photosByDay.keys).sorted()
        var days = dated.map { day in
            Day(day: day, places: (placesByDay[day] ?? []).sorted { ($0.dayOrder ?? .max, $0.title, $0.id) < ($1.dayOrder ?? .max, $1.title, $1.id) },
                photos: photosByDay[day] ?? [])
        }
        if !undated.isEmpty { days.append(Day(day: nil, places: undated.sorted { ($0.title, $0.id) < ($1.title, $1.id) }, photos: undatedPhotos)) }
        self.days = days
        otherPhotos = other
    }
}

/// Das Album: pro Tag die Fotos offen, darunter Ort und eigener Satz (siehe `AlbumRecap`).
struct TripMemoriesView: View {
    @Environment(AlbumStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(TageslichtIslandState.self) private var island: TageslichtIslandState?
    @Environment(\.tripClock) private var clock
    @State private var story: TripRecapSnapshot?
    @State private var returnToMap = false
    @State private var selectedPlace: Place?
    @State private var viewing: PhotoViewing?
    @State private var photoPlace: Place?
    @State private var pickingPhoto = false
    @State private var pickedPhoto: PhotosPickerItem?
    @State private var photoFailed = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var embedded = false
    /// Im Tab: Der Kopf scrollt mit und führt hierüber zu „Deine Reisen“.
    var onBack: (() -> Void)? = nil
    var onPhotos: (() -> Void)? = nil
    var openMap: () -> Void

    private var calendar: TripCalendar { clock?.calendar ?? store.tripCalendar }

    @ViewBuilder var body: some View {
        let recap = AlbumRecap(places: store.franked, photos: store.data.tripMemories, calendar: calendar)
        let isEmpty = recap.days.isEmpty && recap.otherPhotos.isEmpty
        let hasRecapData = !isEmpty
        let showDone = !embedded && dynamicTypeSize.isAccessibilitySize
        let page = Group {
            if isEmpty {
                emptyState(showDone: showDone)
            } else if embedded {
                album(recap).tabAktion { actions(recap, showStory: hasRecapData, showDone: showDone) }
            } else {
                album(recap).festeAktion { actions(recap, showStory: hasRecapData, showDone: showDone) }
            }
        }
        .scrollIndicators(.hidden)
        .background(ReiseStil.papier.ignoresSafeArea())
        .sheet(item: $selectedPlace) { PlaceDetail(placeID: $0.id) }
        .photoViewer($viewing, root: store.root)
        .photosPicker(isPresented: $pickingPhoto, selection: $pickedPhoto, matching: .images)
        .task(id: pickedPhoto) { await addPickedPhoto() }
        .alert("Foto konnte nicht gespeichert werden", isPresented: $photoFailed) {
            Button("Schließen", role: .cancel) {}
        } message: {
            Text("Wähle das Foto bitte noch einmal aus.")
        }
        .fullScreenCover(item: $story, onDismiss: {
            island?.storyPresented = false
            if returnToMap { returnToMap = false; openMap() }
        }) { snapshot in
            TripRecapStory(snapshot: snapshot, root: store.root) { returnToMap = true }
        }
        // Im Tab ohne eigene Navigation, sonst geht der Abstand zur Leiste verloren und der Knopf sitzt tiefer als nebenan.
        if embedded {
            page
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("Reiseerinnerungen")
        } else {
            NavigationStack {
                page.blattKopf(dynamicTypeSize.isAccessibilitySize ? "" : "Album", closeLabel: "Fertig",
                               showsClose: !dynamicTypeSize.isAccessibilitySize, onClose: { dismiss() })
            }
            .presentationDragIndicator(.visible)
            .accessibilityIdentifier("Reiseerinnerungen")
        }
    }

    @ViewBuilder private var header: some View {
        if let onBack {
            TabHeader(title: "Album", subtitle: ReiseStil.zeitraum(store.data.trip) ?? "Reisedaten noch offen", onBack: onBack) {
                EmptyView()
            }
        }
    }

    private func album(_ recap: AlbumRecap) -> some View {
        ScrollView {
            // Der Kopf gehört in denselben Stapel: Ein LazyVStack in einem VStack misst sich beim Scrollen immer neu.
            LazyVStack(alignment: .leading, spacing: 0) {
                header
                ForEach(recap.days) { entry in
                    daySection(entry)
                        .padding(.horizontal, Stitch.Space.page)
                        .padding(.bottom, Stitch.Space.l)
                }
                if !recap.otherPhotos.isEmpty {
                    VStack(alignment: .leading, spacing: Stitch.Space.xs) {
                        SectionTitle(title: "Weitere Fotos") { count(photoCount(recap.otherPhotos.count)) }
                        photos(recap.otherPhotos.map { .memory($0) })
                    }
                    .padding(.horizontal, Stitch.Space.page)
                    .padding(.bottom, Stitch.Space.l)
                }
            }
            .padding(.top, onBack == nil ? Stitch.Space.s : 0)
            .padding(.bottom, Stitch.Space.xs)
            .frame(maxWidth: 680)
            .frame(maxWidth: .infinity)
            .id(NachOben.anfang)
        }
        .modifier(NachOben())
        // Ohne Navigationsleiste liefe der Inhalt sonst lesbar unter die Statusleiste.
        .safeAreaInset(edge: .top, spacing: 0) {
            if embedded { Color.clear.frame(height: 0).background(ReiseStil.papier) }
        }
    }

    private func emptyState(showDone: Bool) -> some View {
        VStack(spacing: 0) {
            header
            TripIntro(title: "Platz für Erinnerungen", message: "Hier findest du deine Fotos und besuchten Orte nach Reisetag.", variant: 1,
                      link: TripIntroLink(title: "Karte öffnen", symbol: "map", identifier: "Karte öffnen", action: openMap)) {
                EmptyView()
            } details: {
                EmptyView()
            } actions: {
                VStack(spacing: Stitch.Space.xs) {
                    if let onPhotos {
                        Button(dynamicTypeSize.isAccessibilitySize ? "Foto hinzufügen" : "Erstes Foto hinzufügen",
                               systemImage: "photo.badge.plus", action: onPhotos)
                            .buttonStyle(StitchButton(primary: true))
                            .accessibilityLabel("Erstes Foto hinzufügen")
                            .accessibilityIdentifier("album-empty-add-photos")
                    }
                    if showDone {
                        Button("Fertig") { dismiss() }.buttonStyle(StitchButton(primary: true))
                    }
                }
                .frame(maxWidth: 680)
                .padding(.bottom, embedded ? Stitch.Space.xs : 0)
            }
        }
    }

    @ViewBuilder private func actions(_ recap: AlbumRecap, showStory: Bool, showDone: Bool) -> some View {
        if showStory {
            let short = dynamicTypeSize.isAccessibilitySize && (verticalSizeClass == .compact || dynamicTypeSize >= .accessibility3)
            Button(short ? "Rückblick" : "Rückblick ansehen", systemImage: "play.fill") {
                let snapshot = TripRecapSnapshot(recap: recap, title: store.tripName, calendar: calendar) {
                    $0.available(root: store.root)
                }
                guard !snapshot.slides.isEmpty else { return }
                island?.storyPresented = true
                story = snapshot
            }
            .buttonStyle(StitchButton(primary: true))
            .accessibilityLabel("Rückblick ansehen")
            .accessibilityIdentifier("recap-open")
        } else if let onPhotos {
            Button("Fotos hinzufügen", systemImage: "photo.badge.plus", action: onPhotos)
                .buttonStyle(StitchButton(primary: true))
                .accessibilityIdentifier("album-primary-add-photos")
        }
        if showDone {
            Button("Fertig") { dismiss() }
                .buttonStyle(StitchButton(primary: !showStory && onPhotos == nil))
        }
    }

    private func photoCount(_ count: Int) -> String { count == 1 ? "1 eigenes Foto" : "\(count) eigene Fotos" }

    private func count(_ text: String) -> some View {
        Text(text).schrift(.neben).foregroundStyle(ReiseStil.sekundaer)
    }

    /// Je Ort seine Fotos, darunter Name und Satz; Fotos ohne Ort folgen am Ende des Tages.
    private func daySection(_ entry: AlbumRecap.Day) -> some View {
        var rest = entry.photos
        let places = entry.places.map { place in
            let own = rest.filter { $0.placeID == place.id || ($0.placeID == nil && AlbumRecap.isNearby($0, place: place)) }
            rest.removeAll { photo in own.contains { $0.id == photo.id } }
            return (place: place, pictures: own.map { TripRecapSnapshot.Photo.memory($0) } + place.photoAssets.map { .place($0) })
        }
        return VStack(alignment: .leading, spacing: Stitch.Space.xs) {
            SectionTitle(title: entry.day.map(calendar.dayTitle)
                         ?? (entry.places.contains(where: { $0.day != nil }) ? "Alter Reisetag prüfen" : "Ohne Reisetag")) {
                count(entry.places.isEmpty ? (entry.photos.count == 1 ? "1 Foto" : "\(entry.photos.count) Fotos")
                      : (entry.places.count == 1 ? "1 Ort" : "\(entry.places.count) Orte"))
            }
            ForEach(places, id: \.place.id) { group in
                if group.pictures.isEmpty {
                    emptyPlaceCard(group.place)
                } else {
                    photos(group.pictures, place: group.place)
                    caption(group.place)
                }
            }
            if !rest.isEmpty { photos(rest.map { .memory($0) }) }
        }
    }

    /// Erstes Foto groß, die übrigen zu zweit darunter; Tippen öffnet das Foto groß.
    private func photos(_ pictures: [TripRecapSnapshot.Photo], place: Place? = nil) -> some View {
        VStack(spacing: Stitch.Space.xs) {
            if let first = pictures.first { tile(first, in: pictures, place: place, big: true) }
            ForEach(Array(stride(from: 1, to: pictures.count, by: 2)), id: \.self) { index in
                HStack(spacing: Stitch.Space.xs) {
                    tile(pictures[index], in: pictures, place: place)
                    if index + 1 < pictures.count { tile(pictures[index + 1], in: pictures, place: place) }
                }
            }
        }
    }

    private func tile(_ picture: TripRecapSnapshot.Photo, in pictures: [TripRecapSnapshot.Photo],
                      place: Place?, big: Bool = false) -> some View {
        let label: String
        var identifier = ""
        switch picture {
        case .memory(let photo):
            label = photo.caption.isEmpty ? "Eigenes Foto, vergrößern" : "Eigenes Foto: \(photo.caption), vergrößern"
            identifier = "album-photo-\(photo.id)"
        case .place:
            label = "Foto von \(place?.title ?? store.tripName), vergrößern"
        }
        return AlbumTile(picture: picture, root: store.root, destination: store.data.trip.destination ?? store.tripName, big: big) { source in
            switch picture {
            case .memory(let photo):
                let own = pictures.compactMap { if case .memory(let item) = $0 { item } else { nil } }
                viewing = store.viewing(photo, in: own)
            case .place(let asset):
                viewing = place?.viewing(asset, from: source)
            }
        }
        .accessibilityLabel(label)
        .accessibilityIdentifier(identifier)
    }

    /// Das gewählte Foto landet direkt bei seinem Ort; die Karte wird dort zum Bild.
    private func addPickedPhoto() async {
        guard let item = pickedPhoto, let place = photoPlace else { return }
        let data = try? await item.loadTransferable(type: Data.self)
        guard !Task.isCancelled else { return }
        let saved = withAnimation(reduceMotion ? nil : Stitch.Motion.panel) {
            data.flatMap { store.addTripMemory(data: $0, placeID: place.id) }
        }
        if saved != nil { Haptik.erfolg() } else { _ = store.takeError(); photoFailed = true }
        pickedPhoto = nil
        photoPlace = nil
    }

    private func emptyPlaceCard(_ place: Place) -> some View {
        let stacked = dynamicTypeSize.isAccessibilitySize
        let layout = stacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Stitch.Space.s))
            : AnyLayout(HStackLayout(spacing: Stitch.Space.s))
        return layout {
            Button { selectedPlace = place } label: {
                layout {
                    ReiseOrtsbild(place: place, root: store.root, width: stacked ? 640 : 160)
                        .frame(width: stacked ? nil : 64, height: stacked ? 160 : 64)
                        .clipShape(RoundedRectangle(cornerRadius: Stitch.Radius.small, style: .continuous))
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: Stitch.Space.xxs) {
                        Text(place.title).schrift(.ort).foregroundStyle(ReiseStil.tinte)
                            .ohneWortbruch(place.title)
                        if !place.note.isEmpty {
                            Text(place.note).schrift(.neben).foregroundStyle(ReiseStil.sekundaer)
                                .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 2)
                        } else {
                            Text("Noch ohne eigenes Foto").schrift(.klein).foregroundStyle(ReiseStil.sekundaer)
                        }
                    }
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(ZeilenDruck())
            .accessibilityLabel("Ort ansehen: \(place.title)")
            if onPhotos != nil {
                Button {
                    photoPlace = place
                    pickingPhoto = true
                } label: {
                    Label("Foto", systemImage: "photo.badge.plus")
                        .schrift(.klein.semibold)
                        .foregroundStyle(ReiseStil.link)
                        .padding(.horizontal, Stitch.Space.s)
                        .frame(minHeight: Stitch.Size.touch)
                        .background(ReiseStil.auswahl, in: Capsule())
                }
                .buttonStyle(KartenDruck())
                .accessibilityLabel("Foto für \(place.title) hinzufügen")
            }
        }
        .padding(Stitch.Space.s)
        .frame(maxWidth: .infinity, minHeight: Stitch.Size.touch, alignment: .leading)
        .background(Stitch.card, in: RoundedRectangle(cornerRadius: Stitch.Radius.card, style: .continuous))
        .padding(.bottom, Stitch.Space.xs)
    }

    private func caption(_ place: Place) -> some View {
        Button { selectedPlace = place } label: {
            VStack(alignment: .leading, spacing: Stitch.Space.xxs) {
                Text(place.title).schrift(.ort).foregroundStyle(ReiseStil.tinte)
                    .ohneWortbruch(place.title)
                if !place.note.isEmpty {
                    Text(place.note).schrift(.neben).foregroundStyle(ReiseStil.tinte)
                        .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 3)
                }
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, minHeight: Stitch.Size.touch, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.bottom, Stitch.Space.xs)
        .accessibilityLabel("Ort ansehen: \(place.title)")
        .accessibilityValue(place.note)
    }
}

/// Eine Fotofläche im Album. Merkt sich ihren Rahmen, damit der Betrachter aus dem Foto wächst.
private struct AlbumTile: View {
    let picture: TripRecapSnapshot.Photo
    let root: URL
    let destination: String
    let big: Bool
    let onOpen: (CGRect) -> Void
    @State private var place = Rahmen()
    /// Das Original für die große Fläche; bis dahin steht das Vorschaubild.
    @State private var sharp: UIImage?

    var body: some View {
        Button { onOpen(place.frame) } label: {
            Color.clear
                .frame(maxWidth: .infinity)
                .frame(height: big ? 250 : 128)
                .overlay { image }
                .clipShape(RoundedRectangle(cornerRadius: big ? Stitch.Radius.card : Stitch.Radius.small, style: .continuous))
                .contentShape(Rectangle())
        }
        .buttonStyle(KartenDruck())
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { place.frame = $0 }
        .task(id: picture) {
            guard big, case .memory = picture else { return }
            sharp = await picture.load(root: root)?.byPreparingForDisplay()
        }
    }

    /// Der Rahmen ändert sich bei jedem Scrollschritt. Als Zustand würde er die Kachel jedes Mal neu zeichnen
    /// und den Stapel neu messen lassen, bis die App hängt. Gebraucht wird er erst beim Tippen.
    private final class Rahmen { var frame: CGRect = .zero }

    @ViewBuilder private var image: some View {
        switch picture {
        case .place(let asset):
            AlbumPhoto(asset: asset, root: root, thumbnailWidth: 960)
        case .memory(let photo):
            if let sharp {
                Image(uiImage: sharp).resizable().scaledToFill()
            } else {
                LokaleFotoflaeche(url: TripMemoryStorage.localURL(for: photo, thumbnail: true, root: root)) {
                    ReiseMotiv(destination: destination, thumbnail: true)
                }
            }
        }
    }
}
