import SwiftUI
import UIKit

@main struct AlbumApp: App {
#if DEBUG && targetEnvironment(simulator)
    private let nativeShareQA = ProcessInfo.processInfo.environment["ALBUM_QA_NATIVE_SHARE"] == "1"
#else
    private let nativeShareQA = false
#endif

    init() {
        // Ortsfotos bleiben zwischengespeichert, damit Karte und Liste auch mit schwachem Netz in Prag Bilder zeigen.
        URLCache.shared = URLCache(memoryCapacity: 20_000_000, diskCapacity: 100_000_000)
        AlbumSchrift.applyNavigationTitles()
    }
    @State private var library: TripLibrary = AlbumApp.makeLibrary()
    #if DEBUG
    @State private var examples: Beispielreisen?
    @State private var openedExamplesOnLaunch = false
    /// „Eigene Reise erstellen“ wartet, bis die Beispiele zu sind; zwei Blätter gleichzeitig gehen nicht.
    @State private var createAfterExamples = false
    @State private var createRequest = false

    private func showExamples() {
        do { examples = try Beispielreisen.make() }
        catch { library.error = "Die Beispielreisen konnten nicht geladen werden." }
    }
    #endif
    @State private var invitation: InvitationRequest?
    @State private var sharedPlaces: SharedPlacesRequest?
    @Environment(\.scenePhase) private var scenePhase
    /// Automatisierte und isolierte UI-Tests dürfen weder echte Daten synchronisieren noch Bilder nachladen.
    #if DEBUG
    private let isUnitTestHost = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    private let isIsolatedStoreTest = ProcessInfo.processInfo.environment["ALBUM_TEST_STORE"] != nil
    #else
    private let isUnitTestHost = false
    private let isIsolatedStoreTest = false
    #endif
    var body: some Scene {
        WindowGroup {
            AlbumExperienceRoot().modifier(TripDaylightHost()).environment(library)
                #if DEBUG
                .accessibilityHidden(examples != nil)
                .environment(\.openExamples, showExamples)
                .task {
                    if !openedExamplesOnLaunch, ProcessInfo.processInfo.arguments.contains("-AlbumBeispielreisen") {
                        openedExamplesOnLaunch = true
                        showExamples()
                    }
                }
                .environment(\.createRequest, $createRequest)
                .fullScreenCover(item: $examples, onDismiss: {
                    guard createAfterExamples else { return }
                    createAfterExamples = false
                    if library.activeStore != nil { _ = library.showLibrary() }
                    createRequest = true
                }) { preview in
                    AlbumExperienceRoot()
                        .modifier(TripDaylightHost())
                        .environment(preview.library)
                        .environment(\.isExampleTrip, true)
                        .environment(\.openExamples, { examples = nil })
                        .environment(\.createOwnTrip, { createAfterExamples = true; examples = nil })
                        .onDisappear { preview.close() }
                }
                .transformEnvironment(\._accessibilityReduceMotion) { value in
                    let isolatedStore = ProcessInfo.processInfo.environment["ALBUM_TEST_STORE"] != nil
                    if isolatedStore && ProcessInfo.processInfo.environment["ALBUM_QA_REDUCE_MOTION"] == "1" {
                        value = true
                    }
                }
                #endif
                .modifier(ConnectionWatcher {
                    if !isUnitTestHost && !isIsolatedStoreTest { library.activeStore?.connectionRestored() }
                })
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active {
                        ensureActiveTrip()
                        if let store = library.activeStore {
                            configureQA(store)
                            if nativeShareQA { store.publishShareContext(); store.drainShareQueue() }
                            else if !isUnitTestHost && !isIsolatedStoreTest { store.drainShareQueue() }
                            store.resumeAutomaticPhotoResolution()
                            if !isUnitTestHost && !isIsolatedStoreTest { Task { await store.sync(); await store.refreshPlaceImages(automatic: true) } }
                        }
                    } else if phase == .inactive || phase == .background {
                        library.activeStore?.pauseAutomaticPhotoResolution()
                        library.refreshActiveEntry()
                    }
                }
                .onChange(of: library.activeID) { _, _ in
                    guard let store = library.activeStore else { return }
                    configureQA(store)
                    store.resumeAutomaticPhotoResolution()
                    if !isUnitTestHost && !isIsolatedStoreTest {
                        Task {
                            await store.sync()
                            await store.refreshPlaceImages(automatic: true)
                        }
                    }
                }
                .onOpenURL { url in
                    if url.isFileURL && url.pathExtension.lowercased() == "pdf" {
                        if library.activeStore == nil { library.restoreLastOpenedTrip() }
                        do {
                            guard let store = library.activeStore else { library.error = "Lege zuerst eine Reise an. Danach kannst du das PDF hinzufügen."; return }
                            let id = UUID().uuidString
                            try store.importPDF(url, id: id)
                            if let doc = store.data.documents.first(where: { $0.id == id }) {
                                let extracted = store.extraction(from: doc)
                                // Auch ein leeres Ergebnis zeigen, sonst wirkt das Öffnen folgenlos.
                                store.pendingExtraction = extracted
                            }
                        } catch { library.error = error.localizedDescription }
                    } else if InvitationLink.token(from: url) != nil {
                        startInvitation(url)
                    } else if TripShareLink.isShareLink(url) {
                        openSharedPlaces(url)
                    }
                }
                // „Einladung öffnen“ in der Übersicht nimmt denselben Weg wie ein angetippter Link.
                .environment(\.openInvitation) { url in
                    if TripShareLink.isShareLink(url) { openSharedPlaces(url); return true }
                    guard InvitationLink.token(from: url) != nil else { return false }
                    startInvitation(url)
                    return true
                }
                .fullScreenCover(item: $invitation) { request in
                    InvitationMoment(request: request,
                                     onDone: { invitation = nil; library.isShowingInvitation = false },
                                     summaryProvider: invitationSummary)
                }
                .sheet(item: $sharedPlaces) { request in
                    SharedPlacesImportView(request: request, library: library) { sharedPlaces = nil }
                }
                .task {
                    // Neuere Liste angesagter Orte, höchstens einmal pro Woche. In Tests liefert live() nichts.
                    Task { await TrendCatalogUpdater.live()?.refreshIfDue() }
                    ensureActiveTrip()
                    guard let store = library.activeStore else { return }
                    configureQA(store)
#if DEBUG
                    if invitation == nil, let mode = ProcessInfo.processInfo.environment["ALBUM_DEMO_INVITE"] {
                        invitation = .demo(mode, sender: ProcessInfo.processInfo.environment["ALBUM_DEMO_SENDER"],
                                           destination: ProcessInfo.processInfo.environment["ALBUM_DEMO_DESTINATION"])
                    }
#endif
                    if nativeShareQA {
                        if ShareInbox().containerURL() == nil { library.error = "Native-Share-QA benötigt die App-Group group.de.privatealbum.prague." }
                        else { store.publishShareContext(); store.drainShareQueue() }
                    } else if !isUnitTestHost && !isIsolatedStoreTest { store.drainShareQueue() }
                    store.resumeAutomaticPhotoResolution()
                    if !isUnitTestHost && !isIsolatedStoreTest { await store.sync(); await store.refreshPlaceImages(automatic: true) }
                }
                .onChange(of: presentedError, initial: true) { _, message in
                    if message != nil { VordersteAnsicht.showMessage { takePresentedError() } }
                }
        }
    }

    private func startInvitation(_ url: URL) {
        guard !library.isManagingAccount else { return }
        let greeting = InvitationLink.greeting(from: url)
        VordersteAnsicht.closeSheets {
            library.isShowingInvitation = true
            invitation = InvitationRequest(sender: greeting.sender, destination: greeting.destination) {
                do {
                    library.joinedInvitationID = try await library.joinInvitation(url)
                    return nil
                } catch {
                    return "Das hat nicht geklappt. \(error.localizedDescription)"
                }
            }
        }
    }

    /// Ein Orte-Link übernimmt nie von selbst, er öffnet nur die Liste zum Bestätigen.
    private func openSharedPlaces(_ url: URL) {
        guard !library.isManagingAccount, invitation == nil else { return }
        guard let places = TripShareLink.places(from: url) else {
            library.error = "Dieser Link mit Orten ist unvollständig oder ungültig."
            return
        }
        VordersteAnsicht.closeSheets { sharedPlaces = SharedPlacesRequest(places: places) }
    }

    private func ensureActiveTrip() {
        guard !library.isManagingAccount, library.activeStore == nil else { return }
        #if DEBUG
        let environment = ProcessInfo.processInfo.environment
        if environment["ALBUM_TEST_STORE"] != nil, environment["ALBUM_LIBRARY_QA"] != "1" {
            if !library.restoreLastOpenedTrip(),
               let id = library.createBlankTrip(title: environment["ALBUM_DEMO_TITLE"] ?? "QA-Reise", destination: "Prag") {
                library.open(id)
            }
            return
        }
        #endif
        // Nur ein ausstehender Import darf die Reiseübersicht beim Start überspringen.
        if let context = library.shareInbox.loadContext(),
           let entry = library.entries.first(where: { $0.id == library.lastOpenedID && $0.albumID == context.albumID }),
           library.shareInbox.items().contains(where: { $0.tripKey == context.tripKey && $0.state == .pending }) {
            library.open(entry.id)
        } else {
            library.dropStaleShareContext()
        }
    }

    private static func makeLibrary() -> TripLibrary {
        #if DEBUG
        let environment = ProcessInfo.processInfo.environment
        let nativeShare = environment["ALBUM_QA_NATIVE_SHARE"] == "1"
        if environment["ALBUM_LIBRARY_QA"] == "1", environment["ALBUM_MY_NAME"] == nil {
            // Keep the opt-in fresh-library UI proof independent from a
            // previous simulator run's global onboarding preference.
            UserDefaults.standard.removeObject(forKey: "album.myName")
        }
        if environment["XCTestConfigurationFilePath"] != nil,
           environment["ALBUM_TEST_STORE"] == nil {
            let sandbox = FileManager.default.temporaryDirectory
                .appendingPathComponent("AlbumUnitLibrary-\(UUID().uuidString)", isDirectory: true)
            let legacy = sandbox.appendingPathComponent("Legacy", isDirectory: true)
            return TripLibrary(root: sandbox.appendingPathComponent("Library", isDirectory: true), legacyRoot: legacy,
                               shareInbox: ShareInbox(root: sandbox.appendingPathComponent("Share", isDirectory: true)))
        }
        if let slot = environment["ALBUM_TEST_STORE"], !nativeShare {
            let safeSlot = String(slot.filter { $0.isLetter || $0.isNumber || $0 == "-" || $0 == "_" })
            let shareRoot = FileManager.default.temporaryDirectory
                .appendingPathComponent("AlbumUITestShare-\(safeSlot)", isDirectory: true)
            return TripLibrary(shareInbox: ShareInbox(root: shareRoot))
        }
        #endif
        return TripLibrary()
    }

    private var presentedError: String? {
        library.error ?? library.activeStore?.error
    }

    private func takePresentedError() -> String? { library.takeError() ?? library.activeStore?.takeError() }

    private func invitationSummary() -> String {
        guard let store = library.activeStore else { return "Reise bereit" }
        let places = store.places.count
        let days = Set(store.places.compactMap(\.plannedDate)).count
        if !store.inbox.isEmpty { return store.inbox.count == 1 ? "1 Idee wartet auf deine Stimme" : "\(store.inbox.count) Ideen warten auf deine Stimme" }
        if places == 0 { return "Reise bereit" }
        return "\(places) \(places == 1 ? "Ort" : "Orte")" + (days > 0 ? " · \(days) \(days == 1 ? "Tag" : "Tage")" : "")
    }

    #if DEBUG
    private func configureQA(_ store: AlbumStore) {
        let environment = ProcessInfo.processInfo.environment
        // Debug builds are also installed on real devices; QA fixtures may only touch an isolated test store.
        guard environment["ALBUM_TEST_STORE"] != nil else { return }
        let root = store.root
        // The card-first shell is an explicit compatibility fixture for the
        // older native-port UI tests only. It is never created in a normal
        // install or by a user-created blank trip.
        let hasSpecializedFixture = ["ALBUM_GLOBAL_IMAGE_QA", "ALBUM_AUTO_PHOTO_QA", "ALBUM_AUTO_PHOTO_LIVE_QA", "ALBUM_LIVE_IMAGE_QA", "ALBUM_DISCOVERY_QA", "ALBUM_DISCOVERY_LIVE_QA"].contains { environment[$0] == "1" }
        let emptyPlacesFixture = environment["ALBUM_EMPTY_TEST_STORE"] == "1"
        if environment["ALBUM_TAGESLICHT_QA"] == "1", store.places.isEmpty {
            var trip = TripInfo.legacyPrague()
            trip.hotel = "Hotel an der Moldau"
            trip.flights = [FlightLeg(direction: .outbound, number: "EW4241", airline: "Eurowings",
                                      from: "Berlin", to: "Prag", date: "04.10.2026",
                                      departure: "08:10", arrival: "09:20")]
            _ = store.updateTrip(trip)
            let day = TripDay(rawValue: "2026-10-05")
            let examples: [(String, String?, Double?, Double?)] = [
                ("Karlsbrücke", "imgPhotoCharlesBridge", 50.0865, 14.4114),
                ("Altstädter Ring", "imgPhotoOldTown", 50.0875, 14.4213),
                ("Café Savoy", "imgThumbCafe", 50.0808, 14.4094),
                ("Letná", "imgPhotoLetna", 50.0966, 14.4165),
                ("Aussicht", nil, nil, nil)
            ]
            store.data.places = examples.enumerated().map { index, item in
                Place(id: "sun-\(index)", title: item.0, author: "Luke", image: item.1.map { .bundled(name: $0) },
                      lat: item.2, lng: item.3, franked: true, plannedDate: day, dayOrder: index)
            }
            _ = store.persist()
        }
        if environment["ALBUM_LIBRARY_QA"] != "1" && !emptyPlacesFixture && !hasSpecializedFixture && store.places.isEmpty {
            var trip = TripInfo.legacyPrague()
            trip.title = "Prag"
            _ = store.updateTrip(trip)
            store.data.places = Place.examples
            _ = store.persist()
        }
        if environment["ALBUM_GLOBAL_IMAGE_QA"] == "1" && store.places.isEmpty {
            var trip = store.data.trip; trip.title = "Japan"; trip.destination = "Tokyo"; _ = store.updateTrip(trip)
            store.data.places = [
                Place(id: "global-tokyo", title: "Tokyo Tower", category: "Sehenswert"),
                Place(id: "global-cafe", title: "Café Central", category: "Essen & Trinken"),
                Place(id: "global-ramen", title: "Ramen", category: "Essen & Trinken"),
                Place(id: "global-retry", title: "Tokyo Skytree", category: "Sehenswert")
            ]; _ = store.persist()
        }
        // configureQA läuft mehrfach. Nur einmal einsetzen, sonst fängt der Zähler jedes Mal wieder bei null an.
        if environment["ALBUM_GLOBAL_IMAGE_QA"] == "1", store.placeResolutionResolver == nil {
            var retryCount = 0
            store.placeResolutionResolver = { place, _ in
                let tokyo = PlaceResolutionCandidate(id: "qa-tokyo", title: place.title, address: "Tokyo, Japan", latitude: 35.6586, longitude: 139.7454, category: place.category)
                if place.id == "global-cafe" { return .needsReview([tokyo, PlaceResolutionCandidate(id: "qa-cafe-2", title: place.title, address: "Chiyoda, Tokyo, Japan", latitude: 35.68, longitude: 139.76, category: place.category)], .ambiguous) }
                if place.id == "global-ramen" { return .needsReview([], .genericConcept) }
                if place.id == "global-retry" { retryCount += 1; return retryCount == 1 ? .failed(retryable: true) : .resolved(tokyo) }
                return .resolved(tokyo)
            }
            store.placeImageSearchResolver = { place, _ in
                let fixtureURL = root.appendingPathComponent("qa-photo.png")
                if !FileManager.default.fileExists(atPath: fixtureURL.path), let bytes = UIImage(systemName: "photo")?.pngData() { try bytes.write(to: fixtureURL, options: .atomic) }
                return PlaceImageSearchResult(image: PlaceImage(imageURL: fixtureURL, sourceURL: URL(string: "https://commons.wikimedia.org/")!, credit: "Lokale Testaufnahme", provider: .wikimedia, licenseName: "CC0", licenseURL: nil, providerPlaceID: "qa-local", confidence: .verified, caption: place.title), candidates: [], selectionVersion: PlaceImageService.ranking)
            }
            // Im echten Betrieb startet das nach dem Abgleich, den es im Testspeicher nicht gibt.
            Task { await store.refreshPlaceImages(automatic: true) }
        }
        if environment["ALBUM_AUTO_PHOTO_QA"] == "1" {
            store.placeResolutionResolver = { place, _ in
                .resolved(PlaceResolutionCandidate(id: "auto-photo-qa", title: place.title, address: "Tokyo, Japan", latitude: 35.6586, longitude: 139.7454, category: place.category))
            }
            store.placeImageSearchResolver = { place, _ in
                let fixtureURL = root.appendingPathComponent("auto-photo-qa.png")
                if !FileManager.default.fileExists(atPath: fixtureURL.path), let bytes = UIImage(systemName: "photo.fill")?.pngData() { try bytes.write(to: fixtureURL, options: .atomic) }
                return PlaceImageSearchResult(image: PlaceImage(imageURL: fixtureURL, sourceURL: URL(string: "https://commons.wikimedia.org/wiki/Category:Tokyo_Tower")!, credit: "Automatisches Testfoto", provider: .wikimedia, licenseName: "CC0", licenseURL: nil, providerPlaceID: "auto-photo-qa", confidence: .verified, caption: place.title), candidates: [], selectionVersion: PlaceImageService.ranking)
            }
        }
        if environment["ALBUM_AUTO_PHOTO_LIVE_QA"] == "1" {
            store.data.trip.destination = "Prag"; _ = store.persist()
            store.placeResolutionResolver = { place, context in await PlaceResolver.resolve(place: place, context: context) }
            store.placeImageSearchResolver = { _, _ in PlaceImageSearchResult(image: nil, candidates: [], selectionVersion: PlaceImageService.ranking) }
            store.placeSourcePreviewResolver = { place, _ in await PlaceImageService.sourcePreview(for: place, allowNetworkFallback: true) }
        }
        if environment["ALBUM_LIVE_IMAGE_QA"] == "1" {
            if store.places.isEmpty {
                var trip = store.data.trip
                trip.title = "Japan · Bildtest"
                trip.destination = "Tokyo, Japan"
                _ = store.updateTrip(trip)
                store.data.places = [
                    Place(id: "live-tokyo", title: "Tokyo Tower", category: "Sehenswert", lat: 35.65858, lng: 139.74543),
                    Place(id: "live-sensoji", title: "Sensō-ji", category: "Sehenswert", lat: 35.7148, lng: 139.7967),
                    Place(id: "live-skytree", title: "Tokyo Skytree", category: "Sehenswert", lat: 35.7101, lng: 139.8107)
                ]
                _ = store.persist()
            }
            store.placeImageSearchResolver = { place, context in
                try await PlaceImageService.search(for: place, region: context.name,
                                                   languageCode: context.preferredLanguageCode)
            }
        }
        if environment["ALBUM_DISCOVERY_QA"] == "1" {
            if store.places.isEmpty {
                var trip = store.data.trip; trip.title = "Prag"; trip.destination = "Prag"; _ = store.updateTrip(trip)
                store.data.places = [Place(id: "existing-bridge", title: "Karlsbrücke", sourceURL: "https://www.wikidata.org/wiki/Q204871", category: "Sehenswert", lat: 50.0865, lng: 14.4114), Place(id: "removed-cathedral", title: "Veitsdom", sourceURL: "https://www.wikidata.org/wiki/Q5949", category: "Sehenswert", lat: 50.0909, lng: 14.4005, deleted: true)]
                _ = store.persist()
            }
            store.discoveryServiceOverride = DiscoveryQAFixtureService()
        }
    }
    #else
    private func configureQA(_ store: AlbumStore) {}
    #endif
}

