import SwiftUI

/// The trip switcher is deliberately independent from an opened trip store.
/// It only renders the library index; opening a card is the point at which a
/// store is created and injected into the native experience.
/// Startet den Beitritt mit einem Einladungslink; `false`, wenn der Link keiner ist.
extension EnvironmentValues {
    @Entry var openInvitation: (URL) -> Bool = { _ in false }
}

struct TripLibraryView: View {
    @Environment(TripLibrary.self) private var library
    @Environment(\.openInvitation) private var openInvitation
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var invitationError: String?
    @State private var showingCreate = false
    @State private var museum = false
    @State private var museumSelection: UUID?
    @State private var removalRequest: TripLibraryEntry?
    let namespace: Namespace.ID
    let openTrip: (UUID) -> Void

    private struct Journey: Identifiable {
        let entry: TripLibraryEntry
        let calendar: TripCalendar
        var id: UUID { entry.id }
        var name: String { entry.destination?.nilIfEmpty ?? entry.title }
        var period: String {
            calendar.rangeLabel(wideMonth: true, includeYear: true) ?? "Zeitraum offen"
        }
        var chapter: String {
            switch calendar.phase {
            case .during: return "Unterwegs"
            case .before: return "Demnächst"
            case .after: return "Erinnerungen"
            case nil: return "In Planung"
            }
        }
        var rank: Int {
            switch calendar.phase {
            case .during: 0
            case .before: 1
            case nil: 2
            case .after: 3
            }
        }
    }

    private var journeys: [Journey] {
        library.entries.map { entry in
            var info = TripInfo()
            info.startDate = entry.startDate
            info.endDate = entry.endDate
            return Journey(entry: entry, calendar: TripCalendar(trip: info))
        }.sorted { a, b in
            if a.rank != b.rank { return a.rank < b.rank }
            if let lhs = a.entry.startDate, let rhs = b.entry.startDate, lhs != rhs {
                return a.calendar.phase == .after ? lhs > rhs : lhs < rhs
            }
            return a.entry.createdAt > b.entry.createdAt
        }
    }

