import SwiftUI
import MapKit

struct NativeHomeView: View {
    @Environment(AlbumStore.self) private var store
    let namespace: Namespace.ID
    let openTrip: () -> Void
    let openLibrary: () -> Void

    private var heroAsset: PlaceImageAsset? {
        store.franked.first(where: { $0.displayImage != nil })?.displayImage
            ?? store.places.first(where: { $0.displayImage != nil })?.displayImage
    }

    private var tripCardID: String {
        #if DEBUG
        if ProcessInfo.processInfo.environment["ALBUM_LEGACY_HOME_QA"] == "1" {
            return "native-trip-prag"
        }
        #endif
        let raw = store.tripName
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US_POSIX"))
        let slug = raw.unicodeScalars.filter { $0.isASCII && CharacterSet.alphanumerics.contains($0) }
            .map(String.init).joined().lowercased()
        return "native-trip-\(slug.isEmpty ? "trip" : slug)"
    }

    private var tripDateLabel: String {
        let calendar = store.tripCalendar
        if let range = ReiseStil.zeitraum(calendar.trip, includeYear: true) { return range }
        return calendar.trip.startDate == nil && calendar.trip.endDate == nil
            ? "Reisedaten noch offen"
            : "Reisezeitraum prüfen"
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Stitch.Space.xl) {
                    HStack {
                        Text("Album").font(Stitch.Face.wordmark()).foregroundStyle(Stitch.action)
                        Spacer()
                        Button(action: openLibrary) { Image(systemName: "square.grid.2x2") }
                            .buttonStyle(HeaderIconButton())
                            .accessibilityLabel("Alle Reisen")
                            .accessibilityIdentifier("library-open")
                    }
                    .padding(.top, Stitch.Space.s)

                    VStack(alignment: .leading, spacing: Stitch.Space.s) {
                        Text("Deine Reise").font(.caption.weight(.semibold)).foregroundStyle(Stitch.inkSoft).textCase(.uppercase)
                        Button(action: openTrip) {
                            ZStack(alignment: .bottomLeading) {
                                AlbumPhoto(asset: heroAsset, root: store.root)
                                PhotoTextScrim()
                                VStack(alignment: .leading, spacing: Stitch.Space.xs) {
                                    HStack(alignment: .top) {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(store.tripName).font(Stitch.Face.display(38, relativeTo: .largeTitle)).foregroundStyle(.white)
                                                .matchedGeometryEffect(id: "trip-title", in: namespace)
                                            Text(tripDateLabel).font(.subheadline).foregroundStyle(.white.opacity(0.9))
                                        }
                                        Spacer()
                                        Image(systemName: "arrow.up.right").font(.headline.weight(.semibold)).foregroundStyle(.white)
                                    }
                                    if !store.data.trip.hotel.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                        Label(store.data.trip.hotel, systemImage: "bed.double")
                                            .font(.footnote).foregroundStyle(.white.opacity(0.9))
                                    }
                                }
                                .padding(Stitch.Space.l)
                            }
                            .frame(height: 236)
                            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                            .background(Stitch.card, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(Stitch.line))
                        }
                        .buttonStyle(.plain)
                        .matchedGeometryEffect(id: "trip-card", in: namespace)
                        .accessibilityIdentifier(tripCardID)
                        .accessibilityLabel("\(store.tripName), \(tripDateLabel)")
                    }

                    Text("Ein Album, das euch durch die Reise begleitet.")
                        .font(.body).foregroundStyle(Stitch.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, Stitch.Space.page)
                .padding(.bottom, Stitch.Space.xxl)
            }
            .scrollIndicators(.hidden)
            .background(Stitch.paper.ignoresSafeArea())
        }
    }
}

/// Merkt sich in dieser Sitzung neu gespeicherte Ideen: Reihenfolge (neueste zuerst), „Neu“-Marke und die kurze Bestätigung.
@Observable
final class NewIdeaTracker {
    private(set) var order: [String] = []

    func added(_ id: String) {
        order.removeAll { $0 == id }
        order.insert(id, at: 0)
    }
}

