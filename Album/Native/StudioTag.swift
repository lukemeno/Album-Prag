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

    @ScaledMetric(relativeTo: .subheadline) private var timeWidth: CGFloat = 50
    @ScaledMetric(relativeTo: .title3) private var tileWidth: CGFloat = 56

    private var calendar: TripCalendar { clock?.calendar ?? store.tripCalendar }
    private var city: String { store.data.trip.destination?.nilIfEmpty ?? store.tripName }

    var body: some View {
        let day = selection.day(in: calendar)
        if let day {
            let stops = store.stops(for: day, calendar: calendar)
            ScrollView {
                VStack(alignment: .leading, spacing: Stitch.Space.m) {
                    dayHeader(day)
                    days(calendar.days, selected: day)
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
            }
            .scrollIndicators(.hidden)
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
                        Text(city).font(Stitch.Face.subheadline.weight(.semibold)).multilineTextAlignment(.leading)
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
                .font(ReiseStil.titel).tracking(-1.9).minimumScaleFactor(0.82)
                .accessibilityAddTraits(.isHeader)
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder private func days(_ values: [TripDay], selected: TripDay) -> some View {
        if values.count <= 5 && type < .xxLarge {
            HStack(spacing: 6) {
                ForEach(values) { day in dayButton(day, selected: selected) }
            }
        } else {
            ScrollViewReader { reader in
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 6) {
                        ForEach(values) { day in
                            dayButton(day, selected: selected)
                                .fixedSize().id(day)
                        }
                    }
                }
                .onChange(of: selected, initial: true) { _, value in
                    reader.scrollTo(value, anchor: .center)
                }
            }
        }
    }

    private func dayButton(_ day: TripDay, selected: TripDay) -> some View {
        Button { selection.select(day) } label: {
            VStack(spacing: 2) {
                Text(calendar.weekday(day)).font(.custom("Inter", size: 13, relativeTo: .footnote))
                Text("\(day.dayOfMonth)").font(.custom("Inter", size: 20, relativeTo: .title3).weight(.bold))
            }
            .padding(.vertical, Stitch.Space.xs)
            .padding(.horizontal, Stitch.Space.xs)
            .frame(minWidth: type >= .xxLarge ? min(tileWidth, 86) : 48, maxWidth: .infinity, minHeight: 64)
            .foregroundStyle(day == selected ? ReiseStil.papier : ReiseStil.tinte)
            .background(day == selected ? ReiseStil.tinte : ReiseStil.auswahl, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .accessibilityLabel(calendar.dayTitle(day))
        .accessibilityAddTraits(day == selected ? .isSelected : [])
        .accessibilityIdentifier("studio-day-\(day.rawValue)")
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
                        ForEach(lines) { line in
                            MapPolyline(coordinates: line.coordinates)
                                .stroke(ReiseStil.link, style: StrokeStyle(lineWidth: 3.5, lineCap: .round, dash: [1, 7]))
                        }
                        ForEach(Array(places.enumerated()), id: \.element.id) { index, place in
                            if let coordinate = place.coordinate {
                                Annotation(place.title, coordinate: coordinate) {
                                    node(index + 1, visited: place.visited, next: next == place.id, size: 32)
                                        .overlay(Circle().stroke(.white, lineWidth: 2))
                                        .shadow(color: .black.opacity(0.15), radius: 3, y: 2)
                                }
                                .annotationTitles(.hidden)
                            }
                        }
                    }
                    .mapStyle(.standard(elevation: .flat, emphasis: .muted, pointsOfInterest: .excludingAll))
                    .allowsHitTesting(false)
                } else {
                    StudioArtwork(destination: city, variant: 1)
                }
                HStack(alignment: .top) {
                    if !coordinates.isEmpty && !type.isAccessibilitySize {
                        Text(coordinates.count == 1 ? "1 Stopp" : "\(coordinates.count) Stopps")
                            .font(.custom("Inter", size: 13, relativeTo: .caption).weight(.medium))
                            .padding(.horizontal, Stitch.Space.s).padding(.vertical, 6)
                            .background(ReiseStil.papier.opacity(0.94), in: RoundedRectangle(cornerRadius: 18))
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
        .font(.custom("Inter", size: 16, relativeTo: .body).weight(.semibold))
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
                Text("Eure Route").font(.custom("Inter", size: 24, relativeTo: .title2).weight(.bold)).tracking(-0.6)
                    .accessibilityAddTraits(.isHeader)
                if !compact { Spacer() }
                addPlace(on: day)
            }
            if stops.isEmpty {
                Text("Dieser Tag ist noch frei. Fügt einen Ort hinzu oder lasst euch eine Route vorschlagen.")
                    .font(.custom("Inter", size: 16, relativeTo: .body))
                    .foregroundStyle(ReiseStil.sekundaer).padding(.vertical, 10)
            }
            ForEach(Array(stops.enumerated()), id: \.element.id) { index, stop in
                let place = stop.place
                let time = stop.arrivalMinute.map(SunArcScale.label) ?? stop.slot.capitalized
                let isNext = next == stop.id
                let leg = stop.walkingMinutes.map { "ca. \($0) Min. zu Fuß" }
                let walk = isNext ? stop.walkingMinutes.map { "\($0) Min. zu Fuß" } : leg
                let state = place.visited ? "Besucht" : [isNext ? "Als Nächstes" : place.category, walk]
                    .compactMap { $0?.nilIfEmpty }.joined(separator: isNext ? "\n" : " · ")
                Button { sheet = .detail(stop.id) } label: {
                    HStack(alignment: .top, spacing: Stitch.Space.xs) {
                        if !compact {
                            Text(time).font(Stitch.Face.subheadline.weight(.medium)).monospacedDigit()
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
                                Text(time).font(.custom("Inter", size: 15, relativeTo: .subheadline)).monospacedDigit()
                                    .foregroundStyle(ReiseStil.sekundaer)
                            }
                            Text(place.title)
                                .font(.custom("TimesNewRomanPSMT", size: 22, relativeTo: .title3))
                                .foregroundStyle(ReiseStil.tinte)
                                .fixedSize(horizontal: false, vertical: true)
                            if !state.isEmpty {
                                Text(state)
                                    .font(Stitch.Face.subheadline.weight(isNext ? .semibold : .regular))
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
                            RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Stitch.card)
                                .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(Stitch.line))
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
        .foregroundStyle(visited ? Color(red: 0.13, green: 0.35, blue: 0.28) : next ? ReiseStil.papier : ReiseStil.link)
        .frame(width: size, height: size)
        .background(visited ? Color(red: 0.80, green: 0.93, blue: 0.85) : next ? ReiseStil.link : ReiseStil.auswahl, in: Circle())
    }
}
