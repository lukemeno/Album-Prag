import SwiftUI
import MapKit

/// Die Höhen des Blatts über der Karte, einschließlich vollständig geschlossen.
enum DrawerDetent: CaseIterable, Hashable { case hidden, collapsed, half, full }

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
    @Environment(\.tageslichtPalette) private var palette
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    @Binding var detent: DrawerDetent
    @Binding var filter: MapFilter
    /// Suchtext aus der Kartenleiste; leer zeigt alles.
    var query = ""
    @Binding var selectedID: String?
    @Binding var selectionRequest: Int
    /// Eingerasteter Blattrand, damit die Karte zwischen Rastpunkten stabil bleibt.
    @Binding var coveredHeight: CGFloat
    @Binding var coveredWidth: CGFloat
    let namespace: Namespace.ID
    let isLandscape: Bool
    let availableHeight: CGFloat
    let availableWidth: CGFloat
    let carousel: MapDayCarousel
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
            if detent != .hidden {
                if detent == .collapsed {
                    navigationStrip
                    ScrollView { carousel }
                        .scrollBounceBehavior(.basedOnSize)
                } else {
                    Group {
                        if dynamicTypeSize.isAccessibilitySize { compactHeader } else { header }
                    }
                    .onGeometryChange(for: CGSize.self) { $0.size } action: { headerSize = $0 }
                    .contentShape(Rectangle())
                    if editing {
                        editList
                    } else {
                        drawerList(includesHeader: dynamicTypeSize.isAccessibilitySize)
                    }
                }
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
            if detent != .hidden {
                // Karte (Halb) oder Papier (Liste voll); reicht unter die Tab-Leiste oder an die linke Bildschirmkante.
                Rectangle().fill(.regularMaterial)
                    .overlay {
                        let color = listOnPaper ? palette.page : palette.card
                        color.opacity(listOnPaper || reduceTransparency || contrast == .increased ? 1 : TageslichtPalette.glassOpacity)
                    }
                    .matchedGeometryEffect(id: "places-drawer-surface", in: namespace, isSource: detent != .hidden)
                    .clipShape(surfaceShape)
                    .stitchElevation(listOnPaper ? .flat : .floating)
                    .ignoresSafeArea(edges: isLandscape ? .leading : .bottom)
            }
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
        .sheet(isPresented: $proposing) { DayPlanPreview() }
    }

    // MARK: Größe

    private var availableExtent: CGFloat { isLandscape ? availableWidth : availableHeight }

    private func extent(for detent: DrawerDetent) -> CGFloat {
        switch detent {
        case .hidden: 0
        case .collapsed: isLandscape ? min(360, availableWidth) : min(232, availableHeight * 0.39)
        case .half:
            isLandscape ? min(max(availableWidth * 0.46, 420), availableWidth) : max(headerSize.height, availableHeight * 0.5)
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

    /// Voll aufgezogen liegt die Liste direkt auf dem Papier (Figma 06); sonst ist das Blatt eine weiße Karte (Figma 05).
    private var listOnPaper: Bool { detent == .full && !isLandscape }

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

    private var header: some View {
        VStack(spacing: Stitch.Space.s) {
            navigationStrip
            HStack(alignment: .center, spacing: Stitch.Space.s) {
                headerIdentity
                Spacer(minLength: 0)
                if hasHeaderActions {
                    if !editing { planDaysButton }
                    organizeButton
                }
                closeHeaderButton
            }
            .padding(.horizontal, Stitch.Space.page)
        }
        .padding(.bottom, Stitch.Space.s)
    }

    /// Bei großer Schrift scrollen Titel und Untertitel mit den Orten.
    private var compactHeader: some View {
        HStack(spacing: Stitch.Space.s) {
            navigationStrip
            if editing {
                Button { editing = false } label: {
                    Image(systemName: "checkmark")
                        .font(.system(size: 17, weight: .semibold))
                        .frame(width: Stitch.Size.button, height: Stitch.Size.button)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Fertig")
            } else if hasHeaderActions {
                Menu {
                    planDaysButton
                    organizeButton
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .font(.system(size: 17, weight: .semibold))
                        .frame(width: Stitch.Size.button, height: Stitch.Size.button)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Listenaktionen")
            }
            closeHeaderButton
        }
        .padding(.trailing, Stitch.Space.page)
    }

    private var headerIdentity: some View {
        VStack(alignment: .leading, spacing: Stitch.Space.xxs) {
            Text(title)
                .font(Stitch.Face.section)
                .foregroundStyle(Stitch.ink)
                .fixedSize(horizontal: false, vertical: true)
                .matchedGeometryEffect(id: "places-drawer-title", in: namespace, isSource: detent != .hidden)
            Text(subtitle).font(.footnote).foregroundStyle(Stitch.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var hasHeaderActions: Bool { !planned.isEmpty && (!isLandscape || detent != .collapsed) }

    private var planDaysButton: some View {
        Button("Planen") { proposing = true }
            .buttonStyle(TextActionButton())
            .accessibilityLabel("Tage planen")
            .accessibilityHint("Schlägt für jeden Tag eine Runde vor")
    }

    private var organizeButton: some View {
        Button(editing ? "Fertig" : "Ordnen") { editing.toggle() }
            .buttonStyle(TextActionButton(tint: Stitch.ink))
            .accessibilityHint(editing ? "" : "Tage und Reihenfolge von Hand ändern")
    }

    private var closeHeaderButton: some View {
        let size = dynamicTypeSize.isAccessibilitySize ? Stitch.Size.button : Stitch.Size.touch
        return Button {
            editing = false
            move(to: .hidden)
        } label: {
            Image(systemName: "xmark")
                .font(.footnote.weight(.semibold))
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .foregroundStyle(Stitch.inkSoft)
                .frame(width: size, height: size)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Liste schließen")
    }

    private var title: String {
        if planned.isEmpty { return "Noch keine Orte" }
        let count = visiblePlaces.count
        return count == 1 ? "1 Ort" : "\(count) Orte"
    }

    private var subtitle: String {
        if planned.isEmpty { return "Orte mit Reisetag stehen hier. Ideen siehst du als Punkte auf der Karte." }
        if let today = store.tripCalendar.todayInTrip {
            let count = store.plan(for: today).count
            return count == 0 ? "Heute ist noch nichts geplant" : "Heute \(count == 1 ? "1 Ort" : "\(count) Orte")"
        }
        let days = Set(planned.compactMap(\.plannedDate)).count
        let open = planned.filter { $0.plannedDate == nil }.count
        var parts = [days == 1 ? "1 Tag geplant" : "\(days) Tage geplant"]
        if open > 0 { parts.append("\(open) ohne Tag") }
        return parts.joined(separator: " · ")
    }

    /// Griff: Ziehen oder Tippen ändert die Höhe.
    private var navigationStrip: some View {
        let compact = detent == .collapsed
        let full = detent == .full
        return HStack(spacing: 0) {
            Button {
                editing = false
                move(to: compact ? .half : .collapsed)
            } label: {
                Image(systemName: compact ? "list.bullet" : "calendar")
                    .frame(width: 48, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel(compact ? "Liste öffnen" : "Tagesroute anzeigen")
            .accessibilityIdentifier(compact ? "map-day-list" : "map-day-overview")
            grabber
            if compact {
                closeHeaderButton
            } else {
                Button {
                    if full { editing = false }
                    toggleGrabber()
                } label: {
                    Image(systemName: full ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right")
                        .frame(width: 48, height: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel(full ? "Verkleinern" : "Vergrößern")
                .accessibilityIdentifier("map-list-resize")
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .padding(.horizontal, 10)
        .foregroundStyle(palette.link)
        .buttonStyle(.plain)
    }

    private var grabber: some View {
        Capsule().fill(Stitch.inkSoft.opacity(0.4)).frame(width: 40, height: 5)
            .frame(maxWidth: .infinity, minHeight: Stitch.Size.touch)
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
                case .collapsed: move(to: .hidden)
                case .hidden: break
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
        let calendar = clock?.calendar ?? store.tripCalendar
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

    private func drawerList(includesHeader: Bool) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    if includesHeader {
                        headerIdentity
                            .padding(.bottom, Stitch.Space.s)
                    }
                    ForEach(listItems) { item in
                        switch item {
                        case .section(let section, let topSpacing):
                            sectionHeader(section)
                                .padding(.top, topSpacing)
                        case .place(let stop):
                            PlaceRow(stop: stop, root: store.root, selected: selectedID == stop.id, onPaper: listOnPaper,
                                     onShow: { onShow(stop.place) }, onDetails: { onDetails(stop.place) })
                                .padding(.top, Stitch.Space.s)
                        }
                    }
                    if listOnPaper {
                        Button { move(to: .half) } label: { Label("Karte wieder anzeigen", systemImage: "map") }
                            .buttonStyle(StitchButton())
                            .padding(.top, Stitch.Space.xl)
                            .accessibilityIdentifier("map-show-map")
                    }
                }
                .scrollTargetLayout()
                .padding(.horizontal, Stitch.Space.page)
                .padding(.top, Stitch.Space.s)
                .padding(.bottom, Stitch.Space.xl)
            }
            .scrollIndicators(.hidden)
            .accessibilityIdentifier("map-places-list")
            .onChange(of: selectionRequest) { _, _ in
                updateListPosition(using: proxy)
            }
            .onChange(of: detent) { _, _ in
                updateListPosition(using: proxy)
            }
            .onAppear {
                updateListPosition(using: proxy)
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
        guard !initialScrollApplied,
              selectionRequest == 0,
              selectedID == nil,
              let today = (clock?.calendar ?? store.tripCalendar).todayInTrip else { return }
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
            let title = section.isToday ? Text("\(Text("Heute").foregroundStyle(palette.link)) \(date)") : date
            let status = Text("Noch frei").font(.subheadline)
            Text("\(title)\n\(status)")
                .font(.title3.weight(.semibold))
                .foregroundStyle(palette.ink)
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
                if section.isToday { Text("Heute").foregroundStyle(palette.link) }
                Text(section.title).foregroundStyle(palette.ink)
            }
            .font(Stitch.Face.section)
            if !stacked { Spacer(minLength: 0) }
            Text(status)
                .font(.footnote.weight(.medium))
                .foregroundStyle(palette.ink)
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
            ForEach(store.tripCalendar.days) { day in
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
            if !outside.isEmpty {
                SwiftUI.Section("Außerhalb der Reise") { ForEach(outside) { editRow($0) } }
                    .listRowBackground(Stitch.card)
            }
            let open = planned.filter { $0.plannedDate == nil }
            if !open.isEmpty {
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
            Text(place.title).font(.body.weight(.semibold)).foregroundStyle(Stitch.ink)
            Spacer(minLength: 0)
            DayMenu(place: place)
        }
    }
}

/// Ein Ort als Zeile: kleine Marke, Name in Serif, Art und Tageszeit; darunter Route und Tag.
/// Tippen zeigt ihn auf der Karte, der Pfeil öffnet das Detail.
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
    /// Breite des Vorschaubilds. Die Aktionszeile rückt um Bild und Abstand ein, damit sie unter dem Namen beginnt.
    private let thumbWidth: CGFloat = 52

    var body: some View {
        let largeType = dynamicTypeSize.isAccessibilitySize
        let actions = largeType
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Stitch.Space.xxs))
            : AnyLayout(HStackLayout(spacing: Stitch.Space.l))
        VStack(alignment: .leading, spacing: Stitch.Space.xs) {
            HStack(spacing: Stitch.Space.s) {
                Button(action: onShow) {
                    HStack(spacing: Stitch.Space.s) {
                        if !largeType {
                            ReiseOrtsbild(place: place, root: root, width: 160)
                                .frame(width: thumbWidth, height: 56)
                                .clipShape(RoundedRectangle(cornerRadius: Stitch.Radius.small, style: .continuous))
                                .accessibilityHidden(true)
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: Stitch.Space.xs) {
                                Text(place.title).font(Stitch.Face.place(22, relativeTo: .title3)).foregroundStyle(Stitch.ink)
                                    .multilineTextAlignment(.leading).lineLimit(largeType ? nil : 2)
                                if place.visited {
                                    Image(systemName: "checkmark.seal.fill").foregroundStyle(Stitch.inkSoft).accessibilityLabel("Besucht")
                                }
                            }
                            Text(meta).font(.footnote).foregroundStyle(stop.note == nil ? DrawerAccessibilityColors.secondary : DrawerAccessibilityColors.accent)
                        }
                        .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint(place.coordinate == nil ? "Keine Kartenposition verfügbar; öffnet die Ortsdetails" : "Zeigt den Ort auf der Karte")
                .accessibilityIdentifier("place-row-\(place.id)")
                Button(action: onDetails) {
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold)).foregroundStyle(Stitch.inkSoft)
                        .frame(minWidth: Stitch.Size.touch, minHeight: Stitch.Size.touch)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Details zu \(place.title)")
                .accessibilityIdentifier("place-details-\(place.id)")
            }
            actions {
                if place.coordinate != nil {
                    Button { openWalkingRoute(to: place) } label: { Label("Route", systemImage: "figure.walk") }
                        .buttonStyle(TextActionButton(tint: DrawerAccessibilityColors.accent))
                }
                if place.category != "Unterkunft" { DayMenu(place: place) }
                if !largeType { Spacer(minLength: 0) }
            }
            .padding(.leading, largeType ? 0 : thumbWidth + Stitch.Space.s)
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
        return parts.joined(separator: " · ")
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
            Picker("Tag", selection: Binding(get: { place.plannedDate }, set: { store.assign(place, toDate: $0) })) {
                Text("Noch ohne Tag").tag(nil as TripDay?)
                if let date = place.plannedDate, !calendar.contains(date) {
                    Text("\(calendar.dayTitle(date)) · außerhalb").tag(Optional(date))
                }
                ForEach(calendar.days) { Text(calendar.dayTitle($0)).tag(Optional($0)) }
            }
        } label: {
            Label(label, systemImage: "calendar")
                .font(.subheadline.weight(.semibold)).foregroundStyle(DrawerAccessibilityColors.accent)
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
