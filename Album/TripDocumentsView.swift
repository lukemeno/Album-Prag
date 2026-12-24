import SwiftUI
import PDFKit
import UniformTypeIdentifiers

struct TripDocumentsView: View {
    @Environment(AlbumStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var importing = false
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
                                Text("Hinterlege den Namen und die Adresse eurer Unterkunft.")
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
                            HStack(spacing: Stitch.Space.xs) {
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
                        Button("Buchung als PDF hinzufügen", systemImage: "doc.badge.plus") { importing = true }
                            .buttonStyle(StitchButton(primary: true))
                            .accessibilityIdentifier("documents-add-pdf")
                        Text("Das PDF bleibt erhalten. Du prüfst die erkannten Daten, bevor du sie übernimmst.")
                            .schrift(.klein).foregroundStyle(Stitch.inkSoft)
                    }

                    section("Album sichern") {
                        Text("Exportiere eine Kopie deiner Reise als Backup.")
                            .schrift(.klein).foregroundStyle(Stitch.inkSoft)
                        ShareLink(item: store.root.appendingPathComponent("album.json")) {
                            Label("Album-Backup exportieren", systemImage: "square.and.arrow.up")
                        }
                        .buttonStyle(StitchButton(primary: false))
                    }
                }
                .padding(Stitch.Space.page)
            }
            .background(PaperBackground())
            .navigationTitle("Unterlagen").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Schließen", systemImage: "xmark") { dismiss() } }
                ToolbarItem(placement: .primaryAction) { Button("Bearbeiten") { editing = true } }
            }
            .fileImporter(isPresented: $importing, allowedContentTypes: [.pdf]) { result in
                do {
                    let id = UUID().uuidString
                    try store.importPDF(result.get(), id: id)
                    if let doc = store.data.documents.first(where: { $0.id == id }) { extraction = store.extraction(from: doc) }
                } catch { store.error = error.localizedDescription }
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

    var body: some View {
        NavigationStack {
            Group {
                if showText {
                    ScrollView { Text(document.extractedText.isEmpty ? "Dieses PDF enthält keinen auslesbaren Text. Bitte das Original ansehen." : document.extractedText).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading).padding() }
                } else if let original {
                    PDFReader(document: original.pdf)
                        .accessibilityIdentifier("today.wallet.original")
                } else {
                    ContentUnavailableView("Original nicht verfügbar", systemImage: "doc.badge.clock",
                                           description: Text(store.isShared
                                                             ? "Verbinde dich mit dem Internet und gleiche die Reise erneut ab."
                                                             : "Importiere das PDF erneut aus deinen Dateien."))
                }
            }
                .onChange(of: document.id, initial: true) {
                    original = LocalBookingPDF(document, in: store.root)
                    showText = false
                }
                .navigationTitle(document.name).navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Schließen", systemImage: "xmark") { dismiss() } }
                    ToolbarItem(placement: .primaryAction) { Button(showText ? "Original" : "Als Text") { showText.toggle() } }
                    if let original {
                        ToolbarItem(placement: .bottomBar) { ShareLink(item: original.url) { Label("PDF teilen", systemImage: "square.and.arrow.up") } }
                    }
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
    @State var trip: TripInfo
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Unterkunft", text: $trip.hotel)
                    TextField("Abflug, z. B. 14:45", text: $trip.outbound)
                    TextField("Ankunft, z. B. 15:55", text: $trip.arrival)
                    TextField("Route, z. B. CGN → PRG", text: $trip.route)
                    TextField("Flugnummer", text: $trip.flightNumber)
                    TextField("Notizen", text: $trip.notes, axis: .vertical)
                        .lineLimit(4...10)
                        .accessibilityLabel("Notizen")
                        .accessibilityIdentifier("TripEditor-Notes")
                }
                .listRowBackground(Stitch.card)
            }.scrollContentBackground(.hidden).background(PaperBackground()).navigationTitle("Reisedaten").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) { Button("Speichern") { if store.updateTrip(trip) { dismiss() } } }
                }
        }
    }
}
