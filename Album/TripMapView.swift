import SwiftUI
import MapKit
import PhotosUI

struct TripMapView: View {
    @Environment(AlbumStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.tripClock) private var clock
    var onBack: () -> Void = {}
    var backLabel = "Zurück"
    var requestedDay: TripDay? = nil
    var openIdea: ((String) -> Void)? = nil
    @Namespace private var mapScope
    /// Der gewählte Tag; nil zeigt alle Tage.
    @State private var selectedDay: TripDay?
    @State private var searching = false
    @FocusState private var searchFocused: Bool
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
    @State private var controlsHeight: CGFloat = 112
    @State private var hasAutoFittedCamera = false
    @State private var projectedPins: [MapPinProjection] = []
    @State private var projectedFingerprint: [String] = []
    /// Offene oder zugestimmte Idee, die gerade auf der Karte entschieden wird.
    /// Ohne Orte kennt die Reise nur den Zielnamen; die Ortssuche macht daraus einen Kartenausschnitt.
    @State private var destinationRegion: MKCoordinateRegion?
    /// Orte, die schon einmal auf der Karte gelandet sind. Nur neue fallen als Stecknadel.
    @AppStorage("album.landedPins") private var landedRaw = ""

    var visible: [Place] {
        store.franked.filter {
            $0.coordinate != nil && filter.matches($0.category) && matchesQuery($0)
                && (selectedDay == nil || $0.plannedDate == selectedDay)
        }
    }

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
    private var nextStopID: String? { route?.places.first { !$0.visited }?.id }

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
        if let selectedDay, !calendar.contains(selectedDay) { self.selectedDay = nil }
        if !visible.contains(where: { $0.id == selectedID }) { selectedID = nil }
        lastTappedClusterID = nil
        routeRevision += 1
    }

    private func pickDay(_ day: TripDay?) {
        guard day != selectedDay else { return }
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.4)) {
            selectedDay = day
            selectedID = nil
            lastTappedClusterID = nil
            if let rect = Self.initialCameraRect(for: visible.compactMap(\.coordinate)) { camera = .rect(rect) }
        }
    }

    var body: some View {
        GeometryReader { geo in
            let isLandscape = geo.size.width > geo.size.height
            let side = isLandscape ? min(coveredWidth, geo.size.width * 0.5) : 0
            let bottom = isLandscape ? 0 : min(coveredHeight, geo.size.height * 0.5)
            ZStack(alignment: isLandscape ? .topLeading : .bottom) {
                mapStage
                    // Kartenlogo und Rechtslink bleiben über dem Blatt, die Knöpfe oben verdecken keinen Halt.
                    // `ignoresSafeArea` nimmt der Karte die Ränder des Geräts, deshalb zählen sie hier mit.
                    .safeAreaPadding(.bottom, bottom + geo.safeAreaInsets.bottom)
                    .safeAreaPadding(.top, isLandscape ? 0 : controlsHeight + geo.safeAreaInsets.top)
                    .safeAreaPadding(.leading, side)
                    .ignoresSafeArea()
                    .accessibilityHidden(detent == .full && !isLandscape)
                if detent != .full || isLandscape {
                    controls
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
                            if abs(controlsHeight - height) > 1 { controlsHeight = height }
                        }
                        .padding(.leading, side)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    if hasAutoFittedCamera {
                        MapUserLocationButton(scope: mapScope)
                            .buttonBorderShape(.circle)
                            .tint(ReiseStil.tinte)
                            // Weiß und rund wie Zurück und Suche, statt die Farbe der Karte durchzulassen.
                            .background(Stitch.card, in: Circle())
                            .stitchElevation(.pinned)
                            .padding(.trailing, Stitch.Space.page)
                            .padding(.bottom, bottom + Stitch.Space.m)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                    }
                }
                PlacesDrawer(detent: $detent, filter: $filter, query: query, day: selectedDay, selectedID: $selectedID,
                             selectionRequest: $selectionRequest, coveredHeight: $coveredHeight, coveredWidth: $coveredWidth,
                             isLandscape: isLandscape, availableHeight: geo.size.height, availableWidth: geo.size.width,
                             onShow: show, onDetails: showDetails)
            }
        }
        .mapScope(mapScope)
        .background(ReiseStil.papier.ignoresSafeArea())
        .preference(key: AssistantBottomClearanceKey.self, value: coveredHeight)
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
        .onChange(of: requestedDay, initial: true) { _, day in if let day { pickDay(day) } }
        .onChange(of: routeInput, initial: true) { _, _ in refreshRoutes() }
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

    /// Zurück, Suche und die Tage schweben über der Karte.
    private var controls: some View {
        VStack(spacing: Stitch.Space.s) {
            HStack(spacing: Stitch.Space.s) {
                Button(action: onBack) { Image(systemName: "chevron.left") }
                    .buttonStyle(HeaderIconButton())
                    .accessibilityLabel(backLabel)
                    .accessibilityIdentifier("trip-back-library")
                if searching {
                    searchBar
                } else {
                    Spacer(minLength: 0)
                    Button {
                        withAnimation(reduceMotion ? nil : .smooth(duration: 0.25)) { searching = true }
                        searchFocused = true
                    } label: { Image(systemName: "magnifyingglass") }
                        .buttonStyle(HeaderIconButton())
                        .accessibilityLabel("Orte durchsuchen")
                        .accessibilityIdentifier("map-search")
                }
            }
            .padding(.horizontal, Stitch.Space.page)
            if !calendar.days.isEmpty { dayPills }
        }
        .padding(.top, Stitch.Space.xs)
    }

    private var dayPills: some View {
        ScrollViewReader { reader in
            ScrollView(.horizontal) {
                HStack(spacing: Stitch.Space.xs) {
                    dayPill("Alle", spoken: "Alle Tage", day: nil).id("alle")
                    ForEach(calendar.days) { day in
                        dayPill("\(calendar.weekday(day)) \(day.dayOfMonth)", spoken: calendar.dayTitle(day), day: day).id(day.rawValue)
                    }
                }
                .padding(.horizontal, Stitch.Space.page)
                .padding(.vertical, Stitch.Space.xxs)
            }
            .scrollIndicators(.hidden)
            .scrollClipDisabled()
            .onChange(of: selectedDay, initial: true) { _, day in reader.scrollTo(day?.rawValue ?? "alle", anchor: .center) }
        }
        .accessibilityLabel("Reisetage")
    }

    private func dayPill(_ title: String, spoken: String, day: TripDay?) -> some View {
        let selected = selectedDay == day
        return Button {
            if !selected { Haptik.auswahl() }
            pickDay(day)
        } label: {
            Text(title).schrift(.neben.semibold).monospacedDigit()
                .foregroundStyle(selected ? ReiseStil.papier : ReiseStil.tinte)
                .padding(.horizontal, Stitch.Space.m)
                .frame(minHeight: Stitch.Size.touch)
                .background(selected ? ReiseStil.tinte : Stitch.card, in: Capsule())
                .stitchElevation(.pinned)
                .contentShape(Capsule())
        }
        .buttonStyle(KartenDruck())
        .accessibilityLabel(spoken)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("map-day-\(day?.rawValue ?? "all")")
    }

    /// Suchfeld und Filter: Tippen filtert Karte und Liste nach Name oder Art.
    private var searchBar: some View {
        HStack(spacing: 0) {
            TextField("Orte durchsuchen", text: $query,
                      prompt: Text(dynamicTypeSize.isAccessibilitySize ? "Suche" : "Orte durchsuchen").foregroundColor(Stitch.inkSoft))
                .schrift(.text).foregroundStyle(Stitch.ink)
                .frame(minHeight: Stitch.Size.touch)
                .focused($searchFocused)
                .submitLabel(.search)
                .accessibilityLabel("Orte durchsuchen")
                .accessibilityIdentifier("map-search-field")
            Menu {
                Picker("Filter", selection: $filter) {
                    ForEach(MapFilter.allCases) { item in
                        if let symbol = item.symbol { Label(item.title, systemImage: symbol).tag(item) } else { Text(item.title).tag(item) }
                    }
                }
            } label: {
                Image(systemName: filter == .all ? "slider.horizontal.3" : "line.3.horizontal.decrease.circle.fill")
                    .font(.body.weight(.semibold)).foregroundStyle(Stitch.ink)
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .frame(width: Stitch.Size.touch, height: Stitch.Size.touch)
            }
            .accessibilityLabel(filter == .all ? "Filter" : "Filter: \(filter.title)")
            .accessibilityIdentifier("map-filter")
            Button {
                query = ""
                filter = .all
                searchFocused = false
                withAnimation(reduceMotion ? nil : .smooth(duration: 0.25)) { searching = false }
            } label: {
                Image(systemName: "xmark").font(.body.weight(.semibold)).foregroundStyle(Stitch.ink)
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .frame(width: Stitch.Size.touch, height: Stitch.Size.touch).contentShape(Rectangle())
            }
            .buttonStyle(RundDruck())
            .accessibilityLabel("Suche beenden")
            .accessibilityIdentifier("map-search-close")
        }
        .padding(.leading, Stitch.Space.m)
        .background(Stitch.card, in: Capsule())
        .stitchElevation(.pinned)
    }

    /// MapKit nie ohne Ausschnitt zeigen: Sonst wählt es selbst einen nach dem Land des Geräts.
    @ViewBuilder private var mapStage: some View {
        if hasAutoFittedCamera {
            map
        } else {
            StudioArtwork(destination: store.data.trip.destination?.nilIfEmpty ?? store.tripName, variant: 1)
                .ignoresSafeArea()
                .onAppear { fitInitialCameraIfNeeded() }
        }
    }

    private var map: some View {
        MapReader { proxy in
            Map(position: $camera, scope: mapScope) {
                ForEach(routes.filter { selectedDay == nil || $0.day == selectedDay }) { entry in
                    RouteDots(lines: selectedDay == nil ? entry.lines : partialLines ?? entry.lines,
                              region: visibleRegion, width: mapSize.width, opacity: selectedDay == nil ? 0.5 : 1)
                }
                // Der gewählte Ort kommt zuletzt und liegt damit über einer Gruppe an derselben Stelle.
                // Gruppen haben keinen Ort und bleiben auch ohne Auswahl dabei.
                ForEach(mapPinGroups.filter { $0.place == nil || $0.place?.id != selectedID } + mapPinGroups.filter { $0.place != nil && $0.place?.id == selectedID }) { group in
                    Annotation(group.title, coordinate: group.markerCoordinate, anchor: group.place == nil || route == nil ? .bottom : .center) {
                        if let place = group.place {
                            let number = route?.places.firstIndex(where: { $0.id == place.id }).map { $0 + 1 }
                            Button { select(place) } label: {
                                if let number {
                                    HaltPin(place: place, number: number, next: nextStopID == place.id,
                                            selected: selectedID == place.id, pending: pendingPins.contains(place.id))
                                } else {
                                    StampPin(place: place, root: store.root, selected: selectedID == place.id,
                                             number: nil, pending: pendingPins.contains(place.id))
                                }
                            }
                            .buttonStyle(RundDruck())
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
                            .buttonStyle(RundDruck())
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
                                .buttonStyle(RundDruck())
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
            .mapControls { }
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
            // Liegt eine Gruppe hinter der gewählten Marke, steht sie daneben. Sonst schaut nur ein Rest ihres Schilds hervor.
            if places.count > 1, let selected, let span = visibleRegion?.span, mapSize.width > 0 {
                let shift = MapPinClustering.sideShift(of: cluster.center, besides: selected.point, width: mapSize.width)
                group.longitudeShift = Double(shift / mapSize.width) * span.longitudeDelta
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
        // Ist ein Tag gewählt, zählen seine Halte. Sonst auch offene Ideen: man soll sehen, wo sie liegen.
        if let rect = Self.initialCameraRect(for: (selectedDay == nil ? visible + ideas : visible).compactMap(\.coordinate))
            ?? Self.initialCameraRect(for: (visible + ideas).compactMap(\.coordinate)) {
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
        let rawWidth = max(maxX - minX, minimumExtent)
        let rawHeight = max(maxY - minY, minimumExtent)
        // Schmale Ausschnitte brauchen mehr seitlichen Rand, damit die Namenspillen der Pins nicht abgeschnitten werden.
        let horizontalPadding: Double = rawWidth < rawHeight * 1.2 || valid.count <= 4 ? 1.55 : 1.35
        let width = rawWidth * horizontalPadding
        let height = rawHeight * 1.25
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
        selectionRequest += 1
    }

    private func showDetails(_ place: Place) {
        focus(place)
        detail = place
    }

    /// Die Auswahl eines sichtbaren Pins löst keine zweite Kamerabewegung aus.
    private func select(_ place: Place) {
        Haptik.auswahl()
        withAnimation(reduceMotion ? nil : .snappy) {
            focus(place)
            if detent == .collapsed { detent = .half }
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

/// Ein Halt des gewählten Tages: Nummer und Name wie im Tagesplan.
private struct HaltPin: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let place: Place
    let number: Int
    let next: Bool
    let selected: Bool
    let pending: Bool

    var body: some View {
        HaltKreis(number: number, visited: place.visited, next: next)
            .overlay(Circle().inset(by: -2).stroke(selected ? ReiseStil.link : Stitch.card, lineWidth: 3))
            .stitchElevation(.object)
            .frame(width: Stitch.Size.touch, height: Stitch.Size.touch)
            .contentShape(Circle())
            .overlay(alignment: .bottom) {
                Text(place.title).schrift(.klein.semibold).foregroundStyle(ReiseStil.tinte)
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .lineLimit(1).fixedSize()
                    .padding(.horizontal, Stitch.Space.xs).padding(.vertical, 2)
                    .background(Stitch.card, in: Capsule())
                    .offset(y: 20)
                    .allowsHitTesting(false)
            }
            .offset(y: pending ? -36 : 0)
            .opacity(pending ? 0 : 1)
            .animation(reduceMotion || pending ? nil : .spring(response: 0.32, dampingFraction: 0.74), value: pending)
            // Der gewählte Halt hebt sich, so findet ihn das Auge sofort wieder.
            .scaleEffect(selected ? 1.12 : 1)
            .animation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.6), value: selected)
    }
}

struct StampPin: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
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
                    Circle().fill(Stitch.card)
                        .overlay(Image(systemName: place.symbol).foregroundStyle(Stitch.ink))
                }
            }
            .padding(3)
            .background {
                outline.fill(selected ? ReiseStil.link : Stitch.card)
                    .rotationEffect(.degrees(-45))
                    .stitchElevation(.object)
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
    @ScaledMetric(relativeTo: .caption) private var minimum: CGFloat = 22
    let text: String

    var body: some View {
        Text(text)
            .schrift(.klein.semibold)
            .foregroundStyle(ReiseStil.papier)
            .padding(.horizontal, 5)
            .frame(minWidth: minimum, minHeight: minimum)
            .fixedSize()
            .background(ReiseStil.link, in: Capsule())
            .overlay(Capsule().strokeBorder(Stitch.card, lineWidth: 1.5))
            .accessibilityHidden(true)
    }
}

private struct MapPinGroup: Identifiable {
    let places: [Place]
    /// Versatz der Marke neben den gewählten Ort. Gezoomt wird weiter auf die echte Mitte.
    var longitudeShift: CLLocationDegrees = 0
    var markerCoordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: coordinate.latitude, longitude: coordinate.longitude + longitudeShift)
    }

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
                            .schrift(.text.semibold)
                        if !place.address.isEmpty {
                            Text(place.address)
                                .schrift(.klein)
                                .foregroundStyle(Stitch.inkSoft)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(ZeilenDruck())
                .accessibilityIdentifier("map-cluster-choice-\(place.id)")
            }
            .blattKopf("Orte auswählen", closeLabel: "Abbrechen", onClose: { dismiss() })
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
        let shape = RoundedRectangle(cornerRadius: Stitch.Radius.small, style: .continuous)
        return ReiseOrtsbild(place: place, root: root, width: 96)
            .frame(width: size, height: size)
            .clipShape(shape)
            .overlay(shape.strokeBorder(Stitch.card, lineWidth: 2))
    }
}

struct PlaceDetail: View {
    @Environment(AlbumStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.tripClock) private var clock
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .footnote) private var visitedStampReserve: CGFloat = 112
    var placeID: String
    @State private var editing = false
    @State private var choosingDay = false
    @State private var viewing: PhotoViewing?
    @State private var pickingPhoto = false
    @State private var photoItem: PhotosPickerItem?
    @State private var photoFailed = false
    /// Nur nach dem Abhaken auf diesem Screen, nicht bei jedem Öffnen.
    @State private var celebrates = false

    var place: Place? { store.places.first { $0.id == placeID } }
    private var calendar: TripCalendar { clock?.calendar ?? store.tripCalendar }

    /// Bild bis an den Rand, Name, Zeit und eigener Satz. Unten steht fest, was unterwegs zählt: abhaken und hingehen.
    var body: some View {
        NavigationStack {
            if let place {
                ZStack(alignment: .topTrailing) {
                    ScrollView {
                        VStack(alignment: .leading, spacing: Stitch.Space.m) {
                            hero(place)
                            VStack(alignment: .leading, spacing: Stitch.Space.m) {
                                titleBlock(place)
                                if !place.note.isEmpty {
                                    Text(place.note).schrift(.text).foregroundStyle(Stitch.ink)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                if !place.address.isEmpty || place.coordinate != nil { mapCard(place) }
                                tiles(place)
                                photosSection(place)
                                if let url = LinkValidation.url(place.sourceURL) {
                                    Link(destination: url) {
                                        Label("Bei \(place.sourceLabel) ansehen", systemImage: "globe")
                                    }
                                    .buttonStyle(StitchButton())
                                }
                                // Wikimedia verlangt die Nennung jeder Urheberin; leise ganz unten.
                                if hasCredits(place) { credits(place) }
                            }
                            .padding(.horizontal, Stitch.Space.page)
                        }
                        .padding(.bottom, Stitch.Space.l)
                    }
                    .accessibilityIdentifier("place-detail-scroll")
                    .scrollIndicators(.hidden)
                    .ignoresSafeArea(edges: .top)

                    HStack(spacing: Stitch.Space.xs) {
                        Button { editing = true } label: { Image(systemName: "pencil") }
                            .buttonStyle(HeaderIconButton())
                            .accessibilityLabel("Bearbeiten")
                            .accessibilityIdentifier("place-detail-edit")
                        Button { dismiss() } label: { Image(systemName: "xmark") }
                            .buttonStyle(HeaderIconButton())
                            .accessibilityLabel("Schließen")
                    }
                    .padding(.trailing, Stitch.Space.page)
                    .padding(.top, Stitch.Space.xs)
                }
                .festeAktion { actions(place) }
                .background(PaperBackground())
                .toolbar(.hidden, for: .navigationBar)
                .sheet(isPresented: $editing) { PlaceEditor(place: place) }
                .sheet(isPresented: $choosingDay) {
                    DayChoiceSheet(place: place, store: store) { choosingDay = false }
                }
                .photoViewer($viewing, root: store.root)
                .photosPicker(isPresented: $pickingPhoto, selection: $photoItem, matching: .images)
                .task(id: photoItem) { await savePhoto(for: place) }
                .alert("Das Foto konnte nicht gespeichert werden", isPresented: $photoFailed) {
                    Button("Schließen", role: .cancel) {}
                }
            }
        }
        // Gelöscht (im Editor): Das Detail hat nichts mehr zu zeigen.
        .onChange(of: place == nil) { _, gone in if gone { dismiss() } }
    }

    // MARK: Kopf

    private func hero(_ place: Place) -> some View {
        Button { viewing = place.viewing() } label: {
            Color.clear.frame(maxWidth: .infinity).frame(height: 236)
                .background { ReiseOrtsbild(place: place, root: store.root, width: 1080) }
                .clipped()
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .allowsHitTesting(!place.photoAssets.isEmpty)
        .accessibilityLabel("Bild von \(place.title)")
        .accessibilityHidden(place.photoAssets.isEmpty)
        .overlay(alignment: .bottomTrailing) {
            if place.visited {
                VisitedStamp()
                    .background { if celebrates && !reduceMotion { VisitSparkles() } }
                    .padding(.trailing, Stitch.Space.l)
                    .offset(y: 36)
                    .transition(reduceMotion ? .opacity : .scale(scale: 1.8).combined(with: .opacity))
            }
        }
        .animation(reduceMotion ? Stitch.Motion.reducedFade : .spring(response: 0.34, dampingFraction: 0.55), value: place.visited)
        .zIndex(1)
    }

    private func titleBlock(_ place: Place) -> some View {
        VStack(alignment: .leading, spacing: Stitch.Space.xxs) {
            Text(place.title).schrift(.ortGross).foregroundStyle(Stitch.ink)
                .ohneWortbruch(place.title)
                .fixedSize(horizontal: false, vertical: true)
                // Der Stempel ragt rechts in die erste Zeile; bei Barrierefreiheitsschrift steht der Titel darunter über die volle Breite.
                .padding(.trailing, place.visited && !type.isAccessibilitySize ? min(visitedStampReserve, 140) : 0)
                .padding(.top, place.visited && type.isAccessibilitySize ? Stitch.Space.xl + Stitch.Space.xs : 0)
                .accessibilityAddTraits(.isHeader)
            Text(when(place)).schrift(.neben).foregroundStyle(Stitch.inkSoft).monospacedDigit()
            if let from = authorLine(place) { Text(from).schrift(.klein).foregroundStyle(Stitch.inkSoft) }
        }
    }

    /// „Samstag, 10:06 bis 10:51“, ohne Tag die Art des Ortes.
    private func when(_ place: Place) -> String {
        guard let day = place.plannedDate, calendar.contains(day) else { return place.category }
        let weekday = calendar.weekday(day, style: .wide)
        guard let stop = store.stops(for: day, calendar: calendar).first(where: { $0.id == place.id }) else { return calendar.dayTitle(day) }
        return "\(weekday), \(stop.zeitraum)"
    }

    private func authorLine(_ place: Place) -> String? {
        guard place.author != store.me, place.author.localizedCaseInsensitiveCompare("Wir") != .orderedSame else { return nil }
        return "Von \(place.author) eingeworfen"
    }

    // MARK: Karte und Kacheln

    private func mapCard(_ place: Place) -> some View {
        let plan = place.plannedDate.map { store.plan(for: $0) } ?? []
        let number = plan.firstIndex { $0.id == place.id }.map { $0 + 1 }
        let next = plan.first { !$0.visited }?.id == place.id
        let row = type.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: Stitch.Space.s)) : AnyLayout(HStackLayout(spacing: Stitch.Space.s))
        return VStack(spacing: 0) {
            if let coordinate = place.coordinate {
                Map(initialPosition: .region(MKCoordinateRegion(center: coordinate, latitudinalMeters: 420, longitudinalMeters: 420)), interactionModes: []) {
                    Annotation(place.title, coordinate: coordinate) {
                        Group {
                            if let number { HaltKreis(number: number, visited: place.visited, next: next) } else { ortspunkt(place) }
                        }
                        .overlay(Circle().inset(by: -2).stroke(Stitch.card, lineWidth: 3))
                    }
                    .annotationTitles(.hidden)
                }
                .mapStyle(.standard(elevation: .flat, emphasis: .muted, pointsOfInterest: .excludingAll))
                .frame(height: 124)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
            row {
                Text(place.address.isEmpty ? store.data.trip.destination ?? store.tripName : place.address)
                    .schrift(.neben.semibold).foregroundStyle(Stitch.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if place.coordinate != nil {
                    // „Karte öffnen“ heißt überall sonst die Karte in Album.
                    Button("Apple Karten") { openInMaps(place) }
                        .buttonStyle(LeiserKnopf())
                        .accessibilityLabel("In Apple Karten öffnen")
                }
            }
            .padding(.horizontal, Stitch.Space.m)
            .padding(.vertical, Stitch.Space.s)
        }
        .background(Stitch.card)
        .clipShape(RoundedRectangle(cornerRadius: Stitch.Radius.card, style: .continuous))
    }

    private func ortspunkt(_ place: Place) -> some View {
        Image(systemName: place.symbol).font(.system(size: 14, weight: .bold))
            .foregroundStyle(ReiseStil.papier)
            .frame(width: 30, height: 30)
            .background(ReiseStil.link, in: Circle())
    }

    private func tiles(_ place: Place) -> some View {
        let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: Stitch.Space.xs)) : AnyLayout(HStackLayout(spacing: Stitch.Space.xs))
        return layout {
            // Nach dem letzten Halt ist das Foto die Hauptaktion unten und steht nicht noch einmal hier.
            if !photoIsNext(place) {
                Button { pickingPhoto = true } label: { Kachel(title: "Foto", symbol: "photo.badge.plus") }
                    .accessibilityLabel("Foto hinzufügen")
                    .accessibilityIdentifier("place-detail-photo")
            }
            Button { choosingDay = true } label: { Kachel(title: "Tag", symbol: "calendar") }
                .accessibilityLabel("Tag")
                .accessibilityValue(place.plannedDate.map { calendar.dayTitle($0) } ?? "Noch offen")
                .accessibilityIdentifier("place-detail-plan")
            if let url = LinkValidation.url(place.sourceURL) {
                ShareLink(item: url, subject: Text(place.title)) { Kachel(title: "Teilen", symbol: "square.and.arrow.up") }
                    .accessibilityLabel("Teilen")
            } else {
                ShareLink(item: [place.title, place.address].filter { !$0.isEmpty }.joined(separator: ", ")) {
                    Kachel(title: "Teilen", symbol: "square.and.arrow.up")
                }
                .accessibilityLabel("Teilen")
            }
        }
        .buttonStyle(KartenDruck())
    }

    // MARK: Fotos

    @ViewBuilder private func photosSection(_ place: Place) -> some View {
        let own = store.tripMemories.filter { $0.placeID == place.id }
        if !own.isEmpty {
            VStack(alignment: .leading, spacing: Stitch.Space.s) {
                SectionTitle("Eure Fotos")
                ScrollView(.horizontal) {
                    HStack(spacing: Stitch.Space.xs) {
                        ForEach(own) { photo in
                            Button { viewing = store.viewing(photo, in: own) } label: {
                                Color.clear.frame(width: 116, height: 100)
                                    .background {
                                        LokaleFotoflaeche(url: store.tripMemoryURL(for: photo, thumbnail: true)) { Stitch.card }
                                    }
                                    .clipShape(RoundedRectangle(cornerRadius: Stitch.Radius.small, style: .continuous))
                            }
                            .buttonStyle(KartenDruck())
                            .accessibilityLabel(photo.caption.isEmpty ? "Eigenes Foto von \(place.title)" : photo.caption)
                            .transition(reduceMotion ? .opacity : .scale(scale: 0.6).combined(with: .opacity))
                        }
                    }
                }
                .scrollIndicators(.hidden)
                .scrollClipDisabled()
            }
            .padding(.top, Stitch.Space.xs)
        }
        if place.photoAssets.count > 1 {
            VStack(alignment: .leading, spacing: Stitch.Space.s) {
                SectionTitle(title: "Bilder vom Ort") {
                    Button("Alle ansehen") { viewing = place.viewing() }
                        .buttonStyle(TextActionButton())
                        .accessibilityIdentifier("place-detail-gallery")
                }
                PhotoStack(photos: place.photoAssets, root: store.root, title: place.title, subtitle: place.category, showsCaption: false) { photo, source in
                    viewing = place.viewing(photo, from: source)
                }
                .frame(height: 300)
            }
            .padding(.top, Stitch.Space.xs)
        }
    }

    private func savePhoto(for place: Place) async {
        guard let photoItem else { return }
        let data = try? await photoItem.loadTransferable(type: Data.self)
        guard !Task.isCancelled else { return }
        let saved = withAnimation(reduceMotion ? nil : Stitch.Motion.decisionReturn) {
            data.flatMap { store.addTripMemory(data: $0, placeID: place.id) }
        }
        if saved != nil { Haptik.erfolg() } else { _ = store.takeError(); photoFailed = true }
        self.photoItem = nil
    }

    // MARK: Feste Aktionen

    /// Vor dem Besuch „Besucht“ und „Route“, danach der Weg zum nächsten Halt. Eine offene Idee braucht zuerst einen Tag.
    @ViewBuilder private func actions(_ place: Place) -> some View {
        if !place.franked {
            Button("Tag wählen", systemImage: "calendar") { choosingDay = true }
                .buttonStyle(StitchButton(primary: true))
        } else if place.visited {
            let undo = type.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(spacing: Stitch.Space.xs))
            undo {
                Text(visitedLine(place)).schrift(.neben).foregroundStyle(Stitch.inkSoft).monospacedDigit()
                Button("Rückgängig") {
                    celebrates = false
                    Haptik.auswahl()
                    withAnimation(reduceMotion ? nil : Stitch.Motion.panel) { _ = store.unmarkVisited(placeID: place.id) }
                }
                .buttonStyle(TextActionButton())
                .accessibilityHint("Nimmt den Besuch zurück")
                .accessibilityIdentifier("besucht-rueckgaengig")
            }
            if let next = following(place) {
                RouteKnopf(place: next, title: "Weiter zu \(next.title)")
            } else if photoIsNext(place) {
                Button("Foto von hier hinzufügen", systemImage: "photo.badge.plus") { pickingPhoto = true }
                    .buttonStyle(StitchButton(primary: true))
                    .accessibilityIdentifier("place-detail-photo")
            }
        } else {
            let pair = type.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: Stitch.Space.xs)) : AnyLayout(HStackLayout(spacing: Stitch.Space.s))
            pair {
                BesuchtKnopf { visit(place) }
                if place.coordinate != nil { RouteKnopf(place: place, title: "Route") }
            }
        }
    }

    /// „Um 10:12 besucht“, an einem anderen Tag mit Wochentag. Ohne gemerkte Zeit nur „Besucht“.
    private func visitedLine(_ place: Place) -> String {
        guard let date = VisitTimes.date(for: place.id, albumID: store.data.albumID) else { return "Besucht" }
        let time = SunArcScale.label(calendar.minute(of: date))
        let day = calendar.day(from: date)
        return day == calendar.today ? "Um \(time) besucht" : "\(calendar.weekday(day, style: .wide)) um \(time) besucht"
    }

    /// Der Stempel fällt aufs Bild, darunter tritt der nächste Schritt an die Stelle von „Besucht“.
    private func visit(_ place: Place) {
        withAnimation(reduceMotion ? nil : Stitch.Motion.panel) {
            guard store.markVisited(placeID: place.id) else { return }
            celebrates = true
            Haptik.stempel(reduceMotion: reduceMotion)
        }
    }

    /// Besucht und kein weiterer Halt an diesem Tag: Jetzt ist das Foto dran.
    private func photoIsNext(_ place: Place) -> Bool { place.franked && place.visited && following(place) == nil }

    /// Der nächste offene Halt am selben Tag.
    private func following(_ place: Place) -> Place? {
        guard let day = place.plannedDate else { return nil }
        return store.plan(for: day).first { !$0.visited && $0.coordinate != nil }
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
        .schrift(.klein).foregroundStyle(Stitch.inkSoft).tint(Stitch.inkSoft)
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
