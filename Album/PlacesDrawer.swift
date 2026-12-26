import SwiftUI
import MapKit

/// Die Höhen des Blatts über der Karte; eingeklappt bleibt der Kopf mit dem Tag stehen.
enum DrawerDetent: CaseIterable, Hashable { case collapsed, half, full }

/// Wählt den Rastpunkt aus der tatsächlichen Fingerposition und einem kleinen, begrenzten Schwunganteil.
/// So kann die Systemprognose einen Zug unterstützen, aber keinen kurzen Zug über mehrere Rastpunkte werfen.
enum DrawerDetentResolver {
    static func target(
        from current: DrawerDetent,
        actualTranslation: CGFloat,
        predictedTranslation: CGFloat,
        extents: [DrawerDetent: CGFloat]
    ) -> DrawerDetent {
        guard let startingExtent = extents[current] else { return current }

        let momentum = predictedTranslation - actualTranslation
        let nextExtent = extents.values
            .filter { momentum >= 0 ? $0 < startingExtent : $0 > startingExtent }
            .min { abs($0 - startingExtent) < abs($1 - startingExtent) }
        let neighboringDistance = nextExtent.map { abs($0 - startingExtent) } ?? 0
        let momentumLimit = min(64, neighboringDistance * 0.2)
        let boundedMomentum = min(max(momentum, -momentumLimit), momentumLimit)
        let projectedExtent = startingExtent - actualTranslation - boundedMomentum

        return DrawerDetent.allCases.reduce(current) { closest, candidate in
            guard let candidateExtent = extents[candidate],
                  let closestExtent = extents[closest] else { return closest }
            return abs(candidateExtent - projectedExtent) < abs(closestExtent - projectedExtent) ? candidate : closest
        }
    }
}

private enum DrawerDragAxis: Equatable { case horizontal, vertical }

// Texte im Blatt: Markenfarben, auf Karte und Papier lesbar.
private enum DrawerAccessibilityColors {
    static let accent = Stitch.action
    static let secondary = Stitch.inkSoft
}

/// Ein Blatt Papier über der Karte: alle beschlossenen Orte nach Tagen, mit Fotos, Route und Tag.
/// Ersetzt das frühere Tagesplan-Blatt; Planen und Umsortieren passieren hier.
/// Bewusst Teil der Karten-Ansicht statt eines Systemblatts, damit die Tab-Leiste erreichbar bleibt.
struct PlacesDrawer: View {
    @Environment(AlbumStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.tripClock) private var clock
    @Binding var detent: DrawerDetent
    @Binding var filter: MapFilter
    /// Suchtext aus der Kartenleiste; leer zeigt alles.
    var query = ""
    /// Der gewählte Tag; nil zeigt alle.
    var day: TripDay?
    @Binding var selectedID: String?
    @Binding var selectionRequest: Int
    /// Eingerasteter Blattrand, damit die Karte zwischen Rastpunkten stabil bleibt.
    @Binding var coveredHeight: CGFloat
    @Binding var coveredWidth: CGFloat
    let isLandscape: Bool
    let availableHeight: CGFloat
    let availableWidth: CGFloat
    var onShow: (Place) -> Void
    var onDetails: (Place) -> Void

    @State private var headerSize = CGSize(width: 360, height: 150)
    @State private var drag: CGFloat = 0
    @State private var dragAxis: DrawerDragAxis?
    @State private var handledSelectionRequest = 0
    @State private var pendingSelectionRequest: Int?
    @State private var initialScrollApplied = false
    @State private var pendingInitialScrollTarget: String?
    @State private var editing = false
    @State private var proposing = false

