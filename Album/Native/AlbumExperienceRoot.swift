import SwiftUI
import UIKit

/// The native Album shell. It keeps the existing store and support screens behind a small,
/// predictable router so only one sheet can be active at a time.
struct AlbumExperienceRoot: View {
    @Environment(TripLibrary.self) private var library
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var tripCardNamespace
    @State private var showingTrip = false
    @State private var section: NativeTripSection = .plan
    @State private var sheet: NativeSheet?
    @State private var readyTripsFor: UUID?
    @State private var assistantSession: AssistantSession?
    @State private var assistantPrompt: String?
    @State private var fanOpen = false
#if DEBUG && targetEnvironment(simulator)
    @State private var nativeShareSheet = false
#endif
    @State private var clipboardOffer = false
    @State private var offeredChangeCount = -1
    @State private var island = TageslichtIslandState()
    @State private var newIdeas = NewIdeaTracker()

    @Environment(\.isExampleTrip) private var isExampleTrip
    @Environment(\.createOwnTrip) private var createOwnTrip
    @AppStorage("album.myName") private var myName = ""
    @State private var openIdeas = 0
    /// Mitte der Reisekarte, aus der die offene Reise gewachsen ist.
    @State private var cardAnchor = UnitPoint.center

    /// Eine Reise wächst aus ihrer Karte und schrumpft beim Schließen dorthin zurück. Die Übersicht bleibt dahinter stehen.
    private var tripTransition: AnyTransition {
        guard !reduceMotion, library.activeStore != nil else { return .opacity }
        return .scale(scale: 0.55, anchor: cardAnchor).combined(with: .opacity)
    }

    /// Die alte Einzelkarte wird nur in expliziten Tests verwendet.
    private var legacyHomeFixture: Bool {
        #if DEBUG
        return ProcessInfo.processInfo.environment["ALBUM_LEGACY_HOME_QA"] == "1"
        #else
        return false
        #endif
    }

    private var explicitStartTab: Bool {
        #if DEBUG
        return ProcessInfo.processInfo.environment["ALBUM_START_TAB"] != nil
        #else
        return false
        #endif
    }

    init() {
        #if DEBUG
        if let raw = ProcessInfo.processInfo.environment["ALBUM_START_TAB"] {
            switch raw {
            case "Reise", "Plan", "Heute": _showingTrip = State(initialValue: true)
            case "Ideen": _showingTrip = State(initialValue: true); _section = State(initialValue: .ideas)
            case "Karte": _showingTrip = State(initialValue: true); _section = State(initialValue: .map)
            case "Album": _showingTrip = State(initialValue: true); _section = State(initialValue: .album)
            case "Gruppe": _showingTrip = State(initialValue: true)
            default: break
            }
        }
        #endif
    }

    private var overlayBlocked: Bool {
        #if DEBUG && targetEnvironment(simulator)
        if nativeShareSheet { return true }
        #endif
        return sheet != nil || fanOpen || island.storyPresented
    }

