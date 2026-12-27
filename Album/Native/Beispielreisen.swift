#if DEBUG
import Foundation

@MainActor struct Beispielreisen: Identifiable {
    let id = UUID()
    let library: TripLibrary

    private init(library: TripLibrary) { self.library = library }

    func close() {
        library.showLibrary()
        try? FileManager.default.removeItem(at: library.root)
    }

    static func make() throws -> Beispielreisen {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("Album-Beispielreisen-\(UUID().uuidString)", isDirectory: true)
        let library = TripLibrary(root: root,
                                  legacyRoot: root.appendingPathComponent("Legacy"),
                                  shareInbox: ShareInbox(root: root.appendingPathComponent("Share")),
                                  storeFactory: { url, inbox, publishes in
                                      AlbumStore(root: url, shareInbox: inbox, publishesShareContext: publishes, localName: "Du")
                                  },
                                  syncServiceFactory: { throw AlbumSyncError.missingConfiguration })
        do {
            for trip in trips {
                guard let first = TripDay(year: 2027, month: trip.month, day: trip.start),
                      let third = TripDay(year: 2027, month: trip.month, day: trip.start + 2),
                      let last = TripDay(year: 2027, month: trip.month, day: trip.start + 3),
                      let id = library.createBlankTrip(title: trip.city, destination: trip.city, startDate: first, endDate: last),
                      library.open(id), let store = library.activeStore else { throw CocoaError(.fileWriteUnknown) }

                store.data.trip.timeZoneIdentifier = trip.zone
                store.data.trip.travelers = ["Lena", "Marek"]
                if trip.city == "Prag" {
                    let group = ["Lena", "Marek", store.me]
                    store.data.trip.expenses = [
                        TravelExpense(title: "Unterkunft", amountCents: 8700, payer: "Lena", participants: group),
                        TravelExpense(title: "Essen", amountCents: 6300, payer: "Marek", participants: group),
                        TravelExpense(title: "Bahn", amountCents: 3750, payer: store.me, participants: group)
                    ]
                }
                store.data.places = trip.ideas.enumerated().map { index, idea in
                    var place = idea
                    place.author = index == 0 ? "Lena" : "Marek"
                    place.approvals = index == 1 ? ["Lena", "Marek"] : [place.author]
                    return place
                } + trip.stops.enumerated().map { index, stop in
                    var place = stop
                    place.franked = true
                    place.visited = index == 0
                    place.plannedDate = third
                    place.dayOrder = index
                    return place
                }
                guard store.persist() else { throw CocoaError(.fileWriteUnknown) }
                library.refreshActiveEntry()
            }
            guard let prague = library.entries.first, library.open(prague.id), library.showLibrary() else {
                throw CocoaError(.fileWriteUnknown)
            }
            return Beispielreisen(library: library)
        } catch {
            library.activeStore?.stopOwnedCallbacks()
            try? FileManager.default.removeItem(at: root)
            throw error
        }
    }

    private struct Trip {
        let city: String
        let month: Int
        let start: Int
        let zone: String
        let ideas: [Place]
        let stops: [Place]
    }

    private static func place(_ name: String, _ category: String, address: String, _ note: String, _ lat: Double, _ lng: Double) -> Place {
        Place(title: name, note: note, category: category, address: address, lat: lat, lng: lng,
              planningSchemaVersion: 2, automaticPhotoSuppressed: true)
    }

    private static var trips: [Trip] {
        [
            Trip(city: "Prag", month: 10, start: 7, zone: "Europe/Prague", ideas: [
                place("An der Moldau", "Sehenswert", address: "Moldauufer, Prag", "Wie wär’s mit einem Spaziergang, wenn die Lichter angehen?", 50.0810, 14.4125),
                place("Petřín", "Aussicht", address: "Kleinseite, Prag", "Schaffen wir es zum Sonnenuntergang auf den Hügel?", 50.0835, 14.3951),
                place("Über den Dächern", "Aussicht", address: "Altstadt, Prag", "Von hier kann man die ganze Altstadt sehen.", 50.0870, 14.4207)
            ], stops: [
                place("Karlsbrücke", "Sehenswert", address: "Kleinseite, Prag", "Vor neun war es fast still auf der Brücke. Dann kam das erste Boot.", 50.0865, 14.4114),
                place("St. Nikolaus", "Sehenswert", address: "Kleinseite, Prag", "Vom Turm aus sehen wir bis zur Teynkirche.", 50.0880, 14.4033),
                place("Lokál", "Essen & Trinken", address: "Kleinseite, Prag", "Ein langer Tisch direkt am Fenster.", 50.0877, 14.4066)
            ]),
            Trip(city: "Porto", month: 8, start: 12, zone: "Europe/Lisbon", ideas: [
                place("Ribeira", "Sehenswert", address: "Ribeira, Porto", "Wie wär’s mit einem Abend am Wasser, direkt an der Brücke?", 41.1405, -8.6130),
                place("Jardim do Morro", "Aussicht", address: "Vila Nova de Gaia", "Von der Wiese aus geht die Sonne über Porto unter.", 41.1378, -8.6097),
                place("São Bento", "Sehenswert", address: "Altstadt, Porto", "Schauen wir uns die blauen Fliesen an?", 41.1456, -8.6108)
            ], stops: [
                place("Ponte Luís I", "Sehenswert", address: "Ribeira, Porto", "Der erste Blick über den Douro.", 41.1400, -8.6094),
                place("Sé do Porto", "Sehenswert", address: "Altstadt, Porto", "Von hier sehen wir die roten Dächer.", 41.1428, -8.6111),
                place("Mercado do Bolhão", "Essen & Trinken", address: "Baixa, Porto", "Die frischen Feigen sind ein Traum.", 41.1487, -8.6078)
            ]),
            Trip(city: "Luzern", month: 6, start: 10, zone: "Europe/Zurich", ideas: [
                place("Am See", "Sehenswert", address: "Seeufer, Luzern", "Wollen wir zum Abendlicht noch eine Runde am See drehen?", 47.0539, 8.3153),
                place("Gütsch", "Aussicht", address: "Gütsch, Luzern", "Von da sehen wir die ganze Stadt.", 47.0524, 8.2917),
                place("Hofkirche", "Sehenswert", address: "Altstadt, Luzern", "Treffen wir uns auf der Treppe?", 47.0561, 8.3143)
            ], stops: [
                place("Kapellbrücke", "Sehenswert", address: "Altstadt, Luzern", "Am Morgen war die Brücke noch fast leer.", 47.0517, 8.3075),
                place("Museggmauer", "Aussicht", address: "Altstadt, Luzern", "Von der Mauer aus sieht man den See.", 47.0552, 8.3057),
                place("Weinmarkt", "Essen & Trinken", address: "Altstadt, Luzern", "Ein Tisch im Schatten des Brunnens.", 47.0521, 8.3045)
            ])
        ]
    }
}
#endif
