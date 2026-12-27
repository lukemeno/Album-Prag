import CoreLocation
import SwiftUI

/// Einmal beim Öffnen abgeleitet. Spätere Änderungen im Abgleich blättern die Story nicht um.
struct TripRecapSnapshot: Identifiable {
    enum Slide: Equatable { case title, numbers, highlight, connections, card }
    enum Photo: Equatable {
        case memory(TripMemoryPhoto)
        case place(PlaceImageAsset)

        var credit: String? {
            guard case .place(let asset) = self else { return nil }
            return asset.credit
        }

        func localURL(root: URL) -> URL? {
            switch self {
            case .memory(let photo):
                let original = TripMemoryStorage.localURL(for: photo, thumbnail: false, root: root)
                if FileManager.default.fileExists(atPath: original.path) { return original }
                return TripMemoryStorage.localURL(for: photo, thumbnail: true, root: root)
            case .place(.uploaded(let uploaded)): return PlaceImageStorage.localURL(for: uploaded, root: root)
            default: return nil
            }
        }

        func load(root: URL) async -> UIImage? {
            if let url = localURL(root: root) { return UIImage(contentsOfFile: url.path) }
            guard case .place(let asset) = self else { return nil }
            if case .bundled(let name) = asset { return UIImage(named: name) }
            guard let url = asset.displayImageURL(width: 960) else { return nil }
            return try? await RemoteImageLoader.load(url)
        }

        func available(root: URL) -> Bool {
            if let local = localURL(root: root) { return FileManager.default.fileExists(atPath: local.path) }
            guard case .place(let asset) = self else { return false }
            if case .bundled(let name) = asset { return UIImage(named: name) != nil }
            return asset.displayImageURL(width: 960) != nil
        }
    }

    struct Highlight {
        let title: String
        let photo: Photo
    }

    struct Route: Identifiable {
        struct Segment {
            let from, to: CGPoint
        }
        let id: TripDay
        let label: String
        let segments: [Segment]
    }

    let id = UUID()
    let title: String
    /// Für das Panorama im Hintergrund.
    let destination: String
    let dates: String?
    let dayCount: Int
    let placeCount: Int
    let photoCount: Int
    let highlight: Highlight?
    let photos: [Photo]
    let routes: [Route]
    let estimatedMeters: Double?

    var slides: [Slide] {
        guard placeCount + photoCount > 0 else { return [] }
        var result: [Slide] = [.title, .numbers]
        if highlight != nil { result.append(.highlight) }
        if !routes.isEmpty { result.append(.connections) }
        return result + [.card]
    }

    init(recap: AlbumRecap, title: String, calendar: TripCalendar, available: (Photo) -> Bool = { _ in true }) {
        self.title = title
        destination = calendar.trip.destination?.nilIfEmpty ?? title
        dates = ReiseStil.zeitraum(calendar.trip, includeYear: true)
        dayCount = calendar.days.count
        let places = recap.days.flatMap(\.places)
        let memories = recap.days.flatMap(\.photos) + recap.otherPhotos
        placeCount = places.count
        photoCount = memories.count
        let linked = Dictionary(grouping: memories, by: \.placeID)
        var pictures: [Photo] = []
        var own: Highlight?
        var fallback: Highlight?
        for day in recap.days {
            for place in day.places {
                if own == nil {
                    let direct = linked[place.id] ?? []
                    let nearby = day.photos.filter { photo in
                        photo.placeID == nil && AlbumRecap.isNearby(photo, place: place)
                    }
                    if let memory = (direct + nearby).first(where: { available(.memory($0)) }) {
                        own = Highlight(title: place.title, photo: .memory(memory))
                    }
                }
                for image in place.photoAssets {
                    if case .uploaded(let uploaded) = image, uploaded.generatedSource == .mapSnapshot { continue }
                    let photo = Photo.place(image)
                    guard available(photo) else { continue }
                    if case .uploaded(let uploaded) = image, uploaded.generatedSource == nil, own == nil {
                        own = Highlight(title: place.title, photo: photo)
                    }
                    if fallback == nil { fallback = Highlight(title: place.title, photo: photo) }
                    if pictures.count < 3 { pictures.append(photo) }
                    break
                }
            }
        }
        highlight = own ?? fallback
        var gallery: [Photo] = []
        for photo in recap.days.flatMap(\.photos) where available(.memory(photo)) {
            gallery.append(.memory(photo))
            if gallery.count == 3 { break }
        }
        photos = Array((gallery + pictures).prefix(3))
        (routes, estimatedMeters) = Self.connections(recap, calendar: calendar)
    }

