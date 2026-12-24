import XCTest
import CoreLocation
@testable import Album

/// Feste Uhrzeit je Ort. Fehlerfälle, vor dem Code aufgeschrieben:
/// 1. Alte Datei ohne Feld öffnet nicht oder bekommt eine erfundene Zeit.
/// 2. Kaputter Wert (−1, 1440, Text) macht die ganze Reise unlesbar.
/// 3. Gesetzte Zeit fehlt nach dem Neustart.
/// 4. Gelöschte Zeit fehlt im Payload statt als `null` gesendet zu werden und kommt vom Server zurück.
/// 5. Zwei Geräte: Die Zeit folgt der jüngeren Umbenennung statt der jüngeren Planung.
/// 6. Nur die Uhrzeit geändert, aber die Planung gilt nicht als geändert.
/// 7. Ort aus dem Plan genommen, Zeit bleibt hängen. Oder: anderer Tag, Zeit ist weg.
/// 8. Rückgängig im Assistenten verliert die Zeit.
/// 9. Schätzung oder Vorschlag überschreibt die feste Zeit oder legt sie auf einen anderen Tag.
@MainActor
final class PlannedMinuteTests: XCTestCase {
    private var roots: [URL] = []

    override func tearDownWithError() throws {
        for root in roots { try? FileManager.default.removeItem(at: root) }
        roots.removeAll()
        try super.tearDownWithError()
    }