/// SwiftUI zeigt an der Wurzel nichts, solange irgendwo ein Blatt offen ist. Meldungen und angetippte Links
/// brauchen aber immer eine sichtbare Antwort.
@MainActor private enum VordersteAnsicht {
    private static var root: UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let windows = (scenes.first { $0.activationState == .foregroundActive } ?? scenes.first)?.windows ?? []
        return (windows.first(where: \.isKeyWindow) ?? windows.first)?.rootViewController
    }

    private static var stack: [UIViewController] {
        var result: [UIViewController] = [], next = root?.presentedViewController
        while let controller = next { result.append(controller); next = controller.presentedViewController }
        return result
    }

    /// Zeigt die Meldung über allem, was gerade offen ist. `take` holt sie erst im letzten Moment ab,
    /// damit eine Ansicht sie vorher selbst zeigen kann.
    static func showMessage(_ take: @escaping () -> String?) {
        Task {
            // Ein Blatt, das gerade kommt oder geht, darf die Meldung nicht mitnehmen.
            for _ in 0..<40 where root == nil || stack.contains(where: { $0.isBeingPresented || $0.isBeingDismissed || $0 is UIAlertController }) {
                try? await Task.sleep(for: .milliseconds(100))
            }
            guard let top = stack.last ?? root, let message = take() else { return }
            let alert = UIAlertController(title: "Album", message: message, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "OK", style: .default))
            top.present(alert, animated: true)
        }
    }

    /// Macht den Platz für einen angetippten Link frei. Ein Formular mit ungespeicherten Eingaben bleibt offen,
    /// der Link folgt dann, sobald es zu ist.
    static func closeSheets(then show: @escaping () -> Void) {
        guard let root, let first = root.presentedViewController, !stack.contains(where: \.isModalInPresentation),
              !(first is UIAlertController) else { show(); return }
        root.dismiss(animated: true) { Task { show() } }
    }
}

