import SwiftUI
import PDFKit
import UniformTypeIdentifiers

struct TripDocumentsView: View {
    @Environment(AlbumStore.self) private var store
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.dismiss) private var dismiss
    @State private var importing = false
    @State private var importError: String?
    @State private var selected: TravelDocument?
    @State private var editing = false
    @State private var extraction: ExtractedTrip?
    private var trip: TripInfo { store.data.trip }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Stitch.Space.xl) {
                    ReiseKontext()
                    section("Anreise") {
                        if let flights = trip.flights, !flights.isEmpty {
                            ForEach(flights) { FlightCard(flight: $0) }
                        } else {
                            HStack(alignment: .top, spacing: Stitch.Space.s) {
                                Image(systemName: "airplane").font(.title3).foregroundStyle(Stitch.action)
                                    .accessibilityHidden(true)
                                VStack(alignment: .leading, spacing: Stitch.Space.xxs) {
                                    Text("Noch kein Flug").schrift(.text.semibold).foregroundStyle(Stitch.ink)
                                    Text("Füge deine Buchungsbestätigung als PDF hinzu, um Flugdaten zu übernehmen.")
                                        .schrift(.klein).foregroundStyle(Stitch.inkSoft)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .stitchCard()
                        }
                    }

                    section("Unterkunft") {
                        if let details = trip.hotelDetails {
                            HotelCard(name: details.name ?? trip.hotel, details: details)
                        } else if trip.hotel.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            VStack(alignment: .leading, spacing: Stitch.Space.s) {
                                Text("Noch keine Unterkunft").schrift(.text.semibold).foregroundStyle(Stitch.ink)
                                Text("Hinterlege den Namen und die Adresse deiner Unterkunft.")
                                    .schrift(.klein).foregroundStyle(Stitch.inkSoft)
                                Button("Unterkunft ergänzen", systemImage: "bed.double.fill") { editing = true }
                                    .buttonStyle(StitchButton())
                                    .accessibilityIdentifier("documents-add-hotel")
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .stitchCard()
                        } else {
                            Label(trip.hotel, systemImage: "bed.double.fill").schrift(.text.semibold).foregroundStyle(Stitch.ink)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .stitchCard()
                        }
                        if trip.travelers?.isEmpty == false || trip.bookingNumber != nil || !trip.notes.isEmpty {
                            VStack(alignment: .leading, spacing: Stitch.Space.xs) {
                                if let travelers = trip.travelers, !travelers.isEmpty {
                                    Label(travelers.joined(separator: " & "), systemImage: "person.2.fill")
                                }
                                if let number = trip.bookingNumber {
                                    Label("Buchung \(number)", systemImage: "number").textSelection(.enabled)
                                }
                                if !trip.notes.isEmpty {
                                    Label(trip.notes, systemImage: "note.text")
                                }
                            }
                            .schrift(.neben).foregroundStyle(Stitch.ink)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .stitchCard()
                        }
                    }

                    section("Dokumente") {
                        ForEach(store.data.documents) { doc in
                            let docLayout = dynamicTypeSize.isAccessibilitySize
                                ? AnyLayout(VStackLayout(alignment: .leading, spacing: Stitch.Space.xxs))
                                : AnyLayout(HStackLayout(spacing: Stitch.Space.xs))
                            docLayout {
                                Button { selected = doc } label: {
                                    HStack(spacing: Stitch.Space.s) {
                                        Image(systemName: "doc.text").foregroundStyle(Stitch.ink)
                                            .frame(width: 36, height: 36).background(Stitch.paper, in: Circle())
                                        Text(doc.name).schrift(.text).foregroundStyle(Stitch.ink).multilineTextAlignment(.leading)
                                            .lineLimit(2).truncationMode(.middle)
                                        Spacer(minLength: 0)
                                        Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(Stitch.inkSoft)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .stitchCard()
                                }
                                .buttonStyle(.plain)
                                Button("Übernehmen") { extraction = store.extraction(from: doc) }
                                    .buttonStyle(TextActionButton())
                                    .accessibilityLabel("Flüge und Hotel aus \(doc.name) übernehmen")
                            }
                        }
                        if let importError {
                            Label(importError, systemImage: "exclamationmark.circle")
                                .schrift(.klein)
                                .foregroundStyle(Stitch.action)
                                .fixedSize(horizontal: false, vertical: true)
                                .accessibilityIdentifier("documents-import-error")
                        }
                        Text("Das PDF bleibt erhalten. Du prüfst die erkannten Daten, bevor du sie übernimmst.")
                            .schrift(.klein).foregroundStyle(Stitch.inkSoft)
                    }

                    section("Album sichern") {
                        Text("Exportiere eine Kopie deiner Reise als Sicherungskopie.")
                            .schrift(.klein).foregroundStyle(Stitch.inkSoft)
                        ShareLink(item: store.root.appendingPathComponent("album.json")) {
                            Label("Sicherungskopie exportieren", systemImage: "square.and.arrow.up")
                        }
                        .buttonStyle(StitchButton(primary: false))
                    }
                }
                .padding(Stitch.Space.page)
            }
            .background(PaperBackground())
            .festeAktion {
                Button("Buchung als PDF hinzufügen", systemImage: "doc.badge.plus") { importing = true }
                    .buttonStyle(StitchButton(primary: true))
                    .accessibilityIdentifier("documents-add-pdf")
            }
            .blattKopf("Unterlagen", onClose: { dismiss() })
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Bearbeiten") { editing = true } } }
            .fileImporter(isPresented: $importing, allowedContentTypes: [.pdf]) { result in
                do {
                    importError = nil
                    let id = UUID().uuidString
                    try store.importPDF(result.get(), id: id)
                    if let doc = store.data.documents.first(where: { $0.id == id }) { extraction = store.extraction(from: doc) }
                } catch {
                    importError = error.localizedDescription
                }
            }
            .sheet(item: $extraction) { ExtractedTripSheet(extracted: $0) }
            .sheet(item: $selected) { DocumentDetail(document: $0) }
            .sheet(isPresented: $editing) { TripEditor(trip: store.data.trip) }
        }
    }

    /// Abschnitt mit Überschrift: 8 pt zwischen Überschrift und Inhalt, 12 pt zwischen Karten.
    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: Stitch.Space.s) {
            SectionTitle(title)
            content()
        }
    }
}

