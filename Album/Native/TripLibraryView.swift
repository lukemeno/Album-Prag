import MapKit
import SwiftUI

/// The trip switcher is deliberately independent from an opened trip store.
/// It only renders the library index; opening a card is the point at which a
/// store is created and injected into the native experience.
/// Startet den Beitritt mit einem Einladungslink; `false`, wenn der Link keiner ist.
extension EnvironmentValues {
    @Entry var isExampleTrip = false
    /// Aus der Beispielreise heraus: Beispiele schließen und „Neue Reise“ öffnen.
    @Entry var createOwnTrip: () -> Void = {}
    /// Von außen gewünscht: Die Übersicht öffnet „Neue Reise“, sobald sie zu sehen ist.
    @Entry var createRequest = Binding.constant(false)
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
    @Environment(\.createRequest) private var createRequest
    #if DEBUG
    @Environment(\.openExamples) private var openExamples
    #endif
    @AppStorage("album.myName") private var myName = ""
    @State private var invitationError: String?
    @State private var showingCreate = false
    @State private var showingProfile = false
    @State private var removalRequest: TripLibraryEntry?
    @State private var rahmen = KartenRahmen()
    @Environment(\.reiseOeffnetVon) private var oeffnetVon
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        NavigationStack {
            Group {
                if isExampleTrip { overview } else { overview.tabAktion { createActions } }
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
        .onChange(of: createRequest.wrappedValue, initial: true) { _, wanted in
            guard wanted, !isExampleTrip else { return }
            createRequest.wrappedValue = false
            showingCreate = true
        }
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
                            Text("Reisen").schrift(.seitentitel).foregroundStyle(ReiseStil.tinte)
                                .accessibilityAddTraits(.isHeader)
                            Spacer(minLength: 0)
                            if isExampleTrip {
                                Text("Du")
                                    .schrift(.klein.semibold).dynamicTypeSize(...DynamicTypeSize.xLarge)
                                    .foregroundStyle(ReiseStil.sekundaer)
                                    .frame(width: 32, height: 32)
                                    .background(ReiseStil.auswahl, in: Circle())
                                    .overlay(Circle().strokeBorder(Stitch.line, lineWidth: 1))
                                    .accessibilityHidden(true)
                            } else {
                                profileButton
                            }
                        }
                        if library.entries.isEmpty {
                            Text("Noch keine Reise").schrift(.neben).foregroundStyle(ReiseStil.sekundaer)
                        } else if isExampleTrip {
                            let row = type >= .xxLarge ? AnyLayout(VStackLayout(alignment: .leading, spacing: Stitch.Space.xxs)) : AnyLayout(HStackLayout(spacing: Stitch.Space.xs))
                            row {
                                Text(travelerSubtitle).schrift(.neben).foregroundStyle(ReiseStil.sekundaer)
                                    .fixedSize(horizontal: false, vertical: true)
                                #if DEBUG
                                if type < .xxLarge { Spacer(minLength: 0) }
                                Button(action: openExamples) {
                                    Text("Beispiele beenden")
                                        .schrift(.klein.semibold)
                                        .foregroundStyle(ReiseStil.link)
                                        .frame(minHeight: Stitch.Size.touch)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .layoutPriority(1)
                                .accessibilityIdentifier("library-examples-close")
                                #endif
                            }
                        }
                    }
                    .padding(.top, Stitch.Space.xxs)

                    if let error = library.error {
                        HStack(alignment: .top, spacing: Stitch.Space.s) {
                            Image(systemName: "exclamationmark.circle").foregroundStyle(Stitch.action)
                            Text(error)
                                .schrift(.klein)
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
                        .buttonStyle(KartenDruck())
                        .accessibilityLabel("Beispielreisen ansehen")
                        .accessibilityIdentifier("library-examples")
                        #else
                        firstCover(title: "Wohin geht’s?", subtitle: "Plane deine erste Reise", destination: "Lissabon")
                        #endif
                    } else {
                        shelf
                    }
                    if !isExampleTrip {
                        Spacer(minLength: 0)
                        SurpriseLink()
                        #if DEBUG
                        if !library.entries.isEmpty {
                            Button("Beispielreisen ansehen", systemImage: "book.pages", action: openExamples)
                                .schrift(.neben.semibold)
                                .foregroundStyle(ReiseStil.link)
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .accessibilityIdentifier("library-examples")
                        }
                        #endif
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
                    ReiseInitialen(names: [])
                }
            }
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(RundDruck())
        .accessibilityLabel("Profil")
        .accessibilityHint("Darstellung, Papierkorb und Konto")
        .accessibilityIdentifier("library-profile")
    }

