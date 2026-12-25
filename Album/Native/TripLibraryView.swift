import SwiftUI

/// The trip switcher is deliberately independent from an opened trip store.
/// It only renders the library index; opening a card is the point at which a
/// store is created and injected into the native experience.
/// Startet den Beitritt mit einem Einladungslink; `false`, wenn der Link keiner ist.
extension EnvironmentValues {
    @Entry var isExampleTrip = false
    #if DEBUG
    @Entry var openExamples: () -> Void = {}
    #endif
    @Entry var openInvitation: (URL) -> Bool = { _ in false }
}

struct TripLibraryView: View {
    @Environment(\.dynamicTypeSize) private var type
    @Environment(TripLibrary.self) private var library
    @Environment(\.openInvitation) private var openInvitation
    @Environment(\.showReadyTrips) private var showReadyTrips
    @Environment(\.isExampleTrip) private var isExampleTrip
    #if DEBUG
    @Environment(\.openExamples) private var openExamples
    #endif
    @AppStorage("album.myName") private var myName = ""
    @State private var invitationError: String?
    @State private var showingCreate = false
    @State private var showingProfile = false
    @State private var removalRequest: TripLibraryEntry?

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                overview
                if !isExampleTrip {
                    let empty = library.entries.isEmpty
                    Button(empty ? "Reise erstellen" : "Neue Reise", systemImage: "plus") { showingCreate = true }
                        .buttonStyle(StitchButton(primary: true))
                        .accessibilityIdentifier(empty ? "library-create-trip-empty" : "library-create-trip")
                        .padding(.horizontal, Stitch.Space.page)
                        .padding(.top, Stitch.Space.xs)
                        .padding(.bottom, empty ? Stitch.Space.m : Stitch.Space.xs)
                }
            }
            .background(ReiseStil.papier.ignoresSafeArea())
            .navigationBarHidden(true)
        }
        .sheet(isPresented: $showingProfile) {
            ProfilSheet().environment(library)
        }
        .sheet(isPresented: $showingCreate) {
            TripCreateView { title, destination, startDate, endDate in
                guard let id = library.createBlankTrip(title: title, destination: destination,
                                                       startDate: startDate, endDate: endDate) else { return false }
                return library.open(id)
            }
            .onReadyCity { if let id = library.activeID { showReadyTrips(id) } }
            .environment(library)
        }
        .tripRemoval(request: $removalRequest)
        // TripLibrary loads its index during initialization and refreshes it
        // after every create/open/background transition; avoid constructing a
        // second store merely to redraw this cache view.
    }

    private var overview: some View {
        GeometryReader { viewport in
            ScrollView {
                VStack(alignment: .leading, spacing: isExampleTrip ? Stitch.Space.m : Stitch.Space.l) {
                    VStack(alignment: .leading, spacing: isExampleTrip ? Stitch.Space.xxs : Stitch.Space.xs) {
                        HStack(spacing: Stitch.Space.s) {
                            Text("Reisen").font(ReiseStil.titel).tracking(-1.9).foregroundStyle(ReiseStil.tinte)
                                .accessibilityAddTraits(.isHeader)
                            Spacer(minLength: 0)
                            if isExampleTrip { travelerMarks } else { profileButton }
                        }
                        if !library.entries.isEmpty {
                            let row = type >= .xxLarge ? AnyLayout(VStackLayout(alignment: .leading, spacing: Stitch.Space.xxs)) : AnyLayout(HStackLayout(spacing: Stitch.Space.xs))
                            row {
                                Text(travelerSubtitle).font(Stitch.Face.subheadline).foregroundStyle(ReiseStil.sekundaer)
                                    .fixedSize(horizontal: false, vertical: true)
                                #if DEBUG
                                if isExampleTrip {
                                    if type < .xxLarge { Spacer(minLength: 0) }
                                    Button(action: openExamples) {
                                        Text("Beispiele beenden")
                                            .font(Stitch.Face.footnote.weight(.semibold))
                                            .foregroundStyle(ReiseStil.link)
                                            .frame(minHeight: Stitch.Size.touch)
                                            .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                    .layoutPriority(1)
                                        .accessibilityIdentifier("library-examples-close")
                                }
                                #endif
                            }
                        } else {
                            Text("Noch keine Reise").font(Stitch.Face.subheadline).foregroundStyle(ReiseStil.sekundaer)
                        }
                    }
                    .padding(.top, Stitch.Space.xxs)

                    if let error = library.error {
                        HStack(alignment: .top, spacing: Stitch.Space.s) {
                            Image(systemName: "exclamationmark.circle").foregroundStyle(Stitch.action)
                            Text(error)
                                .font(Stitch.Face.footnote)
                                .foregroundStyle(Stitch.ink)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .stitchCard(.pinned, padding: Stitch.Space.s)
                    }

                    if library.entries.isEmpty {
                        #if DEBUG
                        Button(action: openExamples) {
                            firstCover(title: "Prag", subtitle: "Beispielreisen ansehen", destination: "Prag")
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Beispielreisen ansehen")
                        .accessibilityIdentifier("library-examples")
                        #else
                        firstCover(title: "Wohin geht’s?", subtitle: "Plane deine erste Reise", destination: "See")
                        #endif
                    } else {
                        LazyVStack(spacing: 14) {
                            ForEach(library.entries) { entry in
                                tripCard(entry)
                            }
                        }
                    }
                    if !isExampleTrip {
                        Spacer(minLength: 0)
                        #if DEBUG
                        if !library.entries.isEmpty {
                            Button("Beispielreisen ansehen", systemImage: "book.pages", action: openExamples)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(ReiseStil.link)
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .accessibilityIdentifier("library-examples")
                        }
                        #endif
                        SurpriseLink()
                        invitationPaste
                    }
                }
                .padding(.horizontal, Stitch.Space.page)
                .padding(.top, Stitch.Space.xs)
                .padding(.bottom, isExampleTrip ? Stitch.Space.xxl : Stitch.Space.xs)
                .frame(minHeight: viewport.size.height, alignment: .top)
            }
            .scrollIndicators(.hidden)
        }
    }

    /// Profil mit Darstellung, Papierkorb und Konto. Auch bei leerer Übersicht erreichbar.
    private var profileButton: some View {
        Button { showingProfile = true } label: {
            Group {
                if library.entries.isEmpty {
                    Image(systemName: "person.crop.circle")
                        .font(.title2.weight(.medium))
                        .foregroundStyle(ReiseStil.tinte)
                } else {
                    travelerMarks
                }
            }
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Profil")
        .accessibilityHint("Darstellung, Papierkorb und Konto")
        .accessibilityIdentifier("library-profile")
    }

    /// Einladung aus der Zwischenablage: Apples Einfügen-Knopf liest sie ohne Nachfrage, weil man selbst tippt.
    private var invitationPaste: some View {
        let row = type >= .xxLarge ? AnyLayout(VStackLayout(spacing: Stitch.Space.xs))
                                   : AnyLayout(HStackLayout(spacing: Stitch.Space.s))
        return VStack(spacing: Stitch.Space.xs) {
            row {
                Text("Einladungslink")
                    .font(Stitch.Face.subheadline)
                    .foregroundStyle(ReiseStil.sekundaer)
                PasteButton(payloadType: String.self) { strings in
                    let text = strings.first?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                    Task { @MainActor in
                        if let url = URL(string: text), openInvitation(url) { invitationError = nil }
                        else { invitationError = "Das ist kein Einladungslink. Kopiere den Link aus der Einladung und versuch es noch einmal." }
                    }
                }
                .labelStyle(.titleAndIcon)
                .buttonBorderShape(.capsule)
                .tint(Stitch.ink)
                .accessibilityIdentifier("library-paste-invitation")
                .frame(minHeight: Stitch.Size.touch)
            }
            if let invitationError {
                Text(invitationError).font(Stitch.Face.footnote).foregroundStyle(Stitch.action)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("library-invitation-error")
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
    }

    private var countLine: String {
        library.entries.count == 1 ? "1 Reise" : "\(library.entries.count) Reisen"
    }

    private var companions: [String] {
        let travelers = library.entries.first { $0.id == library.lastOpenedID }?.travelers ?? []
        return ReiseInitialen.companions(travelers, me: isExampleTrip ? "Du" : myName)
    }

    private var travelerSubtitle: String {
        let names = companions
        guard let last = names.last else { return countLine }
        if names.count > 2 { return "Mit \(names[0]), \(names[1]) und \(names.count - 2) weiteren" }
        return "Mit " + (names.count == 1 ? last : "\(names[0]) und \(last)")
    }

    @ViewBuilder private var travelerMarks: some View {
        if !library.entries.isEmpty { ReiseInitialen(names: companions) }
    }

    private func firstCover(title: String, subtitle: String, destination: String) -> some View {
        ZStack(alignment: .bottomLeading) {
                Color.clear.aspectRatio(1.65, contentMode: .fit)
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(title).font(ReiseStil.ort).tracking(-0.8).minimumScaleFactor(0.7)
                        Text(subtitle).font(.subheadline.weight(.medium))
                    }
                    Spacer()
                    #if DEBUG
                    Image(systemName: "chevron.right").font(.caption.bold())
                        .frame(width: 30, height: 30)
                        .background(.white.opacity(0.25), in: Circle())
                        .overlay(Circle().strokeBorder(.white.opacity(0.4)))
                    #endif
                }
                .foregroundStyle(.white)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .padding(Stitch.Space.page)
        }
        .background { ReiseMotiv(destination: destination) }
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .circular))
    }

    private func tripCard(_ entry: TripLibraryEntry) -> some View {
        let current = entry.id == library.lastOpenedID
        let destination = entry.destination?.nilIfEmpty ?? entry.title
        let customTitle = entry.title.localizedCaseInsensitiveCompare(destination) == .orderedSame ? nil : entry.title.nilIfEmpty
        let date = period(entry)
        return Button {
            _ = library.open(entry.id)
        } label: {
            ZStack(alignment: .bottomLeading) {
                Color.clear.aspectRatio(2, contentMode: .fit)
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(destination).font(ReiseStil.ort).tracking(-0.8).lineLimit(type.isAccessibilitySize ? nil : 2).minimumScaleFactor(0.8)
                        if let customTitle { Text(customTitle).font(.subheadline.weight(.semibold)).lineLimit(2) }
                        Text(date).font(.custom("Inter", size: 13, relativeTo: .footnote).weight(.medium))
                    }
                    .multilineTextAlignment(.leading)
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.35), radius: 5, y: 1)
                    Spacer(minLength: 4)
                    Image(systemName: current ? "checkmark" : "chevron.right")
                        .font(.system(size: current ? 13 : 11, weight: .medium))
                        .foregroundStyle(current ? Color(white: 0.09) : .white)
                        .frame(width: 29, height: 29)
                        .background {
                            if current { Circle().fill(.white) }
                            else { Circle().fill(.ultraThinMaterial).environment(\.colorScheme, .dark) }
                        }
                        .overlay(Circle().strokeBorder(.white.opacity(0.28)))
                        .padding(.bottom, 4)
                }
                .fixedSize(horizontal: false, vertical: true)
                .padding(.leading, Stitch.Space.page).padding(.trailing, Stitch.Space.m).padding(.vertical, Stitch.Space.m)
            }
            .background { ReiseMotiv(destination: destination) }
            .clipShape(RoundedRectangle(cornerRadius: 26, style: .circular))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(current ? "Zuletzt geöffnet" : "")
        .contextMenu {
            if !isExampleTrip {
                Button("Reise löschen", systemImage: "trash", role: .destructive) { removalRequest = entry }
                    .accessibilityIdentifier("library-trip-delete")
            }
        }
        .accessibilityIdentifier("library-trip-\(entry.id.uuidString)")
        .accessibilityLabel([destination, customTitle, date, "öffnen"].compactMap { $0 }.joined(separator: ", "))
    }

    private func period(_ entry: TripLibraryEntry) -> String {
        guard let start = entry.startDate, let end = entry.endDate else { return "Zeitraum offen" }
        var trip = TripInfo()
        trip.startDate = start
        trip.endDate = end
        let repeated = library.entries.contains {
            $0.id != entry.id && ($0.destination ?? $0.title).localizedCaseInsensitiveCompare(entry.destination ?? entry.title) == .orderedSame
        }
        return ReiseStil.zeitraum(trip, includeYear: repeated) ?? "Zeitraum prüfen"
    }
}

