import SwiftUI
import MapKit

enum IdeasMode: Int { case stack, list, collection }

struct NativeIdeasView: View {
    let onHome: () -> Void
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.verticalSizeClass) private var heightClass
    @Environment(\.colorScheme) private var colorScheme
    @State private var canReadMore = false
    @Namespace private var readingArea
    @Environment(AlbumStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Binding var sheet: NativeSheet?
    @Binding var mode: IdeasMode
    @Environment(\.nachOben) private var tabTaps
    /// Idee, die von außen (zum Beispiel von der Karte) direkt im Stapel erscheinen soll. Danach wieder nil.
    @Binding var requestedIdeaID: String?
    /// Angeforderte Idee steht vorn im Stapel, bis eine Entscheidung fällt.
    @State private var priorityID: String?
    @State private var category = "Alle"
    @State private var skipped = Set<String>()
    @State private var reviewed = Set<String>()
    @State private var lastDecision: IdeaDecision?
    /// Zurückgenommene Stimme, deren Karte noch in den Stapel zurückfliegen soll.
    @State private var returning: IdeaDecision?
    @State private var undoCount = 0
    @State private var decisionError: String?
    @State private var match: IdeaMatch?
    @State private var shownMatches = Set<String>()
    @State private var discoveryPresented = false
    @Environment(\.isExampleTrip) private var isExampleTrip
    @State private var distributing = false
    @Environment(NewIdeaTracker.self) private var newIdeas: NewIdeaTracker?
    private let categories = ["Alle", "Essen & Trinken", "Sehenswert", "Aussicht", "Shopping", DayPlanGenerator.nightlife, "Idee"]
    /// Filter für Ideen, die jemand mit Nein oder Ausblenden aussortiert hat.
    private let sortedOut = "Aussortiert"

    private var allIdeas: [Place] {
        // Ungelöste alte Tageszahlen bleiben hier sichtbar, bis jemand ein Datum wählt.
        let approvedButUnplanned = store.places.filter {
            $0.plannedDate == nil && $0.approvals.contains(store.me)
                && !$0.deferred && !$0.passedBy.contains(store.me)
        }
        // Liegt ein geplanter Tag nach einer Kürzung außerhalb der Reise, stünde der Ort sonst nirgends mehr.
        let visibleIDs = Set((store.inbox + store.franked.filter { $0.plannedDate == nil } + approvedButUnplanned
                              + store.outOfRangePlannedPlaces.filter { !$0.deferred && !$0.passedBy.contains(store.me) }).map(\.id))
        return store.places
            .filter { visibleIDs.contains($0.id) }
    }

    private var ideas: [Place] {
        allIdeas.filter { category == "Alle" || $0.category == category }
    }

    /// Anzeige: in dieser Sitzung neu gespeicherte Ideen zuerst (neueste oben), danach die Reihenfolge des Stores.
    private var listIdeas: [Place] {
        let fresh = newIdeas?.order ?? []
        guard !fresh.isEmpty else { return ideas }
        let head = fresh.compactMap { id in ideas.first { $0.id == id } }
        return head + ideas.filter { !fresh.contains($0.id) }
    }

    /// Noch nicht entschieden und in dieser Runde nicht auf „Offen“ gelegt. Eine angeforderte Idee kommt nach vorn.
    private var stack: [Place] {
        let open = store.inbox.filter { !skipped.contains($0.id) }
        guard let priorityID else { return open }
        return open.filter { $0.id == priorityID } + open.filter { $0.id != priorityID }
    }

    private var subtitle: String {
        if mode != .collection && hasNoIdeas { return "Noch keine Ideen" }
        switch mode {
        case .stack:
            // Allein gibt es nichts „gemeinsam“ zu entscheiden; erst mit Mitreisenden.
            let together = store.isShared ? " · gemeinsam entscheiden" : " · entscheiden"
            return (stack.count == 1 ? "Noch 1 Idee" : "Noch \(stack.count) Ideen") + together
        case .list:
            let count = category == sortedOut ? store.deferred.count : ideas.count
            let amount = count == 1 ? "1 Idee" : "\(count) Ideen"
            return category == "Alle" || type.isAccessibilitySize ? amount : "\(amount) · \(category)"
        case .collection:
            let count = store.collectionPosts.count
            if count == 0 { return "Links und Notizen zur Reise" }
            return count == 1 ? "1 Beitrag" : "\(count) Beiträge"
        }
    }

    private var hasNoIdeas: Bool { allIdeas.isEmpty && store.deferred.isEmpty }

    var body: some View {
        Group {
            if mode != .collection && hasNoIdeas && lastDecision == nil {
                emptyState
            } else if showsCompletion {
                completion
            } else if mode == .stack && stack.isEmpty {
                forLater
            } else {
                // Die leere Sammlung hat ihre Hauptaktion fest unten, danach reicht das Plus daneben.
                if mode == .collection && store.collectionPosts.isEmpty {
                    ideaBrowser.tabAktion {
                        Button("Ersten Link sammeln", systemImage: "plus") { sheet = .collectionComposer }
                            .buttonStyle(StitchButton(primary: true))
                            .accessibilityIdentifier("collection-first")
                    }
                } else {
                    ideaBrowser
                }
            }
        }
        .background(ReiseStil.papier.ignoresSafeArea())
        .sensoryFeedback(.impact(weight: .light), trigger: undoCount)
        .alert("Entscheidung nicht möglich", isPresented: Binding(
            get: { decisionError != nil }, set: { if !$0 { decisionError = nil } }
        )) {
            Button("OK") { decisionError = nil }
        } message: { Text(decisionError ?? "") }
        .sheet(item: $match) { result in
            IdeaMatchView(result: result)
        }
        .sheet(isPresented: $discoveryPresented) { NativeDiscoveryView() }
        .onAppear { openRequestedIdea() }
        .onChange(of: requestedIdeaID) { _, _ in openRequestedIdea() }
    }

    private var ideaBrowser: some View {
        GeometryReader { bounds in
            let viewportHeight = bounds.size.height
            let viewport = readingArea
            ScrollViewReader { reader in
                ScrollView {
                    if mode == .stack {
                        let split = heightClass == .compact && bounds.size.width >= 580 && type < .xxLarge
                        let reserved: CGFloat = split ? 68 : type.isAccessibilitySize ? 336 : type >= .xxLarge ? 196 : 136
                        studioStack(height: max(split ? 212 : 280, min(625, viewportHeight - reserved)), split: split)
                            .id(viewport)
                            .onGeometryChange(for: Bool.self) { proxy in
                                proxy.frame(in: .named(viewport)).maxY > viewportHeight + 18
                            } action: { more in canReadMore = more }
                    } else {
                        ideasContent
                    }
                }
                .scrollIndicators(.hidden)
                .scrollBounceBehavior(.basedOnSize)
                .coordinateSpace(name: viewport)
                .modifier(CollectionRefresh(active: mode == .collection, store: store))
                .onChange(of: mode == .stack ? stack.first?.id : nil) { _, next in
                    if next != nil { reader.scrollTo(viewport, anchor: .top) }
                }
                .onChange(of: tabTaps) { _, _ in
                    withAnimation(reduceMotion ? nil : .smooth(duration: 0.35)) {
                        if mode == .stack { reader.scrollTo(viewport, anchor: .top) }
                        else { reader.scrollTo(NachOben.anfang, anchor: .top) }
                    }
                }
            }
        }
    }

    private var ideasContent: some View {
        // Bei großer Schrift scrollt auch die Bereichsauswahl mit, damit die Ideen Platz haben.
        LazyVStack(alignment: .leading, spacing: 0, pinnedViews: type.isAccessibilitySize ? [] : [.sectionHeaders]) {
            tabHeader.id(NachOben.anfang)
            Section {
                VStack(alignment: .leading, spacing: Stitch.Space.m) {
                    if mode == .collection {
                        CollectionFeed()
                    } else {
                        undoButton
                        listContent
                        actionRows
                    }
                }
                .padding(.horizontal, Stitch.Space.page)
                .padding(.bottom, Stitch.Space.l)
            } header: {
                VStack(alignment: .leading, spacing: Stitch.Space.m) {
                    Text(subtitle).schrift(.neben).foregroundStyle(Stitch.inkSoft).monospacedDigit()
                    modeSwitch
                }
                .padding(.horizontal, Stitch.Space.page)
                .padding(.top, Stitch.Space.xs)
                .padding(.bottom, Stitch.Space.s)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(ReiseStil.papier)
            }
        }
    }

    private var showsCompletion: Bool {
        mode == .stack && store.inbox.isEmpty && (!hasNoIdeas || lastDecision != nil)
    }

    /// Derselbe Kopf wie auf jedem Tab. Nach einer Stimme steht statt der Gruppe kurz „zurücknehmen“ da.
    private var tabHeader: some View {
        let dates = ReiseStil.zeitraum(store.data.trip)
        return TabHeader(title: "Ideen", subtitle: [destination, dates].compactMap { $0 }.joined(separator: ", "), onBack: onHome) {
            if mode == .stack, let last = lastDecision, !showsCompletion {
                Button { undo(last) } label: { Image(systemName: "arrow.uturn.backward") }
                    .buttonStyle(HeaderIconButton())
                    .accessibilityLabel("Letzte Stimme zurücknehmen")
                    .accessibilityValue(last.choice.rawValue)
                    .accessibilityIdentifier("native-decide-undo")
            } else {
                KopfPersonen { sheet = .sharing }
            }
            if mode != .stack { EmptyView() }
            else if showsCompletion { moreMenu }
            else if hasNoIdeas && lastDecision == nil {
                Button { mode = .collection } label: { Image(systemName: "tray") }
                    .buttonStyle(HeaderIconButton())
                    .accessibilityLabel("Sammlung")
                    .accessibilityIdentifier("native-ideas-collection")
            } else {
                Button { openList() } label: { Image(systemName: "list.bullet") }
                    .buttonStyle(HeaderIconButton())
                    .accessibilityLabel("Liste")
                    .accessibilityIdentifier("native-ideas-list")
            }
        }
    }

    private var moreMenu: some View {
        Menu {
            Button("Alle Ideen", systemImage: "list.bullet") { openList() }
            Button("Sammlung", systemImage: "tray") { mode = .collection }
        } label: { HeaderIconLabel(symbol: "ellipsis") }
            .accessibilityLabel("Ideenbereiche")
    }

    private func openList() {
        category = allIdeas.isEmpty && !store.deferred.isEmpty ? sortedOut : "Alle"
        mode = .list
    }

    private var agreedIdeas: [Place] { DayPlanPreview.agreedIdeas(in: store) }

    /// Noch nicht geplant und noch nicht für alle entschieden.
    private var openIdeas: [Place] {
        let agreed = Set(agreedIdeas.map(\.id))
        return allIdeas.filter { !agreed.contains($0.id) && $0.passedBy.isEmpty && $0.category != "Unterkunft" }
    }

    private var completionTitle: String {
        let count = agreedIdeas.count
        if !store.isShared {
            return count == 0 ? "Noch kein Favorit" : count == 1 ? "Dein Favorit" : "Deine \(count) Favoriten"
        }
        if count == 0 { return "Noch keine gemeinsame Idee" }
        return "Bei \(count) \(count == 1 ? "Idee" : "Ideen") seid ihr euch einig"
    }

    private var completion: some View {
        ScrollView {
            VStack(spacing: Stitch.Space.m) {
                tabHeader
                VStack(spacing: Stitch.Space.m) {
                    finishedPostcards
                    Text(completionTitle)
                        .schrift(.titel)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: type.isAccessibilitySize ? .infinity : 260)
                        .accessibilityAddTraits(.isHeader)
                    moreFavorites
                    openRow
                    if !store.isShared && !isExampleTrip && !agreedIdeas.isEmpty { inviteRow }
                }
                .padding(.horizontal, Stitch.Space.page)
            }
            .foregroundStyle(ReiseStil.tinte)
            .padding(.bottom, Stitch.Space.l)
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
        .tabAktion {
            if let last = lastDecision {
                Button { undo(last) } label: {
                    Label("Letzte Stimme zurücknehmen", systemImage: "arrow.uturn.backward")
                }
                .buttonStyle(TextActionButton(tint: ReiseStil.link))
                .accessibilityIdentifier("native-decide-undo")
            }
            if agreedIdeas.isEmpty {
                Button("Auswahl öffnen") { openList() }
                    .buttonStyle(StitchButton(primary: true))
                    .accessibilityIdentifier("native-ideas-list")
            } else {
                // Ohne Reisetage gibt es nichts zu verteilen, dann kommt zuerst der Zeitraum.
                let undated = store.tripCalendar.days.isEmpty
                Button(undated ? "Zeitraum festlegen" : "Auf Tage verteilen") {
                    if undated { sheet = .editTrip(focusDates: true) } else { distributing = true }
                }
                    .buttonStyle(StitchButton(primary: true))
                    .accessibilityIdentifier("native-ideas-distribute")
            }
        }
        .sheet(isPresented: $distributing) { DayPlanPreview() }
    }

    /// Der Fächer zeigt drei Favoriten, die übrigen stehen hier mit Namen.
    @ViewBuilder private var moreFavorites: some View {
        let rest = agreedIdeas.dropFirst(3).map(\.title)
        if !rest.isEmpty {
            let names = rest.count <= 2 ? rest.joined(separator: " und ") : "\(rest[0]) und \(rest.count - 1) weitere"
            Button("Auch dabei: \(names)") { openList() }
                .buttonStyle(TextActionButton(tint: ReiseStil.link))
                .accessibilityHint("Öffnet alle Ideen")
                .accessibilityIdentifier("native-ideas-more")
        }
    }

    /// Wer allein plant und Favoriten hat, kann jetzt die anderen abstimmen lassen.
    private var inviteRow: some View {
        ActionRow(title: "Mitreisende abstimmen lassen", subtitle: "Lade sie ein, bevor du alles verteilst",
                  symbol: "person.badge.plus", mat: Stitch.Stamp.mint) { sheet = .sharing }
            .padding(.horizontal, Stitch.Space.m)
            .background(Stitch.card, in: RoundedRectangle(cornerRadius: Stitch.Radius.card, style: .continuous))
            .accessibilityIdentifier("native-ideas-invite")
    }

    @ViewBuilder private var openRow: some View {
        let open = openIdeas
        if let place = open.first {
            let others = place.approvals.filter { $0 != store.me }
            let support = others.count > 1 ? "\(others.count) sind dafür"
                : others.first.map { "\($0) ist dafür" }
                ?? (place.approvals.contains(store.me) ? "du bist dafür" : nil)
            let detail = open.count > 1
                ? "Noch offen, dazu \(open.count - 1) weitere \(open.count == 2 ? "Idee" : "Ideen")"
                : ["Noch offen", support].compactMap { $0 }.joined(separator: ", ")
            Button {
                if open.count > 1 { openList() } else { sheet = .detail(place.id) }
            } label: {
                HStack(spacing: Stitch.Space.s) {
                    ReiseOrtsbild(place: place, root: store.root)
                        .frame(width: 44, height: 44)
                        .clipShape(RoundedRectangle(cornerRadius: Stitch.Radius.thumb, style: .continuous))
                    VStack(alignment: .leading, spacing: 0) {
                        Text(place.title).schrift(.ort).foregroundStyle(Stitch.ink)
                        Text(detail).schrift(.klein).foregroundStyle(ReiseStil.sekundaer)
                    }
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "chevron.right").font(.footnote.weight(.semibold))
                        .foregroundStyle(ReiseStil.sekundaer).accessibilityHidden(true)
                }
                .padding(.horizontal, Stitch.Space.m)
                .padding(.vertical, Stitch.Space.s)
                .background(Stitch.card, in: RoundedRectangle(cornerRadius: Stitch.Radius.card, style: .continuous))
            }
            .buttonStyle(KartenDruck())
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("native-ideas-open")
        }
    }

    /// Die ersten drei gemeinsamen Ideen als Fächer; ohne gemeinsame Idee zwei Motive der Stadt.
    private var finishedPostcards: some View {
        let places = Array(agreedIdeas.prefix(3))
        return GeometryReader { geo in
            let available = max(geo.size.width, 240)
            let cardWidth = min(168, available * (places.count >= 3 ? 0.42 : 0.48))
            let cardHeight = cardWidth * (224.0 / 168.0)
            let spread = min(76, available * (places.count >= 3 ? 0.25 : 0.22))
            ZStack {
                if places.count == 1 {
                    postcard(places[0], variant: 0, width: cardWidth, height: cardHeight)
                } else if places.count >= 3 {
                    postcard(places[0], variant: 1, width: cardWidth, height: cardHeight, showsTitle: false)
                        .rotationEffect(.degrees(-10)).offset(x: -spread, y: 8)
                    postcard(places[2], variant: 2, width: cardWidth, height: cardHeight, showsTitle: false)
                        .rotationEffect(.degrees(10)).offset(x: spread, y: 8)
                    postcard(places[1], variant: 0, width: cardWidth, height: cardHeight)
                        .rotationEffect(.degrees(-1)).offset(y: -8)
                } else {
                    postcard(places.first, variant: 1, width: cardWidth, height: cardHeight, trailingPadding: Stitch.Space.l)
                        .rotationEffect(.degrees(-6)).offset(x: -spread, y: -8)
                    postcard(places.dropFirst().first, variant: 0, width: cardWidth, height: cardHeight)
                        .rotationEffect(.degrees(6)).offset(x: spread, y: 8)
                }
            }
            .frame(width: geo.size.width, height: cardHeight + 36)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 272)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(agreedIdeas.map(\.title).joined(separator: ", "))
        .accessibilityHidden(places.isEmpty)
    }

    private func postcard(_ place: Place?, variant: Int, width: CGFloat, height: CGFloat,
                          trailingPadding: CGFloat = 0, showsTitle: Bool = true) -> some View {
        let shape = RoundedRectangle(cornerRadius: Stitch.Radius.card, style: .continuous)
        let borderColor = colorScheme == .dark ? Color.white.opacity(0.28) : Stitch.card
        return ZStack(alignment: .bottomLeading) {
            if let place {
                ReiseOrtsbild(place: place, root: store.root, width: 600)
                // Im Fächer verdeckt die vordere Karte die Namen der äußeren, deshalb trägt nur sie einen.
                if showsTitle {
                    PhotoTextScrim()
                    Text(place.title).schrift(.ort).foregroundStyle(.white)
                        .lineLimit(3).minimumScaleFactor(0.6)
                        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                        .padding(Stitch.Space.m)
                        .padding(.trailing, trailingPadding)
                }
            } else {
                StudioArtwork(destination: destination, variant: variant)
            }
        }
        .frame(width: width, height: height)
        .clipShape(shape)
        .overlay(shape.strokeBorder(borderColor, lineWidth: colorScheme == .dark ? 2 : 4))
        .stitchElevation(.object)
    }

    private var emptyState: some View {
        TripIntro(title: "Deine erste Idee", message: "Merke dir Orte und Links für deine Reise.", variant: 0,
                  link: TripIntroLink(title: "Orte entdecken", symbol: "sparkles", identifier: "native-discover") { discoveryPresented = true }) {
            tabHeader
        } details: {
            EmptyView()
        } actions: {
            Button(type.isAccessibilitySize ? "Idee hinzufügen" : "Erste Idee hinzufügen", systemImage: "plus") { sheet = .add(Place(title: "", author: store.me)) }
                .buttonStyle(StitchButton(primary: true))
                .accessibilityIdentifier("native-ideas-first")
        }
    }

    private var modeSwitch: some View {
        SegmentPair(titles: ["Stapel", "Liste", "Sammlung"],
                    identifiers: ["native-ideas-stack", "native-ideas-list", "native-ideas-collection"],
                    selection: Binding(get: { mode.rawValue }, set: { mode = IdeasMode(rawValue: $0) ?? .stack }))
    }

    private var destination: String { store.data.trip.destination?.nilIfEmpty ?? store.tripName }

    private func studioStack(height: CGFloat, split: Bool) -> some View {
        let pending = stack
        let seen = reviewed.subtracting(pending.map(\.id)).count
        let layout = split ? AnyLayout(HStackLayout(alignment: .top, spacing: Stitch.Space.l)) : AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
        return layout {
            tabHeader
                .frame(width: split ? 236 : nil, alignment: .leading)
                .zIndex(1)
            VStack(alignment: .leading, spacing: Stitch.Space.xxs) {
                if !pending.isEmpty {
                    TageslichtIdeaDeck(cards: Array(pending.prefix(2)), seen: seen, total: seen + pending.count,
                                       height: height, remainingLabel: subtitle, canReadMore: canReadMore, sheet: $sheet,
                                       returning: $returning) { place, choice in
                        guard stack.first?.id == place.id else { return false }
                        return decide(place, choice)
                    }
                    if reduceMotion, let last = lastDecision {
                        Text("Letzte Entscheidung: \(last.choice.rawValue)")
                            .schrift(.klein).foregroundStyle(ReiseStil.sekundaer)
                    }
                }
            }
            .padding(.top, split ? Stitch.Space.xs : 0)
            .padding(.horizontal, Stitch.Space.page)
        }
        .buttonStyle(.plain)
        .foregroundStyle(ReiseStil.tinte)
        .padding(.bottom, type.isAccessibilitySize ? Stitch.Space.l : Stitch.Space.s)
    }

    /// Alle offenen Ideen liegen auf „später“.
    private var forLater: some View {
        TripIntro(title: "Für später", message: "Die übrigen Ideen warten hier auf deine Stimme.", variant: 1,
                  link: TripIntroLink(title: "Orte vorschlagen", symbol: "sparkles", identifier: "native-discover") { discoveryPresented = true }) {
            tabHeader
        } details: {
            EmptyView()
        } actions: {
            Button(type.isAccessibilitySize ? "Noch einmal ansehen" : "Ideen noch einmal ansehen") {
                withAnimation(reduceMotion ? nil : Stitch.Motion.panel) {
                    skipped.removeAll()
                    reviewed.removeAll()
                    lastDecision = nil
                }
            }
            .buttonStyle(StitchButton(primary: true))
        }
    }

    @discardableResult private func decide(_ place: Place, _ choice: IdeaChoice) -> Bool {
        do {
            let decision = try IdeaDecision.apply(choice, to: place.id, in: store)
            if mode == .stack { reviewed.insert(place.id) }
            if choice == .later { skipped.insert(place.id) }
            else { skipped.remove(place.id) }
            lastDecision = decision
            priorityID = nil
            if let title = decision.match, shownMatches.insert(place.id).inserted {
                match = IdeaMatch(id: place.id, title: title)
            }
            return true
        } catch {
            decisionError = error.localizedDescription
            return false
        }
    }

    private func undo(_ last: IdeaDecision) {
        do {
            try last.undo(in: store)
            skipped.remove(last.id)
            reviewed.remove(last.id)
            priorityID = last.id
            lastDecision = nil
            returning = mode == .stack ? last : nil
            undoCount += 1
        } catch {
            if case IdeaDecision.Failure.expired = error { lastDecision = nil }
            decisionError = error.localizedDescription
        }
    }

    /// Öffnet die angeforderte Idee im Stapel. Ist sie nicht mehr offen, bleibt der Stapel unverändert.
    private func openRequestedIdea() {
        guard let id = requestedIdeaID else { return }
        requestedIdeaID = nil
        guard store.inbox.contains(where: { $0.id == id }) else { return }
        skipped.remove(id)
        priorityID = id
        mode = .stack
    }

    @ViewBuilder private var undoButton: some View {
        if let last = lastDecision {
            Button { undo(last) } label: {
                Label("Rückgängig", systemImage: "arrow.uturn.backward")
                    .schrift(.neben.semibold).foregroundStyle(Stitch.action)
                    .frame(minHeight: 44)
            }
            .accessibilityLabel("Letzte Entscheidung rückgängig")
            .accessibilityIdentifier("native-decide-undo")
            if reduceMotion {
                Text("Letzte Entscheidung: \(last.choice.rawValue)")
                    .schrift(.klein).foregroundStyle(Stitch.inkSoft)
            }
        }
    }

    // MARK: Liste (Figma 04)

    @ViewBuilder private var listContent: some View {
        if type.isAccessibilitySize {
            Menu {
                Picker("Kategorie", selection: $category) {
                    ForEach(categories + [sortedOut], id: \.self) { Text($0) }
                }
            } label: {
                Label(category == "Alle" ? "Alle Kategorien" : category, systemImage: "line.3.horizontal.decrease")
            }
            .buttonStyle(StitchButton())
        } else {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: Stitch.Space.xs) {
                    ForEach(categories + [sortedOut], id: \.self) { item in
                        FilterChip(title: item, selected: category == item) {
                            withAnimation(reduceMotion ? nil : .smooth(duration: 0.25)) { category = item }
                        }
                    }
                }
                .padding(.horizontal, Stitch.Space.page)
            }
            // Läuft bis zum Bildschirmrand aus, statt am Seitenrand abzubrechen.
            .padding(.horizontal, -Stitch.Space.page)
        }
        if category == sortedOut {
            sortedOutContent
        } else if ideas.isEmpty {
            EmptyStateCard(symbol: "lightbulb", title: "Noch keine Ideen in dieser Kategorie",
                           message: "Wähle eine andere Kategorie oder füge eine Idee hinzu.")
        } else {
            LazyVStack(spacing: Stitch.Space.s) {
                ForEach(listIdeas) { place in
                    NativeIdeaRow(place: place, root: store.root, store: store, sheet: $sheet,
                                  openStack: {
                                      skipped.remove(place.id)
                                      priorityID = place.id
                                      mode = .stack
                                  }, vote: { choice in
                                      withAnimation(reduceMotion ? nil : Stitch.Motion.panel) { _ = decide(place, choice) }
                                      Haptik.ablegen()
                                  })
                }
            }
        }
    }

    @ViewBuilder private var sortedOutContent: some View {
        let places = store.deferred.sorted { $0.updatedAt > $1.updatedAt }
        if places.isEmpty {
            EmptyStateCard(symbol: "tray", title: "Nichts aussortiert",
                           message: "Hier findest du Ideen, die du abgelehnt oder ausgeblendet hast.")
        } else {
            LazyVStack(spacing: Stitch.Space.s) {
                ForEach(places) { place in
                    let layout = type >= .xxLarge ? AnyLayout(VStackLayout(alignment: .leading, spacing: Stitch.Space.xs)) : AnyLayout(HStackLayout(spacing: Stitch.Space.s))
                    layout {
                        ReiseOrtsbild(place: place, root: store.root)
                            .frame(width: 56, height: 56)
                            .clipShape(RoundedRectangle(cornerRadius: Stitch.Radius.thumb, style: .continuous))
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(place.title).schrift(.text.semibold).foregroundStyle(Stitch.ink).lineLimit(2)
                            Text(place.category).schrift(.klein).foregroundStyle(Stitch.inkSoft)
                        }
                        if type < .xxLarge { Spacer(minLength: 0) }
                        Button("Zurückholen") { Haptik.ablegen(); withAnimation(reduceMotion ? nil : Stitch.Motion.panel) { store.restoreDeferred(place) } }
                            .buttonStyle(TextActionButton())
                            .accessibilityLabel("\(place.title) zurückholen")
                            .accessibilityIdentifier("restore-dismissed-\(place.id)")
                    }
                    .stitchCard(.pinned, padding: Stitch.Space.s)
                }
            }
        }
    }

    // MARK: Aktionszeilen unter der Liste

    private var actionRows: some View {
        discoverButton.padding(.top, Stitch.Space.xs)
    }

    private var discoverButton: some View {
        Button { discoveryPresented = true } label: {
            HStack(spacing: Stitch.Space.xs) {
                Image(systemName: "sparkle.magnifyingglass").accessibilityHidden(true)
                Text("Orte vorschlagen").schrift(.text.semibold)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .buttonStyle(StitchButton())
        .accessibilityIdentifier("native-discover")
    }
}

struct NativeIdeaStackCard: View {
    let place: Place
    let position: Int
    let total: Int
    let height: CGFloat
    let remainingLabel: String
    let store: AlbumStore
    @Binding var sheet: NativeSheet?
    let vote: (IdeaChoice) -> Void
    let onOpen: () -> Void
    @State private var addingDay = false
    @State private var confirmDelete = false

    var body: some View {
        let poster = IdeaPoster(place: place, position: position, total: total, height: height,
                                store: store, interactiveCounter: true)
        poster
            .contentShape(Rectangle())
            .onTapGesture(perform: onOpen)
            .accessibilityElement(children: .ignore)
            .accessibilityAddTraits(.isButton)
            .accessibilityLabel(poster.spokenLabel)
            .accessibilityValue(remainingLabel)
            .accessibilityHint("Öffnet die Ortsdetails")
            .accessibilityIdentifier("native-idea-\(place.id)")
            .accessibilityAction { onOpen() }
            .accessibilityAction(named: "Dafür") { vote(.yes) }
            .accessibilityAction(named: "Dagegen") { vote(.no) }
            .accessibilityAction(named: "Später") { vote(.later) }
        .contextMenu { cardActions }
        .overlay(alignment: .topTrailing) {
            Menu { cardActions } label: {
                IdeaCounter(position: position, total: total)
                    .frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
            }
            .padding(.trailing, 15).padding(.top, 10)
            .accessibilityLabel("Mehr für \(place.title)")
        }
        .sheet(isPresented: $addingDay) {
            DayChoiceSheet(place: place, store: store) { addingDay = false }
        }
        .modifier(IdeaDeleteConfirmation(place: place, store: store, isPresented: $confirmDelete))
    }
    @ViewBuilder private var cardActions: some View {
        Section("Deine Stimme") {
            Button("Dafür", systemImage: "hand.thumbsup") { vote(.yes) }
            Button("Später", systemImage: "clock") { vote(.later) }
            Button("Dagegen", systemImage: "hand.thumbsdown") { vote(.no) }
        }
        Button("Auf Tag legen", systemImage: "calendar") { addingDay = true }
        Button("Bearbeiten", systemImage: "pencil") { sheet = .add(place) }
        Button("Löschen", systemImage: "trash", role: .destructive) { confirmDelete = true }
    }

}

/// „Löschen“ im Ideen-Menü fragt nach (Figma 36). „Behalten“ lässt die Idee unverändert.
private struct IdeaDeleteConfirmation: ViewModifier {
    let place: Place
    let store: AlbumStore
    @Binding var isPresented: Bool
    func body(content: Content) -> some View {
        content.deleteConfirmation(
            isPresented: $isPresented, name: place.title,
            message: store.isShared ? "Die Idee wird für alle Mitreisenden gelöscht." : "Die Idee wird aus dieser Reise gelöscht.",
            onDelete: { var copy = place; copy.deleted = true; _ = store.upsert(copy) },
            preview: {
                ReiseOrtsbild(place: place, root: store.root, width: 800)
                    .frame(height: 220).frame(maxWidth: .infinity).background(place.mat)
                    .clipShape(RoundedRectangle(cornerRadius: Stitch.Radius.card, style: .continuous))
            })
    }
}


/// Ziehen zum Aktualisieren gibt es nur in der Sammlung: nur dort lädt etwas nach.
private struct CollectionRefresh: ViewModifier {
    let active: Bool
    let store: AlbumStore
    func body(content: Content) -> some View {
        if active {
            content.refreshable { await store.refreshCollectionMetadataIfNeeded(limit: 12, force: true) }
        } else {
            content
        }
    }
}

private struct NativeIdeaRow: View {
    let place: Place
    let root: URL
    let store: AlbumStore
    @Binding var sheet: NativeSheet?
    @State private var addingDay = false
    let openStack: () -> Void
    let vote: (IdeaChoice) -> Void
    @State private var resolutionCandidates: [PlaceResolutionCandidate]?
    @State private var imageTask: Task<Void, Never>?
    @State private var confirmDelete = false
    @Environment(NewIdeaTracker.self) private var newIdeas: NewIdeaTracker?

    private var rowSubtitle: String {
        [place.category, status, place.sourceURL.isEmpty ? "" : place.sourceLabel]
            .filter { !$0.isEmpty }.joined(separator: " · ")
    }

    private var rowDetails: some View {
        Button { sheet = .detail(place.id) } label: {
            OrtInhalt(place: place, root: root, subtitle: rowSubtitle)
        }
        .buttonStyle(ZeilenDruck())
        .accessibilityLabel("\(place.title), \(place.category)")
        .accessibilityValue(status)
        .accessibilityIdentifier("native-idea-\(place.id)")
        .accessibilityAction(named: "Dafür") { vote(.yes) }
        .accessibilityAction(named: "Dagegen") { vote(.no) }
        .accessibilityAction(named: "Später") { vote(.later) }
        .contextMenu { rowActions }
    }

    @ViewBuilder private var rowActions: some View {
        Section("Deine Stimme") {
            if !place.approvals.contains(store.me) {
                Button("Dafür", systemImage: "hand.thumbsup") { vote(.yes) }
            }
            if store.isOpenForMe(place) {
                Button("Später", systemImage: "clock") { vote(.later) }
            }
            if !place.passedBy.contains(store.me) {
                Button("Dagegen", systemImage: "hand.thumbsdown") { vote(.no) }
            }
        }
        if store.isOpenForMe(place) {
            Button("Im Stapel ansehen", systemImage: "rectangle.stack", action: openStack)
        }
        Button("Auf Tag legen", systemImage: "calendar") { addingDay = true }
        Button("Bearbeiten", systemImage: "pencil") { sheet = .add(place) }
        Button("Löschen", systemImage: "trash", role: .destructive) { confirmDelete = true }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Stitch.Space.xs) {
            if newIdeas?.order.contains(place.id) == true { NewBadge() }
            HStack(spacing: 4) {
                rowDetails
                Menu { rowActions } label: {
                    Image(systemName: "ellipsis").font(.body.weight(.semibold)).foregroundStyle(Stitch.ink)
                        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                        .frame(width: 44, height: 44).contentShape(Rectangle())
                }
                .accessibilityLabel("Mehr für \(place.title)")
            }
            .padding(Stitch.Space.s)
            .background(Stitch.card, in: RoundedRectangle(cornerRadius: Stitch.Radius.card, style: .continuous))
            imageStatusControl
                .sheet(isPresented: Binding(
                    get: { resolutionCandidates != nil },
                    set: { if !$0 { resolutionCandidates = nil } }
                )) {
                    resolutionSheet
                }
        }
        .sheet(isPresented: $addingDay) {
            DayChoiceSheet(place: place, store: store) { addingDay = false }
        }
        .modifier(IdeaDeleteConfirmation(place: place, store: store, isPresented: $confirmDelete))
        .onDisappear { imageTask?.cancel() }
    }

    /// Zeigt den Abstimmungsstand dieser Person. „Beschlossen“ entfällt, weil die Gruppenregel offen ist.
    private var status: String {
        let planned = place.plannedDate.map {
            store.tripCalendar.shortDate($0) + (store.tripCalendar.contains($0) ? "" : ", außerhalb der Reise")
        }
        if place.passedBy.contains(store.me) { return "Du bist dagegen" }
        var parts = [planned].compactMap { $0 }
        let others = place.approvals.filter { $0 != store.me }
        switch others.count {
        case 0: break
        case 1: parts.append("\(others[0]) ist dafür")
        default: parts.append("\(others.count) sind dafür")
        }
        if place.approvals.contains(store.me) {
            parts.append("Du bist dafür")
        } else if store.isOpenForMe(place) {
            parts.append("Deine Stimme fehlt")
        }
        return parts.isEmpty ? "noch offen" : parts.joined(separator: " · ")
    }

    @ViewBuilder private var imageStatusControl: some View {
        switch store.placeImageStatus(for: place.id) {
        case .idle, .ready:
            EmptyView()
        case .resolvingPlace:
            imageStatus("Ort wird gesucht …")
        case .loadingPhoto:
            imageStatus("Bild wird gesucht …")
        case .deferred(let retryAfter):
            imageStatus("Bildsuche wartet \(Int(retryAfter.rounded())) s …")
        case .notFound:
            HStack {
                imageStatus("Kein passender Treffer")
                Spacer()
                editPlaceButton
            }
        case .needsReview(let candidates, _):
            if candidates.isEmpty {
                HStack {
                    imageStatus("Ort bitte ergänzen")
                    Spacer()
                    editPlaceButton
                }
            } else {
                HStack {
                    imageStatus("Ort bitte auswählen")
                    Spacer()
                    statusAction("Ort auswählen", id: "native-resolve-\(place.id)") { resolutionCandidates = candidates }
                }
            }
        case .failed(let retryable):
            if retryable {
                HStack {
                    imageStatus("Suche fehlgeschlagen")
                    Spacer()
                    statusAction("Erneut versuchen", id: "native-retry-image-\(place.id)") { retryImage() }
                }
            } else {
                HStack {
                    imageStatus("Kein passender Treffer")
                    Spacer()
                    editPlaceButton
                }
            }
        }
    }

    private func imageStatus(_ text: String) -> some View {
        Text(text)
            .schrift(.klein)
            .foregroundStyle(Stitch.inkSoft)
            .accessibilityIdentifier("native-image-status-\(place.id)")
    }

    private var editPlaceButton: some View {
        statusAction("Ort bearbeiten", id: "native-resolve-\(place.id)") { sheet = .add(place) }
    }

    /// Kleine Textaktion unter der Karte. Die volle Tippfläche liegt im Label, sonst fängt die Karte darüber den Tipp ab.
    private func statusAction(_ title: String, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .frame(minHeight: Stitch.Size.touch)
                .contentShape(Rectangle())
        }
        .schrift(.klein.semibold)
        .accessibilityIdentifier(id)
    }

    private var resolutionSheet: some View {
        NavigationStack {
            List(resolutionCandidates ?? []) { candidate in
                Button {
                    Task {
                        await store.acceptPlaceResolution(placeID: place.id, candidate: candidate)
                        resolutionCandidates = nil
                    }
                } label: {
                    VStack(alignment: .leading, spacing: Stitch.Space.xxs) {
                        Text(candidate.title).schrift(.text).foregroundStyle(Stitch.ink)
                        if !candidate.address.isEmpty {
                            Text(candidate.address).schrift(.klein).foregroundStyle(Stitch.inkSoft)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .accessibilityIdentifier("native-resolution-candidate-\(candidate.id)")
            }
            .blattKopf("Ort auswählen", closeLabel: "Abbrechen", onClose: { resolutionCandidates = nil })
        }
    }

    private func retryImage() {
        imageTask?.cancel()
        imageTask = Task { await store.refreshPlaceImage(id: place.id, force: true) }
    }

}