    private static func connections(_ recap: AlbumRecap, calendar: TripCalendar) -> ([Route], Double?) {
        typealias Pair = (CLLocationCoordinate2D, CLLocationCoordinate2D)
        var days: [(TripDay, [Pair])] = []
        var meters = 0.0
        for day in recap.days {
            guard let date = day.day, calendar.contains(date) else { continue }
            var pairs: [Pair] = []
            // Erst Nachbarpaare bilden, damit fehlende Koordinaten den Faden unterbrechen.
            for (a, b) in zip(day.places, day.places.dropFirst()) {
                guard let start = a.coordinate, let end = b.coordinate else { continue }
                let length = CLLocation(latitude: start.latitude, longitude: start.longitude)
                    .distance(from: CLLocation(latitude: end.latitude, longitude: end.longitude))
                guard length > 0 else { continue }
                pairs.append((start, end))
                meters += length
            }
            if !pairs.isEmpty { days.append((date, pairs)) }
        }
        guard let origin = days.first?.1.first?.0 else { return ([], nil) }
        let latitudeScale = max(0.001, cos(origin.latitude * .pi / 180))
        func project(_ point: CLLocationCoordinate2D) -> CGPoint {
            let longitude = (point.longitude - origin.longitude + 540).truncatingRemainder(dividingBy: 360) - 180
            return CGPoint(x: longitude * latitudeScale, y: -point.latitude)
        }
        var bounds = CGRect.null
        for (_, pairs) in days {
            for pair in pairs {
                bounds = bounds.union(CGRect(origin: project(pair.0), size: .zero))
                bounds = bounds.union(CGRect(origin: project(pair.1), size: .zero))
            }
        }
        let span = max(bounds.width, bounds.height, 0.000001)
        func normalized(_ point: CLLocationCoordinate2D) -> CGPoint {
            let xy = project(point)
            return CGPoint(x: 0.5 + (xy.x - bounds.midX) / span, y: 0.5 + (xy.y - bounds.midY) / span)
        }
        let routes = days.map { date, pairs in
            Route(id: date, label: calendar.shortDate(date), segments: pairs.map {
                Route.Segment(from: normalized($0.0), to: normalized($0.1))
            })
        }
        return (routes, meters)
    }

    func distance(_ meters: Double) -> String {
        if meters < 1000 { return "\(max(1, Int(meters.rounded()))) m" }
        let km = (meters / 1000).formatted(.number.precision(.fractionLength(1)).locale(Locale(identifier: "de_DE")))
        return "\(km) km"
    }

    /// Die Reise in einem Satz, etwa „6 Tage, 3 Orte und 1,1 km zu Fuß“.
    var sentence: String {
        var parts: [String] = []
        if dayCount > 0 { parts.append(dayCount == 1 ? "1 Tag" : "\(dayCount) Tage") }
        if placeCount > 0 { parts.append(placeCount == 1 ? "1 Ort" : "\(placeCount) Orte") }
        if let estimatedMeters {
            parts.append("etwa " + distance(estimatedMeters).replacingOccurrences(of: " ", with: "\u{00a0}") + " Luftlinie")
        } else if placeCount == 0 {
            parts.append(photoCount == 1 ? "1 Foto" : "\(photoCount) Fotos")
        }
        guard let last = parts.popLast() else { return "" }
        return parts.isEmpty ? last : parts.joined(separator: ", ") + " und " + last
    }
}

