import SwiftUI

/// Ink, paper and lettering for the travel poster.
enum TravelPrint {
    static let ivory = Color(red: 1.00, green: 0.96, blue: 0.86)
    static let apricot = Color(red: 1.00, green: 0.76, blue: 0.52)
    static let vermilion = Stitch.dynamic(light: (160, 49, 26), dark: (255, 164, 125))

    static func title(_ size: CGFloat) -> Font {
        .system(size: size, weight: .black, design: .serif).italic()
    }
}

struct PosterTrip: View {
    let title: String
    let subtitle: String
    let top: CGFloat
    let width: CGFloat
    let namespace: Namespace.ID
    @Binding var day: TripDay?
    let openPlan: () -> Void
    @Environment(AlbumStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        VStack(spacing: 0) {
            cover
            if !store.tripCalendar.days.isEmpty { plan }
        }
    }

    private var cover: some View {
        let compact = store.tripCalendar.phase == .during
        let pictureDepth = compact ? 257 : min(396, max(290, width * 0.9 + 12))
        let destination = store.data.trip.destination?.nilIfEmpty ?? title
        return VStack(spacing: 1) {
            Text(title)
                .font(TravelPrint.title(54)).tracking(-1.6)
                .lineLimit(textSize.isAccessibilitySize ? nil : 2)
                .minimumScaleFactor(0.58)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("trip-poster-title")
            Text(subtitle)
                .font(Stitch.Face.subheadline.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)
        }
        .multilineTextAlignment(.center)
        .foregroundStyle(Stitch.midnight)
        .padding(.horizontal, 18)
        .padding(.top, top + 52)
        .frame(maxWidth: .infinity)
        .padding(.bottom, pictureDepth)
        .background {
            GeometryReader { proxy in
                let y = reduceMotion ? 0 : proxy.frame(in: .named("travel-scroll")).minY
                let pull = max(0, y)
                let height = proxy.size.height + pull
                TripIllustration(destination: destination, depth: pictureDepth)
                    .frame(width: proxy.size.width, height: height)
                    .offset(y: -pull)
            }
            .allowsHitTesting(false)
        }
        .overlay(alignment: .bottom) {
            TicketEdge().fill(Stitch.paper).frame(height: 9).allowsHitTesting(false)
        }
    }

    private var plan: some View {
        VStack(spacing: 5) {
            Button(action: openPlan) {
                HStack {
                    Text("Reiseplan").font(Stitch.Face.display(27)).tracking(-1)
                        .accessibilityAddTraits(.isHeader)
                    Spacer()
                    Image(systemName: "arrow.up.right").font(.headline)
                }.frame(minHeight: 44).contentShape(Rectangle())
            }
            .buttonStyle(JournalPress())
            .accessibilityLabel("Reiseplan, Tagesplan öffnen")
            .accessibilityIdentifier("native-open-dayplan")
            NativeDayTiles(selection: $day)
        }
        .foregroundStyle(Stitch.ink)
        .albumSource("plan", in: namespace, enabled: !reduceMotion)
        .padding(.horizontal, 22).padding(.top, 5).padding(.bottom, 14)
        .frame(maxWidth: 620)
    }
}

/// Extend the unprinted sky behind the title. Anchor the subject to the paper
/// edge so longer captions and the shorter in-trip layout keep a clear heading.
private struct TripIllustration: View {
    let destination: String
    let depth: CGFloat

    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width
            let h = proxy.size.height
            if let print = AtlasPrint.forDestination(destination) {
                let bleed = depth > w * 0.8 ? min(w * 0.07, max(0, w * 0.99 - depth)) : 0
                let captionEdge = (h - depth) / h
                let fade = min(0.13, 1 - captionEdge)
                ZStack(alignment: .bottom) {
                    Image(print.rawValue).resizable()
                        .frame(width: w, height: h)
                        .scaleEffect(2.6, anchor: .topLeading)
                    Image(print.rawValue).resizable().scaledToFill()
                        .frame(width: w, height: min(h, w * 1.25), alignment: .bottom)
                        .offset(y: bleed)
                        .frame(width: w, height: h, alignment: .bottom)
                        .mask {
                            LinearGradient(stops: [
                                .init(color: .clear, location: max(0, captionEdge - 0.14)),
                                .init(color: .black.opacity(0.17), location: captionEdge),
                                .init(color: .black, location: captionEdge + fade)
                            ], startPoint: .top, endPoint: .bottom)
                        }
                }
                .clipped()
            } else {
                JournalCover(seed: destination)
                    .overlay(alignment: .top) {
                        LinearGradient(colors: [TravelPrint.ivory.opacity(0.8), TravelPrint.ivory.opacity(0.62), .clear],
                                       startPoint: .top, endPoint: .bottom)
                            .frame(height: h - depth + 94)
                    }
            }
        }
        .accessibilityHidden(true)
    }
}

extension View {
    @ViewBuilder func albumSource(_ id: String, in namespace: Namespace.ID, enabled: Bool) -> some View {
        if #available(iOS 18, *), enabled { matchedTransitionSource(id: id, in: namespace) }
        else { self }
    }

    @ViewBuilder func albumZoom(_ id: String, in namespace: Namespace.ID, enabled: Bool) -> some View {
        if #available(iOS 18, *), enabled { navigationTransition(.zoom(sourceID: id, in: namespace)) }
        else { self }
    }
}