    var body: some View {
        VStack(spacing: 0) {
            header
                .onGeometryChange(for: CGSize.self) { $0.size } action: { headerSize = $0 }
                .contentShape(Rectangle())
            if detent != .collapsed {
                if editing { editList } else { drawerList }
            }
        }
        .frame(width: isLandscape ? layoutExtent : nil,
               height: isLandscape ? nil : layoutExtent,
               alignment: .topLeading)
        .frame(maxWidth: isLandscape ? nil : .infinity,
               maxHeight: isLandscape ? .infinity : nil,
               alignment: .topLeading)
        .clipped()
        .background(alignment: .topLeading) {
            Rectangle().fill(Stitch.paper)
                .clipShape(surfaceShape)
                .stitchElevation(detent == .full && !isLandscape ? .flat : .floating)
                .ignoresSafeArea(edges: isLandscape ? [.leading, .bottom] : .bottom)
        }
        // Unterhalb des kleinsten Blatts bleibt der Kopf vollständig und fährt als Einheit aus dem Bild.
        .offset(x: isLandscape ? currentExtent - layoutExtent : 0,
                y: isLandscape ? 0 : layoutExtent - currentExtent)
        .onChange(of: detent) { _, _ in reportCovered() }
        .onChange(of: availableHeight) { _, _ in reportCovered() }
        .onChange(of: availableWidth) { _, _ in reportCovered() }
        .onChange(of: isLandscape) { _, _ in
            drag = 0
            dragAxis = nil
            reportCovered()
        }
        .onChange(of: headerSize) { _, _ in reportCovered() }
        .onAppear(perform: reportCovered)
        .onChange(of: editing) { _, isEditing in if isEditing { move(to: .full) } }
        .onChange(of: day) { editing = false }
        .sheet(isPresented: $proposing) { DayPlanPreview() }
    }

    // MARK: Größe

    private var availableExtent: CGFloat { isLandscape ? availableWidth : availableHeight }

    private func extent(for detent: DrawerDetent) -> CGFloat {
        switch detent {
        case .collapsed: isLandscape ? min(320, availableWidth) : min(headerSize.height, availableHeight * 0.5)
        case .half:
            isLandscape ? min(max(availableWidth * 0.46, 420), availableWidth) : max(headerSize.height + 60, availableHeight * (dynamicTypeSize.isAccessibilitySize ? 0.5 : 0.4))
        case .full:
            isLandscape ? min(max(availableWidth * 0.66, 480), availableWidth) : max(headerSize.height, availableHeight)
        }
    }

    private var currentExtent: CGFloat {
        min(max(extent(for: detent) - drag, 0), max(availableExtent, isLandscape ? headerSize.width : headerSize.height))
    }

    private var layoutExtent: CGFloat {
        // Beim Schließen bleibt das innere Layout am gestarteten Rastpunkt stabil;
        // die ganze Fläche folgt dem Finger über den Offset, statt die Liste pro Frame neu zu setzen.
        max(max(extent(for: detent), currentExtent), extent(for: .collapsed))
    }

    private var surfaceShape: UnevenRoundedRectangle {
        UnevenRoundedRectangle(
            topLeadingRadius: isLandscape ? 0 : Stitch.Radius.card,
            bottomLeadingRadius: 0,
            bottomTrailingRadius: isLandscape ? Stitch.Radius.card : 0,
            topTrailingRadius: Stitch.Radius.card,
            style: .continuous
        )
    }

    private func reportCovered() {
        let settledExtent = extent(for: detent)
        let newHeight = isLandscape ? 0 : settledExtent
        let newWidth = isLandscape ? settledExtent : 0
        if coveredHeight != newHeight { coveredHeight = newHeight }
        if coveredWidth != newWidth { coveredWidth = newWidth }
    }

    private func move(to target: DrawerDetent) {
        if detent != target { Haptik.auswahl() }
        withAnimation(reduceMotion ? nil : Stitch.Motion.panel) {
            detent = target
            drag = 0
        }
    }

    private func updateDrag(_ value: DragGesture.Value) {
        let translation = value.translation
        let primary = isLandscape ? abs(translation.width) : abs(translation.height)
        let secondary = isLandscape ? abs(translation.height) : abs(translation.width)
        let activeAxis: DrawerDragAxis = isLandscape ? .horizontal : .vertical
        if dragAxis == nil {
            guard max(primary, secondary) >= 8 else { return }
            if primary > secondary * 1.1 {
                dragAxis = activeAxis
            } else if secondary > primary * 1.1 {
                dragAxis = isLandscape ? .vertical : .horizontal
            }
        }
        if dragAxis == activeAxis { drag = isLandscape ? -translation.width : translation.height }
    }

    private var grabberGesture: some Gesture {
        DragGesture(minimumDistance: 6, coordinateSpace: .global)
            .onChanged { updateDrag($0) }
            .exclusively(before: TapGesture())
            .onEnded { result in
                switch result {
                case .first(let value): finishDrag(value)
                case .second: toggleGrabber()
                }
            }
    }