struct TripRecapStory: View {
    let snapshot: TripRecapSnapshot
    let root: URL
    let openMap: () -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.verticalSizeClass) private var heightClass
    @State private var index = 0
    @State private var progress = 0.0
    @State private var paused = false
    @GestureState private var holding = false
    /// Weg beim Herunterziehen; die Story folgt dem Finger.
    @State private var pull: CGFloat = 0
    @State private var shareImage: Image?
    @State private var sharePreviewImage: Image?

    private var slides: [TripRecapSnapshot.Slide] { snapshot.slides }
    private var slide: TripRecapSnapshot.Slide { slides[index] }
    private var manual: Bool { voiceOver || reduceMotion || type >= .xxLarge || heightClass == .compact }
    private var running: Bool { !manual && !paused && !holding && scenePhase == .active && slide != .card }
    private var motion: Double { manual ? 1 : progress }
    private var heading: String { "Rückblick · \(index + 1) von \(slides.count)" }

    var body: some View {
        VStack(spacing: 0) {
            header
            GeometryReader { proxy in
                ScrollView {
                    page
                        .frame(maxWidth: .infinity, minHeight: proxy.size.height, alignment: .center)
                        .padding(.horizontal, Stitch.Space.page)
                        .contentShape(Rectangle())
                }
                .id(index)
                .scrollBounceBehavior(.basedOnSize)
                .simultaneousGesture(DragGesture(minimumDistance: 0).updating($holding) { _, flag, _ in flag = true })
                .simultaneousGesture(SpatialTapGesture().onEnded { event in
                    // Auch auf der letzten Seite, sonst führt ohne Leiste nichts zurück.
                    // Auf der letzten Seite liegen Knöpfe, dort blättert nur ein Tipp auf die Karte zurück.
                    guard !voiceOver, slide != .card else { return }
                    advance(event.location.x < proxy.size.width * 0.4 ? -1 : 1)
                })
            }
            share
            if manual { controls }
        }
        .foregroundStyle(.white)
        .background { backdrop.ignoresSafeArea() }
        .background(Color(red: 0.03, green: 0.04, blue: 0.1).ignoresSafeArea())
        .offset(y: reduceMotion ? 0 : pull)
        .simultaneousGesture(pullToClose)
        .statusBarHidden()
        .task {
            let rendered = await TripRecapCard.images(of: snapshot, root: root)
            shareImage = rendered.card
            sharePreviewImage = rendered.preview
        }
        // Die Schließen-Geste gehört zur ganzen Story, nicht zu jedem einzelnen Text.
        .accessibilityElement(children: .contain)
        .accessibilityAction(.escape) { dismiss() }
        .task(id: running ? index : nil) {
            guard running else { return }
            let start = ContinuousClock.now
            let initial = progress
            while !Task.isCancelled {
                do { try await Task.sleep(for: .milliseconds(40)) } catch { return }
                let delta = start.duration(to: .now).components
                progress = min(1, initial + (Double(delta.seconds) + Double(delta.attoseconds) / 1e18) / 5.2)
                if progress >= 1 { advance(1); return }
            }
        }
    }

    /// Nach unten ziehen schließt, wie beim Foto. Auf der letzten Seite mit großer Schrift scrollt der Inhalt selbst.
    private var pullToClose: some Gesture {
        DragGesture(minimumDistance: 20)
            .onChanged { value in
                guard !scrolls, value.translation.height > abs(value.translation.width) else { return }
                pull = value.translation.height
            }
            .onEnded { value in
                guard pull > 0 else { return }
                if pull > 110 || value.predictedEndTranslation.height > 320 { dismiss() }
                else { withAnimation(.spring(response: 0.36, dampingFraction: 0.78)) { pull = 0 } }
            }
    }

    /// Bei großer Schrift und im Querformat ist die Seite höher als der Bildschirm.
    private var scrolls: Bool { type >= .xxLarge || heightClass == .compact }

    private func advance(_ direction: Int) {
        let target = index + direction
        guard slides.indices.contains(target) else { return }
        progress = 0
        index = target
        if voiceOver { AccessibilityNotification.Announcement(heading).post() }
    }

    private var header: some View {
        VStack(spacing: Stitch.Space.xs) {
            HStack(spacing: Stitch.Space.xs) {
                ForEach(slides.indices, id: \.self) { i in
                    GeometryReader { proxy in
                        let fraction = i < index ? 1.0 : (i == index ? (slide == .card ? 1 : motion) : 0)
                        Capsule().fill(.white.opacity(0.35))
                            .overlay(alignment: .leading) {
                                Capsule().fill(.white).frame(width: proxy.size.width * fraction)
                            }
                    }
                }
            }
            .frame(height: 4)
            .accessibilityHidden(true)
            HStack(spacing: Stitch.Space.s) {
                Text(snapshot.title).schrift(.neben.semibold)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(minHeight: Stitch.Size.touch, alignment: .leading)
                    .accessibilityLabel(heading)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("recap-progress")
                Spacer(minLength: 0)
                if !manual {
                    round(paused ? "Fortsetzen" : "Pause", symbol: paused ? "play.fill" : "pause.fill", id: "pause") {
                        paused.toggle()
                    }
                    .disabled(slide == .card)
                }
                round("Schließen", symbol: "xmark", id: "close") { dismiss() }
            }
        }
        .buttonStyle(.plain)
        .padding(.horizontal, Stitch.Space.m)
        .padding(.top, Stitch.Space.xs)
    }

    private func round(_ title: String, symbol: String, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.body.bold())
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .frame(width: Stitch.Size.touch, height: Stitch.Size.touch)
                .background(.white.opacity(0.16), in: Circle())
        }
        .accessibilityLabel(title)
        .accessibilityIdentifier("recap-\(id)")
    }

    @ViewBuilder private var backdrop: some View {
        ZStack {
            if slide == .highlight, let photo = snapshot.highlight?.photo {
                StudioArtwork.night
                RecapPicture(photo: photo, root: root, zoom: manual ? 1 : 1.11 - motion * 0.1)
                    .id(index)
            } else {
                // Die Hochkant-Fassung bleibt auf der ganzen Höhe scharf und reicht bis zum oberen Rand.
                StudioArtwork(destination: snapshot.destination, variant: 1, portrait: true)
            }
            switch slide {
            case .title, .numbers, .highlight:
                LinearGradient(stops: [.init(color: .black.opacity(0.66), location: 0),
                                       .init(color: .black.opacity(0.54), location: 0.16),
                                       .init(color: .clear, location: 0.34),
                                       .init(color: StudioArtwork.night.opacity(type >= .xxLarge ? 0.8 : 0.36), location: 0.52),
                                       .init(color: StudioArtwork.night.opacity(0.96), location: 0.72)],
                               startPoint: .top, endPoint: .bottom)
            case .connections, .card:
                StudioArtwork.night.opacity(0.82)
            }
        }
    }

    @ViewBuilder private var page: some View {
        switch slide {
        case .title:
            title(snapshot.title, subtitle: snapshot.dates, credit: nil)
        case .numbers:
            VStack(alignment: .leading) {
                Spacer(minLength: Stitch.Space.xl)
                Text(snapshot.sentence).schrift(.seitentitel)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.bottom, Stitch.Space.xl)
            }
            // Sonst gilt die ganze Seite samt Bild als Fläche dieses einen Textes.
            .accessibilityElement(children: .contain)
        case .highlight:
            if let highlight = snapshot.highlight {
                title(highlight.title, subtitle: "Ein Ort aus eurer Reise", credit: highlight.photo.credit)
            }
        case .connections:
            RecapConnections(snapshot: snapshot, progress: paused ? 1 : motion)
        case .card:
            VStack(spacing: Stitch.Space.xs) {
                TripRecapCard(snapshot: snapshot, root: root)
                    .rotationEffect(.degrees(manual ? 0 : -2))
                    .onTapGesture { location in
                        if !voiceOver, location.x < 140 { advance(-1) }
                    }
                    .padding(.vertical, Stitch.Space.m)
                // Das Video zuerst: Auf dem kleinen iPhone ist unter der Karte nur Platz für eine Reihe.
                // Nebeneinander, damit die Seite nicht höher wird; bei großer Schrift untereinander.
                let links = type >= .xLarge ? AnyLayout(VStackLayout(spacing: Stitch.Space.xs)) : AnyLayout(HStackLayout(spacing: Stitch.Space.xs))
                links {
                    RecapVideoButton()
                    Button {
                        openMap()
                        dismiss()
                    } label: {
                        Label("Karte öffnen", systemImage: "map")
                            .frame(maxWidth: .infinity, minHeight: Stitch.Size.touch)
                            .contentShape(Rectangle())
                    }
                    .accessibilityIdentifier("recap-map")
                }
                Button { dismiss() } label: {
                    Label("Fotos und Orte ansehen", systemImage: "photo.on.rectangle")
                        .frame(maxWidth: .infinity, minHeight: Stitch.Size.touch)
                        .contentShape(Rectangle())
                }
                .accessibilityIdentifier("recap-gallery")
            }
            .schrift(.text.semibold)
            .buttonStyle(.plain)
        }
    }

    /// Die eine Hauptaktion: die Karte als Bild verschicken. Der Platz steht, bevor das Bild fertig ist.
    private var share: some View {
        Group {
            if let shareImage {
                ShareLink(item: shareImage, preview: SharePreview(snapshot.title, image: sharePreviewImage ?? shareImage)) { shareLabel }
            } else {
                Button {} label: { shareLabel }.disabled(true)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Rückblick teilen")
        .accessibilityIdentifier("recap-share")
        .padding(.horizontal, Stitch.Space.page)
        .padding(.vertical, Stitch.Space.s)
    }

    private var shareLabel: some View {
        Label("Teilen", systemImage: "square.and.arrow.up")
            .schrift(.text.semibold)
            .foregroundStyle(.black)
            .frame(maxWidth: .infinity, minHeight: Stitch.Size.button)
            .background(.white, in: Capsule())
            .contentShape(Capsule())
    }

    private func title(_ text: String, subtitle: String?, credit: String?) -> some View {
        VStack(alignment: .leading, spacing: Stitch.Space.xs) {
            Spacer(minLength: Stitch.Space.xl)
            if let subtitle {
                Text(subtitle)
                    .schrift(.neben.semibold)
                    .fixedSize(horizontal: false, vertical: true)
            }
            RecapHeading(text: text, size: 62)
            if let credit { Text(credit).schrift(.klein) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.bottom, Stitch.Space.xl)
    }

    private var controls: some View {
        HStack(spacing: Stitch.Space.xs) {
            control("Zurück", symbol: "chevron.left", id: "previous") { advance(-1) }
                .disabled(index == 0)
            control("Weiter", symbol: "chevron.right", id: "next") { advance(1) }
                .disabled(slide == .card)
        }
        .schrift(.neben.semibold)
        .buttonStyle(StoryControlStyle())
        .padding(Stitch.Space.s)
        .background(.black.opacity(0.82))
    }

    private struct StoryControlStyle: ButtonStyle {
        @Environment(\.isEnabled) private var enabled

        func makeBody(configuration: Configuration) -> some View {
            configuration.label
                .foregroundStyle(enabled ? .white : Color(white: 0.72))
                .opacity(configuration.isPressed ? 0.85 : 1)
        }
    }

    private func control(_ title: String, symbol: String, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: Stitch.Space.xxs) {
                Image(systemName: symbol)
                Text(title)
            }
            .frame(maxWidth: .infinity, minHeight: 44)
            .contentShape(Rectangle())
        }
        .accessibilityLabel(title)
        .accessibilityIdentifier("recap-\(id)")
    }
}