    var body: some View {
        NavigationStack {
            GeometryReader { frame in
                ScrollView {
                    VStack(alignment: .leading, spacing: Stitch.Space.l) {
                        if let error = library.error {
                            Label(error, systemImage: "exclamationmark.circle")
                                .font(Stitch.Face.subheadline).foregroundStyle(Stitch.warning)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        if library.entries.isEmpty {
                            welcome(height: frame.size.height + frame.safeAreaInsets.top + frame.safeAreaInsets.bottom)
                        } else {
                            shelf(height: frame.size.height)
                        }
                    }
                    .frame(maxWidth: 620)
                    .padding(.horizontal, library.entries.isEmpty ? 0 : Stitch.Space.page)
                    .frame(maxWidth: .infinity)
                }
                .scrollIndicators(.hidden)
                .scrollBounceBehavior(.basedOnSize)
                .ignoresSafeArea(edges: library.entries.isEmpty && library.error == nil ? .top : [])
                .background(Stitch.paper.ignoresSafeArea())
            }
            .navigationBarHidden(true)
        }
        .sheet(isPresented: $showingCreate) {
            TripCreateView { title, destination, startDate, endDate in
                guard let id = library.createBlankTrip(title: title, destination: destination,
                                                       startDate: startDate, endDate: endDate) else { return false }
                return library.open(id)
            }
            .environment(library)
        }
        .sheet(isPresented: $museum, onDismiss: {
            if let id = museumSelection {
                museumSelection = nil
                openTrip(id)
            }
        }) {
            TripMuseum { museumSelection = $0 }.environment(library)
        }
        .tripRemoval(request: $removalRequest)
    }

    private func welcome(height: CGFloat) -> some View {
        VStack(spacing: 0) {
            JournalWelcome()
                .frame(height: max(360, min(740, height * 0.63)))
            VStack(alignment: .leading, spacing: 0) {
                Text("Wohin geht’s?")
                    .font(Stitch.Face.display(37)).tracking(-1.6)
                    .minimumScaleFactor(0.8)
                    .accessibilityAddTraits(.isHeader)
                Text("Ein Ort für eure Pläne, Lieblingsorte und die Geschichten von unterwegs.")
                    .font(Stitch.Face.body).lineSpacing(2).foregroundStyle(Stitch.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 3)
                    .accessibilityLabel("Noch keine Reise")
                    .accessibilityValue("Ein Ort für eure Pläne, Lieblingsorte und die Geschichten von unterwegs.")
                Button { showingCreate = true } label: {
                    HStack {
                        Text("Reise erstellen").font(Stitch.Face.headline)
                        Spacer()
                        Image(systemName: "arrow.up.right").font(.title3.bold())
                    }
                    .foregroundStyle(Stitch.midnight)
                    .padding(.horizontal, 23).frame(minHeight: 58)
                    .background(Stitch.sun, in: Capsule())
                    .contentShape(Capsule())
                }
                .buttonStyle(JournalPress())
                .accessibilityIdentifier("library-create-trip-empty")
                .padding(.top, 22)
                invitationPaste.frame(maxWidth: .infinity).padding(.top, 10)
            }
            .padding(.horizontal, 24)
            .padding(.top, 27).padding(.bottom, 16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Stitch.paper, in: TicketEdge())
            .padding(.top, -12)
        }
        .foregroundStyle(Stitch.ink)
    }

    private func shelf(height: CGFloat) -> some View {
        let albums = journeys
        let groups = Dictionary(grouping: albums.dropFirst(), by: \.rank)
        return VStack(alignment: .leading, spacing: Stitch.Space.xl) {
            HStack(alignment: .center, spacing: Stitch.Space.m) {
                VStack(alignment: .leading, spacing: Stitch.Space.xs) {
                    Button { museum = true } label: {
                        Label("Reisemuseum", systemImage: "building.columns")
                            .font(Stitch.Face.subheadline.weight(.bold)).frame(minHeight: 44)
                    }
                    .buttonStyle(JournalPress())
                    .foregroundStyle(Stitch.action)
                    .accessibilityIdentifier("library-museum")
                    Text("Deine Reisen").font(Stitch.Face.display()).tracking(-0.9)
                        .accessibilityAddTraits(.isHeader)
                }
                Spacer(minLength: Stitch.Space.s)
                Button { showingCreate = true } label: {
                    Image(systemName: "plus").font(.title3.weight(.semibold))
                        .frame(width: 46, height: 46)
                        .foregroundStyle(Stitch.onAction)
                        .background(Stitch.actionFill, in: Circle())
                }
                .buttonStyle(JournalPress())
                .accessibilityLabel("Neue Reise").accessibilityIdentifier("library-create-trip")
            }
            if let first = albums.first {
                VStack(spacing: -14) {
                    rackRail.allowsHitTesting(false).zIndex(1)
                    heroPoster(first, featuredHeight: max(288, min(440, height * 0.5)))
                }
            }
            if !groups.isEmpty {
                VStack(alignment: .leading, spacing: Stitch.Space.l) {
                    ForEach(groups.keys.sorted(), id: \.self) { rank in
                        if let rows = groups[rank], let title = rows.first?.chapter {
                            VStack(alignment: .leading, spacing: Stitch.Space.xs) {
                                Text(title == albums.first?.chapter ? "Weitere Reisen" : title)
                                    .font(Stitch.Face.section).accessibilityAddTraits(.isHeader)
                                VStack(spacing: Stitch.Space.xs) {
                                    ForEach(rows) { journey in
                                        rackRow(journey)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
        .foregroundStyle(Stitch.ink)
        .padding(.top, Stitch.Space.m)
        .padding(.bottom, Stitch.Space.chapter)
    }

    private var rackRail: some View {
        ZStack(alignment: .top) {
            Capsule().fill(Stitch.actionFill).frame(height: 6).padding(.horizontal, 22)
            HStack {
                RoundedRectangle(cornerRadius: 1.5, style: .continuous).fill(Stitch.actionFill).frame(width: 8, height: 18)
                Spacer()
                RoundedRectangle(cornerRadius: 1.5, style: .continuous).fill(Stitch.actionFill).frame(width: 8, height: 18)
            }
            .padding(.horizontal, 40)
            .padding(.top, 3)
        }
        .frame(height: 22, alignment: .top)
        .accessibilityHidden(true)
    }

    @ViewBuilder private func cover(_ journey: Journey) -> some View {
        Group {
            if let photo = library.cover(for: journey.entry) {
                AlbumPhoto(asset: photo.asset, root: photo.root, thumbnailWidth: 960)
            } else {
                JournalCover(seed: journey.name)
            }
        }
        .matchedGeometryEffect(id: Optional(journey.id), in: namespace)
        .accessibilityHidden(true)
    }

    private func heroPoster(_ journey: Journey, featuredHeight: CGFloat) -> some View {
        let entry = journey.entry
        let ink = posterInk(journey)
        let photoHeight = max(176, min(268, featuredHeight * 0.58))
        let stub = ticketStub(journey)
        return tripControl(journey) {
            VStack(spacing: 0) {
                Rectangle().fill(Stitch.signal).frame(height: 7)
                cover(journey)
                    .frame(maxWidth: .infinity)
                    .frame(height: photoHeight)
                    .clipped()
                HStack(alignment: .center, spacing: 0) {
                    VStack(alignment: .leading, spacing: Stitch.Space.xs) {
                        HStack(alignment: .firstTextBaseline) {
                            JournalEyebrow(journey.chapter).lineLimit(1).minimumScaleFactor(0.7)
                            Spacer(minLength: Stitch.Space.xs)
                            if stub == nil { posterArrow(ink) }
                        }
                        if let days = journey.calendar.daysUntilStart, days > 0 {
                            Text(days == 1 ? "Morgen" : "In \(days) Tagen")
                                .font(Stitch.Face.caption.weight(.semibold))
                                .foregroundStyle(ink.chipInk)
                                .padding(.horizontal, Stitch.Space.xs)
                                .padding(.vertical, Stitch.Space.xxs)
                                .background(ink.chip, in: Capsule())
                        }
                        Text(journey.name).font(Stitch.Face.display(40)).tracking(-1.1)
                            .lineLimit(3).minimumScaleFactor(0.68)
                        if journey.name != entry.title {
                            Text(entry.title).font(Stitch.Face.body).opacity(0.82).lineLimit(2)
                        }
                        Text(entry.unavailableReason ?? journey.period)
                            .font(Stitch.Face.subheadline)
                            .foregroundStyle(entry.unavailableReason == nil ? ink.ink : Stitch.warning)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .multilineTextAlignment(.leading)
                    .padding(Stitch.Space.m)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if let stub {
                        VStack(spacing: Stitch.Space.xxs) {
                            posterArrow(ink)
                            Text(stub.year).font(Stitch.Face.display(18)).monospacedDigit()
                            if let span = stub.span {
                                Text(span).font(Stitch.Face.caption).tracking(0.4)
                                    .multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.8)
                            }
                        }
                        .padding(.horizontal, Stitch.Space.s)
                        .padding(.vertical, Stitch.Space.m)
                        .frame(minWidth: 76)
                        .overlay(alignment: .leading) { TicketDots(color: ink.ink.opacity(0.42)) }
                    }
                }
                .foregroundStyle(ink.ink)
                .background(ink.fill)
                .overlay(alignment: .top) {
                    PerforationLine(color: ink.ink.opacity(0.38))
                        .padding(.horizontal, Stitch.Space.m)
                        .padding(.top, Stitch.Space.xs)
                        .accessibilityHidden(true)
                }
            }
            .background(Stitch.card)
            .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 4, style: .continuous).strokeBorder(Stitch.line, lineWidth: 1)
            }
            .contentShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
            .stitchElevation(.object)
        }
    }

    private func rackRow(_ journey: Journey) -> some View {
        let entry = journey.entry
        return tripControl(journey) {
            HStack(spacing: Stitch.Space.s) {
                cover(journey)
                    .frame(width: 46, height: 58)
                    .clipped()
                    .padding(3)
                    .background(spine(journey))
                    .padding(.leading, Stitch.Space.xs)
                VStack(alignment: .leading, spacing: 2) {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: Stitch.Space.xs) {
                            rowChapter(journey)
                            rowWhen(journey)
                        }
                        VStack(alignment: .leading, spacing: 1) {
                            rowChapter(journey)
                            rowWhen(journey)
                        }
                    }
                    Text(journey.name).font(Stitch.Face.place(20)).lineLimit(2)
                    if journey.name != entry.title {
                        Text(entry.title).font(Stitch.Face.footnote).foregroundStyle(Stitch.inkSoft).lineLimit(1)
                    }
                    Text(entry.unavailableReason ?? journey.period)
                        .font(Stitch.Face.footnote)
                        .foregroundStyle(entry.unavailableReason == nil ? Stitch.inkSoft : Stitch.warning)
                        .lineLimit(2)
                }
                .multilineTextAlignment(.leading)
                .padding(.vertical, Stitch.Space.s)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Stitch.inkSoft)
                    .padding(.trailing, Stitch.Space.s)
                    .accessibilityHidden(true)
            }
            .frame(minHeight: 68)
            .background(Stitch.card)
            .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 4, style: .continuous).strokeBorder(Stitch.line, lineWidth: 1)
            }
            .contentShape(Rectangle())
            .stitchElevation(.pinned)
        }
    }

    private func tripControl<Label: View>(_ journey: Journey, @ViewBuilder label: () -> Label) -> some View {
        let entry = journey.entry
        return Button {
            withAnimation(reduceMotion ? Stitch.Motion.reducedFade : Stitch.Motion.page) { openTrip(entry.id) }
        } label: {
            label()
        }
        .buttonStyle(PosterPress())
        .contextMenu {
            Button("Reise löschen", systemImage: "trash", role: .destructive) { removalRequest = entry }
                .accessibilityIdentifier("library-trip-delete")
        }
        .accessibilityIdentifier("library-trip-\(entry.id.uuidString)")
        .accessibilityLabel("\(journey.name), \(entry.unavailableReason ?? journey.period), öffnen")
    }

    private struct PosterInk {
        var fill: Color
        var ink: Color
        var chip: Color
        var chipInk: Color
    }

    private func posterInk(_ journey: Journey) -> PosterInk {
        if journey.entry.unavailableReason != nil {
            return PosterInk(fill: Stitch.card, ink: Stitch.ink, chip: Stitch.actionFill, chipInk: Stitch.onAction)
        }
        switch journey.calendar.phase {
        case .during:
            return PosterInk(fill: Stitch.sun, ink: Stitch.Stamp.ink, chip: Stitch.actionFill, chipInk: Stitch.onAction)
        case .before:
            return PosterInk(fill: Stitch.actionFill, ink: Stitch.onAction, chip: Stitch.sun, chipInk: Stitch.Stamp.ink)
        case .after:
            return PosterInk(fill: Stitch.card, ink: Stitch.ink, chip: Stitch.actionFill, chipInk: Stitch.onAction)
        case nil:
            return PosterInk(fill: Stitch.card, ink: Stitch.ink, chip: Stitch.actionFill, chipInk: Stitch.onAction)
        }
    }

    private func posterArrow(_ ink: PosterInk) -> some View {
        Image(systemName: "arrow.up.right")
            .font(.footnote.weight(.bold))
            .foregroundStyle(ink.chipInk)
            .frame(width: 32, height: 32)
            .background(ink.chip, in: Circle())
            .accessibilityHidden(true)
    }

    private func rowChapter(_ journey: Journey) -> some View {
        JournalEyebrow(journey.chapter)
            .foregroundStyle(Stitch.inkSoft)
            .lineLimit(1)
            .minimumScaleFactor(0.75)
    }

    @ViewBuilder private func rowWhen(_ journey: Journey) -> some View {
        if let days = journey.calendar.daysUntilStart, days > 0 {
            Text(days == 1 ? "Morgen" : "In \(days) Tagen")
                .font(Stitch.Face.caption.weight(.semibold))
                .foregroundStyle(Stitch.ink)
                .lineLimit(1)
        }
    }

    private func spine(_ journey: Journey) -> Color {
        if journey.entry.unavailableReason != nil { return Stitch.warning }
        switch journey.calendar.phase {
        case .during: return Stitch.signal
        case .before: return Stitch.sun
        case .after: return Stitch.inkSoft
        case nil: return Stitch.actionFill
        }
    }

    private func ticketStub(_ journey: Journey) -> (year: String, span: String?)? {
        guard let start = journey.entry.startDate else { return nil }
        let count = journey.calendar.days.count
        let span: String? = count == 0 ? nil : (count == 1 ? "1 TAG" : "\(count) TAGE")
        return (String(start.rawValue.prefix(4)), span)
    }

    /// Einladung aus der Zwischenablage: Apples Einfügen-Knopf liest sie ohne Nachfrage, weil man selbst tippt.
    private var invitationPaste: some View {
        VStack(spacing: Stitch.Space.xs) {
            HStack(spacing: 8) {
                Text("Einladungslink?")
                    .font(Stitch.Face.footnote).foregroundStyle(Stitch.inkSoft)
                PasteButton(payloadType: String.self) { strings in
                    let text = strings.first?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                    Task { @MainActor in
                        if let url = URL(string: text), openInvitation(url) { invitationError = nil }
                        else { invitationError = "Das ist kein Einladungslink. Kopiere den Link aus der Einladung und versuch es noch einmal." }
                    }
                }
                .labelStyle(.titleAndIcon)
                .buttonBorderShape(.capsule)
                .tint(Stitch.action)
                .accessibilityIdentifier("library-paste-invitation")
            }
            if let invitationError {
                Text(invitationError).font(Stitch.Face.footnote).foregroundStyle(Stitch.warning)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("library-invitation-error")
            }
        }
        .padding(.top, Stitch.Space.xs)
    }

}

struct TripCreateView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var title = ""
    @State private var destination = ""
    @State private var saveError: String?
    @State private var confirmDiscard = false
    let onSave: (String, String?, TripDay?, TripDay?) -> Bool
    /// „Neue Reise“ oder „Reise bearbeiten“; beim Bearbeiten startet das Formular mit den Werten der Reise.
    var heading = "Neue Reise"
    @State private var includeDates = false
    @State private var startDate = Date()
    @State private var endDate = Calendar.current.date(byAdding: .day, value: 4, to: Date()) ?? Date()
    private let initialTitle: String
    private let initialDestination: String
    private let initialIncludesDates: Bool
    /// Beim Anlegen reicht das Ziel; ein eigener Name ist erst beim Bearbeiten nötig.
    private let editing: Bool

    init(heading: String = "Neue Reise", initial: TripInfo? = nil, focusDates: Bool = false,
         onSave: @escaping (String, String?, TripDay?, TripDay?) -> Bool) {
        self.heading = heading
        self.onSave = onSave
        let calendar = initial.map { TripCalendar(trip: $0) }
        let start = initial?.startDate.flatMap { calendar?.date(for: $0) }
        let end = initial?.endDate.flatMap { calendar?.date(for: $0) }
        initialTitle = initial?.title ?? ""
        initialDestination = initial?.destination ?? ""
        initialIncludesDates = start != nil && end != nil
        editing = initial != nil
        _title = State(initialValue: initialTitle)
        _destination = State(initialValue: initialDestination)
        // Neue Reisen fragen den Zeitraum gleich ab; „Weiß ich noch nicht“ ist eine bewusste Wahl.
        _includeDates = State(initialValue: initial == nil || initialIncludesDates || focusDates)
        if let start { _startDate = State(initialValue: start) }
        if let end { _endDate = State(initialValue: end) }
    }

    private var hasChanges: Bool {
        title != initialTitle || destination != initialDestination || (editing && includeDates != initialIncludesDates)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 0) {
                    VStack(spacing: 0) {
                        Rectangle().fill(Stitch.signal).frame(height: 7)
                        JournalCover(seed: posterSeed)
                            .frame(height: 168)
                            .frame(maxWidth: .infinity)
                            .clipped()
                    }
                    .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: Stitch.Space.l) {
                        VStack(alignment: .leading, spacing: Stitch.Space.xs) {
                            HStack(spacing: Stitch.Space.xs) {
                                Capsule().fill(Stitch.signal).frame(width: 18, height: 4)
                                Text("FAHRKARTE").font(Stitch.Face.caption).tracking(1.8)
                            }
                            Text(posterSeed)
                                .font(Stitch.Face.display(34)).tracking(-1.2)
                                .lineLimit(2).minimumScaleFactor(0.72)
                        }
                        .foregroundStyle(Stitch.ink)
                        .accessibilityHidden(true)
                        ticketFields
                        if let saveError {
                            Text(saveError).font(Stitch.Face.footnote).foregroundStyle(Stitch.warning)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(.horizontal, Stitch.Space.l)
                    .padding(.top, 28)
                    .padding(.bottom, Stitch.Space.xl)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Stitch.paper, in: TicketEdge())
                    .padding(.top, -22)
                }
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Stitch.paper.ignoresSafeArea())
            .navigationTitle(heading)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(Stitch.paper, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { if hasChanges { confirmDiscard = true } else { dismiss() } }.accessibilityIdentifier("trip-create-cancel") }
                ToolbarItem(placement: .confirmationAction) {
                    Button(action: commitTrip) {
                        Text("Speichern")
                            .font(Stitch.Face.subheadline.weight(.semibold))
                            .foregroundStyle(Stitch.midnight)
                            .padding(.horizontal, Stitch.Space.s)
                            .padding(.vertical, 6)
                            .background(Stitch.sun, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .disabled((editing ? title : destination).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .accessibilityIdentifier("trip-create-save")
                }
            }
            .discardGuard(hasChanges: hasChanges, isPresented: $confirmDiscard) { dismiss() }
        }
    }