struct LocalBookingPDF {
    let url: URL
    let pdf: PDFDocument

    init?(_ document: TravelDocument, in root: URL) {
        guard TravelDocument.isSafeFilename(document.filename) else { return nil }
        let file = root.appendingPathComponent(document.filename)
        guard let values = try? file.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey]),
              values.isRegularFile == true, values.isSymbolicLink != true,
              let original = PDFDocument(url: file), !original.isLocked, original.pageCount > 0 else { return nil }
        url = file
        pdf = original
    }
}

struct DocumentDetail: View {
    @Environment(AlbumStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let document: TravelDocument
    @State private var showText = false
    @State private var original: LocalBookingPDF?
    @State private var syncing = false
    @State private var syncError: String?

    var body: some View {
        NavigationStack {
            Group {
                if original != nil || store.isShared {
                    detailContent.festeAktion { bottomAction }
                } else {
                    detailContent
                }
            }
            .background(PaperBackground())
            .onChange(of: document.id, initial: true) {
                original = LocalBookingPDF(document, in: store.root)
                showText = false
                syncError = nil
            }
            .blattKopf(document.name, onClose: { dismiss() })
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(showText ? "Original" : "Als Text") { showText.toggle() }
                }
            }
        }
    }

    @ViewBuilder private var detailContent: some View {
        if showText {
            ScrollView {
                Text(document.extractedText.isEmpty ? "Dieses PDF enthält keinen auslesbaren Text. Bitte das Original ansehen." : document.extractedText)
                    .schrift(.text)
                    .foregroundStyle(Stitch.ink)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(Stitch.Space.page)
            }
        } else if let original {
            PDFReader(document: original.pdf)
                .accessibilityIdentifier("today.wallet.original")
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: Stitch.Space.m) {
                    EmptyStateCard(
                        symbol: "doc.badge.clock",
                        title: "Original nicht verfügbar",
                        message: store.isShared
                            ? "Verbinde dich mit dem Internet und gleiche die Reise erneut ab."
                            : "Importiere das PDF erneut aus deinen Dateien."
                    )
                    if let syncError {
                        Label(syncError, systemImage: "exclamationmark.circle")
                            .schrift(.klein)
                            .foregroundStyle(Stitch.action)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(Stitch.Space.page)
            }
        }
    }

    @ViewBuilder private var bottomAction: some View {
        if let original {
            ShareLink(item: original.url) {
                Label("PDF teilen", systemImage: "square.and.arrow.up")
            }
            .buttonStyle(StitchButton(primary: true))
        } else if store.isShared {
            Button(syncing ? "Wird abgeglichen …" : "Erneut abgleichen") { resync() }
                .buttonStyle(StitchButton(primary: true))
                .disabled(syncing)
                .accessibilityIdentifier("document-resync")
        }
    }

    private func resync() {
        syncError = nil
        syncing = true
        Task {
            let ok = await store.syncNow()
            original = LocalBookingPDF(document, in: store.root)
            syncing = false
            if !ok {
                syncError = "Abgleich fehlgeschlagen. Bitte prüfe deine Verbindung und versuche es erneut."
            } else if original == nil {
                syncError = "Das Original konnte noch nicht heruntergeladen werden."
            }
        }
    }
}
struct PDFReader: UIViewRepresentable {
    let document: PDFDocument

    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.document = document
        return view
    }

    func updateUIView(_ uiView: PDFView, context: Context) {
        if uiView.document !== document { uiView.document = document }
    }
}
struct TripEditor: View {
    @Environment(AlbumStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    private let initialTrip: TripInfo
    @State var trip: TripInfo
    @State private var showDiscard = false
    @State private var saveError: String?

    init(trip: TripInfo) {
        self.initialTrip = trip
        _trip = State(initialValue: trip)
    }

    private var hasChanges: Bool { trip != initialTrip }

    var body: some View {
        NavigationStack {
            Form {
                Section("Unterkunft") {
                    labeledField("Name der Unterkunft", placeholder: "z. B. Hotel am Fluss", text: $trip.hotel)
                }
                .listRowBackground(Stitch.card)

                if let flights = trip.flights, !flights.isEmpty {
                    ForEach(flights.indices, id: \.self) { index in
                        let directionLabel = trip.flights?[index].direction == .outbound ? "Hinflug" : "Rückflug"
                        Section(directionLabel) {
                            labeledField("Datum", placeholder: "z. B. 04.10.2026", text: flightBinding(index, \.date))
                            labeledField("Abflug", placeholder: "z. B. 14:45", text: flightBinding(index, \.departure))
                            labeledField("Ankunft", placeholder: "z. B. 15:55", text: flightBinding(index, \.arrival))
                            labeledField("Von", placeholder: "z. B. CGN", text: flightBinding(index, \.from))
                            labeledField("Nach", placeholder: "z. B. PRG", text: flightBinding(index, \.to))
                            labeledField("Flugnummer", placeholder: "z. B. EW 770", text: flightBinding(index, \.number))
                            labeledField("Buchungscode", placeholder: "Optional", text: optionalFlightBinding(index, \.bookingCode))
                        }
                        .listRowBackground(Stitch.card)
                    }
                } else {
                    Section("Flug") {
                        labeledField("Abflug", placeholder: "z. B. 14:45", text: $trip.outbound)
                        labeledField("Ankunft", placeholder: "z. B. 15:55", text: $trip.arrival)
                        labeledField("Route", placeholder: "z. B. CGN → PRG", text: $trip.route)
                        labeledField("Flugnummer", placeholder: "z. B. EW 770", text: $trip.flightNumber)
                    }
                    .listRowBackground(Stitch.card)
                }

                Section("Notizen") {
                    VStack(alignment: .leading, spacing: Stitch.Space.xxs) {
                        Text("Notizen").schrift(.klein.semibold).foregroundStyle(Stitch.inkSoft)
                        TextField("Eigene Hinweise zur Reise", text: $trip.notes, prompt: .platzhalter("Eigene Hinweise zur Reise"), axis: .vertical)
                            .schrift(.text)
                            .foregroundStyle(Stitch.ink)
                            .lineLimit(4...10)
                            .accessibilityLabel("Notizen")
                            .accessibilityIdentifier("TripEditor-Notes")
                    }
                }
                .listRowBackground(Stitch.card)
            }
            .scrollContentBackground(.hidden)
            .background(PaperBackground())
            .blattKopf("Reisedaten", closeLabel: "Abbrechen", onClose: requestClose)
            .discardGuard(hasChanges: hasChanges, isPresented: $showDiscard, onDiscard: { dismiss() })
            .festeAktion {
                if let saveError {
                    Label(saveError, systemImage: "exclamationmark.circle")
                        .schrift(.klein)
                        .foregroundStyle(Stitch.action)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("TripEditor-SaveError")
                }
                Button("Speichern") { save() }
                    .buttonStyle(StitchButton(primary: true))
            }
        }
    }

    private func labeledField(_ label: String, placeholder: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: Stitch.Space.xxs) {
            Text(label).schrift(.klein.semibold).foregroundStyle(Stitch.inkSoft)
            TextField(placeholder, text: text)
                .schrift(.text)
                .foregroundStyle(Stitch.ink)
                .accessibilityLabel(label)
        }
    }