private struct RecapHeading: View {
    let text: String
    let size: CGFloat

    var body: some View {
        Text(text)
            .font(Font.custom("TimesNewRomanPSMT", size: size, relativeTo: .largeTitle))
            .lineLimit(nil)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }
}

private struct RecapPicture: View {
    let photo: TripRecapSnapshot.Photo
    let root: URL
    var zoom: Double = 1
    /// Schon geladen, für das Bild zum Teilen: Beim Zeichnen als Datei wird nichts nachgeladen.
    var loaded: UIImage?
    @State private var image: UIImage?

    var body: some View {
        GeometryReader { proxy in
            if let image = image ?? loaded {
                Image(uiImage: image)
                    .resizable().scaledToFill()
                    .frame(width: proxy.size.width, height: proxy.size.height)
                    .scaleEffect(zoom)
                    .clipped()
            }
        }
        .accessibilityHidden(true)
        .task(id: photo) {
            image = nil
            let loaded = await photo.load(root: root)
            if !Task.isCancelled { image = loaded }
        }
    }
}

private struct RecapConnections: View {
    let snapshot: TripRecapSnapshot
    let progress: Double
    private let colors: [Color] = [Stitch.Stamp.butter, Stitch.Stamp.rose, Stitch.Stamp.mint, Stitch.Stamp.sky, Stitch.Stamp.lilac]

