import MapKit
import SwiftUI

struct StudioTag: View {
    @Binding var sheet: NativeSheet?
    let selection: TodaySelection
    let onHome: () -> Void
    let openMap: () -> Void

    @Environment(AlbumStore.self) private var store
    @Environment(\.tripClock) private var clock
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.verticalSizeClass) private var heightClass

    @State private var mapRegion: MKCoordinateRegion?
    @State private var mapWidth: CGFloat = 0
    @ScaledMetric(relativeTo: .subheadline) private var timeWidth: CGFloat = 50

    private var calendar: TripCalendar { clock?.calendar ?? store.tripCalendar }
    private var city: String { store.data.trip.destination?.nilIfEmpty ?? store.tripName }

    var body: some View {
        let day = selection.day(in: calendar)
        if let day {
            let stops = store.stops(for: day, calendar: calendar)
            ScrollView {
                VStack(alignment: .leading, spacing: Stitch.Space.m) {
                    dayHeader(day)
                    TodayDayStrip(selected: day, calendar: calendar, days: calendar.days,
                                  selection: selection, identifierPrefix: "studio-day")
                    let split = heightClass == .compact && !type.isAccessibilitySize
                    let route = split ? AnyLayout(HStackLayout(alignment: .top, spacing: Stitch.Space.m)) : AnyLayout(VStackLayout(spacing: Stitch.Space.m))
                    route {
                        routePreview(day: day, stops: stops)
                        timeline(day: day, stops)
                    }
                    Button("Tag bearbeiten", systemImage: "pencil") { sheet = .dayPlan(day) }
                        .buttonStyle(StitchButton(primary: true))
                        .accessibilityHint("Öffnet den Tagesplan, in dem ihr Orte verschieben und Zeiten ändern könnt")
                        .accessibilityIdentifier("studio-day-plan")
                }
                .padding(.horizontal, Stitch.Space.page)
                .padding(.top, Stitch.Space.xs)
                .padding(.bottom, Stitch.Space.l)
                .id(NachOben.anfang)
            }
            .modifier(NachOben())
            .scrollIndicators(.hidden)
            // Gescrollter Inhalt läuft unter der Statusleiste weich aus.
            .overlay(alignment: .top) { WeicherRand(edge: .top, height: 32) }
            .foregroundStyle(ReiseStil.tinte)
            .buttonStyle(.plain)
            .background(ReiseStil.papier.ignoresSafeArea())
        } else {
            TripIntro(title: "Wann geht’s los?", message: "Mit einem Zeitraum kannst du deine Ideen auf die Reisetage verteilen.", variant: 2) {
                dayHeader(nil).padding(.horizontal, Stitch.Space.page)
            } details: {
                EmptyView()
            } actions: {
                Button("Zeitraum festlegen", systemImage: "calendar") { sheet = .editTrip(focusDates: true) }
                    .buttonStyle(StitchButton(primary: true))
                    .accessibilityIdentifier("studio-day-edit")
            }
        }
    }

    private func dayHeader(_ day: TripDay?) -> some View {
        VStack(alignment: .leading, spacing: Stitch.Space.m) {
            HStack {
                Button(action: onHome) {
                    HStack(spacing: 6) {
                        Image(systemName: "chevron.left").font(.footnote.bold()).dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                        Text(city).schrift(.neben.semibold).multilineTextAlignment(.leading)
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .accessibilityHint("Öffnet die Reiseübersicht")
                .accessibilityIdentifier("trip-back-library")
                Spacer()
                Button { sheet = .sharing } label: { StudioPeople().frame(minWidth: 44, minHeight: 44).contentShape(Rectangle()) }
                    .accessibilityLabel("Reisegruppe und Einladungen")
            }
            Text(day.map { calendar.weekday($0, style: .wide) } ?? "Tagesplan")
                .schrift(.seitentitel).minimumScaleFactor(0.82)
                .accessibilityAddTraits(.isHeader)
        }
        .buttonStyle(.plain)
    }

    private func routePreview(day: TripDay?, stops: [PlanStop]) -> some View {
        let places = stops.map(\.place)
        let coordinates = places.compactMap(\.coordinate)
        let lines = day.map { MapDayRoute(day: $0, ordered: places).lines } ?? []
        let next = stops.first { !$0.place.visited }?.id
        let target = coordinates.isEmpty ? [clock?.destination].compactMap { $0 } : coordinates
        let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)
        return Button(action: openMap) {
            ZStack(alignment: .topTrailing) {
                if let rect = TripMapView.initialCameraRect(for: target) {
                    Map(position: .constant(.rect(rect)), interactionModes: []) {
                        RouteDots(lines: lines, region: mapRegion, width: mapWidth)
                        ForEach(Array(places.enumerated()), id: \.element.id) { index, place in
                            if let coordinate = place.coordinate {
                                Annotation(place.title, coordinate: coordinate) {
                                    node(index + 1, visited: place.visited, next: next == place.id, size: 32)
                                        .overlay(Circle().stroke(.white, lineWidth: 2))
                                        .stitchElevation(.pinned)
                                }
                                .annotationTitles(.hidden)
                            }
                        }
                    }
                    .mapStyle(.standard(elevation: .flat, emphasis: .muted, pointsOfInterest: .excludingAll))
                    .onMapCameraChange(frequency: .onEnd) { mapRegion = $0.region }
                    .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { mapWidth = $0 }
                    .allowsHitTesting(false)
                } else {
                    StudioArtwork(destination: city, variant: 1)
                }
                HStack(alignment: .top) {
                    if !coordinates.isEmpty && !type.isAccessibilitySize {
                        Text(coordinates.count == 1 ? "1 Stopp" : "\(coordinates.count) Stopps")
                            .schrift(.klein)
                            .padding(.horizontal, Stitch.Space.s).padding(.vertical, 6)
                            .background(ReiseStil.papier.opacity(0.94), in: Capsule())
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                        .font(.system(size: 15, weight: .semibold)).frame(width: 36, height: 36)
                        .background(ReiseStil.papier.opacity(0.92), in: Circle())
                }
                .padding(12)
                .allowsHitTesting(false)
            }
            .frame(maxWidth: .infinity).frame(height: 211)
            .contentShape(shape)
            .clipShape(shape)
            .foregroundStyle(ReiseStil.tinte)
        }
        .accessibilityLabel("Karte öffnen")
        .accessibilityValue(coordinates.count == 1 ? "1 Stopp" : "\(coordinates.count) Stopps")
        .accessibilityHint(coordinates.count > 1 ? "Die gepunktete Linie zeigt die Reihenfolge der Stopps." : "Zeigt die Orte der Reise.")
        .accessibilityIdentifier("studio-day-map")
    }

    /// Offene Ideen oder ein neuer Ort, in beiden Fällen für den gewählten Tag.
    private func addPlace(on day: TripDay) -> some View {
        let newPlace = {
            var place = Place(title: "", author: store.me)
            place.plannedDate = day
            place.franked = true
            place.planningSchemaVersion = 2
            sheet = .add(place)
        }
        return Group {
            if store.inbox.isEmpty {
                Button("Ort ergänzen", action: newPlace)
            } else {
                Menu("Ort ergänzen") {
                    Button("Neuer Ort", systemImage: "plus", action: newPlace)
                    Section("Offene Ideen") {
                        ForEach(store.inbox) { idea in
                            Button(idea.title) { store.assign(idea, toDate: day) }
                        }
                    }
                }
            }
        }
        .schrift(.text.semibold)
        .foregroundStyle(ReiseStil.link)
        .tint(ReiseStil.link)
        .frame(minHeight: 44)
        .accessibilityIdentifier("studio-day-add")
    }

    private func timeline(day: TripDay, _ stops: [PlanStop]) -> some View {
        let next = stops.first { !$0.place.visited }?.id
        let compact = type >= .xxLarge
        let layout = compact ? AnyLayout(VStackLayout(alignment: .leading, spacing: Stitch.Space.xxs)) : AnyLayout(HStackLayout())
        return VStack(alignment: .leading, spacing: 0) {
            layout {
                Text("Eure Route").schrift(.titel)
                    .accessibilityAddTraits(.isHeader)
                if !compact { Spacer() }
                addPlace(on: day)
            }
            if stops.isEmpty {
                Text("Dieser Tag ist noch frei. Fügt einen Ort hinzu oder lasst euch eine Route vorschlagen.")
                    .schrift(.text)
                    .foregroundStyle(ReiseStil.sekundaer).padding(.vertical, 10)
            }
            ForEach(Array(stops.enumerated()), id: \.element.id) { index, stop in
                let place = stop.place
                let time = stop.arrivalMinute.map(SunArcScale.label) ?? stop.slot.capitalized
                let isNext = next == stop.id
                let leg = stop.walkingMinutes.map { "ca. \($0) Min. zu Fuß" }
                let walk = isNext ? stop.walkingMinutes.map { "\($0) Min. zu Fuß" } : leg
                let state = place.visited ? "Besucht" : [isNext ? "Als Nächstes" : place.category, walk]
                    .compactMap { $0?.nilIfEmpty }.joined(separator: "\n")
                Button { sheet = .detail(stop.id) } label: {
                    HStack(alignment: .top, spacing: Stitch.Space.xs) {
                        if !compact {
                            Text(time).schrift(.neben).monospacedDigit()
                                .frame(width: timeWidth, alignment: .leading)
                                .frame(minHeight: 25, alignment: .leading)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        GeometryReader { proxy in
                            if index < stops.count - 1 {
                                Path { path in
                                    path.move(to: CGPoint(x: 12.5, y: 25))
                                    path.addLine(to: CGPoint(x: 12.5, y: proxy.size.height + 32))
                                }
                                .stroke(ReiseStil.sekundaer.opacity(0.45), style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [1, 5]))
                            }
                            node(index + 1, visited: place.visited, next: isNext, size: 25)
                        }
                        .frame(width: 25)
                        VStack(alignment: .leading, spacing: 4) {
                            if compact {
                                Text(time).schrift(.neben).monospacedDigit()
                                    .foregroundStyle(ReiseStil.sekundaer)
                            }
                            Text(place.title)
                                .schrift(.ort)
                                .foregroundStyle(ReiseStil.tinte)
                                .ohneWortbruch(place.title)
                                .fixedSize(horizontal: false, vertical: true)
                            if !state.isEmpty {
                                Text(state)
                                    .schrift(isNext ? .neben.semibold : .neben)
                                    .foregroundStyle(isNext ? ReiseStil.link : ReiseStil.sekundaer)
                            }
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right").font(.footnote.weight(.medium)).foregroundStyle(ReiseStil.sekundaer)
                            .frame(height: 25)
                    }
                    .multilineTextAlignment(.leading)
                    .padding(Stitch.Space.s)
                    .background {
                        if isNext {
                            RoundedRectangle(cornerRadius: Stitch.Radius.card, style: .continuous).fill(Stitch.card)
                                .overlay(RoundedRectangle(cornerRadius: Stitch.Radius.card).strokeBorder(Stitch.line))
                        }
                    }
                    .contentShape(Rectangle())
                }
                .padding(.vertical, Stitch.Space.xxs)
                .accessibilityIdentifier("studio-stop-\(stop.id)")
            }
        }
    }

    private func node(_ number: Int, visited: Bool, next: Bool, size: CGFloat) -> some View {
        Group {
            if visited { Image(systemName: "checkmark") }
            else { Text("\(number)") }
        }
        .font(.system(size: size * 0.48, weight: .semibold))
        .foregroundStyle(visited ? Stitch.Stamp.ink : next ? ReiseStil.papier : ReiseStil.link)
        .frame(width: size, height: size)
        .background(visited ? Stitch.Stamp.mint : next ? ReiseStil.link : ReiseStil.auswahl, in: Circle())
    }
}