    private func flightBinding(_ index: Int, _ keyPath: WritableKeyPath<FlightLeg, String>) -> Binding<String> {
        Binding(
            get: {
                guard let flights = trip.flights, flights.indices.contains(index) else { return "" }
                return flights[index][keyPath: keyPath]
            },
            set: { newValue in
                guard var flights = trip.flights, flights.indices.contains(index) else { return }
                flights[index][keyPath: keyPath] = newValue
                trip.flights = flights
            }
        )
    }

    private func optionalFlightBinding(_ index: Int, _ keyPath: WritableKeyPath<FlightLeg, String?>) -> Binding<String> {
        Binding(
            get: {
                guard let flights = trip.flights, flights.indices.contains(index) else { return "" }
                return flights[index][keyPath: keyPath] ?? ""
            },
            set: { newValue in
                guard var flights = trip.flights, flights.indices.contains(index) else { return }
                let trimmed = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
                flights[index][keyPath: keyPath] = trimmed.isEmpty ? nil : trimmed
                trip.flights = flights
            }
        )
    }

    private func requestClose() {
        if hasChanges { showDiscard = true } else { dismiss() }
    }

    private func save() {
        saveError = nil
        var updated = trip
        if let flights = updated.flights, let outbound = flights.first(where: { $0.direction == .outbound }) ?? flights.first {
            updated.outbound = outbound.departure
            updated.arrival = outbound.arrival
            updated.route = outbound.route
            updated.flightNumber = outbound.number
        }
        if store.updateTrip(updated) {
            dismiss()
        } else {
            saveError = store.tripDateValidationError(updated) ?? store.error ?? "Die Reisedaten konnten nicht gespeichert werden."
        }
    }
}
