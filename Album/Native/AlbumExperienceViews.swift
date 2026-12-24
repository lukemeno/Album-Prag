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
        if let range = calendar.rangeLabel(wideMonth: true, includeYear: true) { return range }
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
    var toastVisible = false
    private var hideTask: Task<Void, Never>?

    func added(_ id: String) {
        order.removeAll { $0 == id }
        order.insert(id, at: 0)
        toastVisible = true
        hideTask?.cancel()
        hideTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            self?.toastVisible = false
        }
    }
}

struct NativeTripExperience: View {
    @Environment(AlbumStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Binding var section: NativeTripSection
    @Binding var collapsed: Bool
    @Binding var sheet: NativeSheet?
    let namespace: Namespace.ID
    let onHome: () -> Void
    let onAssistant: (String?) -> Void
    let onNativeShare: () -> Void
    let onFanOpenChanged: (Bool) -> Void
    @State private var fanOpen = false
    @State private var ideasMode = IdeasMode.stack

    /// Kontext des KI-Untermenüs: Reise, heutiger Reisetag und Anzahl der geplanten Orte.
    private var fanContext: String {
        let calendar = store.tripCalendar
        guard let day = calendar.todayInTrip else { return [store.tripName, calendar.rangeLabel()].compactMap { $0 }.joined(separator: " · ") }
        let count = store.plan(for: day).count
        return "\(store.tripName) · \(calendar.weekday(day)), \(calendar.shortDate(day)) · \(count == 1 ? "1 Ort" : "\(count) Orte")"
    }

    private func tabHeader(_ tab: NativeTripSection) -> some View {
        let collecting = tab == .ideas && ideasMode == .collection
        return TabHeader(title: tab.rawValue,
                  onBack: onHome,
                  onAdd: tab != .ideas ? nil : { sheet = collecting ? .collectionComposer : .add(Place(title: "", author: store.me)) },
                  addLabel: collecting ? "Sammeln" : "Neue Idee") {
            if tab == .ideas {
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
        // TabView hält jeden Tab nach dem ersten Besuch am Leben (Scrollstand, Filter, Kartenausschnitt) und nimmt
        // die versteckten Tabs aus der Bedienhilfe-Hierarchie. Die eigene Leiste (NativeTripPillBar) ersetzt die System-Leiste.
        // Der Kopf hängt an jedem Tab selbst: TabView gibt die Kopf-Einrückung nicht an seine Tabs weiter.
        // Auch das Ausblenden der System-Leiste wirkt nur am Inhalt der Tabs, nicht am TabView.
        TabView(selection: $section) {
            NativeTripView(sheet: $sheet, collapsed: $collapsed, namespace: namespace, onHome: onHome, onAssistant: onAssistant, onNativeShare: onNativeShare)
                .toolbar(.hidden, for: .tabBar)
                .tag(NativeTripSection.plan)
            NativeIdeasView(namespace: namespace, sheet: $sheet, mode: $ideasMode, header: { tabHeader(.ideas) })
                .toolbar(.hidden, for: .tabBar)
                .tag(NativeTripSection.ideas)
            TripMapView().ignoresSafeArea(edges: .bottom)
                .safeAreaInset(edge: .top, spacing: 0) { tabHeader(.map) }
                .toolbar(.hidden, for: .tabBar)
                .tag(NativeTripSection.map)
        }
        .accessibilityHidden(fanOpen)
        .background(Stitch.paper.ignoresSafeArea())
        .overlay(alignment: .bottom) {
            if section != .map {
                let base = Stitch.paper
                LinearGradient(colors: [.clear, base.opacity(0.94), base],
                               startPoint: .top, endPoint: .bottom)
                    .frame(height: 110)
                    .ignoresSafeArea(edges: .bottom)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .overlay {
            ZStack {
                if fanOpen {
                    Stitch.paper.opacity(0.78)
                        .ignoresSafeArea()
                        .contentShape(Rectangle())
                        .onTapGesture { fanOpen = false }
                        .accessibilityHidden(true)
                        .transition(.opacity)
                }
            }
            .animation(reduceMotion ? nil : Stitch.Motion.press, value: fanOpen)
        }
        .overlay(alignment: .bottomTrailing) {
            // Auf der Karte würde der Knopf die Pfeile der Ortsliste verdecken.
            if section != .map {
                NativeArcFAB(isOpen: $fanOpen, contextLabel: fanContext, onAction: { action in
                    switch action {
                    case .memories: sheet = .memories
                    case .camera: sheet = .cameraMemories
                    case .expenses: sheet = .addExpense
                    case .documents: sheet = .documents
                    case .assistant(let prompt): onAssistant(prompt)
                    }
                }, onOpenStateChanged: onFanOpenChanged)
                .padding(.trailing, Stitch.Space.m)
                .padding(.bottom, 10)
            }
        }
        .onChange(of: fanOpen) { _, isOpen in onFanOpenChanged(isOpen) }
    }
}

/// Der aktive Tab bleibt beim Einklappen an derselben Stelle in der Leiste.
struct NativeTripPillBar: View {
    @Binding var selection: NativeTripSection
    let compact: Bool
    @Namespace private var indicator
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        HStack(spacing: Stitch.Space.xxs) {
            ForEach(NativeTripSection.allCases) { item in
                Button {
                    withAnimation(reduceMotion ? nil : Stitch.Motion.press) { selection = item }
                } label: {
                    VStack(spacing: 2) {
                        Image(systemName: item.icon).font(.system(size: 17, weight: .semibold))
                        if !compact { Text(item.rawValue).font(Stitch.Face.caption) }
                    }
                    .foregroundStyle(selection == item ? Stitch.midnight : .white.opacity(0.82))
                    .frame(maxWidth: .infinity, minHeight: compact ? 44 : 52)
                    .background {
                        if selection == item {
                            RoundedRectangle(cornerRadius: 32).fill(Stitch.sun).matchedGeometryEffect(id: "tab", in: indicator)
                        }
                    }
                    .contentShape(Capsule())
                }
                .buttonStyle(JournalPress())
                .accessibilityLabel(item.rawValue)
                .accessibilityIdentifier(item.accessibilityID)
                .accessibilityAddTraits(selection == item ? .isSelected : [])
            }
        }
        .padding(Stitch.Space.xxs)
        .background(Stitch.midnight, in: RoundedRectangle(cornerRadius: 32))
        .overlay(RoundedRectangle(cornerRadius: 32).strokeBorder(.white.opacity(0.12)))
        .stitchElevation(.floating)
        .sensoryFeedback(.selection, trigger: selection)
    }
}

// MARK: Reise

/// Tab „Reise“ (Figma 01): Reisekarte mit Mehr-Menü, Mitreisende und „Einladen“, Reiseplan mit Tagesstreifen,
/// Heute, Unterlagen und die früheren Gruppen-Bereiche als Aktionszeilen.
struct NativeTripView: View {
    @Environment(AlbumStore.self) private var store
    @Environment(TripLibrary.self) private var library
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var removalRequest: TripLibraryEntry?
    @Binding var sheet: NativeSheet?
    @Binding var collapsed: Bool
    let namespace: Namespace.ID
    let onHome: () -> Void
    let onAssistant: (String?) -> Void
    let onNativeShare: () -> Void
    @GestureState(resetTransaction: Transaction(animation: Stitch.Motion.panel)) private var dayDrag: CGFloat = 0
    @State private var chosenDay: TripDay?

    private var tripStatus: String {
        if let index = today.flatMap({ calendar.days.firstIndex(of: $0) }) {
            return "Tag \(index + 1) von \(calendar.days.count)"
        }
        if let days = calendar.daysUntilStart, days > 0 {
            return days == 1 ? "Morgen geht’s los" : "In \(days) Tagen"
        }
        return calendar.phase == .after ? "Rückblick" : "In Planung"
    }

    private func cover(top: CGFloat, width: CGFloat) -> some View {
        PosterTrip(title: store.tripName, subtitle: heroSubtitle, top: top, width: width, namespace: namespace,
                   day: Binding(get: { day }, set: { chosenDay = $0 }),
                   openPlan: { sheet = .dayPlan(day) })
            .matchedGeometryEffect(id: library.activeID, in: namespace)
    }

    private var calendar: TripCalendar { store.tripCalendar }
    private var today: TripDay? { calendar.todayInTrip }
    private var day: TripDay? {
        if let chosenDay, calendar.contains(chosenDay) { return chosenDay }
        // Nach der Reise steht der letzte Reisetag vorn, wie im Rückblick.
        return calendar.phase == .after ? calendar.days.last : (today ?? calendar.days.first)
    }
    private var stops: [PlanStop] {
        guard let day else { return [] }
        return store.stops(for: day)
    }
    private var heroSubtitle: String {
        var parts = [calendar.rangeLabel(wideMonth: true)].compactMap { $0 }
        let count = calendar.days.count
        if count > 0 { parts.append(count == 1 ? "1 Tag" : "\(count) Tage") }
        if parts.isEmpty { return "Reisedaten noch offen" }
        return parts.joined(separator: " · ")
    }
    private var travelers: [String] {
        var names = store.data.trip.travelers ?? []
        names.append(store.me)
        return Array(Set(names.filter { !$0.isEmpty && $0.caseInsensitiveCompare("Wir") != .orderedSame })).sorted {
            if $0 == store.me { return true }
            if $1 == store.me { return false }
            return $0 < $1
        }
    }
    private var flights: [FlightLeg] { store.data.trip.flights ?? [] }

    var body: some View {
        GeometryReader { frame in
            let top = frame.safeAreaInsets.top
            ScrollView {
                VStack(spacing: 0) {
                    cover(top: top, width: frame.size.width)
                        .onGeometryChange(for: Bool.self) { proxy in
                            proxy.frame(in: .named("travel-scroll")).maxY < top + 92
                        } action: { compact in
                            guard compact != collapsed else { return }
                            withAnimation(reduceMotion ? nil : Stitch.Motion.press) { collapsed = compact }
                        }
                    VStack(alignment: .leading, spacing: Stitch.Space.m) {
                        if store.hasPendingScreenshot {
                            Button { sheet = .magicImport } label: {
                                Label("Orte im geteilten Bild erkennen", systemImage: "text.viewfinder")
                            }.buttonStyle(StitchButton(primary:true)).accessibilityIdentifier("import-shared-image")
                        }
                        if calendar.phase == .after { memoriesEntry }
                        if calendar.phase == .during {
                            adventureLink
                            RainSuggestion(sheet:$sheet, ask:onAssistant)
                        }
                        if calendar.days.isEmpty {
                            whenCard
                        } else {
                            dayPage
                        }
                        HStack {
                            Text("Mitreisende").font(Stitch.Face.headline)
                            Spacer()
                            crewRow
                        }
                        if calendar.phase == .before { documentsSection }
                        moreCard
                        WeatherControl()
                        syncLine
                    }
                    .frame(maxWidth: 620, alignment: .leading)
                    .padding(.horizontal, Stitch.Space.page)
                    .padding(.top, 14)
                    .padding(.bottom, 112)
                    .frame(maxWidth: .infinity)
                    .animation(reduceMotion ? nil : Stitch.Motion.press, value: day)
                }
            }
            .coordinateSpace(name: "travel-scroll")
            .scrollIndicators(.hidden)
            .overlay(alignment: .top) { navigation(top: top) }
            .ignoresSafeArea(edges: .top)
        }
        .background(Stitch.paper.ignoresSafeArea())
        .tripRemoval(request: $removalRequest)
    }

    private func navigation(top: CGFloat) -> some View {
        HStack(spacing: Stitch.Space.s) {
            Button(action: onHome) { chromeIcon("chevron.left") }
                .buttonStyle(JournalPress())
                .accessibilityLabel("Deine Reisen")
                .accessibilityIdentifier("trip-back-library")
            Group {
                if collapsed {
                    Text(store.tripName).font(Stitch.Face.section).lineLimit(1)
                } else {
                    phaseBadge.font(Stitch.Face.footnote.weight(.bold)).lineLimit(1)
                        .padding(.horizontal, 14).frame(minHeight: 32)
                        .foregroundStyle(Stitch.midnight)
                        .background(Color.white.opacity(0.91), in: Capsule())
                }
            }
            .frame(maxWidth: .infinity)
            .allowsHitTesting(false)
            tripMenu
        }
        .foregroundStyle(Stitch.ink)
        .padding(.horizontal, Stitch.Space.page)
        .padding(.vertical, Stitch.Space.xs)
        .padding(.top, top)
        .background { if collapsed { Rectangle().fill(.regularMaterial) } }
    }

    private func chromeIcon(_ symbol: String) -> some View {
        Image(systemName: symbol).font(.body.weight(.semibold))
            .foregroundStyle(collapsed ? Stitch.ink : Stitch.midnight)
            .frame(width: Stitch.Size.touch, height: Stitch.Size.touch)
            .background(collapsed ? Color.clear : Color.white.opacity(0.91), in: Circle())
            .overlay(Circle().strokeBorder(.white.opacity(collapsed ? 0 : 0.38), lineWidth: 0.8))
            .contentShape(Circle())
    }

    // MARK: Kopf der Reise

    private var tripMenu: some View {
        Menu {
            Section {
                Button("Unterwegs", systemImage: "location.north.circle") { sheet = .adventure }.accessibilityIdentifier("open-adventure")
                Button("Ideen erkennen", systemImage: "text.viewfinder") { sheet = .magicImport }.accessibilityIdentifier("open-magic-import")
                Button("Travel Match", systemImage: "heart.circle") { sheet = .travelMatch }.accessibilityIdentifier("open-matches")
                Button("Reisefilm", systemImage: "film") { sheet = .tripFilm }.accessibilityIdentifier("open-film")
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
        } label: { chromeIcon("ellipsis") }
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
                Image(systemName: "photo.stack").font(.title2).foregroundStyle(Stitch.action)
                    .frame(width: 44, height: 44).background(Stitch.selection, in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text("Album ansehen").font(Stitch.Face.headline).foregroundStyle(Stitch.ink)
                    Text(summary).font(Stitch.Face.footnote).foregroundStyle(Stitch.inkSoft)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Stitch.inkSoft)
            }
            .frame(maxWidth: .infinity, minHeight: Stitch.Size.touch, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(JournalPress())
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

    @ViewBuilder private var phaseBadge: some View {
        if today != nil {
            Text(tripStatus).accessibilityIdentifier("trip-day-of")
        } else {
            Text(tripStatus)
        }
    }

    private var crewRow: some View {
        Button { sheet = .sharing } label: {
            HStack(spacing: -7) {
                ForEach(Array(travelers.prefix(3).enumerated()), id: \.element) { index, name in
                    let initials = name.split(separator: " ").prefix(2).compactMap(\.first)
                    Text(String(initials).uppercased())
                        .font(Stitch.Face.caption.weight(.semibold))
                        .foregroundStyle(Stitch.Stamp.ink)
                        .frame(width: 34, height: 34)
                        .background([Stitch.sun, Stitch.Stamp.sky, Stitch.Stamp.rose][index], in: Circle())
                        .overlay(Circle().strokeBorder(.white, lineWidth: 1.5))
                }
                Image(systemName: "plus").font(.subheadline.weight(.semibold))
                    .frame(width: 34, height: 34).background(.white, in: Circle())
                    .foregroundStyle(Stitch.scrim)
            }
            .frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
        }
        .buttonStyle(JournalPress())
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel("Personen: \(travelers.map { $0 == store.me ? "\($0), du" : $0 }.joined(separator: ", "))")
        .accessibilityHint("Mitreisende ansehen und einladen")
        .accessibilityIdentifier("native-group-sharing")
    }

    // MARK: Reiseplan

    /// Ohne Zeitraum gibt es weder Reiseplan noch „Heute“; eine Karte fragt danach statt zwei leerer.
    private var whenCard: some View {
        VStack(alignment: .leading, spacing: Stitch.Space.m) {
            Text("Wann fahrt ihr?").font(Stitch.Face.title(26)).foregroundStyle(Stitch.ink)
                .accessibilityAddTraits(.isHeader)
            Text("Mit einem Zeitraum könnt ihr eure Ideen auf die Reisetage verteilen.")
                .font(Stitch.Face.body).lineSpacing(3).foregroundStyle(Stitch.inkSoft)
            Button("Zeitraum festlegen", systemImage: "calendar") { sheet = .editTrip(focusDates: true) }
                .buttonStyle(StitchButton(primary: true))
                .accessibilityIdentifier("native-set-dates")
            Button("Idee einwerfen", systemImage: "plus") { sheet = .add(Place(title: "", author: store.me)) }
                .buttonStyle(StitchButton())
        }
    }

    // MARK: Heute

    private func adjacentDay(_ dx: CGFloat) -> TripDay? {
        guard let day, let index = calendar.days.firstIndex(of: day) else { return nil }
        let next = index + (dx < 0 ? 1 : -1)
        return calendar.days.indices.contains(next) ? calendar.days[next] : nil
    }

    private var dayPage: some View {
        let travel = adjacentDay(dayDrag) == nil ? dayDrag * 0.12 : dayDrag * 0.54
        return ZStack(alignment: .topLeading) {
            todaySection
                .frame(maxWidth: .infinity, alignment: .leading)
                .id(day)
                .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.975, anchor: .topLeading)))
        }
        .offset(x: reduceMotion ? 0 : min(90, max(-90, travel)))
        .contentShape(Rectangle())
        .simultaneousGesture(DragGesture(minimumDistance: 14)
            .updating($dayDrag) { value, state, _ in
                if abs(value.translation.width) > abs(value.translation.height) * 1.5 {
                    state = value.translation.width
                }
            }
            .onEnded { value in
                let dx = value.translation.width
                guard abs(dx) > abs(value.translation.height) * 1.5, abs(dx) > 24,
                      abs(dx) > 62 || abs(value.predictedEndTranslation.width) > 110,
                      let next = adjacentDay(dx) else { return }
                chosenDay = next
            }, isEnabled: calendar.days.count > 1)
    }

    private var todaySection: some View {
        VStack(alignment: .leading, spacing: Stitch.Space.s) {
            if stops.isEmpty {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(heading).font(Stitch.Face.section).foregroundStyle(Stitch.ink)
                            .accessibilityAddTraits(.isHeader)
                        Text("Noch nichts geplant").font(Stitch.Face.subheadline).foregroundStyle(Stitch.inkSoft)
                    }
                    Spacer(minLength: 0)
                    Button { sheet = .add(Place(title: "", author: store.me)) } label: {
                        Image(systemName: "lightbulb").font(.body.weight(.semibold))
                            .frame(width: 44, height: 44)
                            .background(Stitch.sun.opacity(0.35), in: Circle())
                            .contentShape(Circle())
                    }
                    .buttonStyle(JournalPress())
                    .foregroundStyle(Stitch.ink)
                    .accessibilityLabel("Idee einwerfen")
                }
                if let day { dayDocuments(day) }
            } else {
                SectionTitle(title: heading) {
                    Text(stops.count == 1 ? "1 Ort" : "\(stops.count) Orte").font(Stitch.Face.footnote).foregroundStyle(Stitch.inkSoft)
                        .monospacedDigit()
                }
                if let day { dayDocuments(day) }
                // Alle Orte des Tages direkt, wie im Tagesplan; der nächste offene ist hervorgehoben.
                let next = stops.first { !$0.place.visited }
                ForEach(Array(stops.enumerated()), id: \.element.id) { index, stop in
                    // Gehzeit nur zwischen zwei Orten: der Mittelpunkt der Reise ist kein echter Startpunkt.
                    let previous = index == 0 ? nil : stops[index - 1].place.coordinate
                    let minutes = previous.flatMap { origin in
                        stop.place.coordinate.map { DayPlanGenerator.walkingMinutes(DayPlanGenerator.distance(origin, $0)) }
                    }
                    NativeTimelineRow(number: index + 1, stop: stop, root: store.root, walkingMinutes: minutes,
                                      isNext: stop.id == next?.id,
                                      onOpen: { sheet = .detail(stop.place.id) },
                                      onVisited: { var copy = stop.place; copy.visited = true; _ = store.upsert(copy) },
                                      onRoute: { openWalkingRoute(to: stop.place) })
                }
                if let next, !next.place.note.isEmpty {
                    NoteSlip(text: next.place.note).padding(.leading, Stitch.Space.l)
                }
                Button { sheet = .dayPlan(day) } label: {
                    Label("Reihenfolge ändern", systemImage: "arrow.up.arrow.down")
                }
                .buttonStyle(StitchButton())
                .accessibilityIdentifier("native-open-dayplan-list")
            }
        }
    }

    /// Die Unterlage, die an diesem Tag zählt: Flug am Flugtag, Hotel am Anreisetag.
    @ViewBuilder private func dayDocuments(_ day: TripDay) -> some View {
        let legs = flights.filter { Self.flightDay($0.date) == day }
        ForEach(legs) { FlightTicket(leg: $0, legs: flights) { sheet = .documents } }
        let hotel = store.data.trip.hotel.trimmingCharacters(in: .whitespacesAndNewlines)
        if day == store.data.trip.startDate, !hotel.isEmpty {
            Button { sheet = .documents } label: {
                let details = store.data.trip.hotelDetails
                TicketRow(symbol: "bed.double", title: details?.name ?? hotel,
                          detail: details?.checkIn.map { "Heute einchecken ab \($0)" } ?? "Heute einchecken",
                          stub: store.data.trip.bookingNumber, mat: Stitch.Stamp.lilac)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("today-hotel")
        }
    }

    /// Flugdaten sind Text („04.10.2026“); nur eindeutig lesbare Daten zählen, sonst erscheint das Ticket nicht in „Heute“.
    static func flightDay(_ text: String) -> TripDay? {
        let parts = text.trimmingCharacters(in: .whitespaces).split(separator: ".")
        guard parts.count == 3, let day = Int(parts[0]), let month = Int(parts[1]), let year = Int(parts[2]),
              parts[2].count == 4 else { return nil }
        return TripDay(year: year, month: month, day: day)
    }

    private var heading: String {
        guard let day else { return "Dein Plan" }
        return day == today ? "Heute · \(calendar.dayTitle(day))" : calendar.dayTitle(day)
    }

    // MARK: Unterlagen

    @ViewBuilder private var documentsSection: some View {
        let hotel = store.data.trip.hotel.trimmingCharacters(in: .whitespacesAndNewlines)
        if !flights.isEmpty || !hotel.isEmpty {
            VStack(alignment: .leading, spacing: Stitch.Space.s) {
                SectionTitle(title: "Unterlagen") {
                    Button("Alle") { sheet = .documents }.buttonStyle(TextActionButton())
                        .accessibilityLabel("Alle Reiseunterlagen")
                }
                ForEach(flights) { FlightTicket(leg: $0, legs: flights) { sheet = .documents } }
                if !hotel.isEmpty {
                    Button { sheet = .documents } label: {
                        let details = store.data.trip.hotelDetails
                        TicketRow(symbol: "bed.double", title: details?.name ?? hotel,
                                  detail: [details?.checkIn.map { "Check-in ab \($0)" }, details?.checkOut.map { "Check-out bis \($0)" }]
                                    .compactMap { $0 }.joined(separator: " · ").nilIfEmpty ?? "Unterkunft",
                                  stub: store.data.trip.bookingNumber, mat: Stitch.Stamp.lilac)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: Weitere Bereiche (früher „Gruppe“)

    private var adventureLink: some View {
        let next = today.flatMap { store.stops(for:$0).first { !$0.place.visited && !AdventurePlanner.isLodging($0.place) } }
        return Button { sheet = .adventure } label: {
            HStack(spacing: Stitch.Space.m) {
                Image(systemName: "location.north.fill").font(.title3)
                    .frame(width: 44, height: 44).background(.white.opacity(0.18), in: Circle())
                VStack(alignment: .leading, spacing: 3) {
                    Text("Unterwegs").font(.headline)
                    Text(next.map { $0.slot + " · " + $0.place.title } ?? "Treffpunkt, Tickets und Tipps in der Nähe")
                        .font(.subheadline).lineLimit(2)
                }
                Spacer(minLength: 4)
                Image(systemName:"arrow.up.right").font(.headline)
            }
            .padding(Stitch.Space.m)
            .foregroundStyle(.white)
            .background(Stitch.midnight, in: RoundedRectangle(cornerRadius: 24))
        }.buttonStyle(JournalPress()).accessibilityIdentifier("today-adventure")
    }

    private var moreCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            JournalEyebrow("Reiseordner").foregroundStyle(Stitch.inkSoft)
                .padding(.bottom, Stitch.Space.s)
            folderRow("Unterlagen", symbol: "doc.text", id: "native-group-documents") { sheet = .documents }
            rule
            folderRow("Ausgaben", symbol: "eurosign.circle", id: "native-group-expenses") { sheet = .expenses }
            rule
            folderRow("Fotos", symbol: "photo.stack", id: "native-group-memories") { sheet = .memories }
            rule
            folderRow("Reisefilm", symbol: "film", id: "native-trip-film") { sheet = .tripFilm }
            rule
            folderRow("Reise-Assistent", symbol: "sparkles", id: "assistant-launch") { onAssistant(nil) }
        }
    }

    private func folderRow(_ title: String, symbol: String, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: Stitch.Space.m) {
                Image(systemName: symbol).frame(width: 24).foregroundStyle(Stitch.action)
                Text(title).font(Stitch.Face.body.weight(.medium)).foregroundStyle(Stitch.ink)
                Spacer()
                Image(systemName: "chevron.right").font(.footnote.weight(.medium)).foregroundStyle(Stitch.inkSoft)
            }
            .frame(minHeight: 60).contentShape(Rectangle())
        }
        .buttonStyle(JournalPress()).accessibilityIdentifier(id)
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

struct NativeDayTiles: View {
    @Environment(AlbumStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Binding var selection: TripDay?
    private var calendar: TripCalendar { store.tripCalendar }
    @Namespace private var dayIndicator
    private let tileGap: CGFloat = 4

    @Environment(\.dynamicTypeSize) private var typeSize

    private var visibleSlots: Int {
        typeSize.isAccessibilitySize ? 3 : 6
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: tileGap) {
                    ForEach(Array(calendar.days.enumerated()), id: \.element) { index, value in
                        tile(value, index: index)
                            .id(value)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollIndicators(.hidden)
            .scrollTargetBehavior(.viewAligned)
            .onAppear {
                scroll(to: selection ?? calendar.todayInTrip ?? calendar.days.first, using: proxy, animated: false)
            }
            .onChange(of: selection) { _, value in
                scroll(to: value, using: proxy, animated: true)
            }
        }
        .frame(minHeight: 64)
        .animation(reduceMotion ? nil : Stitch.Motion.press, value: selection)
        .sensoryFeedback(.selection, trigger: selection)
        .accessibilityLabel("Reisetage")
    }

    private func scroll(to day: TripDay?, using proxy: ScrollViewProxy, animated: Bool) {
        guard let day else { return }
        let animation: Animation? = reduceMotion || !animated ? nil : Stitch.Motion.press
        withAnimation(animation) { proxy.scrollTo(day, anchor: .center) }
    }

    private func tile(_ value: TripDay, index: Int) -> some View {
        let count = store.plan(for: value).count
        let selected = selection == value
        let showMonth = value.dayOfMonth == 1 && index != 0
        let chosen = Stitch.midnight
        let foreground = selected ? chosen : Stitch.ink
        let secondary = selected ? chosen : Stitch.inkSoft

        return Button { selection = value } label: {
            VStack(spacing: 0) {
                Text(showMonth ? monthLabel(value) : calendar.weekday(value).replacingOccurrences(of: ".", with: "").uppercased())
                    .font(Stitch.Face.caption)
                    .foregroundStyle(secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Text("\(value.dayOfMonth)")
                    .font(Stitch.Face.display(23))
                    .foregroundStyle(foreground)
                    .monospacedDigit()
                Circle()
                    .fill(selected ? chosen : Stitch.signal)
                    .frame(width: 4, height: 4)
                    .padding(.top, 3)
                    .opacity(count > 0 ? 1 : 0)
            }
            .frame(maxWidth: .infinity, minHeight: 64)
            .padding(.horizontal, Stitch.Space.xxs)
            .contentShape(Rectangle())
            .background {
                if selected {
                    RoundedRectangle(cornerRadius: 15, style: .continuous)
                        .fill(Stitch.sun)
                        .matchedGeometryEffect(id: "selected-day", in: dayIndicator)
                }
            }
        }
        .buttonStyle(JournalPress())
        .frame(minHeight: Stitch.Size.touch)
        .containerRelativeFrame(.horizontal, count: visibleSlots, span: 1, spacing: tileGap)
        .accessibilityLabel(calendar.dayTitle(value))
        .accessibilityValue(count == 0 ? "Noch offen" : (count == 1 ? "1 Ort" : "\(count) Orte"))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func monthLabel(_ value: TripDay) -> String {
        calendar.shortDate(value)
            .split(separator: " ")
            .dropFirst()
            .joined(separator: " ")
            .uppercased()
    }
}

// MARK: Tagesplan

struct NativeDayPlanView: View {
    @Environment(AlbumStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var chosenDay:TripDay?
    @State private var detailID:PlanDetailID?
    @State private var proposing = false
    @State private var discovering = false
    @State private var adding = false
    @State private var showMap = false

    init(initialDay: TripDay? = nil) {
        _chosenDay = State(initialValue:initialDay)
    }

    private var calendar:TripCalendar { store.tripCalendar }

    private func itinerary() -> [GuideDay] {
        let dates = calendar.days
        let planned = Dictionary(grouping:store.franked,by:\.plannedDate)
        let windows = DayPlanGenerator.windows(flights:store.data.trip.flights ?? [],calendar:calendar)
        let origin = store.hotelCoordinate
        return dates.map { day in
            guard let window = windows[day], let bucket = planned[day] else { return GuideDay(date:day,stops:[]) }
            let ordered = bucket.sorted { ($0.dayOrder ?? .max,$0.title) < ($1.dayOrder ?? .max,$1.title) }
            return GuideDay(date:day,stops:DayPlanGenerator.timeline(ordered,day:day,window:window,start:origin,calendar:calendar))
        }
    }

    var body: some View {
        let days = itinerary()
        let current = days.first { $0.date == (chosenDay ?? calendar.todayInTrip) } ?? days.first
        let pictures = current?.stops.map(\.place) ?? []
        let hasRoute = days.contains { !$0.located.isEmpty }
        let selected = Binding<TripDay?>(get:{ current?.date },set:{chosenDay = $0})
        return NavigationStack {
            ScrollViewReader { reader in
                ScrollView {
                    LazyVStack(alignment:.leading,spacing:0,pinnedViews:.sectionHeaders) {
                        GuideHero(title:store.tripName,caption:calendar.rangeLabel(wideMonth:true) ?? "Reisedaten noch offen",
                                  places:pictures,map:hasRoute ? { showMap = true } : nil)
                        if let current {
                            Section {
                                dailyPlan(current).id(current.date)
                            } header: {
                                GuideDates(days:days,calendar:calendar,includeAll:false,selection:selected)
                                    .background(GuideStyle.canvas).id("days")
                            }
                        } else {
                            GuideBlank(symbol:"calendar",title:"Wann geht’s los?",
                                       detail:"Trage unter „Reise bearbeiten“ einen Zeitraum ein. Dann kannst du die einzelnen Tage planen.")
                                .padding(20)
                        }
                    }.frame(maxWidth:620).padding(.bottom,20)
                }
                .scrollIndicators(.hidden)
                .onChange(of:chosenDay) { _,_ in
                    withAnimation(reduced ? nil : Stitch.Motion.press) { reader.scrollTo("days",anchor:.top) }
                }
            }
            .background(GuideBackdrop())
            .safeAreaInset(edge:.bottom,spacing:0) {
                if !days.isEmpty {
                    let ready = store.franked.contains { $0.category != "Unterkunft" && $0.coordinate != nil }
                    GuideAction(title:ready ? "Route vorschlagen" : "Orte entdecken",icon:ready ? "wand.and.stars" : "safari") {
                        if ready { proposing = true } else { discovering = true }
                    }
                        .accessibilityIdentifier(ready ? "native-dayplan-propose" : "guide-discover")
                        .frame(maxWidth:620).padding(.horizontal,20).padding(.vertical,10)
                        .frame(maxWidth:.infinity).background(.regularMaterial)
                }
            }
            .navigationTitle("Tagesplan").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.cancellationAction) { Button("Schließen",systemImage:"xmark") { dismiss() } }
                ToolbarItem(placement:.primaryAction) { Button("Neue Idee",systemImage:"plus") { adding = true } }
            }
            .accessibilityHidden(proposing || showMap || discovering || adding || detailID != nil)
            .sheet(isPresented:$discovering) { NativeDiscoveryView() }
            .sheet(isPresented:$showMap) { GuideMapView(days:days,calendar:calendar,initial:current?.date) }
            .sheet(isPresented:$proposing) {
                DayPlanPreview { date in if let date { chosenDay = date } }
            }
            .sheet(isPresented:$adding) { PlaceEditor(place:Place(title:"",author:store.me)) }
            .sheet(item:$detailID) { PlaceDetail(placeID:$0.id) }
        }.tint(GuideStyle.accent)
    }

    private func dailyPlan(_ current:GuideDay) -> some View {
        VStack(alignment:.leading,spacing:14) {
            GuideHeading(section:current,calendar:calendar)
            if current.stops.isEmpty {
                GuideBlank(symbol:"sun.horizon.fill",title:"Noch nichts geplant",
                           detail:store.places.isEmpty ? "Entdeckt Orte für eure Reise oder legt mit dem Plus oben einen Ort an." : "Plant eine Idee mit dem Plus ein. Für einen Routenvorschlag braucht ihr einen eingeplanten Ort mit Kartenposition.")
                suggestions(current.date)
            } else {
                GuideRoute(section:current,open:{ detailID = PlanDetailID(id:$0.id) },visit:{ place in
                    var copy = place
                    copy.visited = true
                    withAnimation(reduced ? Stitch.Motion.reducedFade : Stitch.Motion.press) { _ = store.upsert(copy) }
                })
                Text("Geh- und Besuchszeiten sind geschätzt.").font(.footnote).foregroundStyle(GuideStyle.muted)
            }
        }
        .padding(.horizontal,20).padding(.top,12)
        .transition(.opacity)
    }

    @ViewBuilder private func suggestions(_ day:TripDay) -> some View {
        let free = store.franked.filter { $0.plannedDate == nil && $0.day == nil && $0.category != "Unterkunft" && !$0.visited }
        let candidates = free.isEmpty ? store.places.filter { !$0.franked && !$0.deferred && !$0.visited && $0.category != "Unterkunft" } : free
        if !candidates.isEmpty {
            Text(free.isEmpty ? "Aus euren Ideen" : "Noch ohne Tag")
                .font(.system(.title3,design:.rounded,weight:.bold)).foregroundStyle(GuideStyle.ink).padding(.top,6)
            ForEach(candidates.prefix(4)) { place in
                HStack(spacing:10) {
                    Button { detailID = PlanDetailID(id:place.id) } label: {
                        HStack(spacing:12) {
                            GuidePhoto(place:place,root:store.root,side:54)
                            VStack(alignment:.leading,spacing:3) {
                                Text(place.title).font(.system(.headline,design:.rounded,weight:.bold)).foregroundStyle(GuideStyle.ink)
                                Text(place.category).font(.footnote).foregroundStyle(GuideStyle.muted)
                            }.frame(maxWidth:.infinity,alignment:.leading)
                        }.contentShape(Rectangle())
                    }.buttonStyle(JournalPress())
                    Button { store.assign(place,toDate:day) } label: {
                        Image(systemName:"plus").font(.headline).frame(width:44,height:44)
                            .background(GuideStyle.tint,in:Circle())
                    }.accessibilityLabel("\(place.title) für \(calendar.dayTitle(day)) einplanen")
                        .accessibilityIdentifier("guide-add-\(place.id)")
                }
            }
        }
    }

    private struct PlanDetailID:Identifiable { let id:String }
}


struct NativeNextStopCard: View {
    let stop: PlanStop
    let root: URL
    let onOpen: () -> Void
    let onVisited: () -> Void
    let onRoute: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: Stitch.Space.s) {
            Button(action: onOpen) {
                HStack(spacing: Stitch.Space.m) {
                    StampFrame(mat: stop.place.mat, inset: 4, matWidth: 2, elevation: .flat) {
                        AlbumPhoto(asset: stop.place.displayImage, root: root, thumbnailWidth: 180)
                            .frame(width: 56, height: 64)
                    }
                    VStack(alignment: .leading, spacing: Stitch.Space.xxs) {
                        Text("Als Nächstes").font(Stitch.Face.caption).foregroundStyle(Stitch.action)
                        Text(stop.place.title).font(Stitch.Face.headline).foregroundStyle(Stitch.ink).lineLimit(2)
                        Text(stop.slot.capitalized + (stop.note.map { " · \($0)" } ?? ""))
                            .font(Stitch.Face.footnote).foregroundStyle(Stitch.inkSoft).lineLimit(2)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Stitch.inkSoft)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            HStack(spacing: Stitch.Space.s) {
                if stop.place.coordinate != nil {
                    Button("Route starten", systemImage: "location.fill", action: onRoute).buttonStyle(StitchButton(primary: true))
                        .accessibilityLabel("Route")
                        .accessibilityIdentifier("native-next-route")
                }
                if stop.place.franked && !stop.place.visited {
                    Button("Besucht", systemImage: "checkmark", action: onVisited).buttonStyle(StitchButton())
                        .accessibilityIdentifier("native-next-visited")
                }
            }
        }
        .stitchCard()
        .accessibilityLabel("Nächster Halt: \(stop.place.title)")
    }
}

/// Ein Ort im Tagesplan (Figma 02): Foto, Name, „Zeit · Art“, Pfeil. Der nächste Ort liegt auf Himmelblau.
struct NativeTimelineRow: View {
    let number: Int
    let stop: PlanStop
    let root: URL
    let walkingMinutes: Int?
    var isNext = false
    let onOpen: () -> Void
    let onVisited: () -> Void
    let onRoute: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: Stitch.Space.xs) {
            Button(action: onOpen) {
                HStack(spacing: Stitch.Space.s) {
                    AlbumPhoto(asset: stop.place.displayImage, root: root, thumbnailWidth: 160)
                        .frame(width: 66, height: 66)
                        .background(stop.place.mat)
                        .clipShape(RoundedRectangle(cornerRadius: Stitch.Radius.small, style: .continuous))
                    VStack(alignment: .leading, spacing: 3) {
                        Text(stop.place.title).font(Stitch.Face.headline).foregroundStyle(Stitch.ink).lineLimit(2)
                        Text([stop.slot.capitalized, stop.place.category].filter { !$0.isEmpty }.joined(separator: " · "))
                            .font(Stitch.Face.footnote).foregroundStyle(Stitch.inkSoft).monospacedDigit()
                        if let walkingMinutes {
                            Text("ca. \(walkingMinutes) Min. zu Fuß · Schätzung").font(Stitch.Face.caption).foregroundStyle(Stitch.inkSoft)
                        }
                        if let note = stop.note { Text(note).font(Stitch.Face.caption).foregroundStyle(Stitch.action) }
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Stitch.ink)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if stop.place.coordinate != nil || (stop.place.franked && !stop.place.visited) {
                HStack(spacing: Stitch.Space.l) {
                    if stop.place.coordinate != nil {
                        Button("Route", systemImage: "figure.walk", action: onRoute).buttonStyle(TextActionButton())
                            .accessibilityIdentifier("native-stop-route")
                    }
                    if stop.place.franked && !stop.place.visited {
                        Button("Besucht", systemImage: "checkmark", action: onVisited).buttonStyle(TextActionButton())
                            .accessibilityIdentifier("native-stop-visited")
                    }
                }
                .padding(.leading, 66 + Stitch.Space.s)
            }
        }
        .padding(Stitch.Space.s)
        .background(isNext ? Stitch.selection : Stitch.card, in: RoundedRectangle(cornerRadius: Stitch.Radius.card, style: .continuous))
        .stitchElevation(isNext ? .flat : .pinned)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(number). \(stop.place.title), \(stop.slot)")
    }
}

// MARK: Ideen

enum IdeasMode: Int { case stack, list, collection }

/// Lokale Plakatfarben des Ideen-Stapels: Mitternachtstinte, Elfenbein, Zinnober und sparsam helles Buttergelb.
private enum IdeaDeck {
    static let midnight = Color(red: 0.035, green: 0.055, blue: 0.125)
    static let ivory = Color(red: 0.980, green: 0.957, blue: 0.902)
    static let vermilion = Color(red: 0.925, green: 0.263, blue: 0.157)
    static let radius: CGFloat = 14

    /// Eine gemeinsame Höhe für Karte und Folgekarten, damit der Stapel auf dem iPhone ohne Scrollen passt.
    static func height(_ container: CGFloat) -> CGFloat { min(560, max(340, container * 0.54)) }
}

struct NativeIdeasView<Header: View>: View {
    let namespace: Namespace.ID
    /// Der Tab-Kopf kommt aus der übergeordneten Album-Hülle und bleibt der einzige große Seitenkopf.
    @ViewBuilder var header: Header
    @Environment(AlbumStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Binding var sheet: NativeSheet?
    @Binding var mode: IdeasMode
    @State private var category = "Alle"
    @State private var skipped = Set<String>()
    /// Letzte Entscheidung im Stapel: der Ort vor der Änderung, oder nur „Offen“ für diese Runde.
    @State private var lastDecision: (previous: Place, wasOpen: Bool)?
    @State private var dragX: CGFloat = 0
    @State private var swipeArmed = false
    /// Größte Stapelhöhe dieser Runde: Grundlage für den Filmzähler „03 / 12“.
    @State private var deckHigh = 0
    /// Wischen und Tippen liegen auf derselben Karte; nach einem Wischen öffnet der Tipp nicht die Details.
    @State private var swipedRecently = false
    private let swipeThreshold: CGFloat = 110
    @State private var discoveryPresented = false
    @Environment(NewIdeaTracker.self) private var newIdeas: NewIdeaTracker?
    private let categories = ["Alle", "Essen & Trinken", "Sehenswert", "Aussicht", "Shopping", "Idee"]
    /// Filter für Ideen, die jemand mit Nein oder Ausblenden aussortiert hat.
    private let sortedOut = "Aussortiert"

    private var ideas: [Place] {
        // Ungelöste alte Tageszahlen bleiben hier sichtbar, bis jemand ein Datum wählt.
        let approvedButUnplanned = store.places.filter {
            $0.plannedDate == nil && $0.approvals.contains(store.me)
                && !$0.deferred && !$0.passedBy.contains(store.me)
        }
        let visibleIDs = Set((store.inbox + store.franked.filter { $0.plannedDate == nil } + approvedButUnplanned).map(\.id))
        return store.places
            .filter { visibleIDs.contains($0.id) }
            .filter { category == "Alle" || $0.category == category }
    }

    /// Anzeige: in dieser Sitzung neu gespeicherte Ideen zuerst, danach die Reihenfolge des Stores.
    private var listIdeas: [Place] {
        let fresh = newIdeas?.order ?? []
        guard !fresh.isEmpty else { return ideas }
        let head = fresh.compactMap { id in ideas.first { $0.id == id } }
        return head + ideas.filter { !fresh.contains($0.id) }
    }

    /// Noch nicht entschieden und in dieser Runde nicht auf „Offen“ gelegt.
    private var stack: [Place] { store.inbox.filter { !skipped.contains($0.id) } }

    private var subtitle: String {
        if mode != .collection && hasNoIdeas { return "Noch keine Ideen" }
        switch mode {
        case .stack:
            let together = store.isShared ? " · gemeinsam entscheiden" : " · entscheiden"
            return (stack.count == 1 ? "Noch 1 Idee" : "Noch \(stack.count) Ideen") + together
        case .list:
            return "\(ideas.count == 1 ? "1 Idee" : "\(ideas.count) Ideen") · \(category == "Alle" ? "alle Kategorien" : category)"
        case .collection:
            let count = store.collectionPosts.count
            return count == 1 ? "1 Link oder Nachricht der Gruppe" : "\(count) Links und Nachrichten der Gruppe"
        }
    }

    /// Noch gar keine Ideen: Stapel und Liste zeigen den Leerzustand; die Sammlung bleibt erreichbar.
    private var hasNoIdeas: Bool { ideas.isEmpty && store.inbox.isEmpty && category == "Alle" }

    init(namespace: Namespace.ID, sheet: Binding<NativeSheet?>, mode: Binding<IdeasMode>, @ViewBuilder header: () -> Header) {
        self.namespace = namespace
        _sheet = sheet
        _mode = mode
        self.header = header()
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0, pinnedViews: [.sectionHeaders]) {
                header
                Section {
                    VStack(alignment: .leading, spacing: Stitch.Space.s) {
                        Text(subtitle)
                            .font(Stitch.Face.footnote)
                            .foregroundStyle(Stitch.inkSoft)
                            .monospacedDigit()
                            .accessibilityAddTraits(.isHeader)
                        switch mode {
                        case .collection:
                            CollectionFeed { sheet = .collectionComposer }
                        case _ where hasNoIdeas:
                            emptyState
                        case .stack:
                            stackContent
                        case .list:
                            listContent
                        }
                    }
                    .padding(.horizontal, Stitch.Space.page)
                    // Freiraum für den überlagerten Reise-Dock; die letzte Zeile bleibt vollständig erreichbar.
                    .padding(.bottom, 136)
                } header: {
                    VStack(alignment: .leading, spacing: Stitch.Space.s) {
                        ViewThatFits(in: .horizontal) {
                            ideaActions
                            ideaActions.labelStyle(.iconOnly)
                        }
                        SegmentPair(
                            titles: ["Stapel", "Liste", "Sammlung"],
                            identifiers: ["native-ideas-stack", "native-ideas-list", "native-ideas-collection"],
                            selection: Binding(get: { mode.rawValue }, set: { mode = IdeasMode(rawValue: $0) ?? .stack })
                        )
                    }
                    .padding(.horizontal, Stitch.Space.page)
                    .padding(.top, Stitch.Space.xs)
                    .padding(.bottom, Stitch.Space.m)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Stitch.paper)
                }
            }
        }
        .scrollIndicators(.hidden)
        .refreshable {
            if mode == .collection {
                await store.refreshCollectionMetadataIfNeeded(limit: 12, force: true)
            }
        }
        .background(Stitch.paper.ignoresSafeArea())
        .sheet(isPresented: $discoveryPresented) { NativeDiscoveryView() }
    }

    // MARK: Leerzustand

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: Stitch.Space.m) {
            EmptyStateCard(
                symbol: "sparkles",
                title: "Wo wollt ihr hin?",
                message: "Füge einen Ort oder einen Link hinzu. Dann könnt ihr gemeinsam abstimmen."
            )
            Button("Erste Idee einwerfen") {
                sheet = .add(Place(title: "", author: store.me))
            }
            .buttonStyle(StitchButton(primary: true))
        }
    }

    // MARK: Stapel

    @ViewBuilder private var stackContent: some View {
        if let top = stack.first {
            let next = stack.dropFirst().first
            let third = stack.dropFirst(2).first
            let revealProgress = reduceMotion ? CGFloat.zero : min(abs(dragX) / swipeThreshold, 1)
            let total = max(deckHigh, stack.count)

            VStack(alignment: .leading, spacing: Stitch.Space.s) {
                ZStack(alignment: .top) {
                    if third != nil {
                        RoundedRectangle(cornerRadius: IdeaDeck.radius, style: .continuous)
                            .fill(IdeaDeck.midnight.opacity(0.55))
                            .containerRelativeFrame(.vertical) { height, _ in IdeaDeck.height(height) }
                            .scaleEffect(0.88 + 0.06 * revealProgress, anchor: .bottom)
                            .offset(y: 20 - 9 * revealProgress)
                            .accessibilityHidden(true)
                            .allowsHitTesting(false)
                    }
                    if let next {
                        nextDeckPreview(next, progress: revealProgress)
                            .id(next.id)
                            .scaleEffect(0.94 + (0.06 * revealProgress), anchor: .bottom)
                            .rotationEffect(.degrees(reduceMotion ? 0 : 1.6 * Double(1 - revealProgress)), anchor: .bottom)
                            .offset(y: 11 - (11 * revealProgress))
                            .accessibilityHidden(true)
                            .allowsHitTesting(false)
                    }

                    NativeIdeaStackCard(
                        place: top, root: store.root, store: store, sheet: $sheet,
                        position: total - stack.count + 1, total: total,
                        dragX: dragX, threshold: swipeThreshold,
                        onNo: { decide(top, approve: false) },
                        onOpenLater: {
                            lastDecision = (top, true)
                            withAnimation(reduceMotion ? nil : Stitch.Motion.panel) { _ = skipped.insert(top.id) }
                        },
                        onYes: { decide(top, approve: true) }
                    ) {
                        if swipedRecently {
                            swipedRecently = false
                        } else {
                            sheet = .stackDetail(top.id)
                        }
                    }
                    .albumSource("idea-" + top.id, in: namespace, enabled: !reduceMotion)
                    .id(top.id)
                    .offset(x: dragX)
                    .rotationEffect(.degrees(Double(dragX) / 24), anchor: .bottom)
                    .simultaneousGesture(swipe(top), isEnabled: !reduceMotion)
                    .sensoryFeedback(.selection, trigger: swipeArmed)
                    .transition(
                        reduceMotion
                            ? .opacity
                            : .asymmetric(insertion: .scale(scale: 0.96).combined(with: .opacity), removal: .opacity)
                    )
                }
                // Die sichtbare Kante der Folgekarten gehört zum Stapel; sie nimmt der obersten Karte keine Trefferfläche.
                .padding(.bottom, Stitch.Space.m)
                // Fast randlos: der Stapel nutzt die Seitenränder der Seite bis auf einen schmalen Steg.
                .padding(.horizontal, -Stitch.Space.xs)

                HStack(alignment: .center, spacing: Stitch.Space.s) {
                    Image(systemName: reduceMotion ? "hand.tap" : "arrow.left.and.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Stitch.action)
                        .accessibilityHidden(true)
                    Text(reduceMotion ? "Tippe auf das Foto, um den Ort anzusehen." : "Wische nach rechts für Ja, nach links für Nein.")
                        .font(Stitch.Face.footnote)
                        .foregroundStyle(Stitch.inkSoft)
                    Spacer(minLength: Stitch.Space.xs)
                    undoButton
                }
            }
            .onAppear { deckHigh = max(deckHigh, stack.count) }
            .onChange(of: stack.count) { _, count in deckHigh = count == 0 ? 0 : max(deckHigh, count) }
        } else if skipped.isEmpty {
            EmptyStateCard(symbol: "checkmark.circle", title: "Alles entschieden", message: "Neue Ideen erscheinen hier. In der Liste siehst du alle Orte.")
            undoButton
        } else {
            EmptyStateCard(symbol: "clock", title: "Noch offen", message: "Diese Ideen bleiben offen. Ihr könnt jederzeit neu entscheiden.")
            Button("Weitersehen") {
                withAnimation(reduceMotion ? nil : Stitch.Motion.panel) {
                    skipped.removeAll()
                    lastDecision = nil
                }
            }
            .buttonStyle(StitchButton(primary: true))
            undoButton
        }
    }

    /// Die Folgekarte liegt abgedunkelt hinter der obersten und wird beim Wischen hell; ihr Titel taucht mit auf.
    private func nextDeckPreview(_ place: Place, progress: CGFloat) -> some View {
        IdeaDeck.midnight
            .overlay {
                if let image = place.displayImage {
                    AlbumPhoto(asset: image, root: store.root, thumbnailWidth: 640)
                } else {
                    JournalCover(seed: place.title)
                }
            }
            .overlay(alignment: .bottomLeading) {
                Text(place.title)
                    .font(Stitch.Face.display(34))
                    .foregroundStyle(IdeaDeck.ivory)
                    .lineLimit(2)
                    .minimumScaleFactor(0.6)
                    .padding(Stitch.Space.l)
                    .opacity(progress)
            }
            .overlay(IdeaDeck.midnight.opacity(0.62 * (1 - progress)))
            .containerRelativeFrame(.vertical) { height, _ in IdeaDeck.height(height) }
            .clipShape(RoundedRectangle(cornerRadius: IdeaDeck.radius, style: .continuous))
    }

    private func decide(_ place: Place, approve: Bool) {
        lastDecision = (place, false)
        withAnimation(reduceMotion ? nil : Stitch.Motion.panel) {
            dragX = 0
            _ = store.upsert(store.decided(place, approve: approve))
        }
    }

    @ViewBuilder private var undoButton: some View {
        if let last = lastDecision {
            Button {
                withAnimation(reduceMotion ? nil : Stitch.Motion.panel) {
                    if last.wasOpen {
                        skipped.remove(last.previous.id)
                    } else {
                        _ = store.upsert(last.previous)
                    }
                }
                lastDecision = nil
            } label: {
                Label("Rückgängig", systemImage: "arrow.uturn.backward")
            }
            .buttonStyle(TextActionButton())
            .accessibilityLabel("Letzte Entscheidung rückgängig")
            .accessibilityIdentifier("native-decide-undo")
        }
    }

    /// Waagerechtes Wischen entscheidet; erst deutlich waagerechte Bewegungen zählen, damit Scrollen frei bleibt.
    private func swipe(_ place: Place) -> some Gesture {
        DragGesture(minimumDistance: 13)
            .onChanged { value in
                guard abs(value.translation.width) > abs(value.translation.height) * 1.6 || dragX != 0 else { return }
                dragX = value.translation.width
                swipedRecently = true
                let armed = abs(dragX) >= swipeThreshold
                if armed != swipeArmed { swipeArmed = armed }
            }
            .onEnded { value in
                defer {
                    swipeArmed = false
                    // Der Tipp der Karte kommt kurz nach dem Loslassen; danach wieder normal öffnen.
                    Task { @MainActor in
                        try? await Task.sleep(for: .milliseconds(100))
                        swipedRecently = false
                    }
                }
                let flick = abs(dragX) > 46 && value.velocity.width * dragX > 0 && abs(value.velocity.width) > 650
                if abs(dragX) >= swipeThreshold || flick {
                    decide(place, approve: dragX > 0)
                } else {
                    withAnimation(reduceMotion ? nil : Stitch.Motion.decisionReturn) { dragX = 0 }
                }
            }
    }

    // MARK: Liste

    @ViewBuilder private var listContent: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Stitch.Space.xs) {
                ForEach(categories + [sortedOut], id: \.self) { item in
                    FilterChip(title: item, selected: category == item) { category = item }
                }
            }
            .padding(.vertical, Stitch.Space.xxs)
        }

        if category == sortedOut {
            sortedOutContent
        } else if ideas.isEmpty {
            EmptyStateCard(symbol: "lightbulb", title: "Noch keine Ideen in dieser Kategorie", message: "Wähle eine andere Kategorie oder wirf eine neue Idee ein.")
        } else {
            LazyVStack(spacing: 0) {
                ForEach(listIdeas) { place in
                    NativeIdeaRow(place: place, root: store.root, store: store, sheet: $sheet)
                }
            }
        }
    }

    @ViewBuilder private var sortedOutContent: some View {
        let places = store.deferred.sorted { $0.updatedAt > $1.updatedAt }
        if places.isEmpty {
            EmptyStateCard(symbol: "tray", title: "Nichts aussortiert", message: "Ideen, zu denen ihr Nein sagt, findest du hier wieder.")
        } else {
            LazyVStack(spacing: 0) {
                ForEach(places) { place in
                    HStack(spacing: Stitch.Space.s) {
                        AlbumPhoto(asset: place.displayImage, root: store.root, thumbnailWidth: 240)
                            .frame(width: 76, height: 76)
                            .background(place.mat)
                            .clipShape(RoundedRectangle(cornerRadius: Stitch.Radius.small, style: .continuous))
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: Stitch.Space.xxs) {
                            Text(place.title).font(Stitch.Face.headline).foregroundStyle(Stitch.ink).lineLimit(2)
                            Text(place.category).font(Stitch.Face.footnote).foregroundStyle(Stitch.inkSoft)
                        }
                        Spacer(minLength: 0)
                        Button("Zurückholen") {
                            withAnimation(reduceMotion ? nil : Stitch.Motion.panel) { store.restoreDeferred(place) }
                        }
                        .buttonStyle(TextActionButton())
                        .accessibilityLabel("\(place.title) zurückholen")
                        .accessibilityIdentifier("restore-dismissed-\(place.id)")
                    }
                    .padding(.vertical, Stitch.Space.s)
                    .overlay(alignment: .bottom) { Rectangle().fill(Stitch.line).frame(height: 1).opacity(0.65) }
                }
            }
        }
    }

