import SwiftUI
import MapKit

struct NativeDiscoveryView: View {
    @Environment(AlbumStore.self) private var store
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.dismiss) private var dismiss
    var startsWithTrips = false
    @State private var session: DiscoverySession?
    @State private var cityQuery = ""
    @State private var task: Task<Void, Never>?
    @State private var message: String?
    @State private var mode = Mode.search
    private var discovery: DiscoverySession? { session }
    private var trendCity: TrendCity? { TrendCatalog.current?.city(for: destination) }
    private var destination: String { store.data.trip.destination ?? store.tripName }

    private enum Mode: Int { case trends, trips, search }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Stitch.Space.m) {
                    SegmentPair(titles: ["Angesagt", "Fertige Reisen", "Suchen"],
                                identifiers: ["discovery-mode-trends", "discovery-mode-trips", "discovery-mode-search"],
                                selection: Binding(get: { mode.rawValue }, set: { mode = Mode(rawValue: $0) ?? .search }))
                    switch mode {
                    case .trends:
                        if let trendCity, let catalog = TrendCatalog.current {
                            TrendPlacesView(city: trendCity, asOf: catalog.asOf)
                        } else { noTrends }
                    case .trips:
                        if let trendCity {
                            TrendTripsView(city: trendCity) { dismiss() }
                        } else { noTrends }
                    case .search:
                        search
                    }
                }.padding(Stitch.Space.page)
            }
            .background(ReiseStil.papier.ignoresSafeArea())
            .blattKopf("Entdecken", closeLabel: "Fertig", closeIdentifier: "discovery-close", onClose: { dismiss() })
            .onAppear {
                if session == nil {
                    session = store.discoverySession
                    cityQuery = destination
                    if trendCity != nil { mode = startsWithTrips ? .trips : .trends }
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
    }

    @ViewBuilder private var search: some View {
        Text("Wähle ein oder mehrere Themen für deine Reise. Die Orte stammen aus Wikidata und Wikipedia.")
            .schrift(.neben).foregroundStyle(ReiseStil.sekundaer)
        if let discovery {
            interests(discovery)
            if !discovery.interests.isEmpty {
                cityPicker(discovery)
                phaseContent(discovery)
            }
        } else { ProgressView("Vorschläge werden vorbereitet …").schrift(.neben) }
    }

    private var noTrends: some View {
        VStack(alignment: .leading, spacing: Stitch.Space.m) {
            EmptyStateCard(symbol: "sparkles", title: "Noch keine Liste für \(destination)",
                           message: "Diese Städte gibt es schon: \(availableCities). Sehenswürdigkeiten findest du für jede Stadt über „Suchen“.")
            Button("Orte suchen") { mode = .search }
                .buttonStyle(StitchButton(primary: true))
                .accessibilityIdentifier("discovery-open-search")
        }
    }

    private var availableCities: String {
        (TrendCatalog.current?.cities.map(\.name) ?? []).formatted(.list(type: .and).locale(Locale(identifier: "de_DE")))
    }

    private func interests(_ session: DiscoverySession) -> some View {
        VStack(alignment: .leading, spacing: Stitch.Space.s) {
            Text("Was interessiert dich?").schrift(.text.semibold)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: type >= .xxLarge ? 1 : 2), alignment: .leading, spacing: Stitch.Space.xs) {
                ForEach(DiscoveryInterest.allCases) { interest in
                    let selected = session.interests.contains(interest)
                    Button {
                        var next = session.interests
                        if selected { next.remove(interest) } else { next.insert(interest) }
                        session.saveInterests(next)
                    } label: {
                        Label(interest.title, systemImage: selected ? "checkmark.circle.fill" : "circle")
                            .schrift(.klein.semibold)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(Stitch.Space.s)
                            .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                            .foregroundStyle(selected ? ReiseStil.papier : ReiseStil.tinte)
                            .background(selected ? ReiseStil.tinte : ReiseStil.papier, in: RoundedRectangle(cornerRadius: Stitch.Radius.small, style: .continuous))
                    }.buttonStyle(.plain)
                        .accessibilityIdentifier("discovery-interest-\(interest.rawValue)")
                        .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
            Button("Alle Themen") { session.saveInterests(Set(DiscoveryInterest.allCases)) }
                .schrift(.klein.semibold)
                .frame(minHeight: Stitch.Size.touch, alignment: .leading)
        }.stitchCard()
    }

    private func cityPicker(_ session: DiscoverySession) -> some View {
        VStack(alignment: .leading, spacing: Stitch.Space.s) {
            Text("Welche Stadt besuchst du?").schrift(.text.semibold)
            if let city = session.selectedCity {
                let layout = type >= .xxLarge ? AnyLayout(VStackLayout(alignment: .leading, spacing: Stitch.Space.xs)) : AnyLayout(HStackLayout())
                layout {
                    Label("\(city.name), \(city.country)", systemImage: "mappin.and.ellipse")
                        .schrift(.text)
                    if type < .xxLarge { Spacer() }
                    Button("Ändern") { session.clearCity() }.buttonStyle(TextActionButton())
                }
            } else {
                // Bei großer Schrift steht das Feld über dem Knopf, damit beides die Breite behält.
                let searchRow = type.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: Stitch.Space.xs))
                    : AnyLayout(HStackLayout(spacing: Stitch.Space.xs))
                VStack(alignment: .leading, spacing: Stitch.Space.xxs) {
                    Text("Stadt")
                        .schrift(.klein.semibold)
                        .foregroundStyle(ReiseStil.sekundaer)
                    searchRow {
                        TextField("z. B. Prag", text: $cityQuery, prompt: .platzhalter("z. B. Prag"))
                            .schrift(.text)
                            .textInputAutocapitalization(.words)
                            .submitLabel(.search)
                            .onSubmit { if canSearchCities { startCitySearch(session) } }
                            .padding(.horizontal, Stitch.Space.s)
                            .frame(minHeight: Stitch.Size.touch)
                            .background(ReiseStil.papier, in: RoundedRectangle(cornerRadius: Stitch.Radius.small, style: .continuous))
                            .accessibilityLabel("Stadt suchen")
                            .accessibilityIdentifier("discovery-city-query")
                        Button("Suchen") { startCitySearch(session) }
                            .buttonStyle(TextActionButton())
                            .disabled(!canSearchCities)
                            .accessibilityIdentifier("discovery-search-cities")
                    }
                }
                if session.citySearchHadNoResults {
                    Text("Keine passende Stadt gefunden. Suche eine konkrete Stadt.")
                        .schrift(.klein).foregroundStyle(ReiseStil.sekundaer)
                        .accessibilityIdentifier("discovery-city-no-results")
                }
                ForEach(session.cityCandidates) { city in
                    Button { task?.cancel(); task = Task { await session.selectCity(city) } } label: {
                        HStack {
                            Text("\(city.name), \(city.country)").schrift(.text).foregroundStyle(ReiseStil.tinte)
                            Spacer()
                            Image(systemName: "chevron.right").foregroundStyle(ReiseStil.sekundaer)
                        }
                        .frame(maxWidth: .infinity, minHeight: Stitch.Size.touch, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("discovery-city-\(city.qid)")
                }
            }
        }.stitchCard()
    }

    private var canSearchCities: Bool { !cityQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    private func startCitySearch(_ session: DiscoverySession) {
        task?.cancel()
        task = Task { await session.searchCities(cityQuery) }
    }

    @ViewBuilder private func phaseContent(_ session: DiscoverySession) -> some View {
        if let catalog = session.catalog {
            VStack(alignment: .leading, spacing: Stitch.Space.xxs) {
                Text("\(catalog.coverage.radiusMeters / 1_000) km um das bestätigte Zentrum von \(catalog.city.name) · \(session.matchingItemCount) passende Orte")
                    .schrift(.klein.semibold)
                if catalog.cacheStatus == .stale {
                    Label("Zwischengespeicherte Ergebnisse · Stand \(catalog.fetchedAt.formatted(date: .abbreviated, time: .omitted))", systemImage: "wifi.slash")
                        .schrift(.klein).foregroundStyle(ReiseStil.sekundaer)
                }
            }.accessibilityElement(children: .combine)
                .accessibilityIdentifier("discovery-catalog-summary")
        }
        switch session.phase {
        case .searchingCities: ProgressView("Städte werden gesucht …").schrift(.neben)
        case .loadingCatalog:
            VStack(alignment: .leading, spacing: Stitch.Space.s) {
                ProgressView("Orte werden geladen …").schrift(.neben)
                if session.catalog != nil { resultCards(session) }
            }
        case .needsInterests, .needsCity: EmptyView()
        case .cityChoices: Text("Bitte bestätige die passende Stadt.").schrift(.neben)
        case .failed(let error):
            VStack(alignment: .leading, spacing: Stitch.Space.xs) {
                Text(errorText(error)).schrift(.neben)
                Button("Erneut versuchen") { task?.cancel(); task = Task { await session.retry() } }
                    .buttonStyle(TextActionButton())
            }.stitchCard()
            if (session.catalog?.staleUntil ?? .distantPast) >= Date() {
                resultCards(session)
            }
        case .empty:
            VStack(alignment: .leading, spacing: Stitch.Space.s) {
                EmptyStateCard(symbol: "tray", title: "Keine passenden Orte",
                               message: "Für diese Themen gibt es in diesem Katalog keine passenden Orte.")
                if let error = session.lastRefreshError { Text(errorText(error)).schrift(.klein).foregroundStyle(ReiseStil.sekundaer) }
            }
        case .ready:
            resultCards(session)
            Button("Aktualisieren") { task?.cancel(); task = Task { await session.refresh() } }
                .buttonStyle(TextActionButton()).accessibilityIdentifier("discovery-refresh")
            if let error = session.lastRefreshError { Text(errorText(error)).schrift(.klein).foregroundStyle(ReiseStil.sekundaer) }
        }
    }

    @ViewBuilder private func resultCards(_ session: DiscoverySession) -> some View {
        ForEach(session.filteredItems) { item in discoveryCard(item, session: session) }
        if session.hasMore { Button("Weitere anzeigen") { session.showMore() }.buttonStyle(StitchButton(primary: false)).accessibilityIdentifier("discovery-more") }
    }

    private func discoveryCard(_ item: DiscoveryItem, session: DiscoverySession) -> some View {
        VStack(alignment: .leading, spacing: Stitch.Space.s) {
            Text(item.name)
                .schrift(.ort)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("discovery-item-\(item.qid)")
            if let description = item.description, !description.isEmpty { Text(description).schrift(.neben).foregroundStyle(ReiseStil.sekundaer) }
            Text(item.interests.filter(session.interests.contains).map(\.title).joined(separator: " · "))
                .schrift(.klein).foregroundStyle(Stitch.action)
            Text("Etwa \(item.distanceMeters.formatted()) m vom Stadtzentrum").schrift(.klein).foregroundStyle(ReiseStil.sekundaer)
            if let image = item.image {
                RemoteImage(url: image.imageURL) { phase in
                    switch phase {
                    case .empty:
                        ProgressView("Bild wird geladen …")
                            .schrift(.klein)
                            .frame(maxWidth: .infinity, minHeight: 150)
                            .background(ReiseStil.papier)
                    case .success(let picture):
                        picture.resizable().scaledToFill()
                            .frame(maxWidth: .infinity)
                            .frame(height: 150)
                            .clipped()
                    case .failure:
                        imagePlaceholder
                    @unknown default:
                        imagePlaceholder
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: Stitch.Radius.small, style: .continuous))
                .accessibilityLabel("Foto von \(item.name)")
            } else { imagePlaceholder }
            DisclosureGroup("Details") {
                VStack(alignment: .leading, spacing: Stitch.Space.s) {
                    let coordinate = CLLocationCoordinate2D(latitude: item.latitude, longitude: item.longitude)
                    if canShowMapTiles {
                        let region = MKCoordinateRegion(center: coordinate, span: MKCoordinateSpan(latitudeDelta: 0.012, longitudeDelta: 0.012))
                        Map(initialPosition: .region(region)) { Marker(item.name, coordinate: coordinate) }
                            .frame(height: 170).clipShape(RoundedRectangle(cornerRadius: Stitch.Radius.small, style: .continuous))
                            .accessibilityLabel("Karte mit der Lage von \(item.name)")
                    } else {
                        Link("In Apple Karten öffnen", destination: mapURL(for: item))
                            .buttonStyle(TextActionButton())
                    }
                    Text(item.wikipediaLanguageCount == 1 ? "Auf Wikipedia in einer Sprache beschrieben." : "Auf Wikipedia in \(item.wikipediaLanguageCount) Sprachen beschrieben.")
                        .schrift(.klein).foregroundStyle(ReiseStil.sekundaer)
                    if let image = item.image {
                        Text("Bildnachweis: \(image.credit) · \(image.licenseName)")
                            .schrift(.klein).foregroundStyle(ReiseStil.sekundaer)
                        Link("Bildquelle öffnen", destination: image.sourceURL).buttonStyle(TextActionButton())
                        Link("Lizenzdetails öffnen", destination: image.licenseURL).buttonStyle(TextActionButton())
                    } else {
                        Text("Für diesen Ort ist kein geprüftes Bild verfügbar.").schrift(.klein).foregroundStyle(ReiseStil.sekundaer)
                    }
                }.padding(.top, Stitch.Space.s)
            }
            let footerLayout = type.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: Stitch.Space.xs))
                : AnyLayout(HStackLayout(spacing: Stitch.Space.s))
            footerLayout {
                Link("Wikidata", destination: item.sourceURL)
                    .schrift(.klein.semibold)
                    .foregroundStyle(Stitch.action)
                    .frame(minWidth: Stitch.Size.touch, minHeight: Stitch.Size.touch, alignment: .leading)
                    .contentShape(Rectangle())
                if !type.isAccessibilitySize { Spacer(minLength: 0) }
                adoptionButton(store.discoveryAdoptionStatus(item), item: item)
            }
        }.stitchCard()
    }
    private var imagePlaceholder: some View {
        Label("Kein geprüftes Bild verfügbar", systemImage: "photo").schrift(.klein).foregroundStyle(ReiseStil.sekundaer)
            .frame(maxWidth: .infinity, minHeight: 72).background(ReiseStil.papier, in: RoundedRectangle(cornerRadius: Stitch.Radius.small, style: .continuous))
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
    @ViewBuilder private func adoptionButton(_ result: DiscoveryAdoptionResult?, item: DiscoveryItem) -> some View {
        switch result {
        case .alreadyPresent(_, let planned):
            Text(planned ? "Bereits geplant" : "Bereits in deinen Ideen")
                .schrift(.klein)
                .foregroundStyle(ReiseStil.sekundaer)
                .accessibilityIdentifier("discovery-existing-\(item.qid)")
        case .removed(let id):
            Button("Entfernt · wiederherstellen") { if store.restoreDiscoveryPlace(id: id) { message = "Ort wiederhergestellt." } }
                .buttonStyle(TextActionButton())
                .accessibilityIdentifier("discovery-restore-\(item.qid)")
        case .added:
            Label("In deinen Ideen", systemImage: "checkmark")
                .schrift(.klein.semibold)
                .foregroundStyle(Stitch.action)
        case .failed:
            let failedLayout = type.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: Stitch.Space.xxs))
                : AnyLayout(HStackLayout(spacing: Stitch.Space.xs))
            failedLayout {
                Text("Speichern fehlgeschlagen")
                    .schrift(.klein)
                    .foregroundStyle(Stitch.action)
                Button("Erneut versuchen") { showAdoptionFeedback(item) }
                    .buttonStyle(TextActionButton())
                    .accessibilityIdentifier("discovery-retry-\(item.qid)")
            }
        case nil:
            Button("Als Idee übernehmen") { showAdoptionFeedback(item) }
                .buttonStyle(TextActionButton())
                .accessibilityIdentifier("discovery-adopt-\(item.qid)")
        }
    }
    private func showAdoptionFeedback(_ item: DiscoveryItem) {
        switch store.adoptDiscoveryItem(item) {
        case .added: message = "Zu deinen Ideen hinzugefügt."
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