    private var posterSeed: String {
        let place = destination.trimmingCharacters(in: .whitespacesAndNewlines)
        if !place.isEmpty { return place }
        let name = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if !name.isEmpty { return name }
        return heading
    }

    private var ticketFields: some View {
        VStack(alignment: .leading, spacing: Stitch.Space.m) {
            VStack(alignment: .leading, spacing: Stitch.Space.s) {
                if editing {
                    TextField("Name der Reise", text: $title)
                        .font(Stitch.Face.body)
                        .frame(minHeight: Stitch.Size.touch)
                        .accessibilityIdentifier("trip-create-title")
                    PerforationLine()
                }
                HStack(spacing: Stitch.Space.s) {
                    Image(systemName: "mappin.and.ellipse")
                        .font(.title2).foregroundStyle(Stitch.inkSoft).accessibilityHidden(true)
                    TextField(editing ? "Ziel" : "Wohin geht's?", text: $destination)
                        .font(editing ? Stitch.Face.body : Stitch.Face.title(24))
                        .textContentType(.addressCity)
                        .accessibilityIdentifier("trip-create-destination")
                }
                .frame(minHeight: editing ? Stitch.Size.touch : 64)
            }
            .textFieldStyle(.plain)
            PerforationLine()
            VStack(alignment: .leading, spacing: Stitch.Space.s) {
                Text("Zeitraum").font(Stitch.Face.section).accessibilityAddTraits(.isHeader)
                Picker("Zeitraum", selection: $includeDates) {
                    Text("Mit Daten").tag(true)
                    Text("Weiß ich noch nicht").tag(false)
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("trip-create-dates-toggle")
                if includeDates {
                    DatePicker("Von", selection: $startDate, displayedComponents: .date).datePickerStyle(.compact)
                    DatePicker("Bis", selection: $endDate, in: startDate..., displayedComponents: .date).datePickerStyle(.compact)
                }
            }
            .tint(Stitch.actionFill)
            .animation(reduceMotion ? nil : Stitch.Motion.panel, value: includeDates)
        }
    }

    private func commitTrip() {
        let cleanDestination = destination.trimmingCharacters(in: .whitespacesAndNewlines)
        // Beim Anlegen wird das Ziel zum Namen; umbenennen geht über „Reise bearbeiten“.
        let cleanTitle = editing ? title.trimmingCharacters(in: .whitespacesAndNewlines) : cleanDestination
        guard !cleanTitle.isEmpty else { saveError = editing ? "Gib der Reise einen Namen." : "Wohin geht's?"; return }
        let start: TripDay?
        let end: TripDay?
        if includeDates {
            guard startDate <= endDate, let parsedStart = tripDay(startDate), let parsedEnd = tripDay(endDate) else {
                saveError = "Prüfe den Reisezeitraum."
                return
            }
            start = parsedStart
            end = parsedEnd
        } else {
            start = nil
            end = nil
        }
        guard onSave(cleanTitle, cleanDestination.isEmpty ? nil : cleanDestination, start, end) else {
            saveError = "Die Reise konnte nicht gespeichert werden."
            return
        }
        dismiss()
    }

    private func tripDay(_ date: Date) -> TripDay? {
        let formatter = DateFormatter()
        formatter.calendar = Calendar.current
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = Calendar.current.timeZone
        formatter.dateFormat = "yyyy-MM-dd"
        return TripDay(rawValue: formatter.string(from: date))
    }
}

/// Löschen oder Verlassen einer Reise – derselbe Ablauf aus der Übersicht und aus der geöffneten Reise:
/// Art klären (nur Gerät, für alle, verlassen), nachfragen, dann erst Server, danach Gerät.
private struct TripRemovalFlow: ViewModifier {
    @Environment(TripLibrary.self) private var library
    @Binding var request: TripLibraryEntry?
    @State private var pendingRemoval: PendingRemoval?