private struct ProfilSheet: View {
    @Environment(TripLibrary.self) private var library
    @Environment(\.dismiss) private var dismiss
    @State private var confirmingPurge = false
    @AppStorage("album.myName") private var myName = ""
    @AppStorage(TageslichtAppearance.key) private var appearance: TageslichtAppearance = .automatic

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Stitch.Space.l) {
                    HStack(alignment: .center, spacing: 14) {
                        Text(myName.nilIfEmpty.map { String($0.prefix(1)).uppercased() } ?? "Du")
                            .font(Stitch.Face.headline)
                            .frame(width: 56, height: 56)
                            .foregroundStyle(ReiseStil.papier)
                            .background(ReiseStil.tinte, in: Circle())
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(myName.nilIfEmpty ?? "Dein Profil").font(Stitch.Face.title(28)).tracking(-1)
                            Text(library.entries.count == 1 ? "1 Reise" : "\(library.entries.count) Reisen")
                                .font(Stitch.Face.subheadline).foregroundStyle(ReiseStil.sekundaer)
                        }
                    }
                    if let error = library.error {
                        Text(error).font(.footnote).foregroundStyle(Stitch.action)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Darstellung").font(Stitch.Face.headline).foregroundStyle(ReiseStil.tinte)
                            Text(appearance.title).font(Stitch.Face.subheadline).foregroundStyle(ReiseStil.sekundaer)
                        }
                        Spacer()
                        TageslichtAppearanceMenu()
                    }
                    .stitchCard(.flat, padding: 18)
                    if library.hasDiscardedTrips {
                        VStack(alignment: .leading, spacing: Stitch.Space.s) {
                            Text("Papierkorb").font(.headline).foregroundStyle(ReiseStil.tinte)
                                .accessibilityAddTraits(.isHeader)
                            Text("Entfernte Reisekopien bleiben hier, bis du den Papierkorb leerst.")
                                .font(.footnote).foregroundStyle(ReiseStil.sekundaer)
                            Button("Papierkorb leeren", systemImage: "trash", role: .destructive) {
                                confirmingPurge = true
                            }
                            .frame(minHeight: 44)
                            .accessibilityIdentifier("library-empty-trash")
                        }
                        .stitchCard(.flat, padding: 18)
                    }
                    VStack(alignment: .leading, spacing: Stitch.Space.s) {
                        Text("Konto").font(.headline).foregroundStyle(ReiseStil.tinte)
                            .accessibilityAddTraits(.isHeader)
                        Button {
                            library.isManagingAccount = true
                        } label: {
                            Label("Anonymes Konto löschen", systemImage: "person.crop.circle.badge.minus")
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(ReiseStil.tinte)
                                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint("Zeigt zuerst, welche Gruppenreisen betroffen sind.")
                        .accessibilityIdentifier("library-delete-account")
                    }
                    .stitchCard(.flat, padding: 18)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(Stitch.Space.page)
            }
            .background(ReiseStil.papier.ignoresSafeArea())
            .navigationTitle("Profil")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Fertig") { dismiss() } }
            }
        }
        .alert("Papierkorb leeren?", isPresented: $confirmingPurge) {
            Button("Endgültig löschen", role: .destructive) {
                do { try library.emptyTrash() }
                catch { library.error = "Einige Dateien konnten nicht entfernt werden. Bitte versuche es erneut." }
            }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text("Entfernte Reisekopien mit ihren Fotos und PDFs werden auf diesem iPhone endgültig gelöscht. Aktive Reisen und frühere Migrationssicherungen bleiben erhalten.")
        }
        .sheet(isPresented: Binding(
            get: { library.isManagingAccount },
            set: { library.isManagingAccount = $0 }
        )) {
            AccountDeletionView().environment(library)
        }
    }
}