struct NativeTripExperience: View {
    @Environment(AlbumStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Binding var section: NativeTripSection
    @Binding var sheet: NativeSheet?
    let namespace: Namespace.ID
    let onHome: () -> Void
    let onAssistant: (String?) -> Void
    let onNativeShare: () -> Void
    let onFanOpenChanged: (Bool) -> Void
    @State private var fanOpen = false
    @State private var ideasMode = IdeasMode.stack
    @State private var requestedIdeaID: String?
    @State private var mapOrigin = NativeTripSection.day
    @State private var todaySelection = TodaySelection()
    @Environment(\.tripClock) private var tripClock
    @Environment(\.isExampleTrip) private var isExampleTrip
    /// Höhe des Verlaufs über dem Dock; die Tabs halten ihre festen Knöpfe darüber.
    private let dockFade: CGFloat = 24

    /// Kontext des KI-Untermenüs: Reise, heutiger Reisetag und Anzahl der geplanten Orte.
    private var fanContext: String {
        let calendar = store.tripCalendar
        guard let day = calendar.todayInTrip else { return [store.tripName, ReiseStil.zeitraum(store.data.trip)].compactMap { $0 }.joined(separator: " · ") }
        let count = store.plan(for: day).count
        return "\(store.tripName) · \(calendar.weekday(day)), \(calendar.shortDate(day)) · \(count == 1 ? "1 Ort" : "\(count) Orte")"
    }

    private func tabHeader(_ tab: NativeTripSection) -> some View {
        let collecting = tab == .ideas && ideasMode == .collection
        let needsAdd = tab == .ideas && (!collecting || !store.collectionPosts.isEmpty)
        return TabHeader(title: tab.rawValue,
                  onBack: tab == .map ? { section = mapOrigin } : onHome,
                  onAdd: !needsAdd ? nil : { sheet = collecting ? .collectionComposer : .add(Place(title: "", author: store.me)) },
                  addLabel: collecting ? "Sammeln" : "Neue Idee",
                  backLabel: tab == .map ? "Zurück zu \(mapOrigin.rawValue)" : "Deine Reisen") {
            if tab == .ideas && !collecting {
                Menu {
                    Button("Bilder ergänzen", systemImage: "arrow.clockwise") {
                        Task { await store.refreshPlaceImages(force: false) }
                    }
                    .accessibilityIdentifier("native-refresh-images")
                } label: { HeaderIconLabel(symbol: "ellipsis") }
                    .accessibilityLabel("Ideenbereiche")
            }
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            TabView(selection: $section) {
                NativeTripView(sheet: $sheet, onAssistant: onAssistant, onNativeShare: onNativeShare,
                               onHome: onHome, selection: todaySelection,
                               openIdeas: { ideasMode = store.inbox.isEmpty ? .list : .stack; section = .ideas })
                    .safeAreaPadding(.bottom, dockFade)
                    .toolbar(.hidden, for: .tabBar)
                    .tag(NativeTripSection.plan)
                NativeIdeasView(sheet: $sheet, mode: $ideasMode, onHome: onHome,
                                requestedIdeaID: $requestedIdeaID) { tabHeader(.ideas) }
                    .safeAreaPadding(.bottom, dockFade)
                    .toolbar(.hidden, for: .tabBar)
                    .tag(NativeTripSection.ideas)
                StudioTag(sheet: $sheet, selection: todaySelection, onHome: onHome,
                          openMap: { section = .map })
                    .safeAreaPadding(.bottom, dockFade)
                    .toolbar(.hidden, for: .tabBar)
                    .tag(NativeTripSection.day)
                TripMapView(onRainPlan: { onAssistant(NativeFABAction.rainPrompt) },
                            requestedDay: section == .map ? todaySelection.selectedDay : nil,
                            openIdea: { id in
                                requestedIdeaID = id
                                ideasMode = .stack
                                section = .ideas
                            })
                    .safeAreaInset(edge: .top, spacing: 0) { tabHeader(.map) }
                    .safeAreaPadding(.bottom, dockFade)
                    .toolbar(.hidden, for: .tabBar)
                    .tag(NativeTripSection.map)
                VStack(spacing: 0) {
                    tabHeader(.album)
                    TripMemoriesView(embedded: true, onPhotos: { sheet = .memories }, openMap: { section = .map })
                }
                .safeAreaPadding(.bottom, dockFade)
                .toolbar(.hidden, for: .tabBar)
                .tag(NativeTripSection.album)
            }
            .accessibilityHidden(fanOpen)
            .background(Stitch.paper.ignoresSafeArea())
            // Weicher Übergang zum Dock statt harter Schnittkante.
            .overlay(alignment: .bottom) {
                LinearGradient(colors: [ReiseStil.papier.opacity(0), ReiseStil.papier],
                               startPoint: .top, endPoint: .bottom)
                    .frame(height: dockFade)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            .overlay {
                ZStack {
                    if fanOpen {
                        Stitch.paper.opacity(0.94)
                            .ignoresSafeArea()
                            .contentShape(Rectangle())
                            .onTapGesture { fanOpen = false }
                            .accessibilityHidden(true)
                            .transition(.opacity)
                    }
                }
                .animation(reduceMotion ? nil : Stitch.Motion.press, value: fanOpen)
            }
            .clipped()
            HStack(spacing: 0) {
                TageslichtDock(selection: Binding(get: { section == .map ? mapOrigin : section }, set: { target in
                    if target == .ideas && section == .ideas {
                        ideasMode = ideasMode == .stack ? .list : .stack
                    } else {
                        section = target
                    }
                }), ideasCount: store.inbox.count)
                .opacity(fanOpen ? 0 : 1)
                .allowsHitTesting(!fanOpen)
                .accessibilityHidden(fanOpen)
                if section == .plan && (tripClock?.calendar ?? store.tripCalendar).isValidRange && !store.places.isEmpty {
                    NativeArcFAB(isOpen: $fanOpen, contextLabel: fanContext, onAction: { action in
                        switch action {
                        case .idea: sheet = .add(Place(title: "", author: store.me))
                        case .memories: sheet = .memories
                        case .camera: sheet = .cameraMemories
                        case .expenses: sheet = .addExpense
                        case .documents: sheet = .documents
                        case .assistant(let prompt): onAssistant(prompt)
                        }
                    }, onOpenStateChanged: onFanOpenChanged)
                    .padding(.trailing, 14)
                }
            }
            .background(ReiseStil.papier.ignoresSafeArea(edges: .bottom))
        }
        .onAppear {
            let days = store.tripCalendar.days
            if isExampleTrip, todaySelection.selectedDay == nil, days.count > 2 {
                todaySelection.select(days[2])
            }
        }
        .onChange(of: section) { previous, current in
            if current == .map { mapOrigin = previous }
            fanOpen = false
            if current == .plan && previous != .map {
                todaySelection.now(in: tripClock?.calendar ?? store.tripCalendar)
            }
        }
    }
}

// MARK: Reise

struct NativeTripView: View {
    @Environment(AlbumStore.self) private var store
    @Environment(TripLibrary.self) private var library
    @State private var removalRequest: TripLibraryEntry?
    @Binding var sheet: NativeSheet?
    let onAssistant: (String?) -> Void
    let onNativeShare: () -> Void
    let onHome: () -> Void
    let selection: TodaySelection
    let openIdeas: () -> Void
    @Environment(\.tripClock) private var clock

    private var calendar: TripCalendar { clock?.calendar ?? store.tripCalendar }
    private var travelers: [String] {
        var names = store.data.trip.travelers ?? []
        names.append(store.me)
        return Array(Set(names.filter { !$0.isEmpty && $0.caseInsensitiveCompare("Wir") != .orderedSame })).sorted {
            if $0 == store.me { return true }
            if $1 == store.me { return false }
            return $0 < $1
        }
    }
    private var presentation: TodayPresentation? {
        guard let clock, let day = selection.day(in: clock.calendar) else { return nil }
        return TodayPresentation(day: day, clock: clock, solar: clock.solar(on: day, store: store),
                                 stops: store.stops(for: day, calendar: clock.calendar))
    }

    var body: some View {
        let plan = presentation
        Group {
            if store.places.isEmpty {
                firstTrip(plan)
            } else {
                populatedTrip(plan)
            }
        }
        .tripRemoval(request: $removalRequest)
        .onChange(of: calendar.today) { selection.select(nil) }
        .onChange(of: calendar.snapshot.timeZoneIdentifier) { selection.select(nil) }
        .onChange(of: calendar.trip.startDate) { selection.select(nil) }
        .onChange(of: calendar.trip.endDate) { selection.select(nil) }
    }

    private var tripHeader: some View {
        TodayHero(onBack: onHome, onPeople: { sheet = .sharing }) { tripMenu }
    }

    private func firstTrip(_ plan: TodayPresentation?) -> some View {
        let count = calendar.days.count
        let message = count == 0 ? "Sammle Orte, die dir gefallen."
            : count == 1 ? "Dein Reisetag ist noch frei." : "Alle \(count) Tage sind noch frei."
        let dates = TripIntroLink(title: "Zeitraum festlegen", symbol: "calendar", identifier: "native-set-dates") {
            sheet = .editTrip(focusDates: true)
        }
        return TripIntro(title: "Was möchtest du sehen?", message: message, link: plan == nil ? dates : nil) {
            tripHeader
        } details: {
            if let plan {
                TodayDayStrip(plan: plan, days: calendar.days, selection: selection)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, Stitch.Space.page)
                if !TodayWalletCard.ordered(for: plan.day, trip: store.data.trip, documents: store.data.documents).isEmpty {
                    TodayWalletView(day: plan.day, calendar: plan.clock.calendar) { sheet = .documents }
                        .padding(.horizontal, Stitch.Space.page)
                }
            }
            if calendar.phase == .after { memoriesEntry.padding(.horizontal, Stitch.Space.page) }
            if store.isShared { syncLine }
        } actions: {
            addIdea
        }
    }

    private var addIdea: some View {
        Button("Idee hinzufügen", systemImage: "plus") { sheet = .add(Place(title: "", author: store.me)) }
            .buttonStyle(StitchButton(primary: true))
            .accessibilityIdentifier("trip-add-idea")
    }

    private func populatedTrip(_ plan: TodayPresentation?) -> some View {
        TodayCanvas(plan: plan, selection: selection) {
            tripHeader
        } content: { focus, live in
            VStack(alignment: .leading, spacing: Stitch.Space.l) {
                if calendar.phase == .after { memoriesEntry }
                if let plan {
                    TodayDayPicker(plan: plan, selection: selection, days: calendar.days, focus: focus) {
                        TodayFocusCard(plan: plan, focus: focus, live: live,
                                       previewingTime: selection.previewMinute != nil,
                                       open: { sheet = .detail($0.id) })
                    }
                    todaySection(plan, focus: focus)
                    TodayWalletView(day: plan.day, calendar: plan.clock.calendar) { sheet = .documents }
                    crewRow
                    moreCard
                    syncLine
                } else {
                    undatedContent
                    if store.isShared { syncLine }
                }
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if plan == nil {
                VStack(spacing: Stitch.Space.xs) {
                    addIdea
                    Button("Zeitraum festlegen", systemImage: "calendar") { sheet = .editTrip(focusDates: true) }
                        .buttonStyle(TextActionButton())
                        .accessibilityIdentifier("native-set-dates")
                }
                .padding(.horizontal, TageslichtMetrics.page)
                .padding(.vertical, Stitch.Space.xs)
                .background(ReiseStil.papier)
            }
        }
    }

    // MARK: Kopf der Reise

    private var tripMenu: some View {
        Menu {
            if !calendar.isValidRange || store.places.isEmpty {
                Section {
                    Button("Einladen", systemImage: "person.badge.plus") { sheet = .sharing }
                        .accessibilityIdentifier("native-group-sharing")
                    Button("Unterlagen", systemImage: "doc.text") { sheet = .documents }
                        .accessibilityIdentifier("native-group-documents")
                    Button("Ausgaben", systemImage: "eurosign.circle") { sheet = .expenses }
                        .accessibilityIdentifier("native-group-expenses")
                    Button("Fotos", systemImage: "photo.stack") { sheet = .memories }
                        .accessibilityIdentifier("native-group-memories")
                    Button(AssistantService.isLocal ? "Lokale Reisehilfe" : "Reise-Assistent", systemImage: "sparkles") { onAssistant(nil) }
                        .accessibilityIdentifier("assistant-launch")
                }
            }
            Button("Reise bearbeiten", systemImage: "pencil") { sheet = .editTrip(focusDates: false) }
                .accessibilityIdentifier("trip-edit")
            Button(store.isShared ? "Reise löschen oder verlassen" : "Reise löschen", systemImage: "trash", role: .destructive) {
                removalRequest = library.entries.first { $0.id == library.activeID }
            }
            .accessibilityIdentifier("trip-delete")
#if DEBUG && targetEnvironment(simulator)
            if ProcessInfo.processInfo.environment["ALBUM_QA_NATIVE_SHARE"] == "1" {
                Button("QA Share", systemImage: "square.and.arrow.up", action: onNativeShare)
                    .accessibilityIdentifier("qa-native-share")
            }
#endif
        } label: { HeaderIconLabel(symbol: "ellipsis") }
            .accessibilityLabel("Mehr")
            .accessibilityIdentifier("trip-more-menu")
    }

    /// Nach Reiseende: Einstieg ins Album (TripMemoriesView), mit denselben Zahlen wie das Album selbst.
    private var memoriesEntry: some View {
        let recap = AlbumRecap(places: store.franked, photos: store.data.tripMemories, calendar: calendar)
        let summary = memorySummary(places: recap.days.reduce(0) { $0 + $1.places.count },
                                    photos: recap.days.reduce(recap.otherPhotos.count) { $0 + $1.photos.count })
        return Button { sheet = .recap } label: {
            HStack(spacing: Stitch.Space.s) {
                Image(systemName: "photo.stack").font(.body.weight(.semibold)).foregroundStyle(Stitch.Stamp.ink)
                    .frame(width: 40, height: 40).background(Stitch.Stamp.rose, in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text("Album ansehen").font(Stitch.Face.headline).foregroundStyle(Stitch.ink)
                    Text(summary).font(Stitch.Face.subheadline).foregroundStyle(Stitch.inkSoft)
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, Stitch.Space.xs)
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Stitch.inkSoft)
            }
            .frame(maxWidth: .infinity, minHeight: Stitch.Size.touch, alignment: .leading)
            .contentShape(Rectangle())
            .stitchCard()
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel("Album ansehen")
        .accessibilityValue(summary)
        .accessibilityHint("Blättert durch besuchte Orte und Fotos")
    }

    private func memorySummary(places: Int, photos: Int) -> String {
        if places == 0 && photos == 0 { return "Eure besuchten Orte und Fotos" }
        let placeCount = places == 1 ? "1 Ort erlebt" : "\(places) Orte erlebt"
        let photoCount = photos == 1 ? "1 eigenes Foto" : "\(photos) eigene Fotos"
        return "\(placeCount) · \(photoCount)"
    }

    private var crewRow: some View {
        Button { sheet = .sharing } label: {
            HStack(spacing: Stitch.Space.s) {
                StudioPeople()
                Label("Einladen", systemImage: "plus")
                    .font(Stitch.Face.headline).foregroundStyle(Stitch.ink)
                    .padding(.vertical, Stitch.Space.xs)
                    .padding(.horizontal, Stitch.Space.s)
                    .frame(maxWidth: .infinity, minHeight: Stitch.Size.button)
                    .background(Stitch.card, in: Capsule())
                    .overlay(Capsule().strokeBorder(Stitch.line))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel("Personen: \(travelers.map { $0 == store.me ? "\($0), du" : $0 }.joined(separator: ", "))")
        .accessibilityHint("Mitreisende ansehen und einladen")
        .accessibilityIdentifier("native-group-sharing")
    }

    // MARK: Reiseplan

    private var tripArtwork: some View {
        ReiseMotiv(destination: store.data.trip.destination?.nilIfEmpty ?? store.tripName)
            .aspectRatio(2, contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .accessibilityHidden(true)
    }

    @ViewBuilder private var undatedContent: some View {
        tripArtwork
        if !store.inbox.isEmpty {
            nextIdea
        } else {
            Button("Ideen ansehen", systemImage: "rectangle.stack", action: openIdeas)
                .buttonStyle(StitchButton())
        }
    }

    @ViewBuilder private var nextIdea: some View {
        if let place = store.inbox.first {
            Button(action: openIdeas) {
                HStack(spacing: 14) {
                    ReiseOrtsbild(place: place, root: store.root)
                        .frame(width: 62, height: 68)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                    VStack(alignment: .leading, spacing: 4) {
                        Text(store.inbox.count == 1 ? "Eine Idee ist offen" : "\(store.inbox.count) Ideen sind offen")
                            .font(Stitch.Face.footnote).foregroundStyle(ReiseStil.sekundaer)
                        Text(place.title).font(Stitch.Face.place(26)).multilineTextAlignment(.leading)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right").font(.footnote.weight(.semibold))
                }
                .foregroundStyle(ReiseStil.tinte)
                .contentShape(Rectangle())
                .stitchCard(.flat, padding: 16)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Öffnet die Ideen zum Abstimmen")
        } else {
            Button("Idee hinzufügen", systemImage: "plus") { sheet = .add(Place(title: "", author: store.me)) }
                .buttonStyle(StitchButton())
                .accessibilityIdentifier("trip-add-idea")
        }
    }

    // MARK: Heute

    private func todaySection(_ plan: TodayPresentation, focus: PlanStop?) -> some View {
        let stops = plan.stops
        let leadsWithFirst = focus != nil && focus?.id == stops.first?.id
        let remaining = Array(stops.enumerated().dropFirst(leadsWithFirst ? 1 : 0))
        let showsFollowing = leadsWithFirst && !remaining.isEmpty
        return VStack(alignment: .leading, spacing: Stitch.Space.s) {
            Button { sheet = .dayPlan(plan.day) } label: {
                HStack {
                    Text(showsFollowing ? "Danach" : "Reiseplan").font(Stitch.Face.section)
                    Spacer()
                    if !stops.isEmpty {
                        let count = showsFollowing ? remaining.count : stops.count
                        Text(count == 1 ? "1 Ort" : "\(count) Orte").font(.subheadline)
                    }
                    Image(systemName: "chevron.right").font(.footnote.weight(.semibold))
                }
                .foregroundStyle(Stitch.ink)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(showsFollowing ? "Danach, Tagesplan öffnen" : "Reiseplan, Tagesplan öffnen")
            .accessibilityIdentifier("native-open-dayplan")
            if stops.isEmpty {
                Text("Noch nichts geplant").font(Stitch.Face.subheadline).foregroundStyle(ReiseStil.sekundaer)
                nextIdea
            } else {
                ForEach(remaining, id: \.element.id) { index, stop in
                    NativeTimelineRow(number: index + 1, stop: stop, root: store.root, walkingMinutes: stop.walkingMinutes,
                                      isNext: stop.id == focus?.id, canVisit: false,
                                      onOpen: { sheet = .detail(stop.place.id) },
                                      onVisited: { store.markVisited(placeID: stop.id) },
                                      onRoute: { openWalkingRoute(to: stop.place) })
                }
                if let focus, !focus.place.note.isEmpty {
                    NoteSlip(text: focus.place.note).padding(.leading, Stitch.Space.l)
                }
                if stops.count > 1 {
                    Button { sheet = .dayPlan(plan.day) } label: {
                        Label("Reihenfolge ändern", systemImage: "arrow.up.arrow.down")
                    }
                    .buttonStyle(StitchButton())
                    .accessibilityIdentifier("native-open-dayplan-list")
                }
            }
        }
    }

    // MARK: Weitere Bereiche (früher „Gruppe“)

    private var moreCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            ActionRow(title: "Unterlagen", subtitle: "Flüge, Hotel und PDFs", symbol: "doc.text", mat: Stitch.Stamp.sky) { sheet = .documents }
                .accessibilityIdentifier("native-group-documents")
            rule
            ActionRow(title: "Ausgaben", subtitle: "Kosten aufteilen", symbol: "eurosign.circle", mat: Stitch.Stamp.butter) { sheet = .expenses }
                .accessibilityIdentifier("native-group-expenses")
            rule
            ActionRow(title: "Fotos", subtitle: "Kamera und Mediathek", symbol: "photo.stack", mat: Stitch.Stamp.rose) { sheet = .memories }
                .accessibilityIdentifier("native-group-memories")
            rule
            ActionRow(title: AssistantService.isLocal ? "Lokale Reisehilfe" : "Reise-Assistent",
                      subtitle: AssistantService.isLocal ? "Deine Pläne und Orte" : "Fragen zur Reise", symbol: "sparkles", mat: Stitch.Stamp.lilac) { onAssistant(nil) }
                .accessibilityIdentifier("assistant-launch")
        }
        .stitchCard()
    }

    private var rule: some View { Rectangle().fill(Stitch.line).frame(height: 1) }

    private var syncLine: some View {
        HStack(spacing: Stitch.Space.xs) {
            Circle().fill(store.syncing ? Stitch.action : Stitch.inkSoft).frame(width: 8, height: 8)
            Text(store.syncStatus).font(Stitch.Face.footnote).foregroundStyle(Stitch.inkSoft)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Synchronisierung: \(store.syncStatus)")
    }
}

// MARK: Tagesplan

struct NativeDayPlanView: View {
    @Environment(AlbumStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var chosenDay: TripDay?
    @State private var detailID: String?
    @State private var proposing = false
    @State private var adding = false

    init(initialDay: TripDay) {
        _chosenDay = State(initialValue: initialDay)
    }

    @Environment(\.tripClock) private var tripClock
    private var calendar: TripCalendar { tripClock?.calendar ?? store.tripCalendar }
    private var today: TripDay? { calendar.todayInTrip }
    private var day: TripDay? {
        if let chosenDay, calendar.contains(chosenDay) { return chosenDay }
        return today ?? calendar.days.first
    }
    private var stops: [PlanStop] {
        guard let day else { return [] }
        return store.stops(for: day, calendar: calendar)
    }
    @ViewBuilder private var dayPicker: some View {
        if let day, let index = calendar.days.firstIndex(of: day) {
            Menu {
                ForEach(calendar.days) { date in
                    Button { chosenDay = date } label: {
                        if day == date {
                            Label(calendar.dayTitle(date), systemImage: "checkmark")
                        } else {
                            Text(calendar.dayTitle(date))
                        }
                    }
                }
            } label: {
                VStack(alignment: .leading, spacing: 5) {
                    Text("\(store.tripName) · Tag \(index + 1) von \(calendar.days.count)")
                        .font(Stitch.Face.footnote).foregroundStyle(Stitch.inkSoft)
                    HStack {
                        Text(calendar.dayTitle(day)).font(Stitch.Face.title(25)).tracking(-0.7)
                            .fixedSize(horizontal: false, vertical: true)
                        Image(systemName: "chevron.down").font(.footnote.weight(.semibold))
                    }
                }
                .foregroundStyle(Stitch.ink)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
            }
            .accessibilityLabel(calendar.dayTitle(day))
            .accessibilityHint("Reisetag wechseln")
            .accessibilityIdentifier("dayplan-date")
        } else {
            Text("Noch kein Reisezeitraum").font(Stitch.Face.headline)
        }
    }

    private func moveStop(_ id: String, by offset: Int) {
        guard let day else { return }
        var ids = stops.map(\.id)
        guard let index = ids.firstIndex(of: id), ids.indices.contains(index + offset) else { return }
        ids.swapAt(index, index + offset)
        store.reorder(date: day, ids: ids)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Stitch.Space.l) {
                    dayPicker
                    if stops.isEmpty {
                        EmptyStateCard(symbol: "calendar.badge.plus", title: "Noch nichts geplant",
                                       message: "Fügt einen Ort hinzu oder lasst euch einen Tagesplan vorschlagen.")
                    } else {
                        let next = stops.first(where: { !$0.place.visited })
                        VStack(spacing: Stitch.Space.s) {
                            ForEach(Array(stops.enumerated()), id: \.element.id) { index, stop in
                                NativeTimelineRow(number: index + 1, stop: stop, root: store.root, walkingMinutes: stop.walkingMinutes,
                                                  isNext: stop.id == next?.id,
                                                  moveUp: index == 0 ? nil : { moveStop(stop.id, by: -1) },
                                                  moveDown: index + 1 == stops.count ? nil : { moveStop(stop.id, by: 1) },
                                                  onOpen: { detailID = stop.place.id },
                                                  onVisited: { store.markVisited(placeID: stop.id) },
                                                  onRoute: { openWalkingRoute(to: stop.place) })
                            }
                        }
                    }
                    Button("Tagesplan vorschlagen", systemImage: "wand.and.stars") { proposing = true }
                        .buttonStyle(StitchButton(primary: true))
                        .accessibilityIdentifier("native-dayplan-propose")
                }
                .padding(.horizontal, Stitch.Space.page)
                .padding(.top, Stitch.Space.xs)
                .padding(.bottom, Stitch.Space.xl)
            }
            .scrollIndicators(.hidden)
            .background(Stitch.paper.ignoresSafeArea())
            .navigationTitle("Tagesplan")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Schließen", systemImage: "xmark") { dismiss() } }
                ToolbarItem(placement: .primaryAction) {
                    Button("Neue Idee", systemImage: "plus") { adding = true }
                }
            }
            .sheet(isPresented: $proposing) { DayPlanPreview() }
            .sheet(isPresented: $adding) { PlaceEditor(place: Place(title: "", author: store.me)) }
            .sheet(item: Binding(get: { detailID.map(PlanDetailID.init) }, set: { detailID = $0?.id })) { PlaceDetail(placeID: $0.id) }
        }
        .tint(Stitch.ink)
    }

    private struct PlanDetailID: Identifiable { let id: String }
}

struct NativeTimelineRow: View {
    @Environment(\.tageslichtPalette) private var palette
    let number: Int
    let stop: PlanStop
    let root: URL
    let walkingMinutes: Int?
    var isNext = false
    var canVisit = true
    var moveUp: (() -> Void)?
    var moveDown: (() -> Void)?
    @Environment(\.dynamicTypeSize) private var type
    let onOpen: () -> Void
    let onVisited: () -> Void
    let onRoute: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: Stitch.Space.xs) {
            Button(action: onOpen) {
                let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout(spacing: 12))
                layout {
                    ReiseOrtsbild(place: stop.place, root: root)
                        .frame(width: 66, height: 66)
                        .background(stop.place.mat)
                        .clipShape(RoundedRectangle(cornerRadius: Stitch.Radius.small, style: .continuous))
                    VStack(alignment: .leading, spacing: 3) {
                        Text(stop.place.title).font(Stitch.Face.place(25)).foregroundStyle(ReiseStil.tinte)
                            .fixedSize(horizontal: false, vertical: true).multilineTextAlignment(.leading)
                        Text([stop.arrivalMinute.map(SunArcScale.label) ?? stop.slot.capitalized, stop.place.category].filter { !$0.isEmpty }.joined(separator: " · "))
                            .font(Stitch.Face.footnote).foregroundStyle(palette.secondaryInk).monospacedDigit()
                        if let walkingMinutes {
                            Text("ca. \(walkingMinutes) Min. zu Fuß").font(Stitch.Face.caption).foregroundStyle(palette.secondaryInk)
                        }
                        if let note = stop.note { Text(note).font(Stitch.Face.caption).foregroundStyle(palette.link) }
                    }
                    if !type.isAccessibilitySize { Spacer(minLength: 0) }
                    if stop.place.visited { Image(systemName: "checkmark.circle.fill").foregroundStyle(palette.success).accessibilityLabel("Besucht") }
                    if !type.isAccessibilitySize { Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(palette.ink) }
                }
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if moveUp != nil || moveDown != nil || stop.place.coordinate != nil || (canVisit && stop.place.franked && !stop.place.visited) {
                let layout = type >= .xxLarge ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0)) : AnyLayout(HStackLayout(spacing: 12))
                layout {
                    if moveUp != nil || moveDown != nil {
                        HStack(spacing: 0) {
                            if let moveUp { moveButton(up: true, action: moveUp) }
                            if let moveDown { moveButton(up: false, action: moveDown) }
                        }
                    }
                    if type < .xxLarge { Spacer(minLength: 0) }
                    if stop.place.coordinate != nil {
                        Button("Route", systemImage: "figure.walk", action: onRoute).buttonStyle(TextActionButton())
                            .accessibilityLabel("Route zu \(stop.place.title)")
                            .accessibilityIdentifier("native-stop-route")
                    }
                    if canVisit && stop.place.franked && !stop.place.visited {
                        Button("Besucht", systemImage: "checkmark", action: onVisited).buttonStyle(TextActionButton())
                            .accessibilityIdentifier("native-stop-visited")
                    }
                }
            }
        }
        .padding(Stitch.Space.s)
        .background(Stitch.card, in: RoundedRectangle(cornerRadius: Stitch.Radius.card, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Stitch.Radius.card).strokeBorder(isNext ? Stitch.line : .clear, lineWidth: 1))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(number). \(stop.place.title), \(stop.arrivalMinute.map(SunArcScale.label) ?? stop.slot.capitalized)")
    }

