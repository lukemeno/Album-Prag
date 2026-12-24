import SwiftUI
import MapKit

struct Destination {
    enum Artwork { case prague, coast, map }
    struct Place {
        let name: String
        let coordinate: CLLocationCoordinate2D
        let symbol: String
        init(_ name: String, _ lat: Double, _ lon: Double, _ symbol: String) {
            self.name = name
            coordinate = .init(latitude: lat, longitude: lon)
            self.symbol = symbol
        }
    }
    let title: String
    let artwork: Artwork
    let sights: [Place]
    static let prague = Destination(title: "Prag", artwork: .prague, sights: [
        .init("Karlsbrücke",50.0865,14.4114,"water.waves"), .init("Prager Burg",50.0909,14.4005,"building.2"),
        .init("Café Louvre",50.0821,14.4188,"cup.and.saucer"), .init("Altstädter Ring",50.0875,14.4213,"clock"),
        .init("Petřín",50.0835,14.3951,"tree"), .init("Nationalmuseum",50.0792,14.4308,"building.columns"),
        .init("Kampa",50.0839,14.4081,"leaf"), .init("Vyšehrad",50.0648,14.4178,"shield")
    ])
    static let coast = Destination(title: "Amalfiküste", artwork: .coast, sights: [
        .init("Positano",40.628,14.486,"beach.umbrella"), .init("Amalfi",40.634,14.603,"sailboat"),
        .init("Atrani",40.636,14.610,"sun.max"), .init("Ravello",40.649,14.612,"building.columns"),
        .init("Minori",40.650,14.627,"leaf"), .init("Maiori",40.648,14.641,"water.waves"),
        .init("Cetara",40.647,14.701,"fish"), .init("Vietri sul Mare",40.672,14.728,"ferry")
    ])
}

struct DestinationPicker: View {
    @Binding var trip: Destination
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var loading = false
    @State private var error = ""
    @State private var request: Task<Void, Never>?

    var body: some View {
        NavigationStack {
            List {
                Section("Beispielreisen") {
                    ForEach([Destination.prague, .coast], id: \.title) { option in
                        Button { trip = option; dismiss() } label: {
                            HStack {
                                Text(option.title)
                                Spacer()
                                if trip.title == option.title { Image(systemName: "checkmark") }
                            }
                        }
                    }
                }
                Section {
                    TextField("Stadt oder Region", text: $query).disabled(loading)
                        .submitLabel(.search).onSubmit { search() }
                    Button("Orte suchen", action: search).disabled(loading || query.isEmpty)
                    if loading { ProgressView() }
                    if !error.isEmpty { Text(error).foregroundStyle(.secondary) }
                } footer: {
                    Text("Apple Karten sucht nach Sehenswürdigkeiten. Die Galerie zeigt sie als Beispielplan mit einer Karte des Ziels.")
                }
            }
            .navigationTitle("Reiseziel")
            .toolbar { Button("Schließen") { dismiss() } }
        }.onDisappear { request?.cancel() }
    }

    private func search() {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !loading, !term.isEmpty else { return }
        loading = true
        error = ""
        request = Task { @MainActor in
            defer { loading = false }
            do {
                let location = MKLocalSearch.Request()
                location.naturalLanguageQuery = term
                location.resultTypes = .address
                let region = try await MKLocalSearch(request: location).start()
                guard let center = region.mapItems.first?.placemark.coordinate else { throw MKError(.placemarkNotFound) }
                let nearby = MKLocalSearch.Request()
                nearby.region = MKCoordinateRegion(center: center, latitudinalMeters: 12000, longitudinalMeters: 12000)
                nearby.naturalLanguageQuery = "Sehenswürdigkeiten"
                nearby.resultTypes = .pointOfInterest
                let results = try await MKLocalSearch(request: nearby).start()
                var seen = Set<String>()
                let sights = results.mapItems.compactMap { item -> Destination.Place? in
                    let p = item.placemark.coordinate
                    guard let name = item.name, !name.isEmpty,
                          CLLocation(latitude: p.latitude, longitude: p.longitude).distance(from: CLLocation(latitude: center.latitude, longitude: center.longitude)) < 15000,
                          seen.insert(name).inserted else { return nil }
                    return .init(name, p.latitude, p.longitude, "mappin.circle")
                }
                guard sights.count >= 3 else { throw MKError(.placemarkNotFound) }
                try Task.checkCancellation()
                trip = Destination(title: region.mapItems.first?.name ?? term, artwork: .map, sights: Array(sights.prefix(8)))
                dismiss()
            } catch {
                self.error = "Keine passende Route gefunden. Prüfe die Verbindung oder ergänze das Land."
            }
        }
    }
}