    private func finishDrag(_ value: DragGesture.Value) {
        defer {
            dragAxis = nil
            drag = 0
        }
        let activeAxis: DrawerDragAxis = isLandscape ? .horizontal : .vertical
        guard dragAxis == activeAxis else { return }
        let actualTranslation = isLandscape ? -value.translation.width : value.translation.height
        let predictedTranslation = isLandscape ? -value.predictedEndTranslation.width : value.predictedEndTranslation.height
        let extents = Dictionary(uniqueKeysWithValues: DrawerDetent.allCases.map { ($0, extent(for: $0)) })
        let target = DrawerDetentResolver.target(
            from: detent,
            actualTranslation: actualTranslation,
            predictedTranslation: predictedTranslation,
            extents: extents
        )
        if target != .full { editing = false }
        move(to: target)
    }

    private func toggleGrabber() {
        move(to: detent == .half ? .full : .half)
    }

    // MARK: Kopf

    private var planned: [Place] { store.franked.filter { $0.category != "Unterkunft" } }

    /// Griff, Tag und „Ordnen“, mehr steht nicht im Kopf.
    private var header: some View {
        VStack(spacing: 0) {
            // 44 pt zum Greifen; die unteren 12 pt liegen hinter dem Titel, damit der Kopf nicht höher wird.
            grabber.padding(.bottom, -12)
            let stacked = dynamicTypeSize.isAccessibilitySize
            let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: Stitch.Space.xs)) : AnyLayout(HStackLayout(spacing: Stitch.Space.s))
            layout {
                VStack(alignment: .leading, spacing: 0) {
                    Text(title).schrift(.abschnitt).foregroundStyle(Stitch.ink)
                        .accessibilityAddTraits(.isHeader)
                    Text(subtitle).schrift(.klein).foregroundStyle(Stitch.inkSoft).monospacedDigit()
                        .accessibilityIdentifier("map-day-estimate")
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                if canOrganize {
                    Button(editing ? "Fertig" : "Ordnen") {
                        Haptik.auswahl()
                        editing.toggle()
                    }
                        .buttonStyle(KopfTextButton())
                        .accessibilityHint(editing ? "" : "Tage und Reihenfolge von Hand ändern")
                }
            }
            .padding(.horizontal, Stitch.Space.page)
        }
        .padding(.bottom, Stitch.Space.s)
    }

    private var canOrganize: Bool {
        guard let day else { return !planned.isEmpty }
        return !store.plan(for: day).isEmpty
    }

    private var title: String {
        if let day { return calendar.dayTitle(day) }
        return planned.isEmpty ? "Noch keine Orte" : "Alle Tage"
    }

    private var subtitle: String {
        if let day {
            let stops = dayStops(day)
            if stops.isEmpty { return "Noch frei" }
            let walk = stops.dropFirst().compactMap(\.walkingMinutes).reduce(0, +)
            let count = stops.count == 1 ? "1 Ort" : "\(stops.count) Orte"
            return walk > 0 ? "\(count), \(walk) Min. zu Fuß" : count
        }
        if planned.isEmpty { return "Orte mit Reisetag stehen hier. Ideen siehst du als Punkte auf der Karte." }
        if let today = store.tripCalendar.todayInTrip {
            let count = store.plan(for: today).count
            return count == 0 ? "Heute ist noch nichts geplant" : "Heute \(count == 1 ? "1 Ort" : "\(count) Orte")"
        }
        let days = Set(planned.compactMap(\.plannedDate)).count
        let open = planned.filter { $0.plannedDate == nil }.count
        var parts = [planned.count == 1 ? "1 Ort" : "\(planned.count) Orte", days == 1 ? "1 Tag geplant" : "\(days) Tage geplant"]
        if open > 0 { parts.append("\(open) ohne Tag") }
        return parts.joined(separator: ", ")
    }

    private var calendar: TripCalendar { clock?.calendar ?? store.tripCalendar }

    /// Zeiten aus dem ganzen Tag rechnen, erst dann filtern: Ein Filter verschiebt keine Uhrzeiten.
    private func dayStops(_ day: TripDay) -> [PlanStop] {
        store.stops(for: day, calendar: calendar).filter { filter.matches($0.place.category) && matchesQuery($0.place) }
    }

    /// Griff: Ziehen oder Tippen ändert die Höhe.
    private var grabber: some View {
        Capsule().fill(Stitch.inkSoft.opacity(0.4)).frame(width: 40, height: 5)
            .padding(.top, Stitch.Space.xs)
            .frame(maxWidth: .infinity, minHeight: Stitch.Size.touch, alignment: .top)
            .contentShape(Rectangle())
            .gesture(grabberGesture)
            .accessibilityElement()
            .accessibilityAddTraits(.isButton)
        .accessibilityLabel(detent == .full ? "Liste einklappen" : "Liste ausklappen")
        .accessibilityHint("Ziehen ändert die Höhe der Ortsliste")
        .accessibilityAction { toggleGrabber() }
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: move(to: detent == .collapsed ? .half : .full)
            case .decrement:
                switch detent {
                case .full: move(to: .half)
                case .half: move(to: .collapsed)
                case .collapsed: break
                }
            @unknown default: break
            }
        }
    }

    // MARK: Liste

    private struct Section: Identifiable {
        /// Immer mit „section-“ davor: Orte und Abschnitte teilen sich die Kennungen der Liste.
        let id: String
        let title: String
        var isToday = false
        let stops: [PlanStop]
    }

    private enum ListItem: Identifiable {
        case section(Section, topSpacing: CGFloat)
        case place(PlanStop)

        var id: String {
            switch self {
            case .section(let section, _): section.id
            case .place(let stop): stop.id
            }
        }
    }

    private func matchesQuery(_ place: Place) -> Bool {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty || place.title.localizedCaseInsensitiveContains(text) || place.category.localizedCaseInsensitiveContains(text)
    }

    private var visiblePlaces: [Place] { store.franked.filter { filter.matches($0.category) && matchesQuery($0) } }

    private var sections: [Section] {
        let today = calendar.todayInTrip
        var result: [Section] = []
        // Die Unterkunft zuerst: Unterwegs ist ihre Adresse das, was man am häufigsten sucht.
        let hotels = visiblePlaces.filter { $0.category == "Unterkunft" }
        if !hotels.isEmpty {
            result.append(Section(id: "section-hotel", title: "Unterkunft", stops: hotels.map { PlanStop(place: $0, slot: "", note: nil) }))
        }
        for day in calendar.days {
            // Zeiten aus dem ganzen Tag rechnen, erst dann filtern: Ein Filter verschiebt keine Uhrzeiten.
            let stops = store.stops(for: day, calendar: calendar).filter {
                $0.place.category != "Unterkunft" && filter.matches($0.place.category) && matchesQuery($0.place)
            }
            // Mit Filter nur Tage mit Treffern; ohne Filter alle Reisetage, damit freie Tage sichtbar sind.
            guard !stops.isEmpty || (filter == .all && query.isEmpty) else { continue }
            result.append(Section(id: "section-day-\(day.rawValue)", title: calendar.dayTitle(day), isToday: day == today, stops: stops))
        }
        let outside = visiblePlaces.filter { $0.plannedDate.map { !calendar.contains($0) } == true && $0.category != "Unterkunft" }
        if !outside.isEmpty {
            result.append(Section(id: "section-outside", title: "Außerhalb der Reise", stops: outside.map { PlanStop(place: $0, slot: "", note: nil) }))
        }
        let unresolved = visiblePlaces.filter { $0.plannedDate == nil && $0.day != nil && $0.category != "Unterkunft" }
        if !unresolved.isEmpty {
            result.append(Section(id: "section-legacy", title: "Alter Reisetag prüfen", stops: unresolved.map { PlanStop(place: $0, slot: "", note: nil) }))
        }
        let open = visiblePlaces.filter { $0.plannedDate == nil && $0.day == nil && $0.category != "Unterkunft" }
        if !open.isEmpty {
            result.append(Section(id: "section-open", title: "Noch ohne Tag", stops: open.map { PlanStop(place: $0, slot: "", note: nil) }))
        }
        return result
    }

    private var listItems: [ListItem] {
        let groups = sections
        return groups.enumerated().flatMap { index, section in
            let consecutiveFreeDays = index > 0 && section.stops.isEmpty && groups[index - 1].stops.isEmpty
            let spacing = consecutiveFreeDays ? Stitch.Space.m : Stitch.Space.xl
            var items: [ListItem] = [.section(section, topSpacing: index == 0 ? 0 : spacing)]
            items.append(contentsOf: section.stops.map(ListItem.place))
            return items
        }
    }

    private var drawerList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if let day { dayCard(day) } else { allDays }
                    if !calendar.days.isEmpty && (!planned.isEmpty || !DayPlanPreview.agreedIdeas(in: store).isEmpty) {
                        Button("Tage planen", systemImage: "wand.and.stars") { proposing = true }
                            .buttonStyle(StitchButton())
                            .padding(.top, Stitch.Space.l)
                            .accessibilityHint("Zeigt einen Vorschlag für alle Reisetage")
                    }
                }
                .padding(.horizontal, Stitch.Space.page)
                .padding(.bottom, Stitch.Space.xl)
            }
            .scrollIndicators(.hidden)
            .accessibilityIdentifier("map-places-list")
            // Das Blatt schneidet die Liste unten ab, deshalb läuft sie dort aus.
            .overlay(alignment: .bottom) { WeicherRand(color: Stitch.paper, height: 32).ignoresSafeArea(edges: .bottom) }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if detent == .full && !isLandscape {
                    Button { move(to: .half) } label: {
                        // In sehr großer Schrift reicht ein Wort, sonst nimmt der Knopf der Liste den Platz.
                        Label(dynamicTypeSize.isAccessibilitySize ? "Karte" : "Karte wieder anzeigen", systemImage: "map")
                    }
                        .buttonStyle(StitchButton())
                        .accessibilityLabel("Karte wieder anzeigen")
                        .accessibilityIdentifier("map-show-map")
                        .padding(.horizontal, Stitch.Space.page)
                        .padding(.top, Stitch.Space.xs)
                        .padding(.bottom, Stitch.Space.s)
                        .background(Stitch.paper)
                }
            }
            .onChange(of: selectionRequest) { _, _ in
                updateListPosition(using: proxy)
            }
            .onChange(of: detent) { _, _ in
                updateListPosition(using: proxy)
            }
            // Die Karte öffnet erst ohne, dann mit Tag. Der Sprung zu heute zählt erst, wenn „Alle“ zu sehen ist.
            .onChange(of: day) { _, _ in
                pendingInitialScrollTarget = nil
                initialScrollApplied = false
            }
            // Während die Tageskarte zur ganzen Liste wechselt, geht der Sprung ins Leere. Darum erst danach.
            .task(id: day) {
                guard day == nil else { return }
                try? await Task.sleep(for: .milliseconds(reduceMotion ? 50 : 450))
                guard !Task.isCancelled else { return }
                updateListPosition(using: proxy)
            }
            .onAppear {
                updateListPosition(using: proxy)
            }
        }
    }

    /// Die Halte des gewählten Tages in einer Karte, mit denselben Nummern wie auf der Karte darüber.
    @ViewBuilder private func dayCard(_ day: TripDay) -> some View {
        let stops = dayStops(day)
        let next = store.plan(for: day).first { !$0.visited }?.id
        let order = store.plan(for: day).map(\.id)
        if stops.isEmpty {
            Text(filter == .all && query.isEmpty ? "Dieser Tag ist noch frei." : "An diesem Tag passt nichts zur Suche.")
                .schrift(.text).foregroundStyle(Stitch.inkSoft)
                .padding(.vertical, Stitch.Space.s)
        } else {
            VStack(spacing: 0) {
                ForEach(stops) { stop in
                    let isNext = stop.id == next
                    if stop.id != stops.first?.id { Rectangle().fill(Stitch.line).frame(height: 1) }
                    Button { onDetails(stop.place) } label: {
                        HaltZeile(number: (order.firstIndex(of: stop.id) ?? 0) + 1, stop: stop, next: isNext,
                                  detail: stop.place.visited ? "Besucht" : isNext ? "Als Nächstes" : stop.place.category, showsArrow: true)
                            .padding(.horizontal, Stitch.Space.m)
                            .background(selectedID == stop.id ? ReiseStil.auswahl : .clear)
                    }
                    .buttonStyle(ZeilenDruck())
                    .contextMenu {
                        if stop.place.coordinate != nil {
                            Button("Route", systemImage: "figure.walk") { openWalkingRoute(to: stop.place) }
                            Button("Auf der Karte zeigen", systemImage: "mappin.and.ellipse") { onShow(stop.place) }
                        }
                    }
                    .accessibilityAddTraits(selectedID == stop.id ? .isSelected : [])
                    .accessibilityHint("Öffnet die Ortsdetails")
                    .accessibilityIdentifier("place-row-\(stop.id)")
                    .id(stop.id)
                }
            }
            .background(Stitch.card)
            .clipShape(RoundedRectangle(cornerRadius: Stitch.Radius.card, style: .continuous))
        }
    }

    private var allDays: some View {
        LazyVStack(alignment: .leading, spacing: 0) {
            ForEach(listItems) { item in
                switch item {
                case .section(let section, let topSpacing):
                    sectionHeader(section)
                        .padding(.top, topSpacing)
                case .place(let stop):
                    PlaceRow(stop: stop, root: store.root, selected: selectedID == stop.id, onPaper: true,
                             onShow: { onShow(stop.place) }, onDetails: { onDetails(stop.place) })
                        .padding(.top, Stitch.Space.s)
                }
            }
        }
    }

    private var listIsVisible: Bool {
        detent == .half || detent == .full
    }

    @discardableResult
    private func revealPendingSelection(using proxy: ScrollViewProxy) -> Bool {
        guard listIsVisible,
              selectionRequest != handledSelectionRequest,
              let selectedID,
              sections.contains(where: { section in section.stops.contains { $0.id == selectedID } }) else { return false }

        let request = selectionRequest
        let expectedID = selectedID
        let expectedFilter = filter.rawValue
        guard pendingSelectionRequest != request else { return true }
        pendingSelectionRequest = request
        DispatchQueue.main.async {
            guard self.pendingSelectionRequest == request else { return }
            guard request == selectionRequest,
                  self.selectedID == expectedID,
                  self.filter.rawValue == expectedFilter,
                  self.listIsVisible,
                  self.sections.contains(where: { section in section.stops.contains { $0.id == expectedID } }) else {
                self.pendingSelectionRequest = nil
                return
            }
            self.pendingSelectionRequest = nil
            self.handledSelectionRequest = request
            self.initialScrollApplied = true
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.3)) {
                proxy.scrollTo(expectedID, anchor: .top)
            }
        }
        return true
    }

    private func updateListPosition(using proxy: ScrollViewProxy) {
        guard listIsVisible else { return }
        if revealPendingSelection(using: proxy) { return }
        guard !initialScrollApplied, day == nil,
              selectionRequest == 0,
              selectedID == nil,
              let today = calendar.todayInTrip else { return }
        let targetID = "section-day-\(today.rawValue)"
        let expectedFilter = filter.rawValue
        guard sections.contains(where: { $0.id == targetID }) else { return }
        guard pendingInitialScrollTarget != targetID else { return }
        pendingInitialScrollTarget = targetID
        DispatchQueue.main.async {
            guard self.pendingInitialScrollTarget == targetID else { return }
            guard !self.initialScrollApplied,
                  self.selectionRequest == 0,
                  self.selectedID == nil,
                  self.filter.rawValue == expectedFilter,
                  self.listIsVisible,
                  self.sections.contains(where: { $0.id == targetID }) else {
                self.pendingInitialScrollTarget = nil
                return
            }
            self.pendingInitialScrollTarget = nil
            self.initialScrollApplied = true
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.3)) {
                proxy.scrollTo(targetID, anchor: .top)
            }
        }
    }

    @ViewBuilder private func sectionHeader(_ section: Section) -> some View {
        if section.stops.isEmpty {
            let date = Text(section.title)
            let title = section.isToday ? Text("\(Text("Heute").foregroundStyle(Stitch.action)) \(date)") : date
            let status = Text("Noch frei").font(AlbumSchrift.neben.font)  // bleibt Text für die Einbettung
            Text("\(title)\n\(status)")
                .schrift(.abschnitt)
                .foregroundStyle(Stitch.ink)
                .lineSpacing(Stitch.Space.xxs)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityLabel(section.title)
                .accessibilityValue(section.isToday ? "Heute, Noch frei" : "Noch frei")
                .accessibilityAddTraits(.isHeader)
        } else {
            occupiedSectionHeader(section)
        }
    }

    private func occupiedSectionHeader(_ section: Section) -> some View {
        let count = section.stops.count
        let status = count == 1 ? "1 Ort" : "\(count) Orte"
        let stacked = dynamicTypeSize.isAccessibilitySize
        let layout = stacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Stitch.Space.xxs))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: Stitch.Space.xs))
        return layout {
            HStack(alignment: .firstTextBaseline, spacing: Stitch.Space.xs) {
                if section.isToday { Text("Heute").foregroundStyle(Stitch.action) }
                Text(section.title).foregroundStyle(Stitch.ink)
            }
            .schrift(.abschnitt)
            if !stacked { Spacer(minLength: 0) }
            Text(status)
                .schrift(.klein)
                .foregroundStyle(Stitch.ink)
                .fixedSize(horizontal: !stacked, vertical: true)
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(section.title)
        .accessibilityValue(section.isToday ? "Heute, \(status)" : status)
        .accessibilityAddTraits([.isHeader, .isStaticText])
    }

    // MARK: Bearbeiten

    private var editList: some View {
        List {
            ForEach(day.map { [$0] } ?? store.tripCalendar.days) { day in
                let places = store.plan(for: day)
                SwiftUI.Section(store.tripCalendar.dayTitle(day)) {
                    if places.isEmpty { Text("Noch frei").foregroundStyle(DrawerAccessibilityColors.secondary) }
                    ForEach(places) { editRow($0) }
                        .onMove { source, destination in
                            var ids = places.map(\.id)
                            ids.move(fromOffsets: source, toOffset: destination)
                            store.reorder(date: day, ids: ids)
                        }
                }
                .listRowBackground(Stitch.card)
            }
            let outside = planned.filter { $0.plannedDate.map { !store.tripCalendar.contains($0) } == true }
            if day == nil && !outside.isEmpty {
                SwiftUI.Section("Außerhalb der Reise") { ForEach(outside) { editRow($0) } }
                    .listRowBackground(Stitch.card)
            }
            let open = planned.filter { $0.plannedDate == nil }
            if day == nil && !open.isEmpty {
                SwiftUI.Section("Noch ohne Tag") { ForEach(open) { editRow($0) } }
                    .listRowBackground(Stitch.card)
            }
        }
        .environment(\.editMode, .constant(.active))
        .scrollContentBackground(.hidden)
    }

    private func editRow(_ place: Place) -> some View {
        HStack(spacing: Stitch.Space.s) {
            ReiseOrtsbild(place: place, root: store.root, width: 120).frame(width: Stitch.Size.thumb, height: Stitch.Size.thumb)
                .clipShape(RoundedRectangle(cornerRadius: Stitch.Radius.thumb, style: .continuous))
                .accessibilityHidden(true)
            Text(place.title).schrift(.text.semibold).foregroundStyle(Stitch.ink)
            Spacer(minLength: 0)
            DayMenu(place: place)
        }
    }
}

