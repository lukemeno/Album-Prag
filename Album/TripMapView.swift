import SwiftUI
import MapKit

struct TripMapView: View {
    @Environment(AlbumStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.tripClock) private var clock
    @Environment(\.tageslichtPalette) private var palette
    var onRainPlan: (() -> Void)? = nil
    var requestedDay: TripDay? = nil
    var openIdea: ((String) -> Void)? = nil
    @Namespace private var drawerMorph
    @State private var selectedDay: TripDay?
    @State private var routes: [MapDayRoute] = []
    @State private var routeRevision = 0
    @State private var drawnDays = Set<TripDay>()
    @State private var partialLines: [MapDayRoute.Line]?
    @State private var pendingPins = Set<String>()
    @State private var drawingTask: Task<Void, Never>?
    @State private var mapSize = CGSize.zero
    @State private var camera: MapCameraPosition = .automatic
    @State private var visibleRegion: MKCoordinateRegion?
    @State private var selectedID: String?
    @State private var selectionRequest = 0
    @State private var detail: Place?
    @State private var clusterSelection: MapPinGroup?
    @State private var lastTappedClusterID: String?
    @State private var filter = MapFilter.all
    @State private var query = ""
    @State private var detent = DrawerDetent.half
    @State private var coveredHeight: CGFloat = 0
    @State private var coveredWidth: CGFloat = 0
    @State private var hasAutoFittedCamera = false
    @State private var projectedPins: [MapPinProjection] = []
    @State private var projectedFingerprint: [String] = []
    /// Offene oder zugestimmte Idee, die gerade auf der Karte entschieden wird.
    /// Ohne Orte kennt die Reise nur den Zielnamen; die Ortssuche macht daraus einen Kartenausschnitt.
    @State private var destinationRegion: MKCoordinateRegion?
    /// Orte, die schon einmal auf der Karte gelandet sind. Nur neue fallen als Stecknadel.
    @AppStorage("album.landedPins") private var landedRaw = ""

    var visible: [Place] { store.franked.filter { $0.coordinate != nil && filter.matches($0.category) && matchesQuery($0) } }

    /// Ideen ohne Reisetag, die noch keiner aussortiert hat: offen (Ring) oder schon zugestimmt (Punkt mit Haken).
    var ideas: [Place] {
        let sortedOut = Set(store.deferred.map(\.id))
        return store.places.filter { !$0.franked && !$0.deleted && $0.coordinate != nil && !sortedOut.contains($0.id)
            && filter.matches($0.category) && matchesQuery($0) }
    }

    private func matchesQuery(_ place: Place) -> Bool {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty || place.title.localizedCaseInsensitiveContains(text) || place.category.localizedCaseInsensitiveContains(text)
    }
    private var calendar: TripCalendar { clock?.calendar ?? store.tripCalendar }
    private var route: MapDayRoute? { routes.first { $0.day == selectedDay } }

    private struct RouteInput: Equatable {
        let calendar: TripCalendar.Snapshot
        let today: TripDay?
        let places: [Place]
        let filter: MapFilter
        let query: String
    }

    private var routeInput: RouteInput {
        RouteInput(calendar: calendar.snapshot, today: calendar.todayInTrip, places: store.franked,
                   filter: filter, query: query)
    }

    private func refreshRoutes() {
        let calendar = self.calendar
        let days = Set(store.franked.compactMap(\.plannedDate).filter { calendar.contains($0) })
        routes = days.sorted().compactMap { day in
            let route = MapDayRoute(day: day, ordered: store.plan(for: day)) {
                filter.matches($0.category) && matchesQuery($0)
            }
            return route.places.isEmpty ? nil : route
        }
        let current = store.franked.first { $0.id == selectedID && filter.matches($0.category) && matchesQuery($0) }
        selectedID = current?.id
        if let day = current?.plannedDate, days.contains(day) { selectedDay = day }
        if route == nil {
            selectedDay = routes.first(where: { $0.day == calendar.todayInTrip })?.day
                ?? routes.first(where: { !$0.lines.isEmpty })?.day ?? routes.first?.day
        }
        lastTappedClusterID = nil
        routeRevision += 1
    }