    private var ideaActions: some View {
        HStack(spacing: 10) {
            Button { discoveryPresented = true } label: {
                Label("Entdecken", systemImage: "safari.fill")
            }
            .accessibilityHint("Orte passend zu eurer Reise vorschlagen")
            .accessibilityIdentifier("native-discover")
            Spacer(minLength: 0)
            Button { sheet = .magicImport } label: {
                Label("Import", systemImage: "text.viewfinder")
            }
            .accessibilityLabel("Ideen aus Link, Text oder Screenshot erkennen")
            .accessibilityIdentifier("ideas-import")
            Spacer(minLength: 0)
            Button { sheet = .travelMatch } label: {
                Label("Matches", systemImage: "heart.circle.fill")
            }
            .accessibilityIdentifier("ideas-matches")
        }
        .font(.system(.subheadline, design: .rounded, weight: .bold))
        .buttonStyle(IdeaActionStyle())
    }

    private struct IdeaActionStyle: ButtonStyle {
        func makeBody(configuration: Configuration) -> some View {
            configuration.label
                .fixedSize(horizontal: true, vertical: false)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
                .opacity(configuration.isPressed ? 0.6 : 1)
        }
    }
}

/// Oberste Karte des Stapels: ein Filmbild nahe am Rand mit Plakattypografie, Bildzähler und eingelassener Entscheidungsleiste.
private struct NativeIdeaStackCard: View {
    let place: Place
    let root: URL
    let store: AlbumStore
    @Binding var sheet: NativeSheet?
    let position: Int
    let total: Int
    let dragX: CGFloat
    let threshold: CGFloat
    let onNo: () -> Void
    let onOpenLater: () -> Void
    let onYes: () -> Void
    let onOpen: () -> Void
    @State private var addingDay = false
    @State private var confirmDelete = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .caption) private var barHeight: CGFloat = 88

    private var byline: String {
        let from = place.author.localizedCaseInsensitiveCompare("Wir") == .orderedSame ? nil : "von \(place.author)"
        return [place.category, from].compactMap { $0 }.joined(separator: " · ")
    }

    private var intent: CGFloat { min(abs(dragX) / threshold, 1) }
    private var yesProgress: CGFloat { dragX > 0 ? intent : 0 }
    private var noProgress: CGFloat { dragX < 0 ? intent : 0 }

    var body: some View {
        ZStack {
            Button(action: onOpen) { poster }
                .buttonStyle(.plain)
                .accessibilityLabel("\(place.title), \(place.category)")
                .accessibilityHint("Öffnet die Ortsdetails")
                .accessibilityIdentifier("native-idea-\(place.id)")

            VStack(spacing: 0) {
                topBar
                Spacer(minLength: 0)
                actionBar
            }
        }
        .frame(maxWidth: .infinity)
        .containerRelativeFrame(.vertical) { height, _ in IdeaDeck.height(height) }
        .clipShape(RoundedRectangle(cornerRadius: IdeaDeck.radius, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: IdeaDeck.radius, style: .continuous))
        .stitchElevation(.pinned)
        .sheet(isPresented: $addingDay) {
            DayChoiceSheet(place: place, store: store) { addingDay = false }
        }
        .modifier(IdeaDeleteConfirmation(place: place, store: store, isPresented: $confirmDelete))
    }

    // MARK: Plakat

    private var poster: some View {
        IdeaDeck.midnight
            .overlay {
                Group {
                    if let image = place.displayImage {
                        AlbumPhoto(asset: image, root: root, thumbnailWidth: 1200)
                    } else {
                        JournalCover(seed: place.title)
                    }
                }
                // Leichte Parallaxe: das Bild wandert beim Wischen ein Stück gegen die Karte.
                .scaleEffect(reduceMotion ? 1 : 1.07)
                .offset(x: reduceMotion ? 0 : -dragX * 0.07)
            }
            .overlay { gradient }
            .overlay { swipeTint }
            .overlay(alignment: .bottomLeading) { typography }
            .overlay(alignment: dragX > 0 ? .topLeading : .topTrailing) { swipeStamp }
            .clipped()
    }

    /// Kalibrierter Verlauf: oben ein Hauch für Zähler und Menü, in der Mitte frei, unten tiefes Mitternachtsblau für Schrift und Leiste.
    private var gradient: some View {
        let large = dynamicTypeSize.isAccessibilitySize
        return LinearGradient(stops: [
            .init(color: IdeaDeck.midnight.opacity(0.55), location: 0),
            .init(color: IdeaDeck.midnight.opacity(0), location: 0.2),
            .init(color: IdeaDeck.midnight.opacity(large ? 0.5 : 0), location: large ? 0.2 : 0.38),
            .init(color: IdeaDeck.midnight.opacity(0.66), location: 0.66),
            .init(color: IdeaDeck.midnight.opacity(0.95), location: 1)
        ], startPoint: .top, endPoint: .bottom)
        .accessibilityHidden(true)
    }

    private var typography: some View {
        VStack(alignment: .leading, spacing: Stitch.Space.xs) {
            HStack(alignment: .firstTextBaseline, spacing: Stitch.Space.xs) {
                Rectangle().fill(IdeaDeck.vermilion).frame(width: 9, height: 9)
                Text(byline.uppercased())
                    .font(Stitch.Face.caption)
                    .tracking(1.4)
                    .foregroundStyle(Stitch.sun)
                    .lineLimit(2)
            }
            Text(place.title)
                .font(Stitch.Face.display(40))
                .foregroundStyle(IdeaDeck.ivory)
                .lineLimit(3)
                .minimumScaleFactor(0.55)
                .multilineTextAlignment(.leading)
        }
        .padding(.horizontal, Stitch.Space.l)
        .padding(.bottom, barHeight + Stitch.Space.s)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    // MARK: Live-Entscheidung beim Wischen

    @ViewBuilder private var swipeTint: some View {
        if dragX != 0 {
            LinearGradient(
                colors: [(dragX > 0 ? Stitch.sun : IdeaDeck.vermilion).opacity(0.5 * intent), .clear],
                startPoint: dragX > 0 ? .trailing : .leading,
                endPoint: .center
            )
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    @ViewBuilder private var swipeStamp: some View {
        if dragX != 0 {
            let yes = dragX > 0
            Text(yes ? "JA" : "NEIN")
                .font(Stitch.Face.display(44))
                .tracking(2)
                .foregroundStyle(yes ? Stitch.sun : IdeaDeck.vermilion)
                .padding(.horizontal, Stitch.Space.s)
                .padding(.vertical, Stitch.Space.xxs)
                .overlay(Rectangle().strokeBorder(yes ? Stitch.sun : IdeaDeck.vermilion, lineWidth: 3))
                .rotationEffect(.degrees(yes ? -9 : 9))
                .scaleEffect(0.88 + 0.12 * intent)
                .opacity(intent)
                .padding(.top, 76)
                .padding(.horizontal, Stitch.Space.l)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    // MARK: Zähler und Menü

    private var topBar: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: Stitch.Space.xs) {
                HStack(alignment: .firstTextBaseline, spacing: Stitch.Space.xxs) {
                    Text(String(format: "%02d", position))
                        .font(Stitch.Face.display(28, relativeTo: .title2))
                        .foregroundStyle(IdeaDeck.ivory)
                    Text("/ " + String(format: "%02d", total))
                        .font(Stitch.Face.caption)
                        .foregroundStyle(IdeaDeck.ivory.opacity(0.7))
                }
                .monospacedDigit()
                filmTicks
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Idee \(position) von \(total)")
            .accessibilityIdentifier("native-idea-counter")

            Spacer(minLength: Stitch.Space.s)

            Menu {
                Button("Für mich", systemImage: "checkmark") { _ = store.upsert(store.decided(place, approve: true)) }
                Button("Auf Tag legen", systemImage: "calendar") { addingDay = true }
                Button("Bearbeiten", systemImage: "pencil") { sheet = .add(place) }
                Button("Ausblenden", systemImage: "eye.slash") { store.deferPlace(place) }
                Button("Löschen", systemImage: "trash", role: .destructive) { confirmDelete = true }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(IdeaDeck.ivory)
                    .frame(width: Stitch.Size.touch, height: Stitch.Size.touch)
                    .background(IdeaDeck.midnight.opacity(0.5), in: Circle())
                    .overlay(Circle().strokeBorder(IdeaDeck.ivory.opacity(0.3), lineWidth: 1))
            }
            .accessibilityLabel("Mehr für \(place.title)")
        }
        .padding(.horizontal, Stitch.Space.m)
        .padding(.top, Stitch.Space.s)
    }

    /// Schmale Filmleiste: ein Strich je Idee, der aktuelle länger und in Butter.
    private var filmTicks: some View {
        let count = min(max(total, 1), 12)
        let current = total <= 12 || total < 2
            ? max(position - 1, 0)
            : Int((Double(position - 1) / Double(total - 1) * Double(count - 1)).rounded())
        return HStack(spacing: 3) {
            ForEach(0..<count, id: \.self) { index in
                Capsule()
                    .fill(index == current ? Stitch.sun : IdeaDeck.ivory.opacity(index < current ? 0.7 : 0.3))
                    .frame(width: index == current ? 18 : 6, height: 3)
            }
        }
        .animation(reduceMotion ? nil : Stitch.Motion.press, value: current)
        .accessibilityHidden(true)
    }

    // MARK: Entscheidungsleiste

    private var actionBar: some View {
        HStack(spacing: 0) {
            IdeaDeckAction(kind: .no, progress: noProgress, identifier: "native-decide-no", action: onNo)
            IdeaDeckAction(kind: .open, progress: 0, identifier: "native-decide-open", action: onOpenLater)
            IdeaDeckAction(kind: .yes, progress: yesProgress, identifier: "native-decide-yes", action: onYes)
        }
        .padding(.horizontal, Stitch.Space.s)
        .padding(.vertical, Stitch.Space.xs)
        .overlay(alignment: .top) {
            Rectangle().fill(IdeaDeck.ivory.opacity(0.22)).frame(height: 1).padding(.horizontal, Stitch.Space.m)
        }
    }
}

/// Ein Knopf der Entscheidungsleiste. Beim Wischen füllt sich der passende Knopf live; Ja in Butter, Nein in Zinnober.
private struct IdeaDeckAction: View {
    enum Kind { case no, open, yes }
    let kind: Kind
    let progress: CGFloat
    let identifier: String
    let action: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var title: String { kind == .no ? "Nein" : kind == .open ? "Offen" : "Ja" }
    private var symbol: String { kind == .no ? "xmark" : kind == .open ? "clock" : "checkmark" }
    private var hint: String {
        kind == .no ? "Sortiert die Idee aus" : kind == .open ? "Lässt die Idee vorerst offen" : "Übernimmt die Idee für mich"
    }
    private var tint: Color { kind == .no ? IdeaDeck.vermilion : Stitch.sun }
    private var idleStroke: Color { kind == .yes ? Stitch.sun.opacity(0.85) : IdeaDeck.ivory.opacity(0.5) }

    var body: some View {
        Button(action: action) {
            VStack(spacing: Stitch.Space.xxs) {
                Image(systemName: symbol)
                    .font(.body.weight(.bold))
                    .foregroundStyle(iconColor)
                    .frame(width: Stitch.Size.touch + 4, height: Stitch.Size.touch + 4)
                    .background(Circle().fill(tint.opacity(progress)))
                    .overlay(Circle().strokeBorder(progress > 0.05 ? tint : idleStroke, lineWidth: 1.5))
                    .scaleEffect(1 + 0.2 * progress)
                Text(title)
                    .font(Stitch.Face.caption)
                    .tracking(0.8)
                    .foregroundStyle(IdeaDeck.ivory.opacity(0.9))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity, minHeight: Stitch.Size.button)
            .contentShape(Rectangle())
        }
        .buttonStyle(IdeaDeckPress(reduceMotion: reduceMotion))
        .animation(reduceMotion ? nil : Stitch.Motion.press, value: progress >= 1)
        .accessibilityLabel(title)
        .accessibilityHint(hint)
        .accessibilityIdentifier(identifier)
    }

    private var iconColor: Color {
        if progress > 0.6 { return kind == .no ? IdeaDeck.ivory : IdeaDeck.midnight }
        return kind == .yes ? Stitch.sun : IdeaDeck.ivory
    }
}

private struct IdeaDeckPress: ButtonStyle {
    let reduceMotion: Bool
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.7 : 1)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.94 : 1)
            .animation(reduceMotion ? nil : Stitch.Motion.press, value: configuration.isPressed)
    }
}