struct TripCreateView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var destination = ""
    @State private var saveError: String?
    @State private var confirmDiscard = false
    let onSave: (String, String?, TripDay?, TripDay?) -> Bool
    /// „Neue Reise“ oder „Reise bearbeiten“; beim Bearbeiten startet das Formular mit den Werten der Reise.
    var heading = "Neue Reise"
    @State private var includeDates = false
    @State private var startDate: Date
    @State private var endDate: Date
    private let initialTitle: String
    private let initialDestination: String
    private let initialIncludesDates: Bool
    private let initialStart: Date
    private let initialEnd: Date
    /// Beim Anlegen reicht das Ziel; ein eigener Name ist erst beim Bearbeiten nötig.
    private let editing: Bool
    /// Angetippte Stadt mit fertigen Reisen. Nur dann gehen diese nach dem Anlegen von selbst auf.
    @State private var pickedCity: String?
    @FocusState private var destinationFocused: Bool
    private var readyCityAction: () -> Void = {}

    func onReadyCity(_ action: @escaping () -> Void) -> TripCreateView {
        var copy = self
        copy.readyCityAction = action
        return copy
    }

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
        let first = start ?? Date()
        let last = end ?? Calendar.current.date(byAdding: .day, value: 4, to: first) ?? first
        initialStart = first
        initialEnd = last
        _startDate = State(initialValue: first)
        _endDate = State(initialValue: last)
    }

    private var hasChanges: Bool {
        title != initialTitle || destination != initialDestination || (editing && includeDates != initialIncludesDates)
            || (includeDates && (startDate != initialStart || endDate != initialEnd))
    }

    private var preview: some View {
        let city = destination.trimmingCharacters(in: .whitespacesAndNewlines)
        return ZStack(alignment: .bottomLeading) {
            Color.clear.aspectRatio(2.35, contentMode: .fit)
            VStack(alignment: .leading, spacing: 2) {
                Text(city.isEmpty ? "Wohin geht’s?" : city)
                    .font(Stitch.Face.place(37, relativeTo: .largeTitle)).tracking(-0.9)
                    .lineLimit(2).minimumScaleFactor(0.75)
                if includeDates {
                    Text(startDate..<max(startDate, endDate), format: .interval.day().month(.wide).year())
                        .font(Stitch.Face.footnote.weight(.medium))
                }
            }
            .foregroundStyle(.white)
            .padding(18)
        }
        .background { ReiseMotiv(destination: city) }
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .accessibilityHidden(true)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section { preview }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                Section {
                    if editing {
                        TextField("Name der Reise", text: $title)
                            .accessibilityIdentifier("trip-create-title")
                    }
                    TextField(editing ? "Reiseziel" : "Wohin geht’s?", text: $destination)
                        .textContentType(.addressCity)
                        .submitLabel(.done)
                        .focused($destinationFocused)
                        .accessibilityIdentifier("trip-create-destination")
                    // Beim Tippen machen die Städte Platz, damit der Zeitraum über der Tastatur bleibt.
                    if !editing && (destination.isEmpty || !destinationFocused) {
                        ReadyCityChips(selected: TrendCatalog.current?.city(for: destination)?.id) { city in
                            destination = city.name
                            pickedCity = city.id
                            destinationFocused = false
                        }
                    }
                }
                .listRowBackground(Stitch.card)
                Section("Zeitraum") {
                    Picker("Zeitraum", selection: $includeDates) {
                        Text("Mit Daten").tag(true)
                        Text("Weiß ich noch nicht").tag(false)
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("trip-create-dates-toggle")
                    if includeDates {
                        DatePicker("Von", selection: $startDate, displayedComponents: .date)
                            .onChange(of: startDate) { _, start in
                                if endDate < start { endDate = start }
                            }
                        DatePicker("Bis", selection: $endDate, in: startDate..., displayedComponents: .date)
                    }
                }
                .listRowBackground(Stitch.card)
                if let saveError { Text(saveError).foregroundStyle(Stitch.action).listRowBackground(Stitch.card) }
            }
            .scrollContentBackground(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .background(ReiseStil.papier.ignoresSafeArea())
            .navigationTitle(heading)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { if hasChanges { confirmDiscard = true } else { dismiss() } }.accessibilityIdentifier("trip-create-cancel") }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Speichern") {
                        let cleanDestination = destination.trimmingCharacters(in: .whitespacesAndNewlines)
                        // Beim Anlegen wird das Ziel zum Namen; umbenennen geht über „Reise bearbeiten“.
                        let cleanTitle = editing ? title.trimmingCharacters(in: .whitespacesAndNewlines) : cleanDestination
                        guard !cleanTitle.isEmpty else { saveError = editing ? "Gib der Reise einen Namen." : "Gib ein Reiseziel ein."; return }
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
                        if let pickedCity, TrendCatalog.current?.city(for: cleanDestination)?.id == pickedCity { readyCityAction() }
                        dismiss()
                    }
                    .disabled((editing ? title : destination).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .accessibilityIdentifier("trip-create-save")
                }
            }
            .discardGuard(hasChanges: hasChanges, isPresented: $confirmDiscard) { dismiss() }
        }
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
            catch let failure as TripLibrary.RemovalFailure { library.error = failure.localizedDescription }
            catch let local as CocoaError { library.error = "Die lokale Kopie konnte nicht entfernt werden. " + local.localizedDescription }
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
        case .deviceOnly: "Die Reise wird in den lokalen Papierkorb verschoben. Du kannst ihn im Profil leeren."
        case .deleteForEveryone: "Die Reise wird für alle gelöscht. Das lässt sich nicht rückgängig machen. Die Kopie auf diesem iPhone landet im Papierkorb."
        case .leave: "Du verlässt die Reise. Die anderen behalten sie. Die Kopie auf diesem iPhone landet im Papierkorb."
        }
    }

}

extension View {
    func tripRemoval(request: Binding<TripLibraryEntry?>) -> some View { modifier(TripRemovalFlow(request: request)) }
}