    private func pickDay(_ day: TripDay) {
        guard day != selectedDay, let route = routes.first(where: { $0.day == day }) else { return }
        selectedDay = day
        selectedID = nil
        if let rect = Self.initialCameraRect(for: route.places.compactMap(\.coordinate)) {
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.4)) { camera = .rect(rect) }
        }
    }

    private var dayCarousel: MapDayCarousel {
        MapDayCarousel(routes: routes, selectedDay: selectedDay, selectedID: selectedID, calendar: calendar,
                       root: store.root, onPickDay: pickDay, onShow: show, onDetails: showDetails,
                       onRainPlan: onRainPlan)
    }

    var body: some View {
        GeometryReader { geo in
            let isLandscape = geo.size.width > geo.size.height
            ZStack(alignment: isLandscape ? .topLeading : .bottom) {
                mapStage
                    // Das Kartenfenster folgt dem eingerasteten Blattrand; im Querformat bleibt rechts Kartenfläche frei.
                    .safeAreaPadding(.bottom, isLandscape ? 0 : min(coveredHeight, geo.size.height * 0.5))
                    .safeAreaPadding(.leading, isLandscape ? min(coveredWidth, geo.size.width * 0.5) : 0)
                    .clipShape(RoundedRectangle(cornerRadius: Stitch.Radius.card, style: .continuous))
                    .padding(.top, Stitch.Size.button + Stitch.Space.s + Stitch.Space.xs)
                    .padding(.horizontal, Stitch.Space.page)
                    .accessibilityHidden(detent == .full && !isLandscape)
                searchBar
                    .padding(.leading, isLandscape ? min(coveredWidth, geo.size.width * 0.5) : 0)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                PlacesDrawer(detent: $detent, filter: $filter, query: query, selectedID: $selectedID, selectionRequest: $selectionRequest,
                             coveredHeight: $coveredHeight, coveredWidth: $coveredWidth, namespace: drawerMorph,
                             isLandscape: isLandscape, availableHeight: geo.size.height, availableWidth: geo.size.width,
                             carousel: dayCarousel, onShow: show, onDetails: showDetails)
                    .padding(.horizontal, isLandscape || detent == .full ? 0 : Stitch.Space.page)
                if detent == .hidden {
                    Button {
                        withAnimation(reduceMotion ? nil : Stitch.Motion.panel) {
                            detent = .half
                        }
                    } label: {
                        HStack(spacing: Stitch.Space.s) {
                            Image(systemName: "list.bullet")
                                .font(.subheadline.weight(.semibold))
                            Text(drawerTitle)
                                .font(.subheadline.weight(.semibold))
                                .matchedGeometryEffect(id: "places-drawer-title", in: drawerMorph, isSource: true)
                        }
                        .foregroundStyle(Stitch.ink)
                        .padding(.horizontal, Stitch.Space.m)
                        .frame(minHeight: Stitch.Size.touch)
                        .background {
                            Rectangle().fill(Stitch.card)
                                .matchedGeometryEffect(id: "places-drawer-surface", in: drawerMorph, isSource: true)
                                .clipShape(Capsule())
                        }
                        .stitchElevation(.floating)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Liste öffnen")
                    .accessibilityValue(drawerTitle)
                    .accessibilityHint("Öffnet die Ortsliste")
                    .accessibilityIdentifier("map-drawer-reopen")
                    .padding(.bottom, isLandscape ? 0 : Stitch.Space.m)
                    .padding(.top, isLandscape ? Stitch.Space.s : 0)
                    .padding(.leading, isLandscape ? Stitch.Space.s : 0)
                    .transition(.opacity)
                }
            }
        }
        .background(ReiseStil.papier.ignoresSafeArea())
        .preference(key: AssistantBottomClearanceKey.self, value: coveredHeight)
        .navigationTitle("Karte")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $detail) { PlaceDetail(placeID: $0.id) }
        .task(id: store.tripRegionContext) {
            fitInitialCameraIfNeeded()
            await locateDestinationIfNeeded()
        }
        .onChange(of: (visible + ideas).map(\.id)) { _, _ in fitInitialCameraIfNeeded() }
        .sheet(item: $clusterSelection) { group in
            ClusterMemberPicker(places: group.places) { place in
                guard let current = visible.first(where: { $0.id == place.id }) else {
                    clusterSelection = nil
                    return
                }
                clusterSelection = nil
                select(current)
            }
        }
        .onChange(of: routeInput, initial: true) { _, _ in refreshRoutes() }
        .onChange(of: requestedDay, initial: true) { _, day in if let day { pickDay(day) } }
        .onChange(of: drawingKey, initial: true) { _, key in beginDrawing(key) }
        .onDisappear { stopDrawing() }
        .onChange(of: store.places.map(\.id)) { _, ids in
            lastTappedClusterID = nil
            if let detail, !ids.contains(detail.id) { self.detail = nil }
        }
        .onChange(of: store.data.albumID) { _, _ in
            stopDrawing()
            drawnDays.removeAll()
            selectedDay = nil
            resetCameraForTripChange()
            refreshRoutes()
        }
        .onChange(of: store.tripRegionContext.name) { _, _ in resetCameraForTripChange() }
    }

    /// Suchfeld und Filter über der Karte (Figma 05): Tippen filtert Karte und Liste nach Name oder Art.
    private var searchBar: some View {
        HStack(spacing: Stitch.Space.xs) {
            Image(systemName: "magnifyingglass").font(.body.weight(.semibold)).foregroundStyle(palette.ink)
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .accessibilityHidden(true)
            TextField("Orte durchsuchen", text: $query,
                      prompt: Text(dynamicTypeSize.isAccessibilitySize ? "Suche" : "Orte durchsuchen").foregroundColor(palette.secondaryInk))
                .font(Stitch.Face.body).foregroundStyle(palette.ink)
                .frame(minHeight: Stitch.Size.touch)
                .submitLabel(.search)
                .accessibilityLabel("Orte durchsuchen")
                .accessibilityIdentifier("map-search")
            Menu {
                Picker("Filter", selection: $filter) {
                    ForEach(MapFilter.allCases) { item in
                        if let symbol = item.symbol { Label(item.title, systemImage: symbol).tag(item) } else { Text(item.title).tag(item) }
                    }
                }
            } label: {
                Image(systemName: filter == .all ? "slider.horizontal.3" : "line.3.horizontal.decrease.circle.fill")
                    .font(.body.weight(.semibold)).foregroundStyle(palette.ink)
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .frame(width: Stitch.Size.touch, height: Stitch.Size.touch)
            }
            .accessibilityLabel(filter == .all ? "Filter" : "Filter: \(filter.title)")
            .accessibilityIdentifier("map-filter")
        }
        .padding(.leading, Stitch.Space.m)
        .padding(.trailing, Stitch.Space.xxs)
        .frame(minHeight: Stitch.Size.button)
        .background(palette.card, in: Capsule())
        .overlay(Capsule().strokeBorder(palette.outline))
        .padding(.horizontal, Stitch.Space.page)
        .padding(.top, Stitch.Space.xs)
    }

    private var drawerTitle: String {
        let count = store.franked.filter { filter.matches($0.category) && matchesQuery($0) }.count
        return count == 1 ? "1 Ort" : "\(count) Orte"
    }

    /// MapKit nie ohne Ausschnitt zeigen: Sonst wählt es selbst einen nach dem Land des Geräts.
    @ViewBuilder private var mapStage: some View {
        if hasAutoFittedCamera {
            map
        } else {
            StudioArtwork(destination: store.data.trip.destination?.nilIfEmpty ?? store.tripName, variant: 1)
                .onAppear { fitInitialCameraIfNeeded() }
        }
    }

    private var map: some View {
        MapReader { proxy in
            Map(position: $camera) {
                ForEach(routes) { entry in
                    let selected = entry.day == selectedDay
                    ForEach(selected ? partialLines ?? entry.lines : entry.lines) { line in
                        MapPolyline(coordinates: line.coordinates)
                            .stroke(selected ? ReiseStil.link : ReiseStil.link.opacity(0.35),
                                    style: StrokeStyle(lineWidth: 3.5, lineCap: .round, lineJoin: .round, dash: [1, 7]))
                    }
                }
                ForEach(mapPinGroups) { group in
                    Annotation(group.title, coordinate: group.coordinate, anchor: group.anchor) {
                        if let place = group.place {
                            let number = route?.places.firstIndex(where: { $0.id == place.id }).map { $0 + 1 }
                            Button { select(place) } label: {
                                StampPin(place: place, root: store.root, selected: selectedID == place.id,
                                         number: number, pending: pendingPins.contains(place.id))
                            }
                            .buttonStyle(.plain)
                            .accessibilityElement(children: .combine)
                            .accessibilityLabel(place.title)
                            .accessibilityValue(number.map { "Stopp \($0)" } ?? "")
                            .accessibilityHint("Wählt den Ort in der Liste aus")
                            .accessibilityAddTraits(selectedID == place.id ? .isSelected : [])
                            .accessibilityIdentifier("map-pin-\(place.id)")
                        } else {
                            Button { handleClusterTap(group) } label: {
                                StampClusterPin(places: group.places, root: store.root)
                                    .environment(store)
                            }
                            .buttonStyle(.plain)
                            .accessibilityElement(children: .combine)
                            .accessibilityIdentifier("map-cluster-\(group.id)")
                            .accessibilityLabel("\(group.places.count) Orte")
                            .accessibilityHint("Vergrößert die Karte auf diese Orte oder öffnet die Ortsauswahl")
                        }
                    }
                    .annotationTitles(.hidden)
                }
                ForEach(ideas) { idea in
                    if let coordinate = idea.coordinate {
                        Annotation(idea.title, coordinate: coordinate, anchor: .center) {
                            Button {
                                if let openIdea, store.isOpenForMe(idea) {
                                    openIdea(idea.id)
                                } else {
                                    detail = idea
                                }
                            } label: { IdeaDot(place: idea, approved: idea.approvals.contains(store.me)) }
                                .buttonStyle(.plain)
                                .accessibilityLabel(idea.approvals.contains(store.me) ? "Zugestimmt: \(idea.title)" : "Offene Idee: \(idea.title)")
                                .accessibilityHint(openIdea != nil && store.isOpenForMe(idea) ? "Öffnet die Wischkarte zum Abstimmen" : "Zeigt den Ort")
                                .accessibilityIdentifier("map-idea-\(idea.id)")
                        }
                        .annotationTitles(.hidden)
                    }
                }
            }
            .mapStyle(.standard(elevation: .flat, emphasis: .muted, pointsOfInterest: .excludingAll))
            .onAppear { refreshProjectedPins(using: proxy) }
            .onMapCameraChange(frequency: .continuous) { _ in
                if camera.positionedByUser && drawingTask != nil { stopDrawing() }
            }
            .onMapCameraChange(frequency: .onEnd) { context in
                let region = context.region
                guard region.center.latitude.isFinite,
                      region.center.longitude.isFinite,
                      region.span.latitudeDelta.isFinite,
                      region.span.longitudeDelta.isFinite,
                      region.span.latitudeDelta > 0,
                      region.span.longitudeDelta > 0 else { return }

                let tolerance = 1e-7
                let changed = visibleRegion.map { previous in
                    abs(region.center.latitude - previous.center.latitude) > tolerance
                        || abs(region.center.longitude - previous.center.longitude) > tolerance
                        || abs(region.span.latitudeDelta - previous.span.latitudeDelta) > tolerance
                        || abs(region.span.longitudeDelta - previous.span.longitudeDelta) > tolerance
                } ?? true
                if changed { visibleRegion = region }
                refreshProjectedPins(using: proxy)
            }
            .onGeometryChange(for: CGSize.self) { $0.size } action: { size in
                mapSize = size
                refreshProjectedPins(using: proxy)
            }
            .onChange(of: visibleProjectionFingerprint) { _, _ in
                refreshProjectedPins(using: proxy)
            }
            .mapControls { MapUserLocationButton(); MapCompass() }
            .accessibilityLabel("Karte mit \(visible.count) beschlossenen Orten")
            .accessibilityHint("Karte verschieben oder zoomen; Stecknadeln wählen den Ort in der Liste aus und heben seinen Tag hervor")
        }
    }

    private var visibleProjectionFingerprint: [String] {
        visible.map { place in
            "\(place.id)|\(place.coordinate?.latitude ?? .nan)|\(place.coordinate?.longitude ?? .nan)"
        }
    }

    private var mapPinGroups: [MapPinGroup] {
        guard projectedFingerprint == visibleProjectionFingerprint,
              projectedPins.count == visible.count else {
            return visible.map { MapPinGroup(places: [$0]) }
        }
        return pinGroups(using: projectedPins)
    }

    private func refreshProjectedPins(using proxy: MapProxy) {
        let fingerprint = visibleProjectionFingerprint
        guard !visible.isEmpty else {
            if !projectedPins.isEmpty || !projectedFingerprint.isEmpty {
                projectedPins = []
                projectedFingerprint = []
            }
            return
        }

        let projected = visible.compactMap { place -> MapPinProjection? in
            guard let coordinate = place.coordinate,
                  let point = proxy.convert(coordinate, to: .local),
                  point.x.isFinite,
                  point.y.isFinite else { return nil }
            return MapPinProjection(id: place.id, point: point)
        }
        guard projected.count == visible.count else { return }
        guard projectedFingerprint != fingerprint || Self.projectionsChanged(projected, comparedTo: projectedPins) else { return }
        projectedPins = projected
        projectedFingerprint = fingerprint
    }

    private func pinGroups(using projections: [MapPinProjection]) -> [MapPinGroup] {
        let placesByID = Dictionary(uniqueKeysWithValues: visible.map { ($0.id, $0) })
        let projected = projections
        let selected = projected.first { $0.id == selectedID }
        let candidates = projected.filter { $0.id != selectedID }
        var clusters = MapPinClustering.clusters(from: candidates, collisionDistance: 64)
        if let selected { clusters.append(MapPinCluster(memberIDs: [selected.id], center: selected.point)) }

        return clusters.compactMap { cluster in
            let places = cluster.memberIDs.compactMap { placesByID[$0] }
            guard !places.isEmpty else { return nil }
            var group = MapPinGroup(places: places)
            // Bei fast identischen Koordinaten bleibt die gewählte Marke über dem Punkt erreichbar.
            if places.count > 1, let selected,
               abs(cluster.center.x - selected.point.x) < 58,
               (-8...58).contains(cluster.center.y - selected.point.y),
               cluster.center.y + 64 <= mapSize.height - coveredHeight {
                group.anchor = .top
            }
            return group
        }
        .sorted {
            let leftSelected = $0.places.contains { $0.id == selectedID }
            let rightSelected = $1.places.contains { $0.id == selectedID }
            if leftSelected != rightSelected { return !leftSelected }
            return $0.id < $1.id
        }
    }

    static func projectionsChanged(_ candidate: [MapPinProjection], comparedTo existing: [MapPinProjection], tolerance: CGFloat = 0.5) -> Bool {
        guard candidate.count == existing.count else { return true }
        return zip(candidate, existing).contains { current, previous in
            current.id != previous.id
                || abs(current.point.x - previous.point.x) > tolerance
                || abs(current.point.y - previous.point.y) > tolerance
        }
    }

    private func zoom(into group: MapPinGroup) {
        let span = visibleRegion?.span ?? store.tripRegionContext.region?.span
            ?? MKCoordinateSpan(latitudeDelta: 0.035, longitudeDelta: 0.035)
        let region = MKCoordinateRegion(
            center: group.coordinate,
            span: MKCoordinateSpan(
                latitudeDelta: max(min(span.latitudeDelta * 0.42, 0.012), 0.0002),
                longitudeDelta: max(min(span.longitudeDelta * 0.42, 0.012), 0.0002)
            )
        )
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.45)) {
            camera = .region(region)
        }
    }

    private func handleClusterTap(_ group: MapPinGroup) {
        guard !group.places.isEmpty else { return }
        if lastTappedClusterID == group.id {
            let currentMembers = group.places.filter { place in
                visible.contains { $0.id == place.id }
            }
            guard !currentMembers.isEmpty else { return }
            detail = nil
            clusterSelection = MapPinGroup(places: currentMembers)
            lastTappedClusterID = nil
            return
        }
        lastTappedClusterID = group.id
        zoom(into: group)
    }

    private func fitInitialCameraIfNeeded() {
        guard !hasAutoFittedCamera else { return }
        // Auch offene Ideen zählen für den ersten Ausschnitt: man soll sehen, wo sie liegen, bevor man entscheidet.
        if let rect = Self.initialCameraRect(for: (visible + ideas).compactMap(\.coordinate)) {
            hasAutoFittedCamera = true
            camera = .rect(rect)
        } else if let region = store.tripRegionContext.region {
            hasAutoFittedCamera = true
            visibleRegion = region
            camera = .region(region)
        } else if let region = destinationRegion ?? clock?.destination.map({
            MKCoordinateRegion(center: $0, span: MKCoordinateSpan(latitudeDelta: 0.12, longitudeDelta: 0.12))
        }) {
            hasAutoFittedCamera = true
            visibleRegion = region
            camera = .region(region)
        }
    }

    /// Kennt die Reise nur „Prag“, sucht Apples Ortssuche das Ziel einmal; offline bleibt die Illustration stehen.
    private func locateDestinationIfNeeded() async {
        guard store.tripRegionContext.region == nil,
              let match = await TripDestinationLookup.shared.resolve(for: store, allowTitle: true),
              !Task.isCancelled, store.tripRegionContext.region == nil else { return }
        destinationRegion = MKCoordinateRegion(center: match.coordinate,
                                               span: MKCoordinateSpan(latitudeDelta: 0.12, longitudeDelta: 0.12))
        fitInitialCameraIfNeeded()
    }

    private func resetCameraForTripChange() {
        hasAutoFittedCamera = false
        visibleRegion = nil
        selectedID = nil
        clusterSelection = nil
        lastTappedClusterID = nil
        destinationRegion = nil
        fitInitialCameraIfNeeded()
    }

    /// Builds a stable initial fit without leaving MapKit in content-driven automatic mode.
    static func initialCameraRect(for coordinates: [CLLocationCoordinate2D]) -> MKMapRect? {
        let valid = coordinates.filter { coordinate in
            coordinate.latitude.isFinite && coordinate.longitude.isFinite
        }
        guard !valid.isEmpty else { return nil }

        let points = valid.map(MKMapPoint.init)
        var minX = points[0].x
        var maxX = points[0].x
        var minY = points[0].y
        var maxY = points[0].y
        for point in points.dropFirst() {
            minX = min(minX, point.x)
            maxX = max(maxX, point.x)
            minY = min(minY, point.y)
            maxY = max(maxY, point.y)
        }

        let meanLatitude = valid.map(\.latitude).reduce(0, +) / Double(valid.count)
        let metersPerMapPoint = MKMetersPerMapPointAtLatitude(meanLatitude)
        guard metersPerMapPoint.isFinite, metersPerMapPoint > 0 else { return nil }

        let minimumExtent = 500 / metersPerMapPoint
        let width = max(maxX - minX, minimumExtent) * 1.25
        let height = max(maxY - minY, minimumExtent) * 1.25
        guard width.isFinite, width > 0, height.isFinite, height > 0 else { return nil }

        let centerX = (minX + maxX) / 2
        let centerY = (minY + maxY) / 2
        return MKMapRect(
            x: centerX - width / 2,
            y: centerY - height / 2,
            width: width,
            height: height
        )
    }

    private func focus(_ place: Place) {
        selectedID = place.id
        if let day = place.plannedDate, calendar.contains(day) { selectedDay = day }
        selectionRequest += 1
    }

    private func showDetails(_ place: Place) {
        focus(place)
        detail = place
    }

    /// Die Auswahl eines sichtbaren Pins löst keine zweite Kamerabewegung aus.
    private func select(_ place: Place) {
        withAnimation(reduceMotion ? nil : .snappy) {
            focus(place)
            if detent == .hidden || (detent == .collapsed && route?.places.contains(where: { $0.id == place.id }) != true) {
                detent = .half
            }
        }
    }

    private func show(_ place: Place) {
        guard let coordinate = place.coordinate else { showDetails(place); return }
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.5)) {
            focus(place)
            if detent == .full { detent = .half }
            camera = .region(MKCoordinateRegion(center: coordinate, span: .init(latitudeDelta: 0.012, longitudeDelta: 0.012)))
        }
    }

    private struct DrawingKey: Equatable {
        let day: TripDay?
        let revision: Int
        let singles: Set<String>
        let active: Bool
        let reduced: Bool
    }

    private var drawingKey: DrawingKey {
        let bounds = CGRect(origin: .zero, size: mapSize)
        let visibleIDs = Set(projectedPins.filter { bounds.contains($0.point) }.map(\.id))
        let singles = Set(mapPinGroups.compactMap { $0.place?.id }).intersection(visibleIDs)
        let projected = mapSize != .zero && !projectedPins.isEmpty && projectedFingerprint == visibleProjectionFingerprint
        return DrawingKey(day: selectedDay, revision: routeRevision, singles: singles,
                          active: projected && scenePhase == .active && detent != .full, reduced: reduceMotion)
    }

    private func beginDrawing(_ key: DrawingKey) {
        stopDrawing()
        guard key.active, let route else { return }
        let ordered = route.places.map(\.id).filter { key.singles.contains($0) }
        let landed = Set(landedRaw.split(separator: ",").map(String.init))
        let drops = ordered.filter { !landed.contains($0) }
        if !drops.isEmpty { landedRaw = landed.union(drops).sorted().joined(separator: ",") }
        let first = !route.lines.isEmpty && drawnDays.insert(route.day).inserted
        guard !key.reduced, first || !drops.isEmpty else { return }
        let frames = first ? route.frames() : []
        guard !frames.isEmpty || !drops.isEmpty else { return }
        if !frames.isEmpty { partialLines = [] }
        pendingPins = Set(drops)
        drawingTask = Task { @MainActor in
            for index in 0..<12 {
                do { try await Task.sleep(for: .milliseconds(50)) } catch { return }
                if !frames.isEmpty { partialLines = frames[index] }
                let count = (index + 1) * drops.count / 12
                if count > 0 { pendingPins.subtract(drops.prefix(count)) }
            }
            stopDrawing()
        }
    }

    private func stopDrawing() {
        drawingTask?.cancel()
        drawingTask = nil
        partialLines = nil
        pendingPins.removeAll()
    }
}