/// „Löschen“ im Ideen-Menü fragt nach. „Behalten“ lässt die Idee unverändert.
private struct IdeaDeleteConfirmation: ViewModifier {
    let place: Place
    let store: AlbumStore
    @Binding var isPresented: Bool

    func body(content: Content) -> some View {
        content.deleteConfirmation(
            isPresented: $isPresented,
            name: place.title,
            message: "Die Idee verschwindet auch auf dem anderen iPhone.",
            onDelete: { var copy = place; copy.deleted = true; _ = store.upsert(copy) },
            preview: {
                AlbumPhoto(asset: place.displayImage, root: store.root, thumbnailWidth: 800)
                    .frame(height: 220)
                    .frame(maxWidth: .infinity)
                    .background(place.mat)
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            }
        )
    }
}

private struct NativeIdeaRow: View {
    let place: Place
    let root: URL
    let store: AlbumStore
    @Binding var sheet: NativeSheet?
    @State private var addingDay = false
    @State private var resolutionCandidates: [PlaceResolutionCandidate]?
    @State private var imageTask: Task<Void, Never>?
    @State private var confirmDelete = false
    @Environment(NewIdeaTracker.self) private var newIdeas: NewIdeaTracker?

    var body: some View {
        VStack(alignment: .leading, spacing: Stitch.Space.xs) {
            Button { sheet = .detail(place.id) } label: {
                HStack(alignment: .top, spacing: Stitch.Space.s) {
                    AlbumPhoto(asset: place.displayImage, root: root, thumbnailWidth: 320)
                        .frame(width: 88, height: 96)
                        .background(place.mat)
                        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                        .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: Stitch.Space.xxs) {
                        Text(place.title)
                            .font(Stitch.Face.place(22))
                            .foregroundStyle(Stitch.ink)
                            .lineLimit(2)
                            .minimumScaleFactor(0.78)
                        Text(place.category)
                            .font(Stitch.Face.caption)
                            .foregroundStyle(Stitch.action)
                            .lineLimit(1)
                        Text(status)
                            .font(Stitch.Face.footnote)
                            .foregroundStyle(Stitch.inkSoft)
                            .lineLimit(1)
                        if !place.sourceURL.isEmpty {
                            Label(place.sourceLabel, systemImage: "link")
                                .font(Stitch.Face.caption)
                                .foregroundStyle(Stitch.inkSoft)
                                .lineLimit(1)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    Menu {
                        Button("Für mich", systemImage: "checkmark") { approve() }
                        Button("Auf Tag legen", systemImage: "calendar") { addingDay = true }
                        Button("Bearbeiten", systemImage: "pencil") { sheet = .add(place) }
                        Button("Ausblenden", systemImage: "eye.slash") { store.deferPlace(place) }
                        Button("Löschen", systemImage: "trash", role: .destructive) { confirmDelete = true }
                    } label: {
                        Image(systemName: "ellipsis")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(Stitch.ink)
                            .frame(width: Stitch.Size.touch, height: Stitch.Size.touch)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel("Mehr für \(place.title)")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(place.title), \(place.category)")
            .accessibilityIdentifier("native-idea-\(place.id)")
            .contextMenu {
                Button("Für mich", systemImage: "checkmark", action: approve)
                Button("Ausblenden", systemImage: "eye.slash") { store.deferPlace(place) }
            }

            imageStatusControl
                .sheet(isPresented: Binding(
                    get: { resolutionCandidates != nil },
                    set: { if !$0 { resolutionCandidates = nil } }
                )) {
                    resolutionSheet
                }
        }
        .padding(.vertical, Stitch.Space.m)
        .overlay(alignment: .bottom) {
            Rectangle().fill(Stitch.line).frame(height: 1).opacity(0.65)
        }
        .overlay(alignment: .topLeading) {
            if newIdeas?.order.contains(place.id) == true {
                NewBadge().padding(.top, Stitch.Space.s).padding(.leading, Stitch.Space.s)
            }
        }
        .sheet(isPresented: $addingDay) {
            DayChoiceSheet(place: place, store: store) { addingDay = false }
        }
        .modifier(IdeaDeleteConfirmation(place: place, store: store, isPresented: $confirmDelete))
        .onDisappear { imageTask?.cancel() }
    }

    private var status: String {
        if let day = place.plannedDate { return store.tripCalendar.shortDate(day) }
        return place.approvals.isEmpty ? "noch offen" : "beschlossen"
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
                Spacer(minLength: Stitch.Space.xs)
                editPlaceButton
            }
        case .needsReview(let candidates, _):
            if candidates.isEmpty {
                HStack {
                    imageStatus("Ort bitte ergänzen")
                    Spacer(minLength: Stitch.Space.xs)
                    editPlaceButton
                }
            } else {
                HStack {
                    imageStatus("Ort bitte auswählen")
                    Spacer(minLength: Stitch.Space.xs)
                    statusAction("Ort auswählen", id: "native-resolve-\(place.id)") { resolutionCandidates = candidates }
                }
            }
        case .failed(let retryable):
            if retryable {
                HStack {
                    imageStatus("Suche fehlgeschlagen")
                    Spacer(minLength: Stitch.Space.xs)
                    statusAction("Erneut versuchen", id: "native-retry-image-\(place.id)") { retryImage() }
                }
            } else {
                HStack {
                    imageStatus("Kein passender Treffer")
                    Spacer(minLength: Stitch.Space.xs)
                    editPlaceButton
                }
            }
        }
    }

    private func imageStatus(_ text: String) -> some View {
        Text(text)
            .font(Stitch.Face.caption)
            .foregroundStyle(Stitch.inkSoft)
            .accessibilityIdentifier("native-image-status-\(place.id)")
    }

    private var editPlaceButton: some View {
        statusAction("Ort bearbeiten", id: "native-resolve-\(place.id)") { sheet = .add(place) }
    }

    /// Die volle Tippfläche liegt im Label, damit Retry/Ortswahl auch bei großen Texten sicher erreichbar bleiben.
    private func statusAction(_ title: String, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(Stitch.Face.caption.weight(.semibold))
                .frame(minHeight: Stitch.Size.touch)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(Stitch.action)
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
                        Text(candidate.title).font(Stitch.Face.body.weight(.semibold)).foregroundStyle(Stitch.ink)
                        if !candidate.address.isEmpty {
                            Text(candidate.address).font(Stitch.Face.footnote).foregroundStyle(Stitch.inkSoft)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .accessibilityIdentifier("native-resolution-candidate-\(candidate.id)")
            }
            .navigationTitle("Ort auswählen")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { resolutionCandidates = nil }
                }
            }
        }
    }

    private func retryImage() {
        imageTask?.cancel()
        imageTask = Task { await store.refreshPlaceImage(id: place.id, force: true) }
    }

    private func approve() {
        let decided = store.decided(place, approve: true)
        _ = store.upsert(decided)
    }
}


