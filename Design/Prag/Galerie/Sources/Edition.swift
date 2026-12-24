import SwiftUI
import MapKit
import ImageIO

private enum EditionArtwork {
    static let cache = NSCache<NSString, UIImage>()

    static func image(_ file: String, thumbnail: Bool) -> UIImage? {
        let pixels = thumbnail ? 640 : 2000
        let key = "\(pixels)-\(file)" as NSString
        if let result = cache.object(forKey: key) { return result }
        let url = Bundle.main.bundleURL.appendingPathComponent(file)
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: pixels
        ]
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
        else { return nil }
        let result = UIImage(cgImage: cg)
        cache.setObject(result, forKey: key, cost: cg.bytesPerRow * cg.height)
        return result
    }
}

enum Edition: Int, CaseIterable, Identifiable {
    case vesper, hotel, film, garden, vinyl, fan, post, compass, prism, twilight
    var id: Int { rawValue }

    var name: String {
        switch self {
        case .vesper: "Abendrot"
        case .hotel: "Grand Hôtel"
        case .film: "Kontaktbogen"
        case .garden: "Herbarium"
        case .vinyl: "Vinyl"
        case .fan: "Fächer"
        case .post: "Luftpost"
        case .compass: "Meridian"
        case .prism: "Prisma"
        case .twilight: "Blaue Stunde"
        }
    }

    var colors: (paper: Int, ink: Int, highlight: Int) {
        switch self {
        case .vesper: (0x321620, 0xfff0d7, 0xffaa74)
        case .hotel: (0x082e29, 0xffebc3, 0xe7bd74)
        case .film: (0xf2eee3, 0x1c1b19, 0xc53513)
        case .garden: (0xffe6de, 0x601b36, 0x982945)
        case .vinyl: (0x17181b, 0xf4f3ea, 0xd8ff54)
        case .fan: (0x951921, 0xfff1d6, 0xffce81)
        case .post: (0xd6e6fa, 0x123e7a, 0xb7351b)
        case .compass: (0x062f40, 0xf8f2dc, 0x88e9d8)
        case .prism: (0xf4f0e2, 0x1428bf, 0x1428bf)
        case .twilight: (0x101931, 0xf6f5ff, 0xc0bafd)
        }
    }

    var dark: Bool { [.vesper, .hotel, .vinyl, .fan, .compass, .twilight].contains(self) }
}

struct EditionGrid: View {
    let trip: Destination

    var body: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 19) {
            ForEach(Edition.allCases) { edition in
                NavigationLink(value: names.count + edition.id) {
                    VStack(alignment: .leading, spacing: 8) {
                        EditionCover(edition: edition, trip: trip)
                            .clipShape(.rect(cornerRadius: 16))
                            .overlay { RoundedRectangle(cornerRadius: 16).stroke(.primary.opacity(0.08)) }
                        Text(edition.name).font(.subheadline.weight(.semibold))
                    }
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("edition-" + asset(edition.id))
            }
        }
        .padding(16)
    }
}

// Render the live composition once so its controls stay out of the gallery's accessibility tree.
private struct EditionCover: View {
    let edition: Edition
    let trip: Destination
    @State private var cover: UIImage?

    var body: some View {
        Color(rgb: edition.colors.paper)
            .aspectRatio(0.79, contentMode: .fit)
            .overlay {
                if let cover { Image(uiImage: cover).resizable() }
            }
            .accessibilityHidden(true)
            .task(id: trip.title) { @MainActor in
                let poster = EditionView(edition: edition, trip: trip, thumbnail: true)
                    .frame(width: 400, height: 400 / 0.79, alignment: .top)
                    .clipped()
                let renderer = ImageRenderer(content: poster)
                renderer.scale = 1.5
                cover = renderer.uiImage
            }
    }
}