enum MapFilter: String, CaseIterable, Identifiable {
    case all, food, sights, view
    var id: String { rawValue }
    var title: String { switch self { case .all: "Alle"; case .food: "Essen"; case .sights: "Sehenswert"; case .view: "Aussicht" } }
    var symbol: String? { switch self { case .all: nil; case .food: "fork.knife"; case .sights: "building.columns"; case .view: "binoculars" } }
    func matches(_ category: String) -> Bool {
        switch self {
        case .all: true
        case .food: category == "Essen & Trinken"
        case .sights: category == "Sehenswert"
        case .view: category == "Aussicht"
        }
    }
}

struct StampPin: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.tageslichtPalette) private var palette
    let place: Place
    let root: URL
    let selected: Bool
    let number: Int?
    let pending: Bool

    var body: some View {
        let width: CGFloat = selected ? 52 : 44
        let outline = UnevenRoundedRectangle(topLeadingRadius: 28, bottomLeadingRadius: 5,
                                             bottomTrailingRadius: 28, topTrailingRadius: 28)
        AlbumPhoto(asset: place.displayImage, root: root, thumbnailWidth: 120)
            .frame(width: width, height: width)
            .clipShape(Circle())
            .overlay {
                if place.displayImage == nil {
                    Circle().fill(palette.card)
                        .overlay(Image(systemName: place.symbol).foregroundStyle(palette.ink))
                }
            }
            .padding(3)
            .background {
                outline.fill(selected ? palette.accent : palette.card)
                    .rotationEffect(.degrees(-45))
                    .shadow(color: .black.opacity(0.24), radius: 5, y: 3)
            }
            .overlay(alignment: .topTrailing) {
                if let number {
                    MapNumberBadge(text: number.formatted()).offset(x: 4, y: -4)
                }
            }
            .padding(.bottom, 8)
            .offset(y: pending ? -36 : 0)
            .opacity(pending ? 0 : 1)
            .animation(reduceMotion || pending ? nil : .spring(response: 0.32, dampingFraction: 0.74), value: pending)
            .animation(reduceMotion ? nil : .snappy, value: selected)
    }
}