    /// „Neue Reise“ fest unten, der Einladungslink als leise Textaktion darüber.
    @ViewBuilder private var createActions: some View {
        let empty = library.entries.isEmpty
        if let invitationError {
            Text(invitationError).schrift(.klein).foregroundStyle(Stitch.action)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("library-invitation-error")
        }
        Button("Einladungslink einsetzen") { Task { await pasteInvitation() } }
            .buttonStyle(TextActionButton(tint: ReiseStil.link))
            .accessibilityIdentifier("library-paste-invitation")
        Button(empty ? "Reise erstellen" : "Neue Reise", systemImage: "plus") { showingCreate = true }
            .buttonStyle(StitchButton(primary: true))
            .accessibilityIdentifier(empty ? "library-create-trip-empty" : "library-create-trip")
            .padding(.bottom, empty ? Stitch.Space.m : Stitch.Space.xs)
    }

    /// iOS fragt beim ersten Lesen der Zwischenablage selbst nach.
    /// Das Lesen wartet auf die Antwort und darf die Oberfläche so lange nicht anhalten.
    private func pasteInvitation() async {
        let text = await Task.detached { UIPasteboard.general.string ?? "" }.value
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if let url = InvitationLink.find(in: text) ?? TripShareLink.find(in: text), openInvitation(url) { invitationError = nil }
        else { invitationError = "Das ist kein Einladungslink. Kopiere die ganze Einladung und versuch es noch einmal." }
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

    private func firstCover(title: String, subtitle: String, destination: String) -> some View {
        ZStack(alignment: .bottomLeading) {
                Color.clear.aspectRatio(1.65, contentMode: .fit)
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: Stitch.Space.xxs) {
                        Text(title).schrift(.ortGross).minimumScaleFactor(0.7)
                        Text(subtitle).schrift(.neben)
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
        .clipShape(RoundedRectangle(cornerRadius: Stitch.Radius.stage, style: .continuous))
    }

    /// Vergangene Reisen sind „Erlebt“, die nächste datierte steht groß oben, der Rest ist „Geplant“.
    @ViewBuilder private var shelf: some View {
        let today = TripCalendar(trip: TripInfo()).day(from: Date())
        let past = library.entries
            .filter { entry in (entry.endDate ?? entry.startDate).map { $0 < today } ?? false }
            .sorted { ($0.endDate?.rawValue ?? "") > ($1.endDate?.rawValue ?? "") }
        let open = library.entries
            .filter { entry in !past.contains { $0.id == entry.id } }
            .sorted { ($0.startDate?.rawValue ?? "9999") < ($1.startDate?.rawValue ?? "9999") }
        let next = open.first { $0.startDate != nil }
        let planned = open.filter { $0.id != next?.id }

        if let next {
            VStack(alignment: .leading, spacing: Stitch.Space.s) {
                sectionHeading("Als Nächstes", note: countdown(next))
                tripCard(next, big: true)
            }
        }
        if !planned.isEmpty { tripGrid("Geplant", planned, past: false) }
        if !past.isEmpty { tripGrid("Erlebt", past, past: true) }
    }

    private func sectionHeading(_ title: String, note: String? = nil) -> some View {
        let row = type >= .xxLarge ? AnyLayout(VStackLayout(alignment: .leading, spacing: Stitch.Space.xxs))
                                   : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: Stitch.Space.xs))
        return row {
            Text(title).schrift(.abschnitt).foregroundStyle(ReiseStil.tinte)
                .accessibilityAddTraits(.isHeader)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let note { Text(note).schrift(.neben).foregroundStyle(ReiseStil.sekundaer).monospacedDigit() }
        }
    }

