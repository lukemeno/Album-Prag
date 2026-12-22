import SwiftUI
import CoreLocation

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
        for photo in photos {
            guard let day = photoDay[photo.id] else { continue }
            if !tripHasDates || calendar.contains(day) { photosByDay[day, default: []].append(photo) } else { other.append(photo) }
        }
        let undated = placesByDay.removeValue(forKey: nil) ?? []
        let dated = Set(placesByDay.keys.compactMap { $0 }).union(photosByDay.keys).sorted()
        var days = dated.map { day in
            Day(day: day, places: (placesByDay[day] ?? []).sorted { ($0.dayOrder ?? .max, $0.title, $0.id) < ($1.dayOrder ?? .max, $1.title, $1.id) },
                photos: photosByDay[day] ?? [])
        }
        if !undated.isEmpty { days.append(Day(day: nil, places: undated.sorted { ($0.title, $0.id) < ($1.title, $1.id) }, photos: [])) }
        self.days = days
        otherPhotos = other
    }
}

/// Das Album nach der Reise: pro Tag die besuchten Orte und die eigenen Fotos (siehe `AlbumRecap`).
/// Foto-Stapel und Vollbild-Viewer verwenden dieselben Gesten wie das Ortsdetail.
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
    @State private var viewing: MemoryPhoto?
    @State private var viewingOwn: TripMemoryPhoto?

    var embedded = false
    var onPhotos: (() -> Void)? = nil
    var openMap: () -> Void

    private var calendar: TripCalendar { clock?.calendar ?? store.tripCalendar }

    var body: some View {
        let recap = AlbumRecap(places: store.franked, photos: store.data.tripMemories, calendar: calendar)
        let isEmpty = recap.days.isEmpty && recap.otherPhotos.isEmpty
        let showStory = !isEmpty && calendar.phase == .after
        let showDone = !embedded && dynamicTypeSize.isAccessibilitySize
        let hasActions = showStory || onPhotos != nil || showDone
        return NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Stitch.Space.xl) {
                    if isEmpty {
                        emptyState
                    } else {
                        albumCover(photos: recap.days.flatMap(\.photos) + recap.otherPhotos, subtitle: summary(recap))
                            .padding(.top, Stitch.Space.xs)
                        ForEach(recap.days) { daySection($0) }
                        if !recap.otherPhotos.isEmpty {
                            VStack(alignment: .leading, spacing: Stitch.Space.s) {
                                SectionTitle(title: "Weitere Fotos") {
                                    Text(photoCount(recap.otherPhotos.count)).font(.footnote).foregroundStyle(ReiseStil.sekundaer)
                                }
                                photoGrid(recap.otherPhotos)
                            }
                        }
                    }
                }
                .padding(.horizontal, Stitch.Space.page)
                .padding(.top, Stitch.Space.s)
                .padding(.bottom, hasActions ? Stitch.Space.m : Stitch.Space.xxl)
                .frame(maxWidth: 680)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
            .background(ReiseStil.papier.ignoresSafeArea())
            .navigationTitle(embedded || dynamicTypeSize.isAccessibilitySize ? "" : "Album")
            .toolbar(embedded ? .hidden : .visible, for: .navigationBar)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if !embedded && !dynamicTypeSize.isAccessibilitySize {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button { dismiss() } label: {
                            Text("Fertig")
                                .font(.body.weight(.semibold))
                                .foregroundStyle(ReiseStil.tinte)
                                .frame(minWidth: 44, minHeight: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .tint(ReiseStil.tinte)
                    }
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if hasActions {
                    actionBar(recap, isEmpty: isEmpty, showStory: showStory, showDone: showDone)
                }
            }
            .sheet(item: $selectedPlace) { PlaceDetail(placeID: $0.id) }
            .fullScreenCover(item: $viewing) {
                PhotoViewer(place: $0.place, root: store.root, source: $0.source, photo: $0.asset)
            }
            .fullScreenCover(item: $viewingOwn) { NativeTripMemoryZoom(photo: $0, imageURL: store.tripMemoryURL(for: $0)) }
            .fullScreenCover(item: $story, onDismiss: {
                island?.storyPresented = false
                if returnToMap { returnToMap = false; openMap() }
            }) { snapshot in
                TripRecapStory(snapshot: snapshot, root: store.root) { returnToMap = true }
            }
        }
        .presentationDragIndicator(.visible)
        .accessibilityIdentifier("Reiseerinnerungen")
    }

    private func albumCover(photos: [TripMemoryPhoto], subtitle: String?) -> some View {
        ZStack(alignment: .bottomLeading) {
            if verticalSizeClass != .compact {
                Color.clear.aspectRatio(2, contentMode: .fit)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(store.tripName)
                    .font(verticalSizeClass == .compact ? Stitch.Face.title(24) : ReiseStil.ort)
                    .tracking(-0.8)
                    .accessibilityAddTraits(.isHeader)
                if let subtitle { Text(subtitle).font(Stitch.Face.subheadline.weight(.semibold)) }
            }
            .foregroundStyle(.white)
            .fixedSize(horizontal: false, vertical: true)
            .padding(verticalSizeClass == .compact ? 12 : 20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background {
            if let photo = photos.first,
               let image = UIImage(contentsOfFile: store.tripMemoryURL(for: photo, thumbnail: true).path) {
                GeometryReader { proxy in
                    Image(uiImage: image).resizable().scaledToFill()
                        .frame(width: proxy.size.width, height: proxy.size.height).clipped()
                }
                .overlay(LinearGradient(stops: [
                    .init(color: .clear, location: 0),
                    .init(color: .black.opacity(0.64), location: 0.52),
                    .init(color: .black.opacity(0.88), location: 0.78),
                    .init(color: .black.opacity(0.95), location: 1)
                ], startPoint: .top, endPoint: .bottom))
                .accessibilityHidden(true)
            } else {
                ReiseMotiv(destination: store.data.trip.destination?.nilIfEmpty ?? store.tripName)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
    }

    private func actionBar(_ recap: AlbumRecap, isEmpty: Bool, showStory: Bool, showDone: Bool) -> some View {
        let layout = verticalSizeClass == .compact
            ? AnyLayout(HStackLayout(spacing: Stitch.Space.s))
            : AnyLayout(VStackLayout(spacing: Stitch.Space.xs))
        let shortLabels = dynamicTypeSize.isAccessibilitySize && (verticalSizeClass == .compact || dynamicTypeSize >= .accessibility3)
        return layout {
            if showStory {
                Button(shortLabels ? "Rückblick" : "Rückblick ansehen", systemImage: "play.fill") {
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
            }
            if let onPhotos {
                let title = isEmpty ? "Erstes Foto hinzufügen" : "Kamera und Fotos"
                Button(shortLabels ? "Fotos" : title, systemImage: isEmpty ? "photo.badge.plus" : "camera", action: onPhotos)
                    .buttonStyle(StitchButton(primary: isEmpty))
                    .accessibilityLabel(title)
                    .accessibilityIdentifier("album-add-photos")
            }
            if showDone {
                Button("Fertig") { dismiss() }
                    .buttonStyle(StitchButton(primary: !showStory))
            }
        }
        .padding(.horizontal, Stitch.Space.page)
        .padding(.vertical, Stitch.Space.xs)
        .frame(maxWidth: 680)
        .frame(maxWidth: .infinity)
        .background(ReiseStil.papier)
    }

    private func summary(_ recap: AlbumRecap) -> String {
        let placeCount = recap.days.reduce(0) { $0 + $1.places.count }
        let photos = recap.days.reduce(recap.otherPhotos.count) { $0 + $1.photos.count }
        let places = placeCount == 1 ? "1 Ort" : "\(placeCount) Orte"
        return photos == 0 ? places : "\(places) · \(photoCount(photos))"
    }

    private func photoCount(_ count: Int) -> String { count == 1 ? "1 eigenes Foto" : "\(count) eigene Fotos" }

    /// Leeres Album: Stadtmotiv als Titelbild, eine Hauptaktion für das erste Foto, die Karte als Textlink.
    private var emptyState: some View {
        VStack(alignment: .leading, spacing: Stitch.Space.s) {
            albumCover(photos: [], subtitle: ReiseStil.zeitraum(store.data.trip))
            Text("Noch nichts im Album")
                .font(Stitch.Face.title(25)).tracking(-0.7).foregroundStyle(ReiseStil.tinte)
                .padding(.top, 12)
            Text("Fotos, die ihr unterwegs macht, und besuchte Orte erscheinen hier, sortiert nach Reisetag.")
                .font(.subheadline).foregroundStyle(ReiseStil.sekundaer)
                .fixedSize(horizontal: false, vertical: true)
            Button("Karte öffnen", action: openMap)
                .buttonStyle(TextActionButton(tint: ReiseStil.link))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func daySection(_ entry: AlbumRecap.Day) -> some View {
        VStack(alignment: .leading, spacing: Stitch.Space.s) {
            SectionTitle(title: entry.day.map(calendar.dayTitle)
                         ?? (entry.places.contains(where: { $0.day != nil }) ? "Alter Reisetag prüfen" : "Ohne Reisetag")) {
                Text([entry.places.isEmpty ? nil : (entry.places.count == 1 ? "1 Ort" : "\(entry.places.count) Orte"),
                      entry.photos.isEmpty ? nil : (entry.photos.count == 1 ? "1 Foto" : "\(entry.photos.count) Fotos")]
                        .compactMap { $0 }.joined(separator: " · "))
                    .font(.footnote).foregroundStyle(ReiseStil.sekundaer)
            }
            ForEach(entry.places) { place in placeMemory(place, day: entry.day) }
            if !entry.photos.isEmpty { photoGrid(entry.photos) }
        }
    }

    /// Eigene Fotos eines Tages als Raster; Tippen öffnet das Foto groß.
    private func photoGrid(_ photos: [TripMemoryPhoto]) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 104), spacing: Stitch.Space.xs)], spacing: Stitch.Space.xs) {
            ForEach(photos) { photo in
                Button { viewingOwn = photo } label: {
                    Color.clear.aspectRatio(1, contentMode: .fit)
                        .overlay {
                            if let image = UIImage(contentsOfFile: store.tripMemoryURL(for: photo, thumbnail: true).path) {
                                Image(uiImage: image).resizable().scaledToFill()
                            } else {
                                ReiseMotiv(destination: store.data.trip.destination ?? store.tripName, thumbnail: true)
                            }
                        }
                        .clipShape(RoundedRectangle(cornerRadius: Stitch.Radius.thumb, style: .continuous))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(photo.caption.isEmpty ? "Eigenes Foto, vergrößern" : "Eigenes Foto: \(photo.caption), vergrößern")
                .accessibilityIdentifier("album-photo-\(photo.id)")
            }
        }
    }

    private func placeMemory(_ place: Place, day: TripDay?) -> some View {
        VStack(alignment: .leading, spacing: Stitch.Space.s) {
            if place.photoAssets.count > 1 {
                PhotoStack(photos: place.photoAssets, root: store.root, title: place.title,
                           subtitle: day.map(shortDate) ?? place.category) { asset, source in
                    viewing = MemoryPhoto(place: place, asset: asset, source: source)
                }
                .frame(height: 300)
            } else if let asset = place.image {
                MemorySinglePhoto(place: place, asset: asset, root: store.root,
                                  subtitle: day.map(shortDate) ?? place.category) { photo, source in
                    viewing = MemoryPhoto(place: place, asset: photo, source: source)
                }
                .frame(height: 300)
            }

            Button { selectedPlace = place } label: {
                HStack(spacing: Stitch.Space.s) {
                    if place.photoAssets.isEmpty {
                        ReiseOrtsbild(place: place, root: store.root)
                            .frame(width: 64, height: 72)
                            .clipShape(RoundedRectangle(cornerRadius: 16))
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        if place.photoAssets.isEmpty {
                            Text(place.title).font(Stitch.Face.place(26))
                                .foregroundStyle(ReiseStil.tinte)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        if !place.category.isEmpty {
                            Text(place.category).font(.footnote).foregroundStyle(ReiseStil.sekundaer)
                        }
                    }
                    Spacer(minLength: 0)
                    if !place.photoAssets.isEmpty {
                        Text("Ort ansehen").font(.subheadline.weight(.semibold)).foregroundStyle(ReiseStil.link)
                    }
                    Image(systemName: place.photoAssets.isEmpty ? "chevron.right" : "arrow.up.right").font(.footnote.weight(.semibold)).foregroundStyle(ReiseStil.link)
                        .accessibilityHidden(true)
                }
                .multilineTextAlignment(.leading)
                .frame(minHeight: Stitch.Size.touch)
                .padding(place.photoAssets.isEmpty ? 12 : 0)
                .background(place.photoAssets.isEmpty ? Stitch.card : Color.clear, in: RoundedRectangle(cornerRadius: 24))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Ort ansehen: \(place.title)")
        }
        .padding(.bottom, Stitch.Space.xs)
    }

    private func shortDate(_ day: TripDay) -> String { calendar.dayMonth(day) }
}

private struct MemoryPhoto: Identifiable {
    let id = UUID()
    let place: Place
    let asset: PlaceImageAsset
    let source: CGRect
}

/// Ein einzelnes Foto behält denselben Quellrahmen-Übergang wie die Karten im Stapel.
private struct MemorySinglePhoto: View {
    let place: Place
    let asset: PlaceImageAsset
    let root: URL
    let subtitle: String
    var onOpen: (PlaceImageAsset, CGRect) -> Void
    @State private var frame: CGRect = .zero

    var body: some View {
        Button { onOpen(asset, frame) } label: {
            PhotoCard(asset: asset, root: root, title: place.title, subtitle: subtitle, thumbnailWidth: 960)
        }
        .buttonStyle(.plain)
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame = $0 }
        .accessibilityLabel("Foto von \(place.title), vergrößern")
    }
}