/// Ein Ort als Zeile; darunter Route, Tag und „Karte“.
/// Tippen öffnet wie überall die Details.
private struct PlaceRow: View {
    @Environment(AlbumStore.self) private var store
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let stop: PlanStop
    let root: URL
    let selected: Bool
    /// Liegt die Zeile auf dem Papier (Liste voll), ist sie eine weiße Karte; auf der weißen Karte liegt sie auf Papier.
    var onPaper = false
    var onShow: () -> Void
    var onDetails: () -> Void
    private var place: Place { stop.place }

    var body: some View {
        let largeType = dynamicTypeSize.isAccessibilitySize
        let actions = largeType
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Stitch.Space.xxs))
            : AnyLayout(HStackLayout(spacing: Stitch.Space.m))
        VStack(alignment: .leading, spacing: Stitch.Space.xs) {
            HStack(spacing: Stitch.Space.xxs) {
                Button(action: onDetails) {
                    OrtInhalt(place: place, root: root, subtitle: meta,
                              subtitleColor: stop.note == nil ? DrawerAccessibilityColors.secondary : DrawerAccessibilityColors.accent,
                              visited: place.visited)
                }
                .buttonStyle(ZeilenDruck())
                .accessibilityHint("Öffnet die Ortsdetails")
                .accessibilityIdentifier("place-row-\(place.id)")
                Button(action: onDetails) {
                    ZeilenPfeil()
                        .frame(minWidth: Stitch.Size.touch, minHeight: Stitch.Size.touch)
                        .contentShape(Rectangle())
                }
                .buttonStyle(RundDruck())
                .accessibilityLabel("Details zu \(place.title)")
                .accessibilityIdentifier("place-details-\(place.id)")
            }
            actions {
                if place.coordinate != nil {
                    Button { openWalkingRoute(to: place) } label: { Label("Route", systemImage: "figure.walk") }
                        .buttonStyle(TextActionButton(tint: DrawerAccessibilityColors.accent))
                }
                if place.category != "Unterkunft" { DayMenu(place: place) }
                if place.coordinate != nil {
                    Button(action: onShow) { Label("Karte", systemImage: "mappin.and.ellipse") }
                        .buttonStyle(TextActionButton(tint: DrawerAccessibilityColors.accent))
                        .accessibilityLabel("\(place.title) auf der Karte zeigen")
                        .accessibilityIdentifier("place-show-\(place.id)")
                }
                if !largeType { Spacer(minLength: 0) }
            }
        }
        .padding(Stitch.Space.s)
        .background(onPaper ? Stitch.card : Stitch.paper,
                    in: RoundedRectangle(cornerRadius: Stitch.Radius.card, style: .continuous))
        .overlay {
            if selected {
                RoundedRectangle(cornerRadius: Stitch.Radius.card, style: .continuous)
                    .strokeBorder(Stitch.action, lineWidth: 2)
                    .allowsHitTesting(false)
            }
        }
        .stitchElevation(onPaper && !selected ? .pinned : .flat)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    /// „Sehenswert · 10:06 · bis 18:00“ – nur was stimmt; Unbekanntes bleibt weg.
    private var meta: String {
        var parts = [place.category]
        if let minute = stop.arrivalMinute { parts.append(SunArcScale.label(minute)) }
        else if !stop.slot.isEmpty { parts.append(stop.slot) }
        if let note = stop.note { parts.append(note) } else if let hint = closingHint { parts.append(hint) }
        return parts.filter { !$0.isEmpty }.map { $0.replacingOccurrences(of: " ", with: "\u{00a0}") }
            .joined(separator: " · ")
    }

    private var calendar: TripCalendar { store.tripCalendar }

    private var closingHint: String? {
        guard let day = place.plannedDate, calendar.contains(day), let hours = place.openingHours.flatMap(OpeningHours.init),
              let weekday = DayPlanGenerator.weekday(day, calendar: calendar) else { return nil }
        let ranges = hours.ranges(weekday: weekday)
        guard let last = ranges.last, !(last.lowerBound == 0 && last.upperBound >= 1440) else { return nil }
        return "bis \(OpeningHours.clock(last.upperBound))"
    }
}