    private func tripGrid(_ title: String, _ entries: [TripLibraryEntry], past: Bool) -> some View {
        let columns = entries.count == 1 || type >= .xxLarge ? 1 : 2
        return VStack(alignment: .leading, spacing: Stitch.Space.s) {
            sectionHeading(title)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: Stitch.Space.s), count: columns),
                      spacing: Stitch.Space.s) {
                ForEach(entries) { tripCard($0, past: past) }
            }
        }
    }

    private func countdown(_ entry: TripLibraryEntry) -> String? {
        let tripCalendar = TripCalendar(trip: TripInfo())
        guard let start = entry.startDate, let date = tripCalendar.date(for: start),
              let today = tripCalendar.date(for: tripCalendar.day(from: Date())),
              let days = Calendar.current.dateComponents([.day], from: today, to: date).day else { return nil }
        if days <= 0 { return "Unterwegs" }
        return days == 1 ? "Morgen" : "In \(days) Tagen"
    }

    /// „August“, in anderen Jahren „August 2025“.
    private func month(_ entry: TripLibraryEntry) -> String {
        let tripCalendar = TripCalendar(trip: TripInfo())
        guard let start = entry.startDate, let date = tripCalendar.date(for: start) else { return period(entry) }
        let style = Date.FormatStyle(locale: Locale(identifier: "de_DE")).month(.wide)
        let sameYear = Calendar.current.isDate(date, equalTo: Date(), toGranularity: .year)
        return date.formatted(sameYear ? style : style.year())
    }

    private func tripCard(_ entry: TripLibraryEntry, big: Bool = false, past: Bool = false) -> some View {
        let current = entry.id == library.lastOpenedID
        let destination = entry.destination?.nilIfEmpty ?? entry.title
        let city = destination.split(separator: ",").first.map(String.init) ?? destination
        let customTitle = [city, destination].contains { entry.title.localizedCaseInsensitiveCompare($0) == .orderedSame }
            ? nil : entry.title.nilIfEmpty
        let date = period(entry)
        let companions = ReiseInitialen.companions(entry.travelers, me: isExampleTrip ? "Du" : myName)
        let people = companions.isEmpty ? nil : "mit " + companions.joined(separator: ", ")
        let inset = big ? Stitch.Space.page : Stitch.Space.m
        return Button {
            oeffnetVon(rahmen.anker(entry.id))
            Haptik.auswahl()
            withAnimation(reduceMotion ? nil : .spring(response: 0.42, dampingFraction: 0.9)) { _ = library.open(entry.id) }
        } label: {
            ZStack(alignment: .bottomLeading) {
                Color.clear.frame(height: big ? 216 : 158)
                let row = type >= .xxLarge ? AnyLayout(VStackLayout(alignment: .leading, spacing: Stitch.Space.xs))
                                           : AnyLayout(HStackLayout(alignment: .bottom, spacing: Stitch.Space.xs))
                row {
                    VStack(alignment: .leading, spacing: Stitch.Space.xxs) {
                        Text(city).schrift(big ? .ortGross : .ort)
                            .lineLimit(type.isAccessibilitySize ? nil : 2).minimumScaleFactor(0.7)
                        if let customTitle { Text(customTitle).schrift(.klein.semibold).lineLimit(2) }
                        Text(past ? month(entry) : date).schrift(big ? .neben : .klein)
                    }
                    .multilineTextAlignment(.leading)
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.35), radius: 5, y: 1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if big, !companions.isEmpty { ReiseInitialen(names: companions) }
                }
                .fixedSize(horizontal: false, vertical: true)
                .padding(inset)
            }
            .background { ReiseMotiv(destination: destination) }
            .clipShape(RoundedRectangle(cornerRadius: big ? Stitch.Radius.stage : Stitch.Radius.card, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(KartenDruck())
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { rahmen.frames[entry.id] = $0 }
        .accessibilityValue(current ? "Zuletzt geöffnet" : "")
        .contextMenu {
            if !isExampleTrip {
                Button("Reise löschen", systemImage: "trash", role: .destructive) { removalRequest = entry }
                    .accessibilityIdentifier("library-trip-delete")
            }
        }
        .accessibilityIdentifier("library-trip-\(entry.id.uuidString)")
        .accessibilityLabel([city, customTitle, date, people, "öffnen"].compactMap { $0 }.joined(separator: ", "))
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
    @State private var restored = 0
    @State private var confirmingPurge = false
    @AppStorage("album.myName") private var myName = ""
    @AppStorage(TageslichtAppearance.key) private var appearance: TageslichtAppearance = .automatic

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Stitch.Space.l) {
                    HStack(alignment: .center, spacing: Stitch.Space.m) {
                        Text(myName.nilIfEmpty.map { String($0.prefix(1)).uppercased() } ?? "Du")
                            .schrift(.text.semibold)
                            .frame(width: 56, height: 56)
                            .foregroundStyle(ReiseStil.papier)
                            .background(ReiseStil.tinte, in: Circle())
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(myName.nilIfEmpty ?? "Dein Profil").schrift(.titel)
                            Text(library.entries.count == 1 ? "1 Reise" : "\(library.entries.count) Reisen")
                                .schrift(.neben).foregroundStyle(ReiseStil.sekundaer)
                        }
                    }
                    if let error = library.error {
                        Text(error).schrift(.klein).foregroundStyle(Stitch.action)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    HStack {
                        VStack(alignment: .leading, spacing: Stitch.Space.xxs) {
                            Text("Darstellung").schrift(.text.semibold).foregroundStyle(ReiseStil.tinte)
                            Text(appearance.title).schrift(.neben).foregroundStyle(ReiseStil.sekundaer)
                        }
                        Spacer()
                        TageslichtAppearanceMenu()
                    }
                    .stitchCard(.flat, padding: Stitch.Space.m)
                    if library.hasDiscardedTrips {
                        VStack(alignment: .leading, spacing: Stitch.Space.s) {
                            Text("Papierkorb").schrift(.text.semibold).foregroundStyle(ReiseStil.tinte)
                                .accessibilityAddTraits(.isHeader)
                            Text("Entfernte Reisekopien bleiben hier, bis du den Papierkorb leerst.")
                                .schrift(.klein).foregroundStyle(ReiseStil.sekundaer)
                            ForEach(library.discardedTrips) { trip in discardedRow(trip) }
                            Button("Papierkorb leeren", systemImage: "trash", role: .destructive) {
                                confirmingPurge = true
                            }
                            .frame(minHeight: 44)
                            .accessibilityIdentifier("library-empty-trash")
                        }
                        .stitchCard(.flat, padding: Stitch.Space.m)
                    }
                    VStack(alignment: .leading, spacing: Stitch.Space.s) {
                        Text("Konto").schrift(.text.semibold).foregroundStyle(ReiseStil.tinte)
                            .accessibilityAddTraits(.isHeader)
                        Button {
                            library.isManagingAccount = true
                        } label: {
                            Label("Anonymes Konto löschen", systemImage: "person.crop.circle.badge.minus")
                                .schrift(.neben)
                                .foregroundStyle(ReiseStil.tinte)
                                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(ZeilenDruck())
                        .accessibilityHint("Zeigt zuerst, welche Gruppenreisen betroffen sind.")
                        .accessibilityIdentifier("library-delete-account")
                    }
                    .stitchCard(.flat, padding: Stitch.Space.m)
                    if let hilfe = AlbumWeb.hilfe, let datenschutz = AlbumWeb.datenschutz {
                        VStack(alignment: .leading, spacing: 0) {
                            WebZeile(title: "Hilfe und Kontakt", symbol: "questionmark.circle", url: hilfe)
                                .accessibilityIdentifier("library-help")
                            Divider()
                            WebZeile(title: "Datenschutz", symbol: "hand.raised", url: datenschutz)
                                .accessibilityIdentifier("library-privacy")
                        }
                        .stitchCard(.flat, padding: Stitch.Space.m)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(Stitch.Space.page)
            }
            .background(ReiseStil.papier.ignoresSafeArea())
            .blattKopf("Profil", closeLabel: "Fertig", onClose: { dismiss() })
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
        .sensoryFeedback(.success, trigger: restored)
    }

    private func discardedRow(_ trip: DiscardedTrip) -> some View {
        var info = TripInfo()
        info.startDate = trip.startDate
        info.endDate = trip.endDate
        let details = [ReiseStil.zeitraum(info), trip.wasShared ? "kommt als eigene Reise zurück" : nil].compactMap { $0 }
        return HStack(spacing: Stitch.Space.s) {
            VStack(alignment: .leading, spacing: 2) {
                Text(trip.title).schrift(.neben.semibold).foregroundStyle(ReiseStil.tinte).lineLimit(2)
                if !details.isEmpty {
                    Text(details.joined(separator: " · ")).schrift(.klein).foregroundStyle(ReiseStil.sekundaer)
                }
            }
            .accessibilityElement(children: .combine)
            Spacer(minLength: 0)
            Button {
                withAnimation(.snappy) { if library.restoreDiscardedTrip(trip) != nil { restored += 1 } }
            } label: {
                Text("Zurückholen").schrift(.neben.semibold).foregroundStyle(ReiseStil.tinte)
                    .frame(minHeight: 44).contentShape(Rectangle())
            }
            .buttonStyle(ZeilenDruck())
            .accessibilityLabel("\(trip.title) zurückholen")
            .accessibilityIdentifier("library-restore-trip")
        }
    }
}

struct TripCreateView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var destination = ""
    @State private var saveError: String?
    @State private var confirmDiscard = false
    @State private var search = DestinationSearch()
    @FocusState private var destinationFocused: Bool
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
    private let tripTimeZone: TimeZone
    /// Beim Anlegen reicht das Ziel; ein eigener Name ist erst beim Bearbeiten nötig.
    private let editing: Bool
    /// Angetippte Stadt mit fertigen Reisen. Nur dann gehen diese nach dem Anlegen von selbst auf.
    @State private var pickedCity: String?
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
        tripTimeZone = calendar?.timeZone ?? Calendar.current.timeZone
        let start = initial?.startDate.flatMap { calendar?.date(for: $0) }
        let end = initial?.endDate.flatMap { calendar?.date(for: $0) }
        initialTitle = initial?.title ?? ""
        initialDestination = initial?.destination ?? ""
        initialIncludesDates = start != nil && end != nil
        editing = initial != nil
        _title = State(initialValue: initialTitle)
        _destination = State(initialValue: initialDestination)
        // Neue Reisen beginnen mit „Weiß ich noch nicht“, ohne vorbelegten Zeitraum.
        _includeDates = State(initialValue: initialIncludesDates || focusDates)
        let first = start ?? Date()
        let last = end ?? Calendar.current.date(byAdding: .day, value: 4, to: first) ?? first
        initialStart = first
        initialEnd = last
        _startDate = State(initialValue: first)
        _endDate = State(initialValue: last)
    }

    private var hasChanges: Bool {
        title != initialTitle || destination != initialDestination || includeDates != initialIncludesDates
            || (includeDates && (tripDay(startDate) != tripDay(initialStart) || tripDay(endDate) != tripDay(initialEnd)))
    }

    private var preview: some View {
        let city = Self.city(destination)
        return ZStack(alignment: .bottomLeading) {
            Color.clear.frame(height: editing ? 144 : 196)
            VStack(alignment: .leading, spacing: Stitch.Space.xxs) {
                if !city.isEmpty {
                    Text(city)
                        .schrift(.ortGross)
                        .lineLimit(2).minimumScaleFactor(0.75)
                }
                if includeDates, let periodLabel {
                    Text(periodLabel)
                        .schrift(.klein)
                }
            }
            .foregroundStyle(.white)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, Stitch.Space.page)
            .padding(.vertical, Stitch.Space.m)
        }
        .background { ReiseMotiv(destination: city) }
        .clipShape(RoundedRectangle(cornerRadius: Stitch.Radius.stage, style: .continuous))
        .accessibilityHidden(true)
    }

    /// „Lissabon, Portugal“ heißt auf dem Panorama und als Reisename „Lissabon“.
    private static func city(_ destination: String) -> String {
        (destination.split(separator: ",").first.map(String.init) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var periodLabel: String? {
        var trip = TripInfo()
        trip.startDate = tripDay(startDate)
        trip.endDate = tripDay(max(startDate, endDate))
        return ReiseStil.zeitraum(trip, includeYear: true)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Stitch.Space.l) {
                    preview
                    if editing {
                        VStack(alignment: .leading, spacing: Stitch.Space.xs) {
                            heading(of: "Name der Reise")
                            fieldBox {
                                TextField("Name der Reise", text: $title, prompt: .platzhalter("Name der Reise"))
                                    .accessibilityIdentifier("trip-create-title")
                            }
                        }
                    }
                    destinationSection
                    readyCities
                    dateSection
                    if let saveError { Text(saveError).schrift(.neben).foregroundStyle(Stitch.action) }
                }
                .padding(.horizontal, Stitch.Space.page)
                .padding(.vertical, Stitch.Space.m)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(ReiseStil.papier.ignoresSafeArea())
            .blattKopf(heading, closeLabel: "Abbrechen", closeIdentifier: "trip-create-cancel",
                       onClose: { if hasChanges { confirmDiscard = true } else { dismiss() } })
            .festeAktion {
                Button(editing ? "Änderungen speichern" : "Reise erstellen") {
                    let cleanDestination = destination.trimmingCharacters(in: .whitespacesAndNewlines)
                    // Beim Anlegen wird das Ziel zum Namen; umbenennen geht über „Reise bearbeiten“.
                    let cleanTitle = editing ? title.trimmingCharacters(in: .whitespacesAndNewlines) : Self.city(cleanDestination)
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
                .buttonStyle(StitchButton(primary: true))
                .disabled((editing ? title : destination).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .accessibilityIdentifier("trip-create-save")
            }
            .discardGuard(hasChanges: hasChanges, isPresented: $confirmDiscard) { dismiss() }
        }
    }

    private var destinationSection: some View {
        let label = editing ? "Reiseziel" : "Wohin geht’s?"
        return VStack(alignment: .leading, spacing: Stitch.Space.xs) {
            heading(of: label)
            fieldBox {
                Image(systemName: "mappin.and.ellipse").foregroundStyle(ReiseStil.sekundaer)
                    .accessibilityHidden(true)
                TextField("Stadt oder Region", text: $destination, prompt: .platzhalter("Stadt oder Region"))
                    .textContentType(.addressCity)
                    .submitLabel(.done)
                    .focused($destinationFocused)
                    .onChange(of: destination) { _, query in
                        if destinationFocused { search.update(query) }
                    }
                    .accessibilityLabel(label)
                    .accessibilityIdentifier("trip-create-destination")
            }
            if destinationFocused, !destination.isEmpty, !search.suggestions.isEmpty {
                VStack(spacing: 0) {
                    ForEach(search.suggestions, id: \.self) { suggestion in
                        Button {
                            destination = suggestion
                            destinationFocused = false
                        } label: {
                            Text(suggestion).schrift(.text).foregroundStyle(Stitch.ink)
                                .multilineTextAlignment(.leading)
                                .frame(maxWidth: .infinity, minHeight: Stitch.Size.touch, alignment: .leading)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(KartenDruck())
                        .accessibilityIdentifier("trip-create-suggestion")
                    }
                }
                .padding(.horizontal, Stitch.Space.m)
                .background(Stitch.card, in: RoundedRectangle(cornerRadius: Stitch.Radius.small, style: .continuous))
            }
        }
    }

    /// Beim Tippen machen die Städte den Ortsvorschlägen Platz.
    @ViewBuilder private var readyCities: some View {
        if !editing && (destination.isEmpty || !destinationFocused) {
            ReadyCityChips(selected: TrendCatalog.current?.city(for: destination)?.id) { city in
                destination = city.name
                pickedCity = city.id
                destinationFocused = false
            }
        }
    }

    private var dateSection: some View {
        VStack(alignment: .leading, spacing: Stitch.Space.xs) {
            heading(of: "Wann?")
            VStack(spacing: 0) {
                dateChoice("Weiß ich noch nicht", hint: "Ideen sammeln geht auch ohne Datum", dated: false)
                Divider().overlay(Stitch.line)
                dateChoice("Zeitraum wählen", hint: "Von und bis im Kalender", dated: true)
                if includeDates {
                    Group {
                        DatePicker("Von", selection: $startDate, displayedComponents: .date)
                            .onChange(of: startDate) { _, start in
                                if endDate < start { endDate = start }
                            }
                        DatePicker("Bis", selection: $endDate, in: startDate..., displayedComponents: .date)
                    }
                    .environment(\.timeZone, tripTimeZone)
                    .environment(\.calendar, pickerCalendar)
                    .schrift(.text).foregroundStyle(Stitch.ink)
                    .frame(minHeight: Stitch.Size.touch)
                    .padding(.bottom, Stitch.Space.xs)
                }
            }
            .padding(.horizontal, Stitch.Space.m)
            .background(Stitch.card, in: RoundedRectangle(cornerRadius: Stitch.Radius.card, style: .continuous))
        }
    }

    private func dateChoice(_ title: String, hint: String, dated: Bool) -> some View {
        let selected = includeDates == dated
        return Button {
            destinationFocused = false
            includeDates = dated
        } label: {
            HStack(spacing: Stitch.Space.m) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(title).schrift(.text.semibold).foregroundStyle(Stitch.ink)
                    Text(hint).schrift(.klein).foregroundStyle(ReiseStil.sekundaer)
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: selected ? "largecircle.fill.circle" : "circle")
                    .font(.title2)
                    .foregroundStyle(selected ? ReiseStil.link : ReiseStil.sekundaer)
            }
            .padding(.vertical, Stitch.Space.s)
            .contentShape(Rectangle())
        }
        .buttonStyle(KartenDruck())
        .accessibilityLabel(title)
        .accessibilityHint(hint)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier(dated ? "trip-create-dates-pick" : "trip-create-dates-open")
    }

    /// Für VoiceOver trägt das Feld selbst schon denselben Namen.
    private func heading(of label: String) -> some View {
        Text(label).schrift(.neben.semibold).foregroundStyle(ReiseStil.tinte)
            .accessibilityAddTraits(.isHeader)
    }

    private func fieldBox(@ViewBuilder content: () -> some View) -> some View {
        HStack(spacing: Stitch.Space.s) { content() }
            .schrift(.text).foregroundStyle(Stitch.ink)
            .padding(.horizontal, Stitch.Space.m)
            .frame(minHeight: Stitch.Size.button)
            .background(Stitch.card, in: RoundedRectangle(cornerRadius: Stitch.Radius.small, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Stitch.Radius.small, style: .continuous).strokeBorder(Stitch.line, lineWidth: 1))
    }

    private var pickerCalendar: Calendar {
        var calendar = Calendar.current
        calendar.timeZone = tripTimeZone
        return calendar
    }

    private func tripDay(_ date: Date) -> TripDay? {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = tripTimeZone
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = tripTimeZone
        formatter.dateFormat = "yyyy-MM-dd"
        return TripDay(rawValue: formatter.string(from: date))
    }
}