struct EditionView: View {
    let edition: Edition
    let trip: Destination
    var thumbnail = false
    @Environment(\.dismiss) var dismiss
    @Environment(\.accessibilityReduceMotion) var reduce
    @State var day = 1
    @State var stop = 0
    @State var route = false
    @State var visited = Set<Int>()
    @GestureState var pull: CGFloat = 0
    @GestureState var finger: CGPoint?
    @Namespace var selection

    var paper: Color { Color(rgb: edition.colors.paper) }
    var ink: Color { Color(rgb: edition.colors.ink) }
    var highlight: Color { Color(rgb: edition.colors.highlight) }
    var resting: Animation? { reduce ? nil : .spring(duration: 0.4, bounce: 0.12) }
    var places: [Int] { (0..<3).map { (day + trip.sights.count - 1 + $0) % trip.sights.count } }
    var current: Destination.Place { sight(stop) }
    var dayName: String { ["Sonntag", "Montag", "Dienstag", "Mittwoch", "Donnerstag", "Freitag"][day] }
    var date: String { "\(dayName), \(day + 4). Oktober" }
    func sight(_ index: Int) -> Destination.Place { trip.sights[places[index]] }
    func time(_ index: Int) -> String { ["09:00", "11:00", "15:00"][index] }
    func selectDay(_ value: Int) {
        guard value != day, (0..<6).contains(value) else { return }
        withAnimation(resting) { day = value; stop = 0 }
    }
    func selectStop(_ value: Int) {
        guard (0..<3).contains(value) else { return }
        withAnimation(resting) { stop = value }
    }

    var body: some View {
        if thumbnail {
            composition(width: 400, height: 760)
                .frame(width: 400, height: 760)
                .foregroundStyle(ink)
                .background(paper)
                .buttonStyle(.plain)
        } else {
            detail
        }
    }