    private func root() -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("planned-minute-\(UUID().uuidString)", isDirectory: true)
        roots.append(url)
        return url
    }

    private func day(_ number: Int) -> TripDay { TripDay(rawValue: String(format: "2028-04-%02d", number))! }

    private func place(_ id: String, day number: Int? = 3, order: Int? = 0, minute: Int? = nil, category: String = "Sehenswert") -> Place {
        var place = Place(id: id, title: id, category: category, lat: 35.0, lng: 135.77, franked: true,
                          plannedDate: number.map(day), planningSchemaVersion: 2, dayOrder: order,
                          updatedAt: Date(timeIntervalSince1970: 1_700_000_000))
        place.plannedMinute = minute
        return place
    }

    private func makeStore(_ places: [Place], root: URL? = nil) -> AlbumStore {
        let store = AlbumStore(root: root ?? self.root(), shareInbox: ShareInbox(root: self.root()))
        store.data.places = places
        store.data.trip.title = "Kyoto"
        store.data.trip.startDate = day(3)
        store.data.trip.endDate = day(5)
        store.data.trip.planningSchemaVersion = 2
        XCTAssertTrue(store.persist())
        return store
    }

    private func json(_ place: Place) throws -> [String: Any] {
        try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(place)) as? [String: Any])
    }

    private func decode(_ fields: [String: Any]) throws -> Place {
        try JSONDecoder().decode(Place.self, from: JSONSerialization.data(withJSONObject: fields))
    }

    // MARK: Lesen und Schreiben

    func testOldFileWithoutFieldOpensUnchanged() throws {
        var old = try json(place("a"))
        old.removeValue(forKey: "plannedMinute")
        let opened = try decode(old)
        XCTAssertNil(opened.plannedMinute)
        XCTAssertEqual(opened, place("a"))
    }

    func testValuesOutsideTheDayReadAsNil() throws {
        for (raw, expected) in [(0, 0), (1439, 1439), (-1, nil), (1440, nil)] as [(Int, Int?)] {
            var fields = try json(place("a"))
            fields["plannedMinute"] = raw
            XCTAssertEqual(try decode(fields).plannedMinute, expected, "Rohwert \(raw)")
        }
        var fields = try json(place("a"))
        fields["plannedMinute"] = "14:30"
        XCTAssertNil(try decode(fields).plannedMinute)
        fields["plannedMinute"] = NSNull()
        XCTAssertNil(try decode(fields).plannedMinute)
    }

    func testClearedTimeIsSentAsNull() throws {
        XCTAssertEqual(try json(place("a", minute: 870))["plannedMinute"] as? Int, 870)
        let cleared = try json(place("a"))
        XCTAssertTrue(cleared.keys.contains("plannedMinute"))
        XCTAssertTrue(cleared["plannedMinute"] is NSNull)
    }

    func testSetTimeSurvivesRestartAndCanBeRemoved() throws {
        let folder = root()
        let store = makeStore([place("a")], root: folder)
        XCTAssertTrue(store.setPlannedMinute(870, for: "a"))
        let reopened = AlbumStore(root: folder, shareInbox: ShareInbox(root: root()))
        XCTAssertEqual(reopened.places.first?.plannedMinute, 870)
        XCTAssertTrue(reopened.setPlannedMinute(nil, for: "a"))
        XCTAssertNil(AlbumStore(root: folder, shareInbox: ShareInbox(root: root())).places.first?.plannedMinute)
    }

    // MARK: Abgleich

    func testPlanTimestampDecidesConflictNotTheNewerRename() {
        var local = place("a", minute: 870)
        local.planningUpdatedAt = Date(timeIntervalSince1970: 200)
        local.updatedAt = Date(timeIntervalSince1970: 200)
        var remote = place("a", minute: 600)
        remote.title = "Umbenannt"
        remote.planningUpdatedAt = Date(timeIntervalSince1970: 100)
        remote.updatedAt = Date(timeIntervalSince1970: 900)
        let merged = AlbumMerge.place(local: local, remote: remote)
        XCTAssertEqual(merged.title, "Umbenannt")
        XCTAssertEqual(merged.plannedMinute, 870)

        // Auch das Löschen einer Zeit ist eine Entscheidung und gewinnt, wenn es jünger ist.
        remote.plannedMinute = nil
        remote.planningUpdatedAt = Date(timeIntervalSince1970: 300)
        XCTAssertNil(AlbumMerge.place(local: local, remote: remote).plannedMinute)
    }

    func testChangedTimeStampsThePlanButTitleDoesNot() throws {
        let store = makeStore([place("a", minute: 600)])
        var edited = try XCTUnwrap(store.places.first)
        edited.title = "Neuer Name"
        store.upsert(edited)
        XCTAssertNil(store.places.first?.planningUpdatedAt)
        edited = try XCTUnwrap(store.places.first)
        edited.plannedMinute = 660
        store.upsert(edited)
        XCTAssertNotNil(store.places.first?.planningUpdatedAt)
        XCTAssertTrue(store.data.dirty.contains("a"))
    }

    // MARK: Planen

    func testMovingKeepsAndUnplanningClearsTheTime() throws {
        let store = makeStore([place("a", minute: 870)])
        store.assign(try XCTUnwrap(store.places.first), toDate: day(4))
        XCTAssertEqual(store.places.first?.plannedMinute, 870)
        store.assign(try XCTUnwrap(store.places.first), toDate: nil)
        XCTAssertNil(store.places.first?.plannedMinute)
    }

    func testSettingATimeSortsThePlaceIntoTheDay() {
        let store = makeStore([place("a"), place("b", order: 1), place("c", order: 2)])
        XCTAssertTrue(store.setPlannedMinute(20 * 60, for: "a"))
        XCTAssertEqual(store.plan(for: day(3)).map(\.id), ["b", "c", "a"])
        XCTAssertTrue(store.setPlannedMinute(9 * 60, for: "c"))
        XCTAssertEqual(store.plan(for: day(3)).map(\.id), ["c", "b", "a"])
        XCTAssertFalse(store.setPlannedMinute(1440, for: "a"))
        XCTAssertEqual(store.places.first { $0.id == "a" }?.plannedMinute, 20 * 60)
    }

    func testFixedTimesStayInOrderAfterMergingTwoDevices() {
        // Jedes Gerät hat für sich eine gültige Reihenfolge, erst zusammen widersprechen sie sich.
        let store = makeStore([place("abends", order: 0, minute: 19 * 60), place("offen", order: 1), place("morgens", order: 2, minute: 9 * 60)])
        XCTAssertEqual(store.plan(for: day(3)).map(\.id), ["morgens", "offen", "abends"])
    }

    func testEstimatesFollowFixedTimesAndAreMarked() {
        let store = makeStore([place("a"), place("b", order: 1, minute: 15 * 60), place("c", order: 2)])
        let stops = store.stops(for: day(3))
        XCTAssertEqual(stops.map(\.isFixed), [false, true, false])
        XCTAssertEqual(stops[1].arrivalMinute, 15 * 60)
        XCTAssertEqual(stops[1].slot, "nachmittags")
        XCTAssertEqual(stops[2].arrivalMinute, 16 * 60)
    }

    func testTooTightTimeStaysFixedAndSaysSo() {
        let store = makeStore([place("a"), place("b", order: 1, minute: 10 * 60 + 15)])
        let stops = store.stops(for: day(3))
        XCTAssertEqual(stops[1].arrivalMinute, 10 * 60 + 15)
        XCTAssertEqual(stops[1].note, "davor wird es knapp")
    }

    func testProposalKeepsDayAndTimeOfFixedPlaces() throws {
        let store = makeStore([place("fest", day: 4, order: 0, minute: 11 * 60), place("frei", day: nil, order: nil), place("auch", day: 3)])
        let calendar = store.tripCalendar
        let proposal = DayPlanGenerator.plan(places: store.franked, hotel: nil, calendar: calendar, keepAssigned: false)
        let stop = try XCTUnwrap(proposal.days[day(4)]?.first { $0.id == "fest" })
        XCTAssertEqual(stop.arrivalMinute, 11 * 60)
        XCTAssertTrue(store.apply(proposal))
        XCTAssertEqual(store.places.first { $0.id == "fest" }?.plannedMinute, 11 * 60)
        XCTAssertEqual(store.places.first { $0.id == "fest" }?.plannedDate, day(4))
    }

    func testAssistantUndoRestoresTheTime() throws {
        let store = makeStore([place("a", day: 3, minute: 870)])
        let actions = AssistantActions(store: store)
        try actions.apply([AssistantDay(date: day(5), placeIDs: ["a"], note: "")], to: store)
        XCTAssertEqual(store.places.first?.plannedMinute, 870)
        try actions.undo(in: store)
        XCTAssertEqual(store.places.first?.plannedMinute, 870)
        XCTAssertEqual(store.places.first?.plannedDate, day(3))
        XCTAssertTrue(store.applyAssistantDayAssignments([.init(placeID: "a", date: nil, dayOrder: nil)]))
        XCTAssertNil(store.places.first?.plannedMinute)
        XCTAssertTrue(store.applyAssistantDayAssignments([.init(placeID: "a", date: day(3), dayOrder: 0, plannedMinute: 870)]))
        XCTAssertEqual(store.places.first?.plannedMinute, 870)
    }
}