    var body: some View {
        ZStack {
            stage
                .environment(newIdeas)
                .id(library.activeID)
                .transition(tripTransition)
                .zIndex(library.activeStore == nil ? 0 : 1)
        }
        .background(Stitch.paper.ignoresSafeArea())
        .sheet(item: $sheet, onDismiss: {
            assistantSession?.cancel()
            assistantSession = nil
            assistantPrompt = nil
            if library.activeStore?.pendingExtraction != nil { showPendingExtraction() } else { showReadyTripsIfRequested() }
        }) { route in
            if let store = library.activeStore {
                Group {
                    switch route {
                    case .add(let place): PlaceEditor(place: place)
                    case .readyTrips: NativeDiscoveryView(startsWithTrips: true)
                    case .detail(let id): PlaceDetail(placeID: id)
                    case .documents: TripDocumentsView()
                    case .sharing where isExampleTrip, .name where isExampleTrip, .assistant where isExampleTrip && !AssistantService.isLocal:
                        exampleNotice
                    case .sharing: AlbumSettings()
                    case .name: NamePrompt()
                    case .extraction(let extraction): ExtractedTripSheet(extracted: extraction)
                    case .assistant:
                        if let assistantSession {
                            AssistantView(session: assistantSession,
                                          initialDraft: assistantPrompt == NativeFABAction.rainPrompt ? NativeFABAction.rainPrompt : "")
                                .task {
                                    guard let prompt = assistantPrompt else { return }
                                    assistantPrompt = nil
                                    if prompt != NativeFABAction.rainPrompt { assistantSession.send(prompt) }
                                }
                        } else {
                            ProgressView().task { self.assistantSession = AssistantSession(store: store) }
                        }
                    case .expenses: NativeExpensesView()
                    case .memories: NativeMemoriesView()
                    case .cameraMemories: NativeMemoriesView(startWithCamera: true)
                    case .recap: TripMemoriesView(openMap: { sheet = nil; section = .map })
                    case .collectionComposer: CollectionComposer()
                    case .addExpense: NativeExpensesView(startAdding: true)
                    case .editTrip(let focusDates):
                        TripCreateView(heading: "Reise bearbeiten", initial: store.data.trip, focusDates: focusDates) { title, destination, start, end in
                            var trip = store.data.trip
                            trip.title = title
                            // Eine Zeitzone aus alten Daten gilt nur für das alte Ziel, sonst stimmt „heute“ nicht.
                            if trip.destination != destination { trip.timeZoneIdentifier = nil }
                            trip.destination = destination
                            trip.startDate = start
                            trip.endDate = end
                            guard store.updateTrip(trip) else { return false }
                            library.refreshActiveEntry()
                            return true
                        }
                    }
                }
                .environment(store)
                .environment(newIdeas)
            }
        }
        .onAppear {
            if !explicitStartTab {
                showingTrip = library.activeStore != nil && !legacyHomeFixture
            }
            if let store = library.activeStore {
                if store.myName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { sheet = .name }
                if let extraction = store.pendingExtraction { sheet = .extraction(extraction) }
            }
            checkPasteboard()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { checkPasteboard() }
            if phase == .background { library.refreshActiveEntry() }
        }
        .onChange(of: library.activeID) { previousID, _ in
            // View-local assistant/discovery/sheet state must not leak across trips.
            assistantSession?.cancel()
            assistantSession = nil
            assistantPrompt = nil
            sheet = nil
            fanOpen = false
            clipboardOffer = false
            if previousID != nil {
                newIdeas = NewIdeaTracker()
                island = TageslichtIslandState()
                section = .plan
            }
            showingTrip = library.activeID != nil && !legacyHomeFixture
            if let extraction = library.activeStore?.pendingExtraction {
                sheet = .extraction(extraction)
                return
            }
            // Bei einer Einladung geht es weiter, sobald ihr Bildschirm zu ist.
            guard !library.isShowingInvitation else { return }
            guard let activeID = library.activeID,
                  let store = library.activeStore,
                  store.myName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  !explicitQAName else { showReadyTripsIfRequested(); return }
            // A library card can open a store while the create sheet is still
            // dismissing. Defer the prompt one turn so SwiftUI never stacks
            // two presentations; this also covers cold-start restore.
            Task { @MainActor in
                await Task.yield()
                guard library.activeID == activeID, library.activeStore != nil else { return }
                sheet = .name
            }
        }
        .onChange(of: library.activeStore?.pendingExtraction?.id) { _, id in
            // Ein PDF aus Mail oder Dateien landet auch in einer Reise, die schon offen ist. Ein offenes Blatt geht vor.
            if id != nil, sheet == nil { showPendingExtraction() }
        }
        .onChange(of: sheet?.id) { oldID, newID in
            if oldID == "extraction", newID == nil { library.activeStore?.pendingExtraction = nil }
        }
#if DEBUG && targetEnvironment(simulator)
        .sheet(isPresented: $nativeShareSheet) {
            NativeQAShareSheet(item: URL(string: "https://example.com/album-qa-share")!, onComplete: {
                library.activeStore?.drainShareQueue()
                nativeShareSheet = false
            })
        }
#endif
        .onChange(of: library.isShowingInvitation) { _, showing in
            if !showing { arriveFromInvitation() }
        }
        .readyTripsAfterCreate($readyTripsFor, sheet: $sheet, activeID: library.activeID)
        .onChange(of: newIdeas.order) { _, order in
            if !order.isEmpty { island.confirm("Idee hinzugefügt", identifier: "idea-added-toast") }
        }
    }