private struct MapNumberBadge: View {
    @Environment(\.tageslichtPalette) private var palette
    @ScaledMetric(relativeTo: .caption) private var minimum: CGFloat = 22
    let text: String

    var body: some View {
        Text(text)
            .font(.system(.caption, design: .rounded, weight: .bold))
            .foregroundStyle(palette.actionText)
            .padding(.horizontal, 5)
            .frame(minWidth: minimum, minHeight: minimum)
            .fixedSize()
            .background(palette.accent, in: Capsule())
            .overlay(Capsule().strokeBorder(palette.card, lineWidth: 1.5))
            .accessibilityHidden(true)
    }
}

private struct MapPinGroup: Identifiable {
    let places: [Place]
    var anchor: UnitPoint = .bottom

    var id: String { places.map(\.id).sorted().joined(separator: "|") }
    var title: String { places.count == 1 ? places[0].title : "\(places.count) Orte" }
    var place: Place? { places.count == 1 ? places.first : nil }
    var coordinate: CLLocationCoordinate2D {
        let coordinates = places.compactMap(\.coordinate)
        let count = Double(max(coordinates.count, 1))
        return CLLocationCoordinate2D(
            latitude: coordinates.map(\.latitude).reduce(0, +) / count,
            longitude: coordinates.map(\.longitude).reduce(0, +) / count
        )
    }
}

