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
    private var trendCity: TrendCity? { TrendCatalog.bundled?.city(for: destination) }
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
                        if let trendCity, let catalog = TrendCatalog.bundled {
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
            .navigationTitle("Orte vorschlagen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Fertig") { dismiss() }.accessibilityIdentifier("discovery-close") } }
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
        Text("Wähle ein oder mehrere Themen für eure Reise. Die Orte stammen aus Wikidata und Wikipedia.")
            .font(.subheadline).foregroundStyle(ReiseStil.sekundaer)
        if let discovery {
            interests(discovery)
            if !discovery.interests.isEmpty {
                cityPicker(discovery)
                phaseContent(discovery)
            }
        } else { ProgressView("Vorschläge werden vorbereitet …") }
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
        (TrendCatalog.bundled?.cities.map(\.name) ?? []).formatted(.list(type: .and).locale(Locale(identifier: "de_DE")))
    }

    private func interests(_ session: DiscoverySession) -> some View {
        VStack(alignment: .leading, spacing: Stitch.Space.s) {
            Text("Was interessiert dich?").font(.headline)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: type >= .xxLarge ? 1 : 2), alignment: .leading, spacing: 8) {
                ForEach(DiscoveryInterest.allCases) { interest in
                    let selected = session.interests.contains(interest)
                    Button {
                        var next = session.interests
                        if selected { next.remove(interest) } else { next.insert(interest) }
                        session.saveInterests(next)
                    } label: {
                        Label(interest.title, systemImage: selected ? "checkmark.circle.fill" : "circle")
                            .font(Stitch.Face.footnote.weight(.semibold))
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(10)
                            .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                            .foregroundStyle(selected ? ReiseStil.papier : ReiseStil.tinte)
                            .background(selected ? ReiseStil.tinte : ReiseStil.papier, in: RoundedRectangle(cornerRadius: 16))
                    }.buttonStyle(.plain)
                        .accessibilityIdentifier("discovery-interest-\(interest.rawValue)")
                        .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
            Button("Alle Themen") { session.saveInterests(Set(DiscoveryInterest.allCases)) }
                .font(.caption.weight(.semibold))
                .frame(minHeight: Stitch.Size.touch, alignment: .leading)
        }.stitchCard()
    }

    private func cityPicker(_ session: DiscoverySession) -> some View {
        VStack(alignment: .leading, spacing: Stitch.Space.s) {
            Text("Welche Stadt besucht ihr?").font(.headline)
            if let city = session.selectedCity {
                let layout = type >= .xxLarge ? AnyLayout(VStackLayout(alignment: .leading, spacing: Stitch.Space.xs)) : AnyLayout(HStackLayout())
                layout {
                    Label("\(city.name), \(city.country)", systemImage: "mappin.and.ellipse")
                    if type < .xxLarge { Spacer() }
                    Button("Ändern") { session.clearCity() }.buttonStyle(TextActionButton())
                }
            } else {
                // Bei großer Schrift steht das Feld über dem Knopf, damit beides die Breite behält.
                let searchRow = type.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: Stitch.Space.xs))
                    : AnyLayout(HStackLayout(spacing: Stitch.Space.xs))
                searchRow {
                    TextField("Stadt suchen", text: $cityQuery).textInputAutocapitalization(.words)
                        .submitLabel(.search)
                        .onSubmit { if canSearchCities { startCitySearch(session) } }
                        .accessibilityIdentifier("discovery-city-query")
                    Button("Suchen") { startCitySearch(session) }
                        .disabled(!canSearchCities)
                        .frame(minHeight: Stitch.Size.touch)
                        .accessibilityIdentifier("discovery-search-cities")
                }
                if session.citySearchHadNoResults {
                    Text("Keine passende Stadt gefunden. Suche eine konkrete Stadt.")
                        .font(.caption).foregroundStyle(ReiseStil.sekundaer)
                        .accessibilityIdentifier("discovery-city-no-results")
                }
                ForEach(session.cityCandidates) { city in
                    Button { task?.cancel(); task = Task { await session.selectCity(city) } } label: {
                        HStack { Text("\(city.name), \(city.country)"); Spacer(); Image(systemName: "chevron.right") }
                    }.accessibilityIdentifier("discovery-city-\(city.qid)")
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
            VStack(alignment: .leading, spacing: 4) {
                Text("\(catalog.coverage.radiusMeters / 1_000) km um das bestätigte Zentrum von \(catalog.city.name) · \(session.matchingItemCount) passende Orte")
                    .font(.caption.weight(.semibold))
                if catalog.cacheStatus == .stale {
                    Label("Zwischengespeicherte Ergebnisse · Stand \(catalog.fetchedAt.formatted(date: .abbreviated, time: .omitted))", systemImage: "wifi.slash")
                        .font(.caption).foregroundStyle(ReiseStil.sekundaer)
                }
            }.accessibilityElement(children: .combine)
                .accessibilityIdentifier("discovery-catalog-summary")
        }
        switch session.phase {
        case .searchingCities: ProgressView("Städte werden gesucht …")
        case .loadingCatalog:
            VStack(alignment: .leading, spacing: Stitch.Space.s) {
                ProgressView("Orte werden geladen …")
                if session.catalog != nil { resultCards(session) }
            }
        case .needsInterests, .needsCity: EmptyView()
        case .cityChoices: Text("Bitte bestätige die passende Stadt.").font(.subheadline)
        case .failed(let error):
            VStack(alignment: .leading, spacing: 8) {
                Text(errorText(error)).font(.subheadline)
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
                if let error = session.lastRefreshError { Text(errorText(error)).font(.caption).foregroundStyle(ReiseStil.sekundaer) }
            }
        case .ready:
            resultCards(session)
            Button("Aktualisieren") { task?.cancel(); task = Task { await session.refresh() } }
                .buttonStyle(TextActionButton()).accessibilityIdentifier("discovery-refresh")
            if let error = session.lastRefreshError { Text(errorText(error)).font(.caption).foregroundStyle(ReiseStil.sekundaer) }
        }
    }

    @ViewBuilder private func resultCards(_ session: DiscoverySession) -> some View {
        ForEach(session.filteredItems) { item in discoveryCard(item, session: session) }
        if session.hasMore { Button("Weitere anzeigen") { session.showMore() }.buttonStyle(StitchButton(primary: false)).accessibilityIdentifier("discovery-more") }
    }

    private func discoveryCard(_ item: DiscoveryItem, session: DiscoverySession) -> some View {
        VStack(alignment: .leading, spacing: Stitch.Space.s) {
            Text(item.name)
                .font(Stitch.Face.place(26, relativeTo: .title2))
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("discovery-item-\(item.qid)")
            if let description = item.description, !description.isEmpty { Text(description).font(.subheadline).foregroundStyle(ReiseStil.sekundaer) }
            Text(item.interests.filter(session.interests.contains).map(\.title).joined(separator: " · "))
                .font(.caption.weight(.medium)).foregroundStyle(Stitch.action)
            Text("Etwa \(item.distanceMeters.formatted()) m vom Stadtzentrum").font(.caption).foregroundStyle(ReiseStil.sekundaer)
            if let image = item.image {
                AsyncImage(url: image.imageURL) { phase in
                    switch phase {
                    case .empty:
                        ProgressView("Bild wird geladen …").frame(maxWidth: .infinity, minHeight: 150)
                    case .success(let picture):
                        picture.resizable().scaledToFill().frame(height: 150).clipped()
                    case .failure:
                        imagePlaceholder
                    @unknown default:
                        imagePlaceholder
                    }
                }
            } else { imagePlaceholder }
            DisclosureGroup("Details") {
                VStack(alignment: .leading, spacing: Stitch.Space.s) {
                    let coordinate = CLLocationCoordinate2D(latitude: item.latitude, longitude: item.longitude)
                    if canShowMapTiles {
                        let region = MKCoordinateRegion(center: coordinate, span: MKCoordinateSpan(latitudeDelta: 0.012, longitudeDelta: 0.012))
                        Map(initialPosition: .region(region)) { Marker(item.name, coordinate: coordinate) }
                            .frame(height: 170).clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .accessibilityLabel("Karte mit der Lage von \(item.name)")
                    } else {
                        Link("In Apple Karten öffnen", destination: mapURL(for: item))
                            .buttonStyle(TextActionButton())
                    }
                    Text(item.wikipediaLanguageCount == 1 ? "Auf Wikipedia in einer Sprache beschrieben." : "Auf Wikipedia in \(item.wikipediaLanguageCount) Sprachen beschrieben.")
                        .font(.caption).foregroundStyle(ReiseStil.sekundaer)
                    if let image = item.image {
                        Text("Bildnachweis: \(image.credit) · \(image.licenseName)")
                            .font(.caption2).foregroundStyle(ReiseStil.sekundaer)
                        Link("Bildquelle öffnen", destination: image.sourceURL).buttonStyle(TextActionButton())
                        Link("Lizenzdetails öffnen", destination: image.licenseURL).buttonStyle(TextActionButton())
                    } else {
                        Text("Für diesen Ort ist kein geprüftes Bild verfügbar.").font(.caption).foregroundStyle(ReiseStil.sekundaer)
                    }
                }.padding(.top, Stitch.Space.s)
            }
            HStack {
                Link("Wikidata", destination: item.sourceURL).font(.caption)
                Spacer()
                adoptionButton(store.discoveryAdoptionStatus(item), item: item)
            }
        }.stitchCard()
    }
    private var imagePlaceholder: some View {
        Label("Kein geprüftes Bild verfügbar", systemImage: "photo").font(.caption).foregroundStyle(ReiseStil.sekundaer)
            .frame(maxWidth: .infinity, minHeight: 72).background(ReiseStil.papier, in: RoundedRectangle(cornerRadius: 10))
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
        case .alreadyPresent(_, let planned): Text(planned ? "Bereits geplant" : "Bereits in euren Ideen").font(.caption).accessibilityIdentifier("discovery-existing-\(item.qid)")
        case .removed(let id): Button("Entfernt · wiederherstellen") { if store.restoreDiscoveryPlace(id: id) { message = "Ort wiederhergestellt." } }.accessibilityIdentifier("discovery-restore-\(item.qid)")
        case .added: Label("In euren Ideen", systemImage: "checkmark").font(.caption.weight(.semibold))
        case .failed: Text("Speichern fehlgeschlagen").font(.caption)
        case nil: Button("Als Idee übernehmen") { showAdoptionFeedback(item) }.font(.caption.weight(.semibold)).frame(minHeight: Stitch.Size.touch).accessibilityIdentifier("discovery-adopt-\(item.qid)")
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

