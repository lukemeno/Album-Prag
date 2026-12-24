import SwiftUI
import MapKit

struct NativeDiscoveryView: View {
    @Environment(AlbumStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @FocusState private var searching: Bool
    @State private var session: DiscoverySession?
    @State private var cityQuery = ""
    @State private var task: Task<Void, Never>?
    @State private var message: String?
    @State private var editingTopics = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if let session {
                        if let city = session.selectedCity {
                            destination(city, session: session)
                        } else {
                            introduction
                        }
                        if session.selectedCity == nil || editingTopics || session.interests.isEmpty {
                            interests(session)
                        }
                        if !session.interests.isEmpty {
                            if session.selectedCity == nil { cityPicker(session) }
                            phaseContent(session)
                        }
                        Text("Die Vorschläge basieren auf Wikidata und der Zahl der Wikipedia-Sprachversionen. Bewertungen spielen keine Rolle.")
                            .font(.footnote).foregroundStyle(GuideStyle.muted)
                    } else {
                        ProgressView("Vorschläge werden vorbereitet …")
                    }
                }
                .frame(maxWidth: 620, alignment: .leading)
                .padding(.horizontal, Stitch.Space.page)
                .padding(.top, 12).padding(.bottom, 32)
                .frame(maxWidth: .infinity)
                .foregroundStyle(GuideStyle.ink)
                .animation(reduceMotion ? nil : Stitch.Motion.press, value: session?.selectedCity?.id)
            }
            .scrollDismissesKeyboard(.interactively)
            .background { GuideBackdrop() }
            .navigationTitle("Orte vorschlagen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Fertig") { dismiss() }.accessibilityIdentifier("discovery-close")
                }
            }
            .onAppear {
                if session == nil {
                    session = store.discoverySession
                    cityQuery = store.data.trip.destination ?? store.tripName
                }
                if let session, session.selectedCity != nil, task == nil {
                    task = Task {
                        await session.reloadIfNeeded()
                        if !Task.isCancelled { task = nil }
                    }
                }
            }
            .onDisappear { task?.cancel(); task = nil }
            .alert("Orte vorschlagen", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
                Button("OK") { message = nil }
            } message: { Text(message ?? "") }
        }
        .tint(GuideStyle.accent)
    }

    private var introduction: some View {
        GuideHero(title: "Deine Themen", caption: "Was möchtest du auf der Reise erleben?", places: [], map: nil)
            .padding(.horizontal, -Stitch.Space.page)
    }

    private var controlLayout: AnyLayout {
        typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: 12))
    }

    private func interests(_ session: DiscoverySession) -> some View {
        let count = session.interests.count
        let all = count == DiscoveryInterest.allCases.count
        let columns = typeSize.isAccessibilitySize ? 1 : (typeSize >= .xLarge ? 2 : 3)
        return VStack(alignment: .leading, spacing: 8) {
            controlLayout {
                Text(count == 0 ? "Wähle mindestens ein Thema" : count == 1 ? "Ein Thema ausgewählt" : "\(count) Themen ausgewählt")
                    .font(.subheadline).foregroundStyle(GuideStyle.muted)
                if !typeSize.isAccessibilitySize { Spacer(minLength: 0) }
                Button(all ? "Auswahl löschen" : "Alle Themen") {
                    withAnimation(reduceMotion ? nil : Stitch.Motion.press) {
                        session.saveInterests(all ? [] : Set(DiscoveryInterest.allCases))
                        if all { editingTopics = true }
                    }
                }
                .font(.subheadline.bold()).foregroundStyle(GuideStyle.accent)
                .frame(minHeight: 44).contentShape(Rectangle())
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: columns), spacing: 8) {
                ForEach(DiscoveryInterest.allCases) { interest in
                    topicButton(interest, session: session)
                }
            }
            .sensoryFeedback(.selection, trigger: session.interests)
        }
    }

    private func topicButton(_ interest: DiscoveryInterest, session: DiscoverySession) -> some View {
        let selected = session.interests.contains(interest)
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(HStackLayout(spacing: 12)) : AnyLayout(VStackLayout(spacing: 8))
        return Button {
            var next = session.interests
            if selected { next.remove(interest) } else { next.insert(interest) }
            withAnimation(reduceMotion ? nil : Stitch.Motion.press) {
                session.saveInterests(next)
                if next.isEmpty { editingTopics = true }
            }
        } label: {
            layout {
                Image(systemName: interest.discoverySymbol)
                    .font(.title2.weight(.medium))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(selected ? GuideStyle.sun : GuideStyle.accent)
                    .accessibilityHidden(true)
                Text(interest.title)
                    .font(.system(.footnote, weight: .bold))
                    .multilineTextAlignment(typeSize.isAccessibilitySize ? .leading : .center)
                    .fixedSize(horizontal: false, vertical: true)
                    .foregroundStyle(selected ? .white : GuideStyle.ink)
            }
            .padding(.horizontal, typeSize.isAccessibilitySize ? 28 : 4).padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: 100)
            .background(selected ? GuideStyle.night : GuideStyle.surface, in: RoundedRectangle(cornerRadius: 20))
            .overlay(alignment: .topTrailing) {
                if selected {
                    Image(systemName: "checkmark").font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.white).padding(10).accessibilityHidden(true)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(JournalPress())
        .accessibilityIdentifier("discovery-interest-\(interest.rawValue)")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func destination(_ city: DiscoveryCity, session: DiscoverySession) -> some View {
        let topics = DiscoveryInterest.allCases.filter(session.interests.contains)
        let expanded = editingTopics || topics.isEmpty
        let selection = topics.count == DiscoveryInterest.allCases.count ? "Alle Themen" : topics.map(\.title).joined(separator: " · ")
        return VStack(alignment: .leading, spacing: 12) {
            controlLayout {
                VStack(alignment: .leading, spacing: 4) {
                    Text(city.name)
                        .font(.system(.largeTitle, weight: .heavy))
                        .tracking(-0.9).accessibilityAddTraits(.isHeader)
                    Text(city.country).font(.subheadline).foregroundStyle(GuideStyle.muted)
                }
                if !typeSize.isAccessibilitySize { Spacer(minLength: 0) }
                Button("Ändern") {
                    task?.cancel()
                    cityQuery = city.name
                    session.clearCity()
                }
                .font(.subheadline.bold()).foregroundStyle(GuideStyle.accent)
                .frame(minHeight: 44).contentShape(Rectangle()).accessibilityLabel("Stadt ändern")
            }
            Button {
                withAnimation(reduceMotion ? nil : Stitch.Motion.press) { editingTopics.toggle() }
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "slider.horizontal.3")
                    Text(expanded ? "Themen auswählen" : selection)
                        .multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                    Image(systemName: expanded ? "chevron.up" : "chevron.down").font(.footnote.bold())
                }
                .font(.system(.subheadline, weight: .bold))
                .foregroundStyle(GuideStyle.accent)
                .padding(.horizontal, 16).padding(.vertical, 12).frame(minHeight: 48)
                .background(GuideStyle.tint, in: RoundedRectangle(cornerRadius: 16))
            }
            .buttonStyle(JournalPress()).disabled(topics.isEmpty)
            .accessibilityValue(expanded ? "Aufgeklappt" : "Zugeklappt")
        }
    }

    private func cityPicker(_ session: DiscoverySession) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Welche Stadt besucht ihr?")
                .font(.system(.title3, weight: .bold))
                .accessibilityAddTraits(.isHeader)
            controlLayout {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").foregroundStyle(GuideStyle.muted).accessibilityHidden(true)
                    TextField("Stadt suchen", text: $cityQuery)
                        .textInputAutocapitalization(.words).autocorrectionDisabled()
                        .focused($searching).submitLabel(.search)
                        .onSubmit { search(session) }
                        .accessibilityIdentifier("discovery-city-query")
                }
                .padding(.horizontal, 16).frame(minHeight: 52)
                .background(GuideStyle.surface, in: RoundedRectangle(cornerRadius: 16))
                Button("Suchen") { search(session) }
                    .buttonStyle(DiscoveryActionStyle())
                    .disabled(cityQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .accessibilityIdentifier("discovery-search-cities")
            }
            if session.citySearchHadNoResults {
                notice("Keine Stadt gefunden. Prüfe die Schreibweise oder suche nach einem anderen Stadtnamen.", symbol: "magnifyingglass")
                    .accessibilityIdentifier("discovery-city-no-results")
            }
            if !session.cityCandidates.isEmpty {
                Text("Welche Stadt meinst du?").font(.subheadline).foregroundStyle(GuideStyle.muted)
                VStack(spacing: 0) {
                    ForEach(session.cityCandidates) { city in
                        if city.id != session.cityCandidates.first?.id { Divider() }
                        Button {
                            searching = false
                            editingTopics = false
                            task?.cancel()
                            task = Task { await session.selectCity(city) }
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "mappin").foregroundStyle(GuideStyle.accent)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(city.name).font(.headline)
                                    Text(city.country).font(.footnote).foregroundStyle(GuideStyle.muted)
                                }
                                Spacer(minLength: 0)
                                Image(systemName: "chevron.right").font(.footnote.bold()).foregroundStyle(GuideStyle.muted)
                            }
                            .multilineTextAlignment(.leading).padding(.vertical, 12).contentShape(Rectangle())
                        }
                        .buttonStyle(JournalPress())
                        .accessibilityIdentifier("discovery-city-\(city.qid)")
                    }
                }
                .padding(.horizontal, 16)
                .background(GuideStyle.surface, in: RoundedRectangle(cornerRadius: 20))
            }
        }
    }

    private func search(_ session: DiscoverySession) {
        let query = cityQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return }
        searching = false
        task?.cancel()
        task = Task { await session.searchCities(query) }
    }

    @ViewBuilder private func phaseContent(_ session: DiscoverySession) -> some View {
        if let catalog = session.catalog {
            let count = session.matchingItemCount
            VStack(alignment: .leading, spacing: 8) {
                Text("\(GuideStyle.count(count)) im Umkreis von \(catalog.coverage.radiusMeters / 1_000) km")
                    .font(.system(.headline, weight: .bold))
                if catalog.cacheStatus == .stale {
                    Label("Gespeicherte Ergebnisse vom \(catalog.fetchedAt.formatted(date: .abbreviated, time: .omitted))", systemImage: "wifi.slash")
                        .font(.footnote).foregroundStyle(GuideStyle.muted)
                }
                if let error = session.lastRefreshError {
                    Text(errorText(error)).font(.footnote).foregroundStyle(GuideStyle.muted)
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("discovery-catalog-summary")
        }
        switch session.phase {
        case .searchingCities:
            ProgressView("Städte werden gesucht …")
        case .loadingCatalog:
            ProgressView("Orte werden geladen …")
            if session.catalog != nil { resultCards(session) }
        case .needsInterests, .needsCity, .cityChoices:
            EmptyView()
        case .failed(let error):
            VStack(alignment: .leading, spacing: 8) {
                notice(errorText(error), symbol: "exclamationmark.circle")
                Button("Erneut versuchen") { task?.cancel(); task = Task { await session.retry() } }
                    .buttonStyle(DiscoveryActionStyle())
            }
            if (session.catalog?.staleUntil ?? .distantPast) >= Date() {
                resultCards(session)
            }
        case .empty:
            if session.interests.count < DiscoveryInterest.allCases.count {
                VStack(alignment: .leading, spacing: 12) {
                    notice("Zu diesen Themen haben wir hier keine Orte gefunden.", symbol: "binoculars")
                    Button("Alle Themen anzeigen") { session.saveInterests(Set(DiscoveryInterest.allCases)) }
                        .buttonStyle(DiscoveryActionStyle())
                }
            } else {
                notice("Für diese Stadt gibt es noch keine Vorschläge. Versuche es mit einer Stadt in der Nähe.", symbol: "binoculars")
            }
        case .ready:
            resultCards(session)
            Button { task?.cancel(); task = Task { await session.refresh() } } label: {
                Label("Aktualisieren", systemImage: "arrow.clockwise")
                    .font(.subheadline.bold()).foregroundStyle(GuideStyle.accent)
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(JournalPress()).accessibilityIdentifier("discovery-refresh")
        }
    }

    private func notice(_ text: String, symbol: String) -> some View {
        Label {
            Text(text).font(.subheadline).foregroundStyle(GuideStyle.muted)
        } icon: {
            Image(systemName: symbol).foregroundStyle(GuideStyle.accent)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private func resultCards(_ session: DiscoverySession) -> some View {
        if let catalog = session.catalog {
            ForEach(session.filteredItems) { item in
                DiscoveryPlaceCard(item: item, city: catalog.city, interests: session.interests) {
                    adoptionButton(store.discoveryAdoptionStatus(item), item: item)
                }
            }
        }
        if session.hasMore {
            Button("Weitere anzeigen") { session.showMore() }
                .buttonStyle(DiscoveryActionStyle()).accessibilityIdentifier("discovery-more")
        }
    }

    @ViewBuilder private func adoptionButton(_ result: DiscoveryAdoptionResult?, item: DiscoveryItem) -> some View {
        switch result {
        case .alreadyPresent(_, let planned):
            Text(planned ? "Bereits geplant" : "Bereits in euren Ideen")
                .font(.footnote.bold()).foregroundStyle(GuideStyle.muted)
                .accessibilityIdentifier("discovery-existing-\(item.qid)")
        case .removed(let id):
            Button("Wiederherstellen") {
                if store.restoreDiscoveryPlace(id: id) { message = "Ort wiederhergestellt." }
            }
            .buttonStyle(DiscoveryActionStyle())
            .accessibilityLabel("Entfernten Ort wiederherstellen")
            .accessibilityIdentifier("discovery-restore-\(item.qid)")
        case .added:
            Label("In euren Ideen", systemImage: "checkmark").font(.footnote.bold())
        case .failed:
            Text("Speichern fehlgeschlagen").font(.footnote).foregroundStyle(Stitch.warning)
        case nil:
            Button("Als Idee übernehmen") { showAdoptionFeedback(item) }
                .buttonStyle(DiscoveryActionStyle()).accessibilityIdentifier("discovery-adopt-\(item.qid)")
        }
    }
    private func showAdoptionFeedback(_ item: DiscoveryItem) {
        switch store.adoptDiscoveryItem(item) {
        case .added: message = "Zur gemeinsamen Ideenliste hinzugefügt."
        case .failed: message = "Speichern fehlgeschlagen. Bitte erneut versuchen."
        default: break
        }
    }
    private func errorText(_ error: DiscoveryServiceError) -> String {
        switch error {
        case .disabled: "Entdecken ist derzeit deaktiviert."
        case .unauthorized: "Die Anmeldung konnte nicht geprüft werden. Bitte erneut versuchen."
        case .offline: "Keine Verbindung. Gespeicherte Ergebnisse bleiben verfügbar."
        case .rateLimited: "Die Quelle begrenzt gerade Anfragen. Bitte später erneut versuchen."
        case .sourceUnavailable: "Die Datenquelle ist gerade nicht erreichbar."
        case .invalidRequest, .invalidResponse: "Die Anfrage konnte nicht verarbeitet werden."
        }
    }
}

private struct DiscoveryPlaceCard<Action: View>: View {
    let item: DiscoveryItem
    let city: DiscoveryCity
    let interests: Set<DiscoveryInterest>
    @ViewBuilder var action: () -> Action
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showsDetails = false

    var body: some View {
        VStack(spacing: 0) {
            if let image = item.image, let url = SyncedImageAddress.imageURL(image.imageURL.absoluteString) {
                RemoteImage(url: url) { phase in
                    switch phase {
                    case .success(let photo):
                        Color.clear.aspectRatio(1.9, contentMode: .fit)
                            .overlay { photo.resizable().scaledToFill() }.clipped()
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(image.caption ?? item.name)
                        content(showsCompass: false)
                    case .empty:
                        GuideStyle.tint.aspectRatio(1.9, contentMode: .fit)
                            .overlay { ProgressView().accessibilityLabel("Bild wird geladen") }
                        content(showsCompass: false)
                    default:
                        content(showsCompass: true)
                    }
                }
            } else {
                content(showsCompass: true)
            }
        }
        .background(GuideStyle.surface)
        .clipShape(RoundedRectangle(cornerRadius: 24))
    }

    private func content(showsCompass: Bool) -> some View {
        let layout = typeSize >= .xLarge
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: 12))
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(item.interests.filter(interests.contains).map(\.title).joined(separator: " · "))
                        .font(.system(.footnote, weight: .bold))
                        .foregroundStyle(GuideStyle.accent)
                    Text(item.name)
                        .font(.system(.title2, weight: .heavy))
                        .tracking(-0.5).accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("discovery-item-\(item.qid)")
                    Text(distance)
                        .font(.footnote).foregroundStyle(GuideStyle.muted)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if showsCompass, !typeSize.isAccessibilitySize, item.distanceMeters > 0 {
                    DiscoveryCompass(angle: bearing).frame(width: 84, height: 84)
                }
            }
            if let description = item.description, !description.isEmpty {
                Text(description).font(.subheadline).foregroundStyle(GuideStyle.muted)
            }
            layout {
                Button {
                    withAnimation(reduceMotion ? nil : Stitch.Motion.press) { showsDetails.toggle() }
                } label: {
                    HStack(spacing: 4) {
                        Text("Details")
                        Image(systemName: showsDetails ? "chevron.up" : "chevron.down").font(.caption.bold())
                    }
                    .font(.subheadline.bold()).foregroundStyle(GuideStyle.accent)
                    .frame(minHeight: 44).contentShape(Rectangle())
                }
                .buttonStyle(JournalPress())
                .accessibilityValue(showsDetails ? "Aufgeklappt" : "Zugeklappt")
                if typeSize < .xLarge { Spacer(minLength: 0) }
                action()
            }
            if showsDetails { details }
        }
        .padding(16)
    }

    private var bearing: Double {
        let rad = Double.pi / 180
        let from = city.latitude * rad
        let to = item.latitude * rad
        let delta = (item.longitude - city.longitude) * rad
        return atan2(sin(delta) * cos(to), cos(from) * sin(to) - sin(from) * cos(to) * cos(delta)) / rad
    }

    private var distance: String {
        guard item.distanceMeters > 0 else { return "Im Stadtzentrum" }
        let length = item.distanceMeters < 1000 ? "\(item.distanceMeters) m"
            : "\((Double(item.distanceMeters) / 1000).formatted(.number.precision(.fractionLength(0...1)))) km"
        let directions = ["nördlich", "nordöstlich", "östlich", "südöstlich", "südlich", "südwestlich", "westlich", "nordwestlich"]
        return "\(length) \(directions[(Int((bearing / 45).rounded()) + 8) % 8]) vom Zentrum"
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 12) {
            Divider()
            let coordinate = CLLocationCoordinate2D(latitude: item.latitude, longitude: item.longitude)
            if canShowMapTiles {
                let region = MKCoordinateRegion(center: coordinate, span: MKCoordinateSpan(latitudeDelta: 0.012, longitudeDelta: 0.012))
                Map(initialPosition: .region(region)) { Marker(item.name, coordinate: coordinate) }
                    .frame(height: 180).clipShape(RoundedRectangle(cornerRadius: 16))
                    .accessibilityLabel("Karte mit der Lage von \(item.name)")
            } else {
                Link("In Apple Karten öffnen", destination: mapURL(for: item))
            }
            Text("Lage: \(item.latitude.formatted(.number.precision(.fractionLength(5)))), \(item.longitude.formatted(.number.precision(.fractionLength(5))))")
            Text("\(item.wikipediaLanguageCount) \(item.wikipediaLanguageCount == 1 ? "Sprachversion" : "Sprachversionen") auf Wikipedia. Die Zahl gibt einen Hinweis auf die Bekanntheit des Ortes.")
            Link("Wikidata", destination: item.sourceURL)
            if let image = item.image {
                Text("Bildnachweis: \(image.credit) · \(image.licenseName)")
                Link("Bildquelle öffnen", destination: image.sourceURL)
                Link("Lizenzdetails öffnen", destination: image.licenseURL)
            } else {
                Text("Für diesen Ort ist kein geprüftes Bild verfügbar.")
            }
        }
        .font(.footnote).foregroundStyle(GuideStyle.muted)
    }

    private var canShowMapTiles: Bool {
        #if DEBUG
        let environment = ProcessInfo.processInfo.environment
        return environment["ALBUM_TEST_STORE"] == nil || environment["ALBUM_DISCOVERY_LIVE_QA"] == "1"
        #else
        return true
        #endif
    }
    private func mapURL(for item: DiscoveryItem) -> URL {
        var components = URLComponents()
        components.scheme = "https"; components.host = "maps.apple.com"
        components.queryItems = [URLQueryItem(name: "ll", value: "\(item.latitude),\(item.longitude)"), URLQueryItem(name: "q", value: item.name)]
        return components.url ?? item.sourceURL
    }
}