#if DEBUG
private struct DiscoveryQAFixtureService: DiscoveryServiceProtocol {
    private var city: DiscoveryCity {
        DiscoveryCity(qid: "Q1085", name: "Prag", country: "Tschechien", latitude: 50.087, longitude: 14.421,
                      sourceURL: URL(string: "https://www.wikidata.org/wiki/Q1085")!)
    }
    func searchCities(query: String, languageCode: String) async throws -> [DiscoveryCity] { [city] }
    func catalog(cityQID: String, languageCode: String) async throws -> DiscoveryCatalog {
        let values: [(String, String, Double, Double, Int)] = [
            ("Q193369", "Prager Burg", 50.0908, 14.4006, 66),
            ("Q204871", "Karlsbrücke", 50.0865, 14.4114, 62),
            ("Q5949", "Veitsdom", 50.0909, 14.4005, 60)
        ]
        let items = values.map { qid, name, latitude, longitude, count in
            DiscoveryItem(qid: qid, name: name, description: "Lokaler Testvorschlag", latitude: latitude, longitude: longitude,
                          interests: [.architecture, .history], wikipediaLanguageCount: count,
                          sourceURL: URL(string: "https://www.wikidata.org/wiki/\(qid)")!, distanceMeters: 1000, image: nil)
        }
        let now = Date()
        return DiscoveryCatalog(protocolVersion: 1, catalogVersion: 1, rankingVersion: 1, city: city,
                                languageCode: "de", coverage: DiscoveryCoverage(kind: .radius, radiusMeters: 25000, label: "25 km um Prag"),
                                items: items, fetchedAt: now, expiresAt: now.addingTimeInterval(7 * 86400),
                                staleUntil: now.addingTimeInterval(30 * 86400), cacheStatus: .fresh)
    }
}
#endif