    private struct PendingRemoval { let entry: TripLibraryEntry; let kind: TripLibrary.Removal }

    func body(content: Content) -> some View {
        content
            .onChange(of: request?.id) { _, id in
                guard id != nil, let entry = request else { return }
                request = nil
                prepareRemoval(entry)
            }
            .alert(pendingRemoval.map(title) ?? "",
                   isPresented: Binding(get: { pendingRemoval != nil }, set: { if !$0 { pendingRemoval = nil } }),
                   presenting: pendingRemoval) { pending in
                Button(confirmLabel(pending.kind), role: .destructive) { remove(pending) }
                Button("Abbrechen", role: .cancel) {}
            } message: { pending in
                Text(message(pending.kind))
            }
    }

    private func name(of entry: TripLibraryEntry) -> String { entry.destination?.nilIfEmpty ?? entry.title }

    private func prepareRemoval(_ entry: TripLibraryEntry) {
        Task {
            do { pendingRemoval = PendingRemoval(entry: entry, kind: try await library.removal(for: entry.id)) }
            catch { library.error = "Für eine geteilte Reise braucht das Löschen eine Internetverbindung. Bitte versuch es gleich noch einmal." }
        }
    }

    private func remove(_ pending: PendingRemoval) {
        Task {
            do { try await library.remove(pending.entry.id, as: pending.kind) }
            catch { library.error = "„\(name(of: pending.entry))“ wurde nicht gelöscht. Prüfe deine Internetverbindung und versuch es noch einmal." }
        }
    }