    var body: some View {
        VStack(alignment: .leading, spacing: Stitch.Space.m) {
            Canvas { context, size in
                let side = max(1, min(size.width, size.height) - 30)
                func position(_ p: CGPoint) -> CGPoint {
                    CGPoint(x: size.width / 2 + side * (p.x - 0.5), y: size.height / 2 + side * (p.y - 0.5))
                }
                for (i, route) in snapshot.routes.enumerated() {
                    let color = colors[i % colors.count]
                    let fraction = min(1, max(0, progress * 2 * Double(snapshot.routes.count) - Double(i)))
                    var line = Path()
                    for segment in route.segments {
                        line.move(to: position(segment.from))
                        line.addLine(to: position(segment.to))
                    }
                    let trace = line.trimmedPath(from: 0, to: fraction)
                    context.drawLayer { layer in
                        layer.addFilter(.shadow(color: color.opacity(0.45), radius: 6))
                        layer.stroke(trace, with: .color(color), style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    }
                    for segment in route.segments {
                        for point in [segment.from, segment.to] {
                            let p = position(point)
                            let marker = Path(ellipseIn: CGRect(x: p.x - 4, y: p.y - 4, width: 8, height: 8))
                            context.fill(marker, with: .color(.white))
                            context.stroke(marker, with: .color(color), lineWidth: 2)
                        }
                    }
                }
            }
            .aspectRatio(1, contentMode: .fit)
            .frame(maxWidth: 430)
            .accessibilityHidden(true)
            if let meters = snapshot.estimatedMeters {
                RecapHeading(text: snapshot.distance(meters), size: 56)
                Text("Geschätzte Strecke zwischen besuchten Orten").schrift(.neben)
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 110), alignment: .leading)]) {
                ForEach(Array(snapshot.routes.enumerated()), id: \.element.id) { index, route in
                    HStack {
                        Circle().fill(colors[index % colors.count]).frame(width: 10, height: 10)
                        Text(route.label)
                    }
                    .schrift(.neben.semibold)
                }
            }
        }
        .padding(.vertical, Stitch.Space.s)
    }
}