struct DayChoiceSheet: View {
    let place: Place
    let store: AlbumStore
    let close: () -> Void
    var body: some View {
        VStack(spacing: 0) {
            PlaceSheetHeader(title: "Tag auswählen", onBack: close, onClose: close)
            ScrollView {
                VStack(alignment: .leading, spacing: Stitch.Space.m) {
                    VStack(alignment: .leading, spacing: Stitch.Space.xxs) {
                        Text(place.title).font(Stitch.Face.title()).foregroundStyle(Stitch.ink)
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

enum NativeFABAction {
    case memories
    case camera
    case expenses
    case documents
    case assistant(String?)
}

struct NativeArcFAB: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Binding var isOpen: Bool
    let contextLabel: String
    let onAction: (NativeFABAction) -> Void
    let onOpenStateChanged: (Bool) -> Void
    @State private var mode: FanMode = .closed
    @State private var pointerStart: Date?
    @State private var holdTask: Task<Void, Never>?
    @State private var dwellTask: Task<Void, Never>?
    @State private var holdActivated = false
    @State private var cancelled = false
    @State private var candidate: Int?
    @State private var tapHandledByDrag = false
    @State private var tapWaitingForDragEnd = false
    private let hold: TimeInterval = 0.35
    private let dwell: TimeInterval = 0.48

    private enum FanMode: Equatable { case closed, main, sub }
    /// Drei Aktionen zum schnellen Festhalten unterwegs, gleichmäßig auf dem Bogen verteilt.
    private let mainPositions: [(CGFloat, CGFloat)] = [(-34, -216), (-128, -108), (-170, 0)]
    private let submenuPositions: [(CGFloat, CGFloat)] = [(-41, -165), (-130, -110), (-161, -55), (-170, 0)]
    private var positions: [(CGFloat, CGFloat)] { mode == .sub ? submenuPositions : mainPositions }

    init(
        isOpen: Binding<Bool>,
        contextLabel: String,
        onAction: @escaping (NativeFABAction) -> Void,
        onOpenStateChanged: @escaping (Bool) -> Void = { _ in }
    ) {
        _isOpen = isOpen
        self.contextLabel = contextLabel
        self.onAction = onAction
        self.onOpenStateChanged = onOpenStateChanged
    }

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            if mode != .closed {
                ForEach(0..<positions.count, id: \.self) { index in
                    fanNode(index: index)
                        .id("native-fan-node-\(index)")
                }
            }
            Button(action: buttonTap) {
                Image(systemName: "plus")
                    .rotationEffect(.degrees(mode == .closed ? 0 : 135))
                    .animation(reduceMotion ? nil : Stitch.Motion.panel, value: mode)
                    .font(.title3.weight(.semibold))
                    .frame(width: 56, height: 56)
                    .foregroundStyle(Color.white)
                    .background(Stitch.signal, in: RoundedRectangle(cornerRadius: 28))
                    .stitchElevation(.floating)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .highPriorityGesture(dragGesture)
            .accessibilityLabel(mode == .closed ? "Aktionen öffnen" : "Aktionen schließen")
            .accessibilityHint("Öffnet Assistent, Kamera, Erinnerungen, Ausgaben und Unterlagen")
            .accessibilityIdentifier("native-fab")
            .accessibilityAddTraits(.isButton)
        }
        .frame(width: 220, height: 272, alignment: .bottomTrailing)
        .overlay(alignment: .topTrailing) {
            if mode == .sub {
                Label(contextLabel, systemImage: "map")
                    .font(Stitch.Face.caption)
                    .foregroundStyle(Stitch.ink)
                    .fixedSize()
                    .padding(.horizontal, Stitch.Space.s)
                    .frame(minHeight: Stitch.Space.xl)
                    .background(Stitch.card, in: Capsule())
                    .stitchElevation(.pinned)
                    .offset(y: 12)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                    .transition(.opacity)
            }
        }
        // Haptik wie im Prototyp: Öffnen und Wechsel ins KI-Untermenü mittel, Schließen leicht,
        // Überfahren eines Knotens als Auswahl.
        .sensoryFeedback(trigger: mode) { old, new in
            switch (old, new) {
            case (.closed, .main), (.main, .sub): .impact(weight: .medium)
            case (_, .closed): .impact(weight: .light)
            default: nil
            }
        }
        .sensoryFeedback(.selection, trigger: candidate) { _, new in new != nil }
        .onDisappear { cancelGestures() }
        .onChange(of: isOpen) { _, open in
            if !open, mode != .closed { closeMenu() }
        }
    }

    @ViewBuilder private func fanNode(index: Int) -> some View {
        let isSubmenu = mode == .sub
        let spec = fanNodeSpec(index: index, submenu: isSubmenu)
        let hint = !isSubmenu && index == 0 ? "Öffnet Plan heute, Essen und Regen" : ""
        let node = Button(action: { commitFanNode(index) }) {
            Image(systemName: spec.icon)
                .font(.body.weight(.semibold))
                .foregroundStyle(spec.green ? Stitch.card : Stitch.ink)
                .frame(width: 52, height: 52)
                .background(spec.green ? Stitch.ink : Stitch.card, in: Circle())
                .overlay(Circle().strokeBorder(candidate == index ? Stitch.action : Stitch.line, lineWidth: candidate == index ? 2 : 1))
                .stitchElevation(.object)
        }
        .buttonStyle(.plain)
        .frame(width: 52, height: 52)
        .contentShape(Circle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spec.title)
        .accessibilityIdentifier(spec.id)
        .accessibilityHint(hint)
        .accessibilityAddTraits(.isButton)
        .overlay(alignment: .trailing) {
            // Im KI-Untermenü ist der KI-Knoten aktiv: Schildchen grün gefüllt, wie im Prototyp.
            let active = isSubmenu && spec.green
            HStack(spacing: Stitch.Space.xxs) {
                Text(spec.title)
                if spec.green {
                    Text("KI")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(active ? Stitch.ink : Stitch.card)
                        .padding(.horizontal, Stitch.Space.xs)
                        .frame(minHeight: 20)
                        .background(active ? Stitch.card : Stitch.ink, in: Capsule())
                }
            }
                .font(Stitch.Face.caption)
                .foregroundStyle(active ? Stitch.card : Stitch.ink)
                .fixedSize(horizontal: true, vertical: false)
                .lineLimit(1)
                .padding(.horizontal, Stitch.Space.s)
                .frame(minHeight: Stitch.Space.xl)
                .background(active ? Stitch.ink : Stitch.card, in: Capsule())
                .stitchElevation(.pinned)
                .offset(x: -62)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .position(x: 192 + positions[index].0, y: 244 + positions[index].1)
        .opacity(mode == .closed ? 0 : 1)
        .scaleEffect(mode == .closed ? 0.84 : 1)
        .allowsHitTesting(mode != .closed)
        .animation(reduceMotion ? nil : Stitch.Motion.press, value: mode)
        node
    }

    private func fanNodeSpec(index: Int, submenu: Bool) -> (icon: String, title: String, id: String, green: Bool) {
        if submenu {
            switch index {
            case 0: return ("sparkles", "Reise fragen", "native-fan-sub-ai", true)
            case 1: return ("calendar", "Plan für heute", "native-fan-sub-plan", false)
            case 2: return ("fork.knife", "Essen in der Nähe", "native-fan-sub-food", false)
            default: return ("cloud.rain", "Falls es regnet", "native-fan-sub-rain", false)
            }
        }
        switch index {
        case 0: return ("sparkles", "Reise fragen", "native-fan-ai", true)
        case 1: return ("camera", "Foto machen", "native-fan-camera", false)
        default: return ("eurosign.circle", "Ausgabe erfassen", "native-fan-exp", false)
        }
    }

    private func commitFanNode(_ index: Int) {
        switch mode {
        case .main:
            switch index {
            case 0: switchToSub()
            case 1: commit(.camera)
            case 2: commit(.expenses)
            default: break
            }
        case .sub:
            switch index {
            case 0: commit(.assistant(nil))
            case 1: commit(.assistant("Plane den heutigen Tag für uns."))
            case 2: commit(.assistant("Welche Essenstipps aus unseren Ideen passen heute?"))
            case 3: commit(.assistant("Was können wir heute bei Regen unternehmen?"))
            default: break
            }
        case .closed: break
        }
    }

    private func toggleByAccessibility() {
        if mode == .closed { openMain() } else { closeMenu() }
    }

    private var dragGesture: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                if pointerStart == nil {
                    pointerStart = Date()
                    holdActivated = false
                    cancelled = false
                    tapHandledByDrag = false
                    tapWaitingForDragEnd = false
                    holdTask = Task { @MainActor in
                        try? await Task.sleep(for: .milliseconds(Int(hold * 1_000)))
                        guard !Task.isCancelled, pointerStart != nil, !cancelled else { return }
                        holdActivated = true
                        openMain()
                    }
                }
                if !holdActivated && hypot(value.translation.width, value.translation.height) > 10 {
                    cancelled = true
                    holdTask?.cancel()
                    return
                }
                guard mode != .closed else { return }
                updateHover(value.translation)
                if candidate == 0 && mode == .main && dwellTask == nil {
                    dwellTask = Task { @MainActor in
                        try? await Task.sleep(for: .milliseconds(Int(dwell * 1_000)))
                        guard !Task.isCancelled, holdActivated, candidate == 0, mode == .main else { return }
                        switchToSub()
                        dwellTask = nil
                    }
                }
            }
            .onEnded { value in
                let wasHold = holdActivated
                let hovered = candidate
                let moved = hypot(value.translation.width, value.translation.height) > 10
                holdTask?.cancel(); holdTask = nil
                dwellTask?.cancel(); dwellTask = nil
                if wasHold, let hovered, moved { commitCandidate(hovered) }
                else if !wasHold && !cancelled && !moved {
                    if tapWaitingForDragEnd {
                        tapWaitingForDragEnd = false
                    } else {
                        tapHandledByDrag = true
                    }
                    toggleByAccessibility()
                }
                pointerStart = nil
                holdActivated = false
                cancelled = false
                candidate = nil
            }
    }

    private func buttonTap() {
        if tapHandledByDrag {
            tapHandledByDrag = false
        } else if pointerStart != nil {
            tapWaitingForDragEnd = true
        } else {
            toggleByAccessibility()
        }
    }

    private func openMain() {
        withAnimation(reduceMotion ? nil : Stitch.Motion.press) { mode = .main }
        isOpen = true
        onOpenStateChanged(true)
    }

    private func switchToSub() {
        withAnimation(reduceMotion ? nil : Stitch.Motion.press) { mode = .sub }
        isOpen = true
        onOpenStateChanged(true)
        candidate = nil
    }

    private func closeMenu() {
        holdTask?.cancel(); dwellTask?.cancel()
        withAnimation(reduceMotion ? nil : Stitch.Motion.press) { mode = .closed }
        candidate = nil
        isOpen = false
        onOpenStateChanged(false)
    }

    private func updateHover(_ translation: CGSize) {
        let nearest = positions.enumerated().min { lhs, rhs in
            hypot(translation.width - lhs.element.0, translation.height - lhs.element.1)
                < hypot(translation.width - rhs.element.0, translation.height - rhs.element.1)
        }
        guard let nearest, hypot(translation.width - nearest.element.0, translation.height - nearest.element.1) <= 58 else {
            candidate = nil
            dwellTask?.cancel(); dwellTask = nil
            return
        }
        let previous = candidate
        candidate = nearest.offset
        if previous != candidate {
            dwellTask?.cancel()
            dwellTask = nil
        }
    }

    private func commitCandidate(_ index: Int) {
        switch mode {
        case .main:
            switch index { case 0: switchToSub(); case 1: commit(.camera); case 2: commit(.expenses); default: break }
        case .sub:
            switch index {
            case 0: commit(.assistant(nil))
            case 1: commit(.assistant("Plane den heutigen Tag für uns."))
            case 2: commit(.assistant("Welche Essenstipps aus unseren Ideen passen heute?"))
            case 3: commit(.assistant("Was können wir heute bei Regen unternehmen?"))
            default: break
            }
        case .closed: break
        }
    }

    private func commit(_ action: NativeFABAction) {
        closeMenu()
        onAction(action)
    }

    private func cancelGestures() {
        holdTask?.cancel(); dwellTask?.cancel()
        pointerStart = nil; candidate = nil; holdActivated = false; cancelled = true
        tapHandledByDrag = false; tapWaitingForDragEnd = false
        mode = .closed
        isOpen = false
        onOpenStateChanged(false)
    }
}

extension AlbumStore {
    /// Reisename für Überschriften und Chips. Das Modell kennt noch keinen Namen; mit den flexiblen Reisen (B1)
    /// kommt er aus der Reise selbst. Bis dahin gibt es genau eine Reise.
    /// Name der Reise aus den Reisedaten. Blank trips must not inherit a
    /// destination from the historical Prague fixture.
    var tripName: String {
        let title = data.trip.title?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return title.isEmpty ? (data.trip.destination?.nilIfEmpty ?? "Deine Reise") : title
    }
}