/// Tag eines Ortes wählen; der Ort kommt ans Ende des Tages.
struct DayMenu: View {
    @Environment(AlbumStore.self) private var store
    let place: Place
    var body: some View {
        Menu {
            Picker("Tag", selection: Binding(get: { place.plannedDate }, set: { store.assign(place, toDate: $0); Haptik.ablegen() })) {
                Text("Noch ohne Tag").tag(nil as TripDay?)
                if let date = place.plannedDate, !calendar.contains(date) {
                    Text("\(calendar.dayTitle(date)) · außerhalb").tag(Optional(date))
                }
                ForEach(calendar.days) { Text(calendar.dayTitle($0)).tag(Optional($0)) }
            }
        } label: {
            Label(label, systemImage: "calendar")
                .schrift(.neben.semibold).foregroundStyle(DrawerAccessibilityColors.accent)
                .frame(minHeight: Stitch.Size.touch)
        }
        .accessibilityLabel(place.plannedDate.map { "Tag ändern, jetzt \(calendar.dayTitle($0))" }
            ?? (place.day == nil ? "Tag festlegen" : "Alten Reisetag prüfen"))
    }

    private var calendar: TripCalendar { store.tripCalendar }

    private var label: String {
        if let date = place.plannedDate { return calendar.shortDate(date) }
        return place.day == nil ? "Tag festlegen" : "Alten Tag prüfen"
    }
}

/// Fußweg in Apple Karten.
func openWalkingRoute(to place: Place) {
    guard let coordinate = place.coordinate else { return }
    let item = MKMapItem(placemark: MKPlacemark(coordinate: coordinate))
    item.name = place.title
    item.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeWalking])
}