/// Die Karte bleibt eine lokale Vorschau. Die Galerie verwendet dieselbe Momentaufnahme.
struct TripRecapCard: View {
    let snapshot: TripRecapSnapshot
    let root: URL
    var pictures: [UIImage?] = []
    @Environment(\.dynamicTypeSize) private var type

    private func picture(_ i: Int) -> some View {
        RecapPicture(photo: snapshot.photos[i], root: root, loaded: pictures.indices.contains(i) ? pictures[i] : nil)
    }

    /// Die Karte als Bild zum Verschicken sowie eine kompakte, quadratische Vorschau für das Teilen-Blatt.
    @MainActor static func images(of snapshot: TripRecapSnapshot, root: URL) async -> (card: Image?, preview: Image?) {
        var pictures: [UIImage?] = []
        for photo in snapshot.photos { pictures.append(await photo.load(root: root)) }
        guard !Task.isCancelled else { return (nil, nil) }
        let renderer = ImageRenderer(content: TripRecapCard(snapshot: snapshot, root: root, pictures: pictures)
            .frame(width: 402)
            .dynamicTypeSize(.large)
            .environment(\.colorScheme, .light))
        renderer.scale = 3
        let card = renderer.uiImage.map { Image(uiImage: $0) }
        let preview = previewImage(of: snapshot, pictures: pictures)
        return (card, preview)
    }