/// Ortsvorschläge für das Reiseziel, während man tippt.
@MainActor @Observable
private final class DestinationSearch: NSObject, MKLocalSearchCompleterDelegate {
    private(set) var suggestions: [String] = []
    @ObservationIgnored private let completer = MKLocalSearchCompleter()
    /// Wie bei `TripDestinationLookup`: in UI-Tests nur mit echter Suche, wenn ausdrücklich gewünscht.
    @ObservationIgnored private let enabled: Bool = {
        #if DEBUG
        let environment = ProcessInfo.processInfo.environment
        return environment["ALBUM_TEST_STORE"] == nil || environment["ALBUM_LIVE_SEARCH_QA"] == "1"
        #else
        return true
        #endif
    }()

    override init() {
        super.init()
        completer.delegate = self
        completer.resultTypes = .address
        if #available(iOS 18.0, *) { completer.addressFilter = MKAddressFilter(including: [.locality, .country]) }
    }

    func update(_ query: String) {
        let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard enabled, !query.isEmpty else { suggestions = []; return }
        completer.queryFragment = query
    }

    nonisolated func completerDidUpdateResults(_ completer: MKLocalSearchCompleter) {
        let raw = completer.results.map { result in
            result.subtitle.isEmpty || result.title.contains(",") ? result.title : "\(result.title), \(result.subtitle)"
        }
        Task { @MainActor in
            var seen = Set<String>()
            suggestions = Array(raw.filter { seen.insert($0).inserted }.prefix(4))
        }
    }

