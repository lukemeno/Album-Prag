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

    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var mapRegion: MKCoordinateRegion?
    @State private var mapWidth: CGFloat = 0
    @State private var ordering = false
    @State private var proposing = false
    /// Der ganze Plan zum Verschicken. Wird nur bei geänderten Orten neu gebaut.
    @State private var share: TripShare?
    @ScaledMetric(relativeTo: .subheadline) private var timeWidth: CGFloat = 50

    private var calendar: TripCalendar { clock?.calendar ?? store.tripCalendar }
    private var city: String { store.data.trip.destination?.nilIfEmpty ?? store.tripName }
    private var compact: Bool { type >= .xxLarge }

    var body: some View {
        if let day = selection.day(in: calendar) {
            let stops = store.stops(for: day, calendar: calendar)
            Group {
                if ordering && stops.count > 1 { orderList(day: day, stops) } else { overview(day: day, stops) }
            }
            .tabAktion { mainAction(stops, day: day) }
            // Gescrollter Inhalt läuft unter der Statusleiste weich aus.
            // Nicht höher als der Abstand über dem Kopf, sonst verblasst der Titel.
            .overlay(alignment: .top) { WeicherRand(edge: .top, height: ordering ? 0 : Stitch.Space.xs) }
            .foregroundStyle(ReiseStil.tinte)
            .buttonStyle(.plain)
            .background(ReiseStil.papier.ignoresSafeArea())
            .onChange(of: day) { ordering = false }
            .task(id: store.data.places) { share = store.sharedPlan }
            .sheet(isPresented: $proposing) { DayPlanPreview() }
        } else {
            TripIntro(title: "Wann geht’s los?", message: "Mit einem Zeitraum kannst du deine Ideen auf die Reisetage verteilen.", variant: 2) {
                TabHeader(title: "Tag", subtitle: "Reisedaten noch offen", onBack: onHome) { KopfPersonen { sheet = .sharing } }
            } details: {
                EmptyView()
            } actions: {
                Button("Zeitraum festlegen", systemImage: "calendar") { sheet = .editTrip(focusDates: true) }
                    .buttonStyle(StitchButton(primary: true))
                    .accessibilityIdentifier("studio-day-edit")
            }
        }
    }

    // MARK: Übersicht

    private func overview(day: TripDay, _ stops: [PlanStop]) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header(day: day, stops)
                VStack(alignment: .leading, spacing: Stitch.Space.m) {
                    dayStrip(day)
                    let split = heightClass == .compact && !type.isAccessibilitySize
                    let route = split ? AnyLayout(HStackLayout(alignment: .top, spacing: Stitch.Space.m)) : AnyLayout(VStackLayout(spacing: Stitch.Space.m))
                    route {
                        routePreview(day: day, stops: stops)
                        TagesInhalt(day: day, forward: selection.forward) { timeline(stops, day: day) }
                    }
                    .wischtTage(calendar.days, selected: day) { day in
                        Haptik.auswahl()
                        selection.go(to: day, in: calendar)
                    }
                    if let share, !stops.isEmpty {
                        TripShareButton(share: share)
                            .buttonStyle(TextActionButton(tint: ReiseStil.link))
                            .frame(maxWidth: .infinity)
                    }
                }
                .padding(.horizontal, Stitch.Space.page)
                .padding(.bottom, Stitch.Space.l)
            }
            .id(NachOben.anfang)
        }
        .modifier(NachOben())
        .scrollIndicators(.hidden)
    }

    private func header(day: TripDay, _ stops: [PlanStop]) -> some View {
        let count = stops.count == 1 ? "1 Ort" : "\(stops.count) Orte"
        return TabHeader(title: calendar.weekday(day, style: .wide),
                         subtitle: "\(calendar.dayMonth(day)), \(stops.isEmpty ? "noch frei" : count)", onBack: onHome) {
            if stops.count > 1 {
                Button(ordering ? "Fertig" : "Ordnen") {
                    Haptik.auswahl()
                    withAnimation(reduceMotion ? nil : .smooth(duration: 0.3)) { ordering.toggle() }
                }
                .buttonStyle(KopfTextButton())
                .accessibilityHint(ordering ? "Zeigt den Tag wieder mit Karte" : "Reihenfolge der Orte ändern")
                .accessibilityIdentifier("studio-day-plan")
            }
        }
    }

    private func dayStrip(_ day: TripDay) -> some View {
        TodayDayStrip(selected: day, calendar: calendar, days: calendar.days,
                      selection: selection, identifierPrefix: "studio-day")
            .fixedSize(horizontal: false, vertical: true)
    }

    private var planButton: some View {
        Button("Tagesplan vorschlagen", systemImage: "wand.and.stars") { proposing = true }
            .accessibilityHint("Zeigt einen Vorschlag für alle Reisetage. Erst Übernehmen speichert den Plan.")
            .accessibilityIdentifier("native-dayplan-propose")
    }

    /// Derselbe nächste Halt wie auf der Reise-Seite. Die Uhrzeit zählt nur am heutigen Tag.
    private func nextStop(_ stops: [PlanStop], day: TripDay) -> PlanStop? {
        stops.nextOpen(at: day == calendar.todayInTrip ? clock?.minute : nil)
    }

    @ViewBuilder private func mainAction(_ stops: [PlanStop], day: TripDay) -> some View {
        if stops.isEmpty || ordering {
            planButton.buttonStyle(StitchButton(primary: true))
        } else if stops.allSatisfy(\.place.visited) {
            // Der Tag ist geschafft. Zu planen gibt es nichts mehr, jetzt zählen die Bilder.
            Button("Fotos vom Tag hinzufügen", systemImage: "camera") { sheet = .memories }
                .buttonStyle(StitchButton(primary: true))
                .accessibilityIdentifier("studio-day-photos")
        } else {
            planButton.buttonStyle(TextActionButton(tint: ReiseStil.link))
            if let next = nextStop(stops.filter { $0.place.coordinate != nil }, day: day) {
                RouteKnopf(place: next.place).accessibilityIdentifier("studio-day-route")
            } else {
                Button("Karte öffnen", systemImage: "map", action: openMap)
                    .buttonStyle(StitchButton(primary: true))
            }
        }
    }

    // MARK: Karte

    private func routePreview(day: TripDay, stops: [PlanStop]) -> some View {
        let places = stops.map(\.place)
        let coordinates = places.compactMap(\.coordinate)
        let next = nextStop(stops, day: day)?.id
        let target = coordinates.isEmpty ? [clock?.destination].compactMap { $0 } : coordinates
        let shape = RoundedRectangle(cornerRadius: Stitch.Radius.card, style: .continuous)
        return Button(action: openMap) {
            ZStack(alignment: .topTrailing) {
                if let rect = TripMapView.initialCameraRect(for: target) {
                    Map(position: .constant(.rect(rect)), interactionModes: []) {
                        RouteDots(lines: MapDayRoute(day: day, ordered: places).lines, region: mapRegion, width: mapWidth)
                        ForEach(Array(places.enumerated()), id: \.element.id) { index, place in
                            if let coordinate = place.coordinate {
                                Annotation(place.title, coordinate: coordinate) {
                                    HaltKreis(number: index + 1, visited: place.visited, next: next == place.id)
                                        .overlay(Circle().inset(by: -2).stroke(Stitch.card, lineWidth: 3))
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
                Image(systemName: "arrow.up.left.and.arrow.down.right")
                    .schrift(.neben.semibold)
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .frame(width: 36, height: 36)
                    .background(Stitch.card, in: Circle())
                    .padding(Stitch.Space.s)
                    .allowsHitTesting(false)
            }
            .frame(maxWidth: .infinity).frame(height: 164)
            .contentShape(shape)
            .clipShape(shape)
            .foregroundStyle(ReiseStil.tinte)
        }
        .buttonStyle(KartenDruck())
        .accessibilityLabel("Karte öffnen")
        .accessibilityValue(coordinates.count == 1 ? "1 Stopp" : "\(coordinates.count) Stopps")
        .accessibilityHint(coordinates.count > 1 ? "Die gepunktete Linie zeigt die Reihenfolge der Stopps." : "Zeigt die Orte der Reise.")
        .accessibilityIdentifier("studio-day-map")
    }

    // MARK: Zeitstrang

    private func timeline(_ stops: [PlanStop], day: TripDay) -> some View {
        let next = nextStop(stops, day: day)?.id
        return VStack(alignment: .leading, spacing: 0) {
            if stops.isEmpty {
                Text("Dieser Tag ist noch frei. Fügt mit dem Plus einen Ort hinzu oder lasst euch eine Route vorschlagen.")
                    .schrift(.text)
                    .foregroundStyle(ReiseStil.sekundaer)
            }
            ForEach(Array(stops.enumerated()), id: \.element.id) { index, stop in
                Button { sheet = .detail(stop.id) } label: {
                    row(stop, number: index + 1, isNext: next == stop.id,
                        walk: index + 1 < stops.count ? stops[index + 1].fussweg : nil, isLast: index + 1 == stops.count)
                }
                .buttonStyle(ZeilenDruck())
                .accessibilityIdentifier("studio-stop-\(stop.id)")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func status(_ stop: PlanStop, isNext: Bool) -> String {
        stop.place.visited ? "Besucht" : isNext ? "Als Nächstes" : stop.place.category
    }

    /// Uhrzeit, Nummer mit gepunktetem Weg, Name und Bild. Der Fußweg steht zwischen zwei Halten.
    private func row(_ stop: PlanStop, number: Int, isNext: Bool, walk: String?, isLast: Bool) -> some View {
        HStack(alignment: .top, spacing: Stitch.Space.s) {
            if !compact {
                Text(stop.uhrzeit).schrift(.neben.semibold).monospacedDigit()
                    .frame(width: timeWidth, alignment: .leading)
                    .padding(.top, Stitch.Space.xxs)
            }
            VStack(spacing: Stitch.Space.xxs) {
                HaltKreis(number: number, visited: stop.place.visited, next: isNext)
                if !isLast { WegPunkte() }
            }
            VStack(alignment: .leading, spacing: 0) {
                if compact {
                    Text(stop.uhrzeit).schrift(.neben.semibold).monospacedDigit()
                }
                Text(stop.place.title).schrift(.ort).ohneWortbruch(stop.place.title)
                Text([status(stop, isNext: isNext), stop.note].compactMap { $0?.nilIfEmpty }.joined(separator: ", "))
                    .schrift(isNext ? .klein.semibold : .klein)
                    .foregroundStyle(isNext ? ReiseStil.link : ReiseStil.sekundaer)
                if !isLast {
                    Group {
                        if let walk { Label(walk, systemImage: "figure.walk").foregroundStyle(ReiseStil.sekundaer) } else { Color.clear.frame(height: 1) }
                    }
                    .schrift(.klein)
                    .padding(.vertical, Stitch.Space.m)
                }
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            if !compact {
                ReiseOrtsbild(place: stop.place, root: store.root)
                    .frame(width: 52, height: 52)
                    .clipShape(RoundedRectangle(cornerRadius: Stitch.Radius.small, style: .continuous))
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .foregroundStyle(ReiseStil.tinte)
        .contentShape(Rectangle())
    }

    // MARK: Ordnen

    /// Derselbe Screen mit Ziehgriffen. Pfeile gibt es nur, wo Ziehen schwerfällt: mit VoiceOver und sehr großer Schrift.
    private func orderList(day: TripDay, _ stops: [PlanStop]) -> some View {
        VStack(spacing: 0) {
            header(day: day, stops)
            dayStrip(day).padding(.horizontal, Stitch.Space.page)
            List {
                ForEach(Array(stops.enumerated()), id: \.element.id) { index, stop in
                    HStack(spacing: Stitch.Space.s) {
                        HaltKreis(number: index + 1, visited: stop.place.visited)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(stop.place.title).schrift(.ort).ohneWortbruch(stop.place.title)
                            Text([stop.uhrzeit, stop.note].compactMap { $0?.nilIfEmpty }.joined(separator: ", "))
                                .schrift(.klein).foregroundStyle(ReiseStil.sekundaer).monospacedDigit()
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        if voiceOver || type.isAccessibilitySize {
                            moveButton(stop, up: true, at: index, in: stops, day: day)
                            moveButton(stop, up: false, at: index, in: stops, day: day)
                        }
                    }
                    .padding(.vertical, Stitch.Space.xs)
                    .listRowBackground(Stitch.card)
                    .listRowInsets(EdgeInsets(top: 0, leading: Stitch.Space.m, bottom: 0, trailing: Stitch.Space.m))
                    .accessibilityIdentifier("dayplan-row-\(stop.id)")
                }
                .onMove { source, target in
                    var ids = stops.map(\.id)
                    ids.move(fromOffsets: source, toOffset: target)
                    store.reorder(date: day, ids: ids)
                }
            }
            .environment(\.editMode, .constant(.active))
            .contentMargins(.horizontal, Stitch.Space.page, for: .scrollContent)
            .contentMargins(.top, Stitch.Space.m, for: .scrollContent)
            .scrollContentBackground(.hidden)
            .scrollBounceBehavior(.basedOnSize)
        }
    }

    @ViewBuilder private func moveButton(_ stop: PlanStop, up: Bool, at index: Int, in stops: [PlanStop], day: TripDay) -> some View {
        let target = up ? index - 1 : index + 1
        if stops.indices.contains(target) {
            Button {
                var ids = stops.map(\.id)
                ids.swapAt(index, target)
                Haptik.auswahl()
                withAnimation(reduceMotion ? nil : Stitch.Motion.panel) { store.reorder(date: day, ids: ids) }
            } label: {
                Image(systemName: up ? "arrow.up" : "arrow.down").font(.subheadline.weight(.semibold))
                    .frame(width: Stitch.Size.touch, height: Stitch.Size.touch).contentShape(Rectangle())
            }
            .accessibilityLabel("\(stop.place.title) \(up ? "nach oben" : "nach unten") verschieben")
            .accessibilityIdentifier("dayplan-\(up ? "up" : "down")-\(stop.id)")
        }
    }
}