private struct ClusterMemberPicker: View {
    let places: [Place]
    let select: (Place) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List(places) { place in
                Button {
                    select(place)
                } label: {
                    VStack(alignment: .leading, spacing: Stitch.Space.xxs) {
                        Text(place.title)
                            .font(.body.weight(.semibold))
                        if !place.address.isEmpty {
                            Text(place.address)
                                .font(.caption)
                                .foregroundStyle(Stitch.inkSoft)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("map-cluster-choice-\(place.id)")
            }
            .navigationTitle("Orte auswählen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

struct StampClusterPin: View {
    let places: [Place]
    let root: URL

    private var featured: [Place] {
        Array(places.sorted { lhs, rhs in
            if (lhs.image != nil) != (rhs.image != nil) { return lhs.image != nil }
            return lhs.id < rhs.id
        }.prefix(2))
    }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            if featured.count > 1 {
                stamp(featured[0], size: 39)
                    .rotationEffect(.degrees(-7))
                    .offset(x: -7, y: 6)
            }
            if let front = featured.last {
                stamp(front, size: 42)
                    .rotationEffect(.degrees(3))
                    .offset(x: 2, y: 4)
            }
        }
        .frame(width: 58, height: 58)
        .overlay(alignment: .bottom) {
            MapNumberBadge(text: "\(places.count) Orte")
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        }
        .accessibilityHidden(true)
    }

    private func stamp(_ place: Place, size: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        return ReiseOrtsbild(place: place, root: root, width: 96)
            .frame(width: size, height: size)
            .clipShape(shape)
            .overlay(shape.strokeBorder(Stitch.card, lineWidth: 2))
    }
}

struct PlaceDetail: View {
    @Environment(AlbumStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    var placeID: String
    @State private var editing = false
    @State private var choosingDay = false
    @State private var gallery: GalleryStart?
    @Environment(\.dynamicTypeSize) private var type
    @State private var viewing: PhotoView?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var place: Place? { store.places.first { $0.id == placeID } }

    /// Die Galerie öffnet bei diesem Foto.
    private struct GalleryStart: Identifiable {
        let id: Int
    }

    /// Ein Foto des Stapels im Vollbild, mit dem Rahmen, aus dem es wächst.
    private struct PhotoView: Identifiable {
        let id = UUID()
        let photo: PlaceImageAsset
        let source: CGRect
    }

    /// Ortsdetail nach Figma 10 (Kopf, Foto, Karte mit Kacheln, Fotos) und 11 (Weitere Infos: Ort und Adresse, Warum da hin, Planung, Bearbeiten).
    var body: some View {
        NavigationStack {
            if let place {
                VStack(spacing: 0) {
                    PlaceSheetHeader(title: place.franked ? "Ort" : "Idee", onClose: { dismiss() })
                    ScrollView {
                        VStack(alignment: .leading, spacing: Stitch.Space.m) {
                            hero(place)
                            summaryCard(place)
                            if place.franked {
                                VisitedTrack(visited: place.visited) { store.markVisited(placeID: place.id) }
                                    .id(place.id)
                            }
                            if place.photoAssets.count > 1 { photosSection(place) }
                            SectionTitle("Weitere Infos").padding(.top, Stitch.Space.xs)
                            if !place.address.isEmpty || place.coordinate != nil { addressCard(place) }
                            if !place.note.isEmpty { noteCard(place) }
                            planningCard(place)
                            Button("Ort bearbeiten") { editing = true }
                                .buttonStyle(StitchButton())
                                .accessibilityLabel("Bearbeiten")
                            // Wikimedia verlangt die Nennung jeder Urheberin; leise ganz unten.
                            if hasCredits(place) { credits(place) }
                        }
                        .padding(.horizontal, Stitch.Space.page)
                        .padding(.bottom, Stitch.Space.xl)
                    }
                    .accessibilityIdentifier("place-detail-scroll")
                    .scrollIndicators(.hidden)
                }
                .background(PaperBackground())
                .toolbar(.hidden, for: .navigationBar)
                .sheet(isPresented: $editing) { PlaceEditor(place: place) }
                .sheet(isPresented: $choosingDay) {
                    DayChoiceSheet(place: place, store: store) { choosingDay = false }
                }
                .fullScreenCover(item: $gallery) { start in
                    PlaceGallery(place: place, root: store.root, index: start.id) { gallery = nil }
                }
                .fullScreenCover(item: $viewing) { PhotoViewer(place: place, root: store.root, source: $0.source, photo: $0.photo) }
            }
        }
        // Gelöscht (im Editor): Das Detail hat nichts mehr zu zeigen.
        .onChange(of: place == nil) { _, gone in if gone { dismiss() } }
    }

    private func hero(_ place: Place) -> some View {
        Group {
            if place.photoAssets.count > 1 {
                PhotoStack(photos: place.photoAssets, root: store.root, title: place.title, subtitle: place.category, showsCaption: false) { photo, source in
                    var instant = Transaction(animation: nil); instant.disablesAnimations = true
                    withTransaction(instant) { viewing = PhotoView(photo: photo, source: source) }
                }
                .frame(height: 300)
            } else {
                Color.clear.aspectRatio(1.7, contentMode: .fit)
                    .background { ReiseOrtsbild(place: place, root: store.root, width: 1080) }
                    .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
            }
        }
        .overlay(alignment: .topLeading) {
            if place.visited {
                VisitedStamp().padding(Stitch.Space.m)
                    .transition(reduceMotion ? .opacity : .scale(scale: 1.8).combined(with: .opacity))
            }
        }
        .animation(reduceMotion ? Stitch.Motion.reducedFade : .spring(response: 0.34, dampingFraction: 0.55), value: place.visited)
    }

    /// Karte mit Name, Kategorie und Ort, Herkunft und den vier Kacheln Route, Plan, Teilen, Website.
    private func summaryCard(_ place: Place) -> some View {
        VStack(alignment: .leading, spacing: Stitch.Space.s) {
            Text(place.title).font(ReiseStil.ort).tracking(-0.9).foregroundStyle(Stitch.ink)
                .fixedSize(horizontal: false, vertical: true)
            Text(([place.category] + facts(place).prefix(1)).filter { !$0.isEmpty }.joined(separator: " · "))
                .font(Stitch.Face.subheadline).foregroundStyle(Stitch.inkSoft)
            if let from = authorLine(place) { Text(from).font(Stitch.Face.footnote).foregroundStyle(Stitch.inkSoft) }
            let count = LinkValidation.url(place.sourceURL) == nil ? 3 : 4
            let columns = type.isAccessibilitySize ? 1 : (type >= .xLarge ? 2 : count)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: columns), spacing: 8) {
                Button { openWalkingRoute(to: place) } label: { TileFace(title: "Route", symbol: "location") }
                    .buttonStyle(.plain).disabled(place.coordinate == nil).opacity(place.coordinate == nil ? 0.45 : 1)
                    .accessibilityLabel("Route")
                Button { choosingDay = true } label: { TileFace(title: "Plan", symbol: "plus", selected: place.plannedDate != nil) }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Plan")
                    .accessibilityIdentifier("place-detail-plan")
                shareTile(place)
                websiteTile(place)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .stitchCard(.pinned, padding: Stitch.Space.m)
    }

    @ViewBuilder private func shareTile(_ place: Place) -> some View {
        if let url = LinkValidation.url(place.sourceURL) {
            ShareLink(item: url, subject: Text(place.title)) { TileFace(title: "Teilen", symbol: "square.and.arrow.up") }
                .buttonStyle(.plain).accessibilityLabel("Teilen")
        } else {
            ShareLink(item: [place.title, place.address].filter { !$0.isEmpty }.joined(separator: ", ")) {
                TileFace(title: "Teilen", symbol: "square.and.arrow.up")
            }
            .buttonStyle(.plain).accessibilityLabel("Teilen")
        }
    }

    @ViewBuilder private func websiteTile(_ place: Place) -> some View {
        if let url = LinkValidation.url(place.sourceURL) {
            Link(destination: url) { TileFace(title: "Website", symbol: "globe") }
                .buttonStyle(.plain)
                .accessibilityLabel("Bei \(place.sourceLabel) ansehen")
        }
    }

    private func photosSection(_ place: Place) -> some View {
        VStack(alignment: .leading, spacing: Stitch.Space.s) {
            SectionTitle(title: "Fotos") {
                Button("Alle ansehen") { gallery = GalleryStart(id: 0) }
                    .buttonStyle(TextActionButton())
                    .accessibilityIdentifier("place-detail-gallery")
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: Stitch.Space.xs) {
                    ForEach(Array(place.photoAssets.enumerated()), id: \.offset) { offset, asset in
                        Button { gallery = GalleryStart(id: offset) } label: {
                            AlbumPhoto(asset: asset, root: store.root, thumbnailWidth: 300)
                                .frame(width: 116, height: 100)
                                .clipShape(RoundedRectangle(cornerRadius: Stitch.Radius.small, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Foto von \(place.title)")
                    }
                }
            }
        }
    }

    private func addressCard(_ place: Place) -> some View {
        VStack(alignment: .leading, spacing: Stitch.Space.s) {
            Text("Ort & Adresse").font(Stitch.Face.section).foregroundStyle(Stitch.ink)
            if !place.address.isEmpty {
                Text(place.address).font(Stitch.Face.subheadline).foregroundStyle(Stitch.inkSoft)
            }
            if place.coordinate != nil {
                Button("In Karten öffnen") { openInMaps(place) }.buttonStyle(StitchButton())
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .stitchCard(.pinned, padding: Stitch.Space.m)
    }

    private func noteCard(_ place: Place) -> some View {
        VStack(alignment: .leading, spacing: Stitch.Space.xs) {
            Text("Warum da hin?").font(Stitch.Face.section).foregroundStyle(Stitch.ink)
            Text(place.note).font(Stitch.Face.body).foregroundStyle(Stitch.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .stitchCard(.pinned, padding: Stitch.Space.m)
    }

    private func planningCard(_ place: Place) -> some View {
        VStack(alignment: .leading, spacing: Stitch.Space.s) {
            Text("Planung").font(Stitch.Face.section).foregroundStyle(Stitch.ink)
            Button { choosingDay = true } label: {
                LabeledFieldBox(label: "Tag") {
                    Text(place.plannedDate.map { store.tripCalendar.dayTitle($0) } ?? "Noch offen")
                }
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(place.plannedDate.map { "Tag, \(store.tripCalendar.dayTitle($0))" } ?? "Tag, noch offen")
            .accessibilityAddTraits(.isButton)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .stitchCard(.pinned, padding: Stitch.Space.m)
    }

    /// Adresse, Tag, Herkunft – nur was stimmt.
    private func facts(_ place: Place) -> [String] {
        var lines: [String] = []
        if !place.address.isEmpty { lines.append(place.address) }
        return lines
    }

    private func authorLine(_ place: Place) -> String? {
        guard place.author != store.me, place.author.localizedCaseInsensitiveCompare("Wir") != .orderedSame else { return nil }
        return "Von \(place.author) eingeworfen"
    }

    private func openInMaps(_ place: Place) {
        guard let coordinate = place.coordinate else { return }
        let item = MKMapItem(placemark: MKPlacemark(coordinate: coordinate))
        item.name = place.title
        item.openInMaps()
    }

    private func hasCredits(_ place: Place) -> Bool {
        place.image?.credit != nil || !(place.gallery ?? []).isEmpty
    }

    private func credits(_ place: Place) -> some View {
        VStack(alignment: .leading, spacing: Stitch.Space.xxs) {
            if let source = place.image?.sourceURL, let url = URL(string: source) {
                let license: String? = if case .external(let image) = place.image { image.licenseName } else { nil }
                Link("Foto: \(place.image?.credit ?? "Quelle")\(license.map { " · \($0)" } ?? "")", destination: url)
                if case .external(let image) = place.image,
                   let licenseName = image.licenseName,
                   let licenseURL = image.licenseURL.flatMap(URL.init(string:)) {
                    Link("Lizenz · \(licenseName)", destination: licenseURL)
                }
            } else if let credit = place.image?.credit {
                Text(credit)
            }
            ForEach(place.gallery ?? [], id: \.imageURL) { image in
                if let url = URL(string: image.sourceURL) {
                    Link("Foto: \(image.credit)\(image.licenseName.map { " · \($0)" } ?? "")", destination: url)
                }
            }
        }
        .font(.caption).foregroundStyle(Stitch.inkSoft).tint(Stitch.inkSoft)
    }
}

/// Galerie (Figma 12): dunkle Seite, großes Foto mit „Name · n von m“, Bildnachweis, Vorschaustreifen.
struct PlaceGallery: View {
    let place: Place
    let root: URL
    let onClose: () -> Void
    @State private var index: Int

    init(place: Place, root: URL, index: Int = 0, onClose: @escaping () -> Void) {
        self.place = place
        self.root = root
        self.onClose = onClose
        _index = State(initialValue: index)
    }

    private var photos: [PlaceImageAsset] { place.photoAssets.isEmpty ? (place.displayImage.map { [$0] } ?? []) : place.photoAssets }

    var body: some View {
        VStack(spacing: 0) {
            PlaceSheetHeader(title: "Fotos", dark: true, onClose: onClose)
            ScrollView {
                VStack(alignment: .leading, spacing: Stitch.Space.s) {
                    if photos.indices.contains(index) {
                        AlbumPhoto(asset: photos[index], root: root, thumbnailWidth: 1200)
                            .frame(height: 490).frame(maxWidth: .infinity)
                            .clipShape(RoundedRectangle(cornerRadius: Stitch.Radius.card, style: .continuous))
                            .accessibilityLabel("Foto von \(place.title), \(index + 1) von \(photos.count)")
                        Text("\(place.title) · \(index + 1) von \(photos.count)")
                            .font(Stitch.Face.headline).foregroundStyle(Stitch.onAction).monospacedDigit()
                        if let credit = photos[index].credit {
                            Text("Foto: \(credit)").font(Stitch.Face.footnote).foregroundStyle(Stitch.onAction.opacity(0.85))
                        }
                    }
                    if photos.count > 1 {
                        HStack(spacing: Stitch.Space.xs) {
                            ForEach(Array(photos.enumerated()), id: \.offset) { offset, asset in
                                Button { index = offset } label: {
                                    AlbumPhoto(asset: asset, root: root, thumbnailWidth: 300)
                                        .frame(maxWidth: .infinity).frame(height: 100)
                                        .clipShape(RoundedRectangle(cornerRadius: Stitch.Radius.small, style: .continuous))
                                        .overlay(RoundedRectangle(cornerRadius: Stitch.Radius.small, style: .continuous)
                                            .strokeBorder(Stitch.onAction, lineWidth: offset == index ? 2 : 0))
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Foto \(offset + 1) wählen")
                                .accessibilityAddTraits(offset == index ? .isSelected : [])
                            }
                        }
                    }
                }
                .padding(.horizontal, Stitch.Space.page).padding(.bottom, Stitch.Space.xl)
            }
            .scrollIndicators(.hidden)
        }
        .background(Stitch.scrim.ignoresSafeArea())
        .environment(\.colorScheme, .dark)
    }
}

/// Idee auf der Karte: blasser Ring, solange offen; ausgefüllt mit Haken, sobald du zugestimmt hast.
/// Erst mit einem Reisetag wird daraus eine Briefmarke.
private struct IdeaDot: View {
    let place: Place
    let approved: Bool
    var body: some View {
        ZStack {
            Circle().fill(approved ? Stitch.ink : Stitch.card)
            Circle().strokeBorder(approved ? Stitch.ink : Stitch.inkSoft, lineWidth: 2)
            Image(systemName: approved ? "checkmark" : place.symbol)
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(approved ? Stitch.card : Stitch.inkSoft)
        }
        .frame(width: 22, height: 22)
        .opacity(approved ? 1 : 0.85)
        .frame(width: 44, height: 44)
        .contentShape(Circle())
    }
}