private extension DiscoveryInterest {
    var discoverySymbol: String {
        switch self {
        case .cultureMuseums: "building.columns.fill"
        case .history: "hourglass"
        case .architecture: "building.2.fill"
        case .natureParks: "tree.fill"
        case .viewpoints: "binoculars.fill"
        case .art: "paintpalette.fill"
        }
    }
}

private struct DiscoveryActionStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.subheadline, weight: .bold))
            .foregroundStyle(.white).multilineTextAlignment(.center)
            .padding(.horizontal, 16).padding(.vertical, 8).frame(minHeight: 48)
            .background(GuideStyle.night, in: RoundedRectangle(cornerRadius: 16))
            .opacity(enabled ? (configuration.isPressed ? 0.85 : 1) : 0.5)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
            .animation(reduceMotion ? nil : Stitch.Motion.press, value: configuration.isPressed)
    }
}

/// Die Nadel zeigt vom bestätigten Stadtzentrum zum Ort, unabhängig von der Geräteausrichtung.
private struct DiscoveryCompass: View {
    let angle: Double

    var body: some View {
        Canvas { context, size in
            let scale = min(size.width, size.height) / 100
            context.translateBy(x: size.width / 2, y: size.height / 2)
            context.scaleBy(x: scale, y: scale)
            func circle(_ radius: CGFloat) -> Path {
                Path(ellipseIn: CGRect(x: -radius, y: -radius, width: radius * 2, height: radius * 2))
            }
            context.fill(circle(50), with: .color(GuideStyle.tint))
            context.fill(circle(45), with: .color(GuideStyle.night))
            context.stroke(circle(32), with: .color(.white.opacity(0.15)), lineWidth: 1)
            for i in 0..<32 {
                var tick = Path()
                tick.move(to: CGPoint(x: 0, y: -41))
                tick.addLine(to: CGPoint(x: 0, y: i.isMultiple(of: 8) ? -35 : -38))
                context.stroke(tick, with: .color(.white.opacity(i.isMultiple(of: 8) ? 1 : 0.45)), lineWidth: i.isMultiple(of: 8) ? 2 : 1)
                context.rotate(by: .degrees(11.25))
            }
            context.draw(Text("N").font(.system(size: 10, weight: .heavy)).foregroundColor(.white), at: CGPoint(x: 0, y: -24))
            context.rotate(by: .degrees(angle))
            var needle = Path()
            needle.move(to: CGPoint(x: 0, y: -33))
            needle.addLine(to: CGPoint(x: 9, y: 0))
            needle.addLine(to: CGPoint(x: -9, y: 0))
            needle.closeSubpath()
            context.fill(needle, with: .color(GuideStyle.sun))
            context.rotate(by: .degrees(180))
            context.fill(needle, with: .color(Stitch.sun))
            context.fill(circle(5), with: .color(.white))
            context.fill(circle(2.5), with: .color(GuideStyle.night))
        }
        .accessibilityHidden(true)
    }
}
