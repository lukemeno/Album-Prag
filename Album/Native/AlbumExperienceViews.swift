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
                        Text("Deine Reise").schrift(.klein.semibold).foregroundStyle(Stitch.inkSoft).textCase(.uppercase)
                        Button(action: openTrip) {
                            ZStack(alignment: .bottomLeading) {
                                AlbumPhoto(asset: heroAsset, root: store.root)
                                PhotoTextScrim()
                                VStack(alignment: .leading, spacing: Stitch.Space.xs) {
                                    HStack(alignment: .top) {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(store.tripName).schrift(.seitentitel).foregroundStyle(.white)
                                                .matchedGeometryEffect(id: "trip-title", in: namespace)
                                            Text(tripDateLabel).schrift(.neben).foregroundStyle(.white.opacity(0.9))
                                        }
                                        Spacer()
                                        Image(systemName: "arrow.up.right").font(.headline.weight(.semibold)).foregroundStyle(.white)
                                    }
                                    if !store.data.trip.hotel.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                        Label(store.data.trip.hotel, systemImage: "bed.double")
                                            .schrift(.klein).foregroundStyle(.white.opacity(0.9))
                                    }
                                }
                                .padding(Stitch.Space.l)
                            }
                            .frame(height: 236)
                            .clipShape(RoundedRectangle(cornerRadius: Stitch.Radius.card, style: .continuous))
                            .background(Stitch.card, in: RoundedRectangle(cornerRadius: Stitch.Radius.card, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: Stitch.Radius.card, style: .continuous).strokeBorder(Stitch.line))
                        }
                        .buttonStyle(.plain)
                        .matchedGeometryEffect(id: "trip-card", in: namespace)
                        .accessibilityIdentifier(tripCardID)
                        .accessibilityLabel("\(store.tripName), \(tripDateLabel)")
                    }

                    Text("Ein Album, das euch durch die Reise begleitet.")
                        .schrift(.text).foregroundStyle(Stitch.inkSoft)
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
    var noticesSuppressed = false
    @Environment(TageslichtIslandState.self) private var island
    @State private var fanOpen = false
    @State private var ideasMode = IdeasMode.stack
    @State private var requestedIdeaID: String?
    @State private var mapOrigin = NativeTripSection.day
    @State private var todaySelection = TodaySelection()
    @Environment(\.tripClock) private var tripClock
    @Environment(\.isExampleTrip) private var isExampleTrip
    @Environment(\.accessibilityReduceTransparency) private var opaque
    /// Höhe des Verlaufs über der Leiste.
    private let dockFade: CGFloat = 24
    @State private var pinnedHeights: [NativeTripSection: CGFloat] = [:]
    /// Tippen auf den schon offenen Tab scrollt ihn nach oben.
    @State private var tabTaps: [NativeTripSection: Int] = [:]

    /// Mit fester Hauptaktion bleiben 8 pt bis zur Leiste, sonst läuft der Inhalt weich aus.
    private func ueberLeiste(_ tab: NativeTripSection) -> CGFloat {
        (pinnedHeights[tab] ?? 0) > 0 ? Stitch.Space.xs : dockFade
    }

    /// Der Tag, um den es in Reise, Tag und Karte gerade geht.
    private var currentDay: TripDay? { todaySelection.day(in: tripClock?.calendar ?? store.tripCalendar) }

    /// Rechts neben der Leiste steht auf jedem Tab derselbe runde Knopf; er legt an, was zum Tab gehört.
    @ViewBuilder private var plus: some View {
        switch section {
        case .plan:
            SchnellMenue(isOpen: $fanOpen, onAction: { action in
                switch action {
                case .idea: sheet = .add(Place(title: "", author: store.me))
                case .memories: sheet = .memories
                case .camera: sheet = .cameraMemories
                case .expenses: sheet = .addExpense
                case .documents: sheet = .documents
                case .assistant(let prompt): onAssistant(prompt)
                }
            }, onOpenStateChanged: onFanOpenChanged)
        case .ideas:
            let collecting = ideasMode == .collection
            Button { sheet = collecting ? .collectionComposer : .add(Place(title: "", author: store.me)) } label: { PlusKreis() }
                .buttonStyle(RundDruck())
                .accessibilityLabel(collecting ? "Sammeln" : "Neue Idee")
                .accessibilityIdentifier("native-new-place")
        case .day:
            addToDay
        case .album:
            Button { sheet = .memories } label: { PlusKreis() }
                .buttonStyle(RundDruck())
                .accessibilityLabel("Fotos hinzufügen")
                .accessibilityIdentifier("album-add-photos")
        case .map:
            EmptyView()
        }
    }

    /// Ein neuer Ort oder eine offene Idee, in beiden Fällen für den gewählten Tag.
    @ViewBuilder private var addToDay: some View {
        let newPlace = {
            var place = Place(title: "", author: store.me)
            if let day = currentDay {
                place.plannedDate = day
                place.franked = true
                place.planningSchemaVersion = 2
            }
            sheet = .add(place)
        }
        Group {
            if let day = currentDay, !store.inbox.isEmpty {
                Menu {
                    Button("Neuer Ort", systemImage: "plus", action: newPlace)
                    Section("Offene Ideen") {
                        ForEach(store.inbox) { idea in
                            Button(idea.title) {
                                store.assign(idea, toDate: day)
                                Haptik.ablegen()
                                island.confirm("\(idea.title) liegt auf \(store.tripCalendar.dayTitle(day))")
                            }
                        }
                    }
                } label: { PlusKreis() }
            } else {
                Button(action: newPlace) { PlusKreis() }
            }
        }
        .buttonStyle(RundDruck())
        .accessibilityLabel("Ort ergänzen")
        .accessibilityIdentifier("studio-day-add")
    }

    var body: some View {
        GeometryReader { geo in
            VStack(spacing: 0) {
                TabView(selection: $section) {
                    NativeTripView(sheet: $sheet, onAssistant: onAssistant, onNativeShare: onNativeShare,
                                   onHome: onHome, selection: todaySelection, openDay: { section = .day }, openAlbum: { section = .album },
                                   openIdeas: { ideasMode = store.inbox.isEmpty ? .list : .stack; section = .ideas },
                                   openMap: { section = .map })
                        .safeAreaPadding(.bottom, ueberLeiste(.plan))
                        .toolbar(.hidden, for: .tabBar)
                        .environment(\.meldeFesteHoehe) { if $0 > 0 { pinnedHeights[.plan] = $0 } }
                        .environment(\.nachOben, tabTaps[.plan] ?? 0)
                    .tag(NativeTripSection.plan)
                    NativeIdeasView(onHome: onHome, sheet: $sheet, mode: $ideasMode,
                                    requestedIdeaID: $requestedIdeaID)
                        .safeAreaPadding(.bottom, ueberLeiste(.ideas))
                        .toolbar(.hidden, for: .tabBar)
                        .environment(\.meldeFesteHoehe) { if $0 > 0 { pinnedHeights[.ideas] = $0 } }
                        .environment(\.nachOben, tabTaps[.ideas] ?? 0)
                    .tag(NativeTripSection.ideas)
                    StudioTag(sheet: $sheet, selection: todaySelection, onHome: onHome,
                              openMap: { section = .map })
                        .safeAreaPadding(.bottom, ueberLeiste(.day))
                        .toolbar(.hidden, for: .tabBar)
                        .environment(\.meldeFesteHoehe) { if $0 > 0 { pinnedHeights[.day] = $0 } }
                        .environment(\.nachOben, tabTaps[.day] ?? 0)
                    .tag(NativeTripSection.day)
                    TripMapView(onBack: { section = mapOrigin }, backLabel: "Zurück zu \(mapOrigin.rawValue)",
                                requestedDay: section == .map ? currentDay : nil,
                                openIdea: { id in
                                    requestedIdeaID = id
                                    ideasMode = .stack
                                    section = .ideas
                                })
                        .toolbar(.hidden, for: .tabBar)
                    .tag(NativeTripSection.map)
                    TripMemoriesView(embedded: true, onBack: onHome, onPhotos: { sheet = .memories }, openMap: { section = .map })
                    .safeAreaPadding(.bottom, ueberLeiste(.album))
                    .toolbar(.hidden, for: .tabBar)
                    .environment(\.meldeFesteHoehe) { if $0 > 0 { pinnedHeights[.album] = $0 } }
                        .environment(\.nachOben, tabTaps[.album] ?? 0)
                    .tag(NativeTripSection.album)
                }
                .accessibilityHidden(fanOpen)
                .background(Stitch.paper.ignoresSafeArea())
                // Weicher Übergang zur Leiste. Eine feste Hauptaktion bringt ihren eigenen Verlauf mit.
                .overlay(alignment: .bottom) {
                    if section != .map && (pinnedHeights[section] ?? 0) == 0 { WeicherRand(height: dockFade) }
                }
                // Meldungen liegen über dem Dock: weder der Titel noch die Seite bewegt sich.
                .overlay(alignment: .bottom) {
                    TageslichtIsland(state: island, suppressed: noticesSuppressed, showPreview: false,
                                     showStop: false, allowFixture: true)
                        // Nicht auf die festen Knöpfe des Tabs legen.
                        .padding(.bottom, max(pinnedHeights[section] ?? 0, section == .map ? 0 : 72) + Stitch.Space.m)
                        .accessibilityHidden(fanOpen)
                }
                // Die Karte läuft in alle sicheren Bereiche durch, alle anderen Tabs enden an ihnen.
                .clipShape(EdgeClipShape(insets: section == .map ? geo.safeAreaInsets : EdgeInsets()))
                // Die Karte ist eine eigene Ebene mit Zurück-Knopf und Blatt, ohne Leiste und ohne Plus.
                if section != .map {
                    HStack(spacing: 0) {
                        TageslichtDock(selection: Binding(get: { section }, set: { target in
                            if target == section { tabTaps[target, default: 0] += 1 } else { section = target }
                        }), ideasCount: store.inbox.count)
                        .accessibilityHidden(fanOpen)
                        Spacer(minLength: Stitch.Space.m)
                        Color.clear.frame(width: TageslichtMetrics.plus, height: TageslichtMetrics.plus)
                    }
                    .padding(.horizontal, Stitch.Space.page)
                    .padding(.vertical, TageslichtMetrics.dockAbstand)
                    .background(ReiseStil.papier.ignoresSafeArea(edges: .bottom))
                }
            }
            // Eine durchgehende Abdunklung ohne Nahtkante über Dock und Inhalt; nur das Plus bleibt darüber.
            .overlay {
                if fanOpen && section != .map {
                    Rectangle().fill(.ultraThinMaterial).overlay(Stitch.paper.opacity(opaque ? 1 : 0.62))
                        .ignoresSafeArea()
                        .contentShape(Rectangle())
                        .onTapGesture { fanOpen = false }
                        .accessibilityHidden(true)
                        .transition(.opacity)
                }
            }
            .animation(reduceMotion ? nil : Stitch.Motion.press, value: fanOpen)
            .overlay(alignment: .bottomTrailing) {
                if section != .map {
                    plus.frame(width: TageslichtMetrics.plus, height: TageslichtMetrics.plus)
                        .padding(.trailing, Stitch.Space.page)
                        .padding(.bottom, TageslichtMetrics.dockAbstand)
                }
            }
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
    @Environment(\.dynamicTypeSize) private var type
    @State private var removalRequest: TripLibraryEntry?
    @State private var story: TripRecapSnapshot?
    @State private var distributing = false
    @Binding var sheet: NativeSheet?
    let onAssistant: (String?) -> Void
    let onNativeShare: () -> Void
    let onHome: () -> Void
    let selection: TodaySelection
    let openDay: () -> Void
    let openAlbum: () -> Void
    let openIdeas: () -> Void
    let openMap: () -> Void
    @Environment(\.tripClock) private var clock

    private var calendar: TripCalendar { clock?.calendar ?? store.tripCalendar }
    private var companions: [String] { ReiseInitialen.companions(store.data.trip.travelers ?? [], me: store.me) }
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
            } else if calendar.phase == .after {
                afterTrip
            } else {
                populatedTrip(plan)
            }
        }
        .tripRemoval(request: $removalRequest)
        .sheet(isPresented: $distributing) { DayPlanPreview() }
        .fullScreenCover(item: $story) { snapshot in
            TripRecapStory(snapshot: snapshot, root: store.root, openMap: openMap)
        }
        .onChange(of: calendar.today) { selection.select(nil) }
        .onChange(of: calendar.snapshot.timeZoneIdentifier) { selection.select(nil) }
        .onChange(of: calendar.trip.startDate) { selection.select(nil) }
        .onChange(of: calendar.trip.endDate) { selection.select(nil) }
    }

    private var tripHeader: some View {
        TabHeader(title: store.tripName, subtitle: ReiseStil.zeitraum(store.data.trip) ?? "Reisedaten noch offen", onBack: onHome) {
            KopfPersonen { sheet = .sharing }
            tripMenu
        }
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
                TodayDayStrip(selected: plan.day, calendar: plan.clock.calendar, days: calendar.days, selection: selection)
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
            VStack(spacing: Stitch.Space.xs) {
                if hasReadyTrips {
                    Button(type.isAccessibilitySize ? "Fertige Reise" : "Fertige Reise ansehen", systemImage: "sparkles") { sheet = .readyTrips }
                        .buttonStyle(StitchButton())
                        .accessibilityIdentifier("trip-ready-trips")
                }
                addIdea
            }
        }
    }

    private var hasReadyTrips: Bool {
        TrendCatalog.current?.city(for: store.data.trip.destination ?? store.tripName) != nil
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
                if let plan {
                    let flight = flight(on: plan.day)
                    TodayDayPicker(plan: plan, selection: selection, days: calendar.days, focus: focus) {
                        if let flight {
                            wallet(plan, title: flight.direction == .outbound ? "Hinflug" : "Rückflug")
                        } else if let focus {
                            TodayFocusCard(plan: plan, stop: focus, live: live,
                                           previewingTime: selection.previewMinute != nil,
                                           open: { sheet = .detail($0.id) })
                        }
                    }
                    laterStops(plan, after: flight == nil ? focus : nil, next: focus)
                    if flight == nil, !TodayWalletCard.ordered(for: plan.day, trip: store.data.trip, documents: store.data.documents).isEmpty {
                        wallet(plan, title: "Unterlagen")
                    }
                    moreCard
                    if store.isShared { syncLine }
                } else {
                    undatedContent
                    if store.isShared { syncLine }
                }
            }
        } action: { focus in
            tripAction(focus, dated: plan != nil)
        }
    }

    /// Die eine Hauptaktion ist immer der nächste sinnvolle Schritt:
    /// Zeitraum, dann abstimmen, dann verteilen, unterwegs loslaufen, am Ende des Tages Fotos.
    @ViewBuilder private func tripAction(_ focus: PlanStop?, dated: Bool) -> some View {
        if !dated {
            Button("Zeitraum festlegen", systemImage: "calendar") { sheet = .editTrip(focusDates: true) }
                .buttonStyle(TextActionButton())
                .accessibilityIdentifier("native-set-dates")
            addIdea
        } else if calendar.phase == .during, let place = focus?.place, place.coordinate != nil {
            RouteKnopf(place: place).accessibilityIdentifier("native-next-route")
        } else if calendar.phase == .during, let stops = presentation?.stops, !stops.isEmpty, stops.allSatisfy(\.place.visited) {
            Button("Fotos vom Tag hinzufügen", systemImage: "photo.badge.plus") { sheet = .memories }
                .buttonStyle(StitchButton(primary: true))
                .accessibilityIdentifier("trip-day-photos")
        } else if !store.inbox.isEmpty {
            let count = store.inbox.count == 1 ? "1 Idee" : "\(store.inbox.count) Ideen"
            Button(companions.isEmpty ? "\(count) entscheiden" : "Über \(count) abstimmen", systemImage: "rectangle.stack", action: openIdeas)
                .buttonStyle(StitchButton(primary: true))
                .accessibilityIdentifier("trip-vote-ideas")
        } else if DayPlanPreview.agreedIdeas(in: store).contains(where: { $0.plannedDate == nil }) {
            Button("Auf Tage verteilen", systemImage: "calendar.badge.plus") { distributing = true }
                .buttonStyle(StitchButton(primary: true))
                .accessibilityIdentifier("trip-distribute")
        } else {
            addIdea
        }
    }

    // MARK: Nach der Reise

    /// Erst die Bilder, dann was noch dazugehört. Geplant wird nichts mehr.
    private var afterTrip: some View {
        let recap = AlbumRecap(places: store.franked, photos: store.data.tripMemories, calendar: calendar)
        let places = recap.days.flatMap(\.places)
        let photos = store.tripMemories
        let snapshot = TripRecapSnapshot(recap: recap, title: store.tripName, calendar: calendar)
        let dates = ReiseStil.zeitraum(store.data.trip) ?? ""
        let days = calendar.days.count
        return ScrollView {
            VStack(spacing: Stitch.Space.m) {
                tripHeader
                VStack(spacing: Stitch.Space.m) {
                    memoryCover(places: places, photos: photos)
                    VStack(spacing: 0) {
                        if !photos.isEmpty {
                            quietRow("Fotos hinzufügen", dates, "camera", "native-group-memories") { sheet = .memories }
                            rule
                        } else if !snapshot.slides.isEmpty {
                            quietRow("Rückblick ansehen", "Eure Orte der Reise", "play", "after-trip-recap") { story = snapshot }
                            rule
                        }
                        quietRow("Tage ansehen", days == 1 ? "1 Tag" : "\(days) Tage", "list.bullet", "native-open-dayplan", action: openDay)
                        rule
                        quietRow("Ausgaben", store.expenseSummary, "eurosign", "native-group-expenses") { sheet = .expenses }
                        rule
                        quietRow("Unterlagen", store.documentSummary, "doc.text", "native-group-documents") { sheet = .documents }
                    }
                    .padding(.horizontal, Stitch.Space.m)
                    .background(Stitch.card, in: RoundedRectangle(cornerRadius: Stitch.Radius.card, style: .continuous))
                    if store.isShared { syncLine }
                }
                .padding(.horizontal, Stitch.Space.page)
                .padding(.bottom, Stitch.Space.l)
            }
            .id(NachOben.anfang)
        }
        .modifier(NachOben())
        .scrollIndicators(.hidden)
        .tabAktion {
            if photos.isEmpty {
                Button("Fotos hinzufügen", systemImage: "camera") { sheet = .memories }
                    .buttonStyle(StitchButton(primary: true))
                    .accessibilityIdentifier("native-group-memories")
            } else if !snapshot.slides.isEmpty {
                Button("Rückblick ansehen", systemImage: "play.fill") { story = snapshot }
                    .buttonStyle(StitchButton(primary: true))
                    .accessibilityIdentifier("after-trip-recap")
            }
        }
        .foregroundStyle(ReiseStil.tinte)
        .background(ReiseStil.papier.ignoresSafeArea())
    }

    /// Das erste eigene Foto groß, darunter zwei weitere. Ohne eigene Fotos steht das Bild des Reiseziels da.
    private func memoryCover(places: [Place], photos: [TripMemoryPhoto]) -> some View {
        let destination = store.data.trip.destination?.nilIfEmpty ?? store.tripName
        let small = Array(photos.dropFirst().prefix(2))
        var counts: [String] = []
        if !places.isEmpty { counts.append(places.count == 1 ? "1 Ort" : "\(places.count) Orte") }
        if !photos.isEmpty { counts.append(photos.count == 1 ? "1 eigenes Foto" : "\(photos.count) eigene Fotos") }
        return VStack(spacing: Stitch.Space.xxs) {
            Color.clear.frame(minHeight: 214)
                .overlay {
                    ZStack {
                        if let first = photos.first {
                            LokaleFotoflaeche(url: store.tripMemoryURL(for: first)) { ReiseMotiv(destination: destination) }
                        } else {
                            ReiseMotiv(destination: destination)
                        }
                        LinearGradient(colors: [.clear, .black.opacity(0.7)], startPoint: .center, endPoint: .bottom)
                    }
                }
                .overlay(alignment: .bottomLeading) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text("\(store.isShared ? "Euer" : "Dein") \(destination)").schrift(.ortGross)
                            .ohneWortbruch(destination)
                        if !counts.isEmpty { Text(counts.joined(separator: ", ")).schrift(.neben.semibold) }
                    }
                    .foregroundStyle(.white)
                    .padding(Stitch.Space.m)
                }
                .clipped()
                .accessibilityElement(children: .combine)
            if small.count == 2 {
                HStack(spacing: Stitch.Space.xxs) {
                    ForEach(small) { photo in
                        Color.clear.frame(height: 118)
                            .overlay {
                                LokaleFotoflaeche(url: store.tripMemoryURL(for: photo, thumbnail: true)) { Stitch.card }
                            }
                            .clipped()
                            .accessibilityHidden(true)
                    }
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: Stitch.Radius.stage, style: .continuous))
    }

    private func quietRow(_ title: String, _ subtitle: String, _ symbol: String, _ identifier: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: Stitch.Space.s) {
                Image(systemName: symbol).font(.body.weight(.semibold)).foregroundStyle(ReiseStil.link)
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .frame(width: 24)
                VStack(alignment: .leading, spacing: 0) {
                    Text(title).schrift(.text.semibold).foregroundStyle(ReiseStil.tinte)
                    Text(subtitle).schrift(.klein).foregroundStyle(ReiseStil.sekundaer)
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                ZeilenPfeil()
            }
            .padding(.vertical, Stitch.Space.s)
            .contentShape(Rectangle())
        }
        .buttonStyle(ZeilenDruck())
        .accessibilityIdentifier(identifier)
    }

    private func flight(on day: TripDay) -> FlightLeg? {
        (store.data.trip.flights ?? []).first { DayPlanGenerator.flightDay($0) == day }
    }

    private func wallet(_ plan: TodayPresentation, title: String) -> some View {
        TodayWalletView(title: title, day: plan.day, calendar: plan.clock.calendar) { sheet = .documents }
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
                    Button("Reisehilfe", systemImage: "sparkles") { onAssistant(nil) }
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
        return Button(action: openAlbum) {
            HStack(spacing: Stitch.Space.s) {
                Image(systemName: "photo.stack").font(.body.weight(.semibold)).foregroundStyle(Stitch.Stamp.ink)
                    .frame(width: 40, height: 40).background(Stitch.Stamp.rose, in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text("Album ansehen").schrift(.text.semibold).foregroundStyle(Stitch.ink)
                    Text(summary).schrift(.neben).foregroundStyle(Stitch.inkSoft)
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
        .buttonStyle(KartenDruck())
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

    // MARK: Reiseplan

    private var tripArtwork: some View {
        ReiseMotiv(destination: store.data.trip.destination?.nilIfEmpty ?? store.tripName)
            .aspectRatio(2, contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: Stitch.Radius.card, style: .continuous))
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
            OrtZeile(place: place, root: store.root,
                     subtitle: store.inbox.count == 1 ? "Eine Idee ist offen" : "\(store.inbox.count) Ideen sind offen",
                     onOpen: openIdeas) { ZeilenPfeil() }
                .stitchCard(.flat, padding: Stitch.Space.m)
                .accessibilityHint("Öffnet die Ideen zum Abstimmen")
        }
    }

    // MARK: Heute

    /// Was nach dem großen Halt kommt. Alles andere, auch das Umordnen, steht im Tag.
    private func laterStops(_ plan: TodayPresentation, after focus: PlanStop?, next: PlanStop?) -> some View {
        let stops = Array(plan.stops.enumerated())
        let position = focus.flatMap { focus in stops.firstIndex { $0.element.id == focus.id } }
        let later = position.map { Array(stops.dropFirst($0 + 1)) } ?? stops
        return VStack(alignment: .leading, spacing: Stitch.Space.s) {
            HStack {
                Text(position == nil ? "Reiseplan" : "Danach").schrift(.abschnitt).foregroundStyle(ReiseStil.tinte)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: Stitch.Space.xs)
                Button(action: openDay) {
                    HStack(spacing: Stitch.Space.xxs) {
                        Text("Ganzer Tag")
                        Image(systemName: "chevron.right").font(.footnote.weight(.semibold))
                    }
                }
                .buttonStyle(TextActionButton(tint: ReiseStil.link))
                .accessibilityIdentifier("native-open-dayplan")
            }
            if stops.isEmpty {
                // Offene Ideen stehen schon in der Hauptaktion unten.
                Text("Noch nichts geplant").schrift(.neben).foregroundStyle(ReiseStil.sekundaer)
            } else if later.isEmpty {
                Text("Der Rest des Tages ist frei.").schrift(.neben).foregroundStyle(ReiseStil.sekundaer)
            } else {
                VStack(spacing: 0) {
                    ForEach(later, id: \.element.id) { index, stop in
                        Button { sheet = .detail(stop.id) } label: {
                            HaltZeile(number: index + 1, stop: stop, next: stop.id == next?.id,
                                      detail: stop.fussweg ?? stop.place.category, connected: stop.id != later.last?.element.id)
                        }
                        .buttonStyle(ZeilenDruck())
                        .accessibilityIdentifier("trip-stop-\(stop.id)")
                    }
                }
                .padding(.horizontal, Stitch.Space.m)
                .padding(.vertical, Stitch.Space.xs)
                .background(Stitch.card, in: RoundedRectangle(cornerRadius: Stitch.Radius.card, style: .continuous))
            }
        }
    }

    // MARK: Weitere Bereiche (früher „Gruppe“)

    /// Nur, was sonst keinen Platz hat, mit dem echten Stand darunter. Fotos gehören ins Album,
    /// die Reisehilfe ins Plus und die Gruppe in den Kopf. Wer allein plant, bekommt hier die Einladung.
    private var moreCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            if companions.isEmpty {
                ActionRow(title: "Mitreisende einladen", subtitle: "Zusammen Ideen sammeln und abstimmen",
                          symbol: "person.badge.plus", mat: Stitch.Stamp.mint) { sheet = .sharing }
                    .accessibilityIdentifier("native-group-sharing")
                rule
            }
            ActionRow(title: "Unterlagen", subtitle: store.documentSummary, symbol: "doc.text", mat: Stitch.Stamp.sky) { sheet = .documents }
                .accessibilityIdentifier("native-group-documents")
            rule
            ActionRow(title: "Ausgaben", subtitle: store.expenseSummary, symbol: "eurosign.circle", mat: Stitch.Stamp.butter) { sheet = .expenses }
                .accessibilityIdentifier("native-group-expenses")
        }
        .stitchCard()
    }

    private var rule: some View { Rectangle().fill(Stitch.line).frame(height: 1) }

    private var syncLine: some View {
        HStack(spacing: Stitch.Space.xs) {
            Circle().fill(store.syncing ? Stitch.action : Stitch.inkSoft).frame(width: 8, height: 8)
            Text(store.syncStatus).schrift(.klein).foregroundStyle(Stitch.inkSoft)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Synchronisierung: \(store.syncStatus)")
    }
}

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
                        Text(place.title).schrift(.ort).foregroundStyle(Stitch.ink)
                        Text("Wann möchtet ihr hier vorbeischauen?").schrift(.neben).foregroundStyle(Stitch.inkSoft)
                    }
                    VStack(spacing: 0) {
                        ForEach(store.tripCalendar.days) { day in
                            let count = store.stops(for: day).count
                            let stops = count == 0 ? "Noch frei" : count == 1 ? "1 Halt" : "\(count) Halte"
                            Button {
                                store.assign(place, toDate: day)
                                Haptik.ablegen()
                                close()
                            } label: {
                                HStack(spacing: Stitch.Space.s) {
                                    Image(systemName: place.plannedDate == day ? "checkmark" : "calendar")
                                        .font(.body.weight(.semibold)).foregroundStyle(Stitch.ink)
                                        .frame(width: 24)
                                    Text(store.tripCalendar.dayTitle(day)).schrift(.text).foregroundStyle(Stitch.ink)
                                        .multilineTextAlignment(.leading)
                                    Spacer(minLength: Stitch.Space.xs)
                                    Text(stops).schrift(.klein).foregroundStyle(Stitch.inkSoft).monospacedDigit()
                                }
                                .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(ZeilenDruck())
                            .accessibilityLabel(store.tripCalendar.dayTitle(day))
                            .accessibilityValue(stops)
                            .accessibilityAddTraits(place.plannedDate == day ? .isSelected : [])
                            .accessibilityIdentifier("native-day-\(day.rawValue)")
                        }
                    }
                    .stitchCard(.pinned, padding: Stitch.Space.m)
                }
                .padding(.horizontal, Stitch.Space.page).padding(.bottom, Stitch.Space.l)
            }
            .scrollIndicators(.hidden)
            .festeAktion {
                Button("Noch offen lassen") {
                    if place.franked { store.assign(place, toDate: nil); Haptik.auswahl() }
                    close()
                }
                .buttonStyle(StitchButton())
                .accessibilityIdentifier("native-day-open")
            }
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

private struct EdgeClipShape: Shape {
    let insets: EdgeInsets

    func path(in rect: CGRect) -> Path {
        Path(CGRect(
            x: rect.minX - insets.leading,
            y: rect.minY - insets.top,
            width: rect.width + insets.leading + insets.trailing,
            height: rect.height + insets.top + insets.bottom
        ))
    }
}