    private var stage: some View {
        ZStack(alignment: .bottom) {
            if let store = library.activeStore {
                if showingTrip || !legacyHomeFixture {
                    VStack(spacing: 0) {
                        // Auf der Reise zeigt die Fokuskarte denselben Halt, dort keine Pille.
                        // Auf Reise und Tag steht der Halt schon auf der Seite. Meldungen erscheinen unten über dem Dock.
                        TageslichtIsland(state: island, suppressed: overlayBlocked || clipboardOffer,
                                         showPreview: false, showStop: section != .plan && section != .day,
                                         showNotices: false)
                        if clipboardOffer && !overlayBlocked {
                            NativeClipboardNote(onPaste: pasteClipboard, onDismiss: { clipboardOffer = false })
                                .padding(.top, Stitch.Space.s)
                        }
                        NativeTripExperience(section: $section, sheet: $sheet,
                                             namespace: tripCardNamespace,
                                             onHome: { closeTrip() },
                                             onAssistant: { prompt in openAssistant(prompt) },
                                             onNativeShare: {
#if DEBUG && targetEnvironment(simulator)
                                                 nativeShareSheet = true
#endif
                                             },
                                             onFanOpenChanged: { fanOpen = $0 },
                                             noticesSuppressed: overlayBlocked || clipboardOffer)
                    }
                    .background(ReiseStil.papier.ignoresSafeArea(edges: .top))
                    .environment(island)
                    .environment(store)
                    .transition(reduceMotion ? .opacity : .asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .move(edge: .leading).combined(with: .opacity)))
                } else {
                    NativeHomeView(namespace: tripCardNamespace,
                                   openTrip: { withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.32)) { showingTrip = true } },
                                   openLibrary: { _ = library.showLibrary() })
                        .environment(store)
                        .transition(reduceMotion ? .opacity : .move(edge: .leading).combined(with: .opacity))
                }
            } else {
                VStack(spacing: 0) {
                    TripLibraryView()
                        .environment(\.reiseOeffnetVon, { cardAnchor = $0 })
                        .environment(\.showReadyTrips, { readyTripsFor = $0 })
                    if !library.entries.isEmpty {
                        TageslichtDock(selection: Binding(get: { .plan }, set: { target in
                            guard target != .plan, library.restoreLastOpenedTrip() else { return }
                            section = target
                        }), ideasCount: openIdeas)
                        .padding(.horizontal, Stitch.Space.page)
                        .padding(.vertical, TageslichtMetrics.dockAbstand)
                        .task(id: library.lastOpenedID) {
                            openIdeas = library.openIdeaCount(for: isExampleTrip ? "Du" : myName)
                        }
                    }
                }
                .background(ReiseStil.papier.ignoresSafeArea())
            }
        }
        .background(Stitch.paper.ignoresSafeArea())
    }

    /// Eingeladene landen direkt bei den Ideen, über die sie abstimmen können. Vorher fragt die App nach dem Namen.
    private func arriveFromInvitation() {
        guard let id = library.joinedInvitationID else { return }
        library.joinedInvitationID = nil
        guard id == library.activeID, let store = library.activeStore else { return }
        if !store.inbox.isEmpty { section = .ideas }
        guard store.myName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, !explicitQAName else { return }
        Task { @MainActor in
            // Erst die Einladung ganz schließen lassen, sonst verschluckt iOS das Blatt.
            try? await Task.sleep(for: .milliseconds(700))
            guard library.activeID == id, sheet == nil else { return }
            sheet = .name
        }
    }

    private func showPendingExtraction() {
        Task { @MainActor in
            await Task.yield()
            guard sheet == nil, let extraction = library.activeStore?.pendingExtraction else { return }
            sheet = .extraction(extraction)
        }
    }

    /// Nach „Los nach …“ öffnet die neue Reise ihre fertigen Reisen, nach einer offenen Namensfrage.
    private func showReadyTripsIfRequested() {
        Task { @MainActor in
            await Task.yield()
            guard sheet == nil, library.takeReadyTripsRequest() else { return }
            sheet = .readyTrips
        }
    }

    private var exampleNotice: some View {
        VStack(spacing: 0) {
            PlaceSheetHeader(title: "Beispielreise") { sheet = nil }
            ScrollView {
                VStack(alignment: .leading, spacing: Stitch.Space.m) {
                    Text(AssistantService.isLocal
                         ? "In der Beispielreise kannst du Ideen ausprobieren und mit der Reisehilfe planen. Zum Teilen brauchst du eine eigene Reise."
                         : "In der Beispielreise kannst du Ideen ausprobieren. Teilen und die Reisehilfe stehen dir in deinen eigenen Reisen zur Verfügung.")
                        .schrift(.text).foregroundStyle(ReiseStil.sekundaer)
                    VStack(spacing: Stitch.Space.xs) {
                        Button("Eigene Reise erstellen", systemImage: "plus") { sheet = nil; createOwnTrip() }
                            .buttonStyle(StitchButton(primary: true))
                            .accessibilityIdentifier("example-create-trip")
                        Button("Weiter umsehen") { sheet = nil }
                            .buttonStyle(TextActionButton())
                            .frame(maxWidth: .infinity)
                            .accessibilityIdentifier("example-continue")
                    }
                    .padding(.top, Stitch.Space.xs)
                }
                .padding(.horizontal, Stitch.Space.page)
                .padding(.top, Stitch.Space.xs)
                .padding(.bottom, Stitch.Space.page)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .background(ReiseStil.papier.ignoresSafeArea())
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private func closeTrip() {
        withAnimation(reduceMotion ? nil : .spring(response: 0.4, dampingFraction: 0.92)) {
            showingTrip = false
            _ = library.showLibrary()
        }
    }

    private var explicitQAName: Bool {
        #if DEBUG
        let value = ProcessInfo.processInfo.environment["ALBUM_MY_NAME"] ?? ""
        return !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        #else
        return false
        #endif
    }

    private func openAssistant(_ prompt: String? = nil) {
        guard let store = library.activeStore else { return }
        if isExampleTrip && !AssistantService.isLocal { sheet = .assistant; return }
        if assistantSession == nil { assistantSession = AssistantSession(store: store) }
        assistantPrompt = prompt
        sheet = .assistant
    }

    private func pasteClipboard() {
        guard let store = library.activeStore else { return }
        let board = UIPasteboard.general
        let raw = board.url?.absoluteString ?? board.string
        clipboardOffer = false
        // Kopiert wird oft Text mit einem Link darin, nicht nur der Link allein.
        guard let raw, let link = LinkValidation.url(raw) else {
            island.confirm("Kein Link in der Zwischenablage")
            return
        }
        sheet = .add(Place(title: "", sourceURL: link.absoluteString, author: store.me))
    }

    /// Looking at pasteboard metadata is permission safe. Contents are read only after the user taps Einfügen.
    private func checkPasteboard() {
        guard !isExampleTrip else { return }
        let board = UIPasteboard.general
        guard board.changeCount != offeredChangeCount, board.hasURLs || board.hasStrings else { return }
        let count = board.changeCount
        let tripID = library.activeID
        Task { @MainActor in
            guard let patterns = try? await board.detectedPatterns(for: [\.probableWebURL]), patterns.contains(\.probableWebURL) else { return }
            guard library.activeID == tripID, board.changeCount == count else { return }
            offeredChangeCount = count
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.28)) { clipboardOffer = true }
        }
    }
}