    @MainActor static func image(of snapshot: TripRecapSnapshot, root: URL) async -> Image? {
        await images(of: snapshot, root: root).card
    }

    @MainActor private static func previewImage(of snapshot: TripRecapSnapshot, pictures: [UIImage?]) -> Image? {
        let metrics = [
            snapshot.dayCount > 0 ? (snapshot.dayCount == 1 ? "1 Tag" : "\(snapshot.dayCount) Tage") : nil,
            snapshot.placeCount == 1 ? "1 Ort" : "\(snapshot.placeCount) Orte",
            snapshot.photoCount == 1 ? "1 Foto" : "\(snapshot.photoCount) Fotos"
        ].compactMap { $0 }.joined(separator: ", ")

        let preview = VStack(alignment: .leading, spacing: Stitch.Space.xs) {
            Group {
                if let first = pictures.compactMap({ $0 }).first {
                    Image(uiImage: first).resizable().scaledToFill()
                } else {
                    ReiseMotiv(destination: snapshot.destination, thumbnail: true)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 150)
            .clipped()
            .clipShape(RoundedRectangle(cornerRadius: Stitch.Radius.small, style: .continuous))

            Text(snapshot.title)
                .font(Font.custom("TimesNewRomanPSMT", size: 28))
                .lineLimit(2)
                .minimumScaleFactor(0.75)
            Text(metrics)
                .schrift(.neben.semibold)
                .foregroundStyle(Color(red: 0.25, green: 0.26, blue: 0.32))
                .lineLimit(2)
                .minimumScaleFactor(0.8)
        }
        .foregroundStyle(Color(red: 0.04, green: 0.06, blue: 0.13))
        .padding(Stitch.Space.m)
        .frame(width: 280, height: 280, alignment: .topLeading)
        .background(.white)
        .dynamicTypeSize(.large)
        .environment(\.colorScheme, .light)

        let renderer = ImageRenderer(content: preview)
        renderer.scale = 2
        return renderer.uiImage.map { Image(uiImage: $0) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Stitch.Space.xs) {
            if !snapshot.photos.isEmpty {
                HStack(spacing: 4) {
                    picture(0)
                    if snapshot.photos.count > 1 {
                        VStack(spacing: 4) {
                            ForEach(1..<snapshot.photos.count, id: \.self) { i in
                                picture(i)
                            }
                        }
                    }
                }
                .aspectRatio(1.46, contentMode: .fit)
                .background(Color(white: 0.88))
                .clipShape(RoundedRectangle(cornerRadius: 19))
            } else {
                ReiseMotiv(destination: snapshot.title)
                    .aspectRatio(1.46, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 19))
            }
            RecapHeading(text: snapshot.title, size: 48)
            if let dates = snapshot.dates { Text(dates).font(.subheadline.weight(.medium)) }
            Divider()
            let counts = type.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
                : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
            counts {
                if snapshot.dayCount > 0 { count(snapshot.dayCount, "Tag", "Tage") }
                count(snapshot.placeCount, "Ort", "Orte")
                count(snapshot.photoCount, "Foto", "Fotos")
            }
            let credits = snapshot.photos.compactMap(\.credit)
            if !credits.isEmpty {
                Text(credits.joined(separator: " · ")).font(.footnote)
            }
            // Wer die Karte geschickt bekommt, sieht, womit sie entstanden ist.
            Text("Gemacht mit Album")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color(red: 0.38, green: 0.38, blue: 0.42))
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .foregroundStyle(Color(red: 0.04, green: 0.06, blue: 0.13))
        .padding(16)
        .background(.white, in: RoundedRectangle(cornerRadius: 30, style: .continuous))
        .frame(maxWidth: 460)
    }

    private func count(_ value: Int, _ one: String, _ many: String) -> some View {
        let label = value == 1 ? one : many
        let number = Text("\(value)").font(.title2.bold())
        return Text("\(number)\n\(label)")
            .font(.subheadline)
            .lineSpacing(4)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityLabel("\(value) \(label)")
    }
}