    private func moveButton(up: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: up ? "arrow.up" : "arrow.down")
                .font(.subheadline.weight(.semibold))
                .frame(width: 38, height: 38)
                .background(ReiseStil.papier, in: Circle())
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(stop.place.title) \(up ? "nach oben" : "nach unten") verschieben")
        .accessibilityIdentifier("dayplan-\(up ? "up" : "down")-\(stop.id)")
    }
}

// MARK: Ideen

struct DayChoiceSheet: View {
    let place: Place
    let store: AlbumStore
    let close: () -> Void
    var body: some View {
        VStack(spacing: 0) {
            PlaceSheetHeader(title: "Tag auswählen", onClose: close)
            ScrollView {
                VStack(alignment: .leading, spacing: Stitch.Space.m) {
                    VStack(alignment: .leading, spacing: Stitch.Space.xxs) {
                        Text(place.title).font(Stitch.Face.place(30)).foregroundStyle(Stitch.ink)
                        Text("Wann möchtet ihr hier vorbeischauen?").font(Stitch.Face.subheadline).foregroundStyle(Stitch.inkSoft)
                    }
                    VStack(spacing: 0) {
                        ForEach(store.tripCalendar.days) { day in
                            Button {
                                store.assign(place, toDate: day)
                                close()
                            } label: {
                                HStack(spacing: Stitch.Space.s) {
                                    Image(systemName: place.plannedDate == day ? "checkmark" : "calendar")
                                        .font(.body.weight(.semibold)).foregroundStyle(Stitch.ink)
                                        .frame(width: 24)
                                    Text(store.tripCalendar.dayTitle(day)).font(Stitch.Face.body).foregroundStyle(Stitch.ink)
                                    Spacer(minLength: 0)
                                }
                                .frame(maxWidth: .infinity, minHeight: Stitch.Size.touch, alignment: .leading)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(store.tripCalendar.dayTitle(day))
                            .accessibilityAddTraits(place.plannedDate == day ? .isSelected : [])
                            .accessibilityIdentifier("native-day-\(day.rawValue)")
                        }
                    }
                    .stitchCard(.pinned, padding: Stitch.Space.m)
                    Button("Noch offen lassen") {
                        if place.franked { store.assign(place, toDate: nil) }
                        close()
                    }
                    .buttonStyle(StitchButton())
                    .accessibilityIdentifier("native-day-open")
                }
                .padding(.horizontal, Stitch.Space.page).padding(.bottom, Stitch.Space.xl)
            }
            .scrollIndicators(.hidden)
        }
        .background(PaperBackground())
        .presentationDetents([.medium, .large])
    }
}

extension AlbumStore {
    /// Name der Reise aus den Reisedaten. Blank trips must not inherit a
    /// destination from the historical Prague fixture.
    var tripName: String {
        let title = data.trip.title?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return title.isEmpty ? (data.trip.destination?.nilIfEmpty ?? "Deine Reise") : title
    }
}