    private var detail: some View {
        GeometryReader { geo in
            let height = max(710, geo.size.height)
            ScrollView {
                composition(width: geo.size.width, height: height)
                    .frame(width: geo.size.width, height: height)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollIndicators(.hidden)
        }
        .buttonStyle(.plain)
        .foregroundStyle(ink)
        .background(paper.ignoresSafeArea())
        .preferredColorScheme(edition.dark ? .dark : .light)
        .toolbar(.hidden, for: .navigationBar)
        .sensoryFeedback(.selection, trigger: day)
        .sensoryFeedback(.selection, trigger: stop)
        .sensoryFeedback(.impact(weight: .light), trigger: visited)
        .sheet(isPresented: $route) {
            GalleryMap(trip: trip, places: places, stop: $stop, bg: paper, ink: ink, accent: highlight)
        }
    }

    @ViewBuilder func composition(width w: CGFloat, height h: CGFloat) -> some View {
        switch edition {
        case .vesper: vesper(w, h)
        case .hotel: hotel(w, h)
        case .film: film(w, h)
        case .garden: garden(w, h)
        case .vinyl: vinyl(w, h)
        case .fan: fan(w, h)
        case .post: post(w, h)
        case .compass: compass(w, h)
        case .prism: prism(w, h)
        case .twilight: twilight(w, h)
        }
    }

    func scene(_ number: Int, zoom: CGFloat = 1, pan: CGFloat = 0) -> some View {
        GeometryReader { geo in
            if trip.artwork == .map && !thumbnail {
                Map(interactionModes: []) {
                    ForEach(places, id: \.self) { i in
                        Marker(trip.sights[i].name, coordinate: trip.sights[i].coordinate).tint(.orange)
                    }
                }
                .id(day)
                .allowsHitTesting(false)
            } else if trip.artwork == .map {
                Image(systemName: "map.fill").resizable().scaledToFit().padding(24)
                    .frame(maxWidth: .infinity, maxHeight: .infinity).background(ink.opacity(0.12))
            } else if let artwork = EditionArtwork.image(
                trip.artwork == .coast ? "Coast.png" : String(format: "%02d.jpg", number),
                thumbnail: thumbnail
            ) {
                Image(uiImage: artwork)
                    .resizable().scaledToFill()
                    .frame(width: geo.size.width, height: geo.size.height)
                    .scaleEffect(zoom).offset(x: reduce ? 0 : pan)
            }
        }
        .clipped().allowsHitTesting(false).accessibilityHidden(true)
    }

    func bar<Title: View>(@ViewBuilder title: () -> Title) -> some View {
        HStack(spacing: 0) {
            Button { dismiss() } label: {
                Image(systemName: "square.grid.2x2").frame(width: 44, height: 44)
            }.accessibilityLabel("Galerie")
            title().frame(maxWidth: .infinity).lineLimit(1).minimumScaleFactor(0.65)
            Button { route = true } label: {
                Image(systemName: "map").frame(width: 44, height: 44)
            }.accessibilityLabel("Route auf der Karte")
        }
        .font(.system(size: 18, weight: .medium))
        .padding(.horizontal, 12)
    }

    func caption(_ text: String, size: CGFloat = 11) -> some View {
        Text(text.uppercased()).font(.system(size: size, weight: .semibold, design: .monospaced))
            .tracking(1.6).lineLimit(1).minimumScaleFactor(0.68)
    }

    func title(_ font: Font, uppercase: Bool = false) -> some View {
        Text(uppercase ? trip.title.uppercased() : trip.title).font(font)
            .lineLimit(1).minimumScaleFactor(0.21).allowsTightening(true)
    }

    func dayButton<Label: View>(_ n: Int, @ViewBuilder label: () -> Label) -> some View {
        Button { selectDay(n) } label: {
            label().contentShape(Rectangle())
        }
        .accessibilityLabel("\(n + 4). Oktober")
        .accessibilityAddTraits(n == day ? .isSelected : [])
    }

    func stopButton<Label: View>(_ n: Int, @ViewBuilder label: () -> Label) -> some View {
        Button { selectStop(n) } label: {
            label().contentShape(Rectangle())
        }
        .accessibilityLabel(time(n) + " " + sight(n).name)
        .accessibilityIdentifier("halt-\(n)")
        .accessibilityAddTraits(n == stop ? .isSelected : [])
    }

    func visit(_ n: Int) -> some View {
        let key = day * 3 + n
        let checked = visited.contains(key)
        return Button {
            withAnimation(resting) {
                if checked { visited.remove(key) } else { visited.insert(key) }
            }
        } label: {
            Image(systemName: checked ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 20, weight: .light))
                .foregroundStyle(checked ? highlight : ink.opacity(0.55))
                .contentTransition(.symbolEffect(.replace))
                .frame(width: 44, height: 44)
        }
        .accessibilityLabel(sight(n).name + (checked ? ", Besuch zurücknehmen" : ", als besucht markieren"))
    }

    func days(_ font: Font, square: Bool = false) -> some View {
        HStack(spacing: 0) {
            ForEach(0..<6) { n in
                dayButton(n) {
                    Text("\(n + 4)").font(font)
                        .foregroundStyle(day == n ? paper : ink)
                        .frame(maxWidth: .infinity).frame(height: 46)
                        .background {
                            if n == day {
                                RoundedRectangle(cornerRadius: square ? 3 : 24)
                                    .fill(highlight).frame(width: 42, height: 42)
                                    .matchedGeometryEffect(id: "date", in: selection)
                            }
                        }
                }
            }
        }
    }

    func advanceDay() -> some Gesture {
        DragGesture(minimumDistance: 10, coordinateSpace: .global)
            .updating($pull) { value, state, _ in
                if abs(value.translation.width) > abs(value.translation.height) {
                    state = min(110, max(-110, value.translation.width))
                }
            }
            .onEnded { v in
                guard abs(v.translation.width) > abs(v.translation.height) else { return }
                let x = v.predictedEndTranslation.width
                if abs(x) > 54 { selectDay(day + (x < 0 ? 1 : -1)) }
            }
    }
}