    private func title(_ pending: PendingRemoval) -> String {
        switch pending.kind {
        case .deviceOnly: "„\(name(of: pending.entry))“ löschen?"
        case .deleteForEveryone: "„\(name(of: pending.entry))“ für alle löschen?"
        case .leave: "„\(name(of: pending.entry))“ verlassen?"
        }
    }

    private func confirmLabel(_ kind: TripLibrary.Removal) -> String {
        switch kind {
        case .deviceOnly: "Löschen"
        case .deleteForEveryone: "Für alle löschen"
        case .leave: "Verlassen"
        }
    }

    private func message(_ kind: TripLibrary.Removal) -> String {
        switch kind {
        case .deviceOnly: "Pläne, Ideen, Unterlagen und Erinnerungen dieser Reise verschwinden von diesem iPhone."
        case .deleteForEveryone: "Die Reise verschwindet für alle Mitreisenden, mit allen Fotos und Unterlagen. Das lässt sich nicht rückgängig machen."
        case .leave: "Die Reise verschwindet von diesem iPhone. Die anderen behalten sie."
        }
    }

}

private struct PosterPress: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.94 : 1)
            .scaleEffect(!reduceMotion && configuration.isPressed ? 0.985 : 1)
            .animation(reduceMotion ? nil : Stitch.Motion.press, value: configuration.isPressed)
    }
}

private struct TicketDots: View {
    var color: Color

    var body: some View {
        Canvas { context, size in
            var y: CGFloat = 1
            while y < size.height {
                let dot = CGRect(x: (size.width - 3) / 2, y: y, width: 3, height: 3)
                context.fill(Path(ellipseIn: dot), with: .color(color))
                y += 7
            }
        }
        .frame(width: 8)
        .accessibilityHidden(true)
    }
}

extension View {
    func tripRemoval(request: Binding<TripLibraryEntry?>) -> some View { modifier(TripRemovalFlow(request: request)) }
}