enum NativeTripSection: String, CaseIterable, Identifiable {
    case plan = "Reise", ideas = "Ideen", day = "Tag", album = "Album", map = "Karte"
    var id: String { rawValue }
    var accessibilityID: String {
        switch self {
        case .plan: "native-tab-plan"
        case .ideas: "native-tab-ideas"
        case .day: "native-tab-day"
        case .map: "native-tab-map"
        case .album: "native-tab-album"
        }
    }
    var icon: String {
        switch self {
        case .plan: "book.closed"
        case .ideas: "rectangle.portrait.on.rectangle.portrait.angled"
        case .day: "calendar.day.timeline.left"
        case .map: "map"
        case .album: "photo"
        }
    }
}

enum NativeSheet: Identifiable {
    case add(Place), readyTrips, detail(String), documents, sharing, name, extraction(ExtractedTrip), assistant, expenses, memories, cameraMemories, recap, collectionComposer, addExpense, editTrip(focusDates: Bool)
    var id: String {
        switch self {
        case .add(let place): "add-\(place.id)"
        case .readyTrips: "ready-trips"
        case .detail(let id): "detail-\(id)"
        case .documents: "documents"
        case .sharing: "sharing"
        case .name: "name"
        case .extraction: "extraction"
        case .assistant: "assistant"
        case .expenses: "expenses"
        case .memories: "memories"
        case .cameraMemories: "camera-memories"
        case .recap: "recap"
        case .collectionComposer: "collection-composer"
        case .addExpense: "add-expense"
        case .editTrip: "edit-trip"
        }
    }
}

private struct NativeClipboardNote: View {
    let onPaste: () -> Void
    let onDismiss: () -> Void
    @Environment(\.dynamicTypeSize) private var type

    var body: some View {
        let layout = type >= .xxLarge ? AnyLayout(VStackLayout(alignment: .leading, spacing: Stitch.Space.xs)) : AnyLayout(HStackLayout(spacing: Stitch.Space.xs))
        layout {
            Label("Link als Idee hinzufügen?", systemImage: "link")
                .schrift(.neben.semibold)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: Stitch.Space.xs) {
                Button("Einfügen", action: onPaste).buttonStyle(TextActionButton())
                Button(action: onDismiss) {
                    Image(systemName: "xmark")
                        .font(.system(size: 16, weight: .semibold))
                        .frame(width: Stitch.Size.touch, height: Stitch.Size.touch)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Link-Hinweis schließen")
            }
            .layoutPriority(1)
        }
        .padding(Stitch.Space.s)
        .background(Stitch.card, in: RoundedRectangle(cornerRadius: Stitch.Radius.card, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Stitch.Radius.card, style: .continuous).strokeBorder(Stitch.line))
        .stitchElevation(.floating)
        .padding(.horizontal, Stitch.Space.page)
    }
}

#if DEBUG && targetEnvironment(simulator)
private struct NativeQAShareSheet: UIViewControllerRepresentable {
    let item: URL
    let onComplete: () -> Void
    func makeUIViewController(context: Context) -> UIActivityViewController {
        let controller = UIActivityViewController(activityItems: [item], applicationActivities: nil)
        controller.completionWithItemsHandler = { _, _, _, _ in onComplete() }
        return controller
    }
    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
#endif