    nonisolated func completer(_ completer: MKLocalSearchCompleter, didFailWithError error: any Error) {
        Task { @MainActor in suggestions = [] }
    }
}

/// Löschen oder Verlassen einer Reise – derselbe Ablauf aus der Übersicht und aus der geöffneten Reise:
/// Art klären (nur Gerät, für alle, verlassen), nachfragen, dann erst Server, danach Gerät.
private struct TripRemovalFlow: ViewModifier {
    @Environment(TripLibrary.self) private var library
    @Binding var request: TripLibraryEntry?
    @State private var pendingRemoval: PendingRemoval?
    /// Was gerade beim Server läuft. Ohne diese Zeile wirkt der Tipp bei schlechtem Netz tot.
    @State private var working: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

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
            .overlay {
                if let working {
                    HStack(spacing: Stitch.Space.s) {
                        ProgressView().tint(ReiseStil.tinte)
                        Text(working).schrift(.text.semibold).foregroundStyle(ReiseStil.tinte)
                    }
                    .padding(Stitch.Space.m)
                    .background(Stitch.card, in: Capsule())
                    .shadow(color: .black.opacity(0.14), radius: 18, y: 6)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("trip-removal-working")
                    .transition(.opacity)
                }
            }
            .disabled(working != nil)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: working)
    }

    /// Erst nach einem kurzen Moment, damit bei gutem Netz nichts aufblitzt.
    private func showing<T>(_ text: String, _ work: () async throws -> T) async rethrows -> T {
        let hint = Task { @MainActor in
            try await Task.sleep(for: .milliseconds(350))
            working = text
        }
        defer { hint.cancel(); working = nil }
        return try await work()
    }

    private func name(of entry: TripLibraryEntry) -> String { entry.destination?.nilIfEmpty ?? entry.title }

    private func prepareRemoval(_ entry: TripLibraryEntry) {
        Task {
            do { pendingRemoval = PendingRemoval(entry: entry, kind: try await showing("Einen Moment …") { try await library.removal(for: entry.id) }) }
            catch { library.error = "Für eine geteilte Reise braucht das Löschen eine Internetverbindung. Bitte versuch es gleich noch einmal." }
        }
    }

    private func remove(_ pending: PendingRemoval) {
        Task {
            do {
                try await showing(pending.kind == .leave ? "Reise wird verlassen" : "Reise wird gelöscht") {
                    try await library.remove(pending.entry.id, as: pending.kind)
                }
                Haptik.erfolg()
            }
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
