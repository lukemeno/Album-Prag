import XCTest
@testable import Album

@MainActor
final class LocalTravelHelpTests: XCTestCase {
    private func makeStore() -> AlbumStore {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        addTeardownBlock { try? FileManager.default.removeItem(at: root) }
        let store = AlbumStore(root: root, publishesShareContext: false)
        store.data.trip = .legacyPrague()
        let day = TripInfo.legacyPragueStart
        store.data.places = [
            Place(title: "Café am Park", category: "Essen & Trinken", franked: true, plannedDate: day, dayOrder: 1),
            Place(title: "Brücke", franked: true, visited: true, plannedDate: day, dayOrder: 0),
            Place(title: "Stadtmuseum"),
            Place(title: "Galerie", deferred: true),
            Place(title: "Altes Kino", deleted: true)
        ]
        return store
    }

    func testIsolatedServiceDoesNotRequestLocationOrChangeStoredPlaces() async throws {
        guard AssistantService.isLocal else { return XCTFail("Isolierter Test darf keinen Online-Assistenten starten.") }
        XCTAssertFalse(AssistantService.allowsLocation)
        let location = await AssistantLocationProvider().request()
        XCTAssertNil(location)
        let store = makeStore()
        let before = store.data.places
        let result = try await AssistantService().send(store: store, message: NativeFABAction.rainPrompt,
                                                       history: [], preferences: [], location: nil, webSearch: true)
        XCTAssertTrue(result.answer.contains("Lokal aus deinem Album"))
        XCTAssertTrue(result.answer.contains("Café am Park"))
        XCTAssertTrue(result.answer.contains("Stadtmuseum"))
        XCTAssertFalse(result.answer.contains("Brücke"))
        XCTAssertFalse(result.answer.contains("Galerie"))
        XCTAssertFalse(result.answer.contains("Altes Kino"))
        XCTAssertFalse(result.answer.contains("°"))
        XCTAssertTrue(result.sources.isEmpty && result.places.isEmpty && result.plan.isEmpty)
        XCTAssertNil(result.usage)
        XCTAssertEqual(store.data.places, before)
    }

    func testPlanUsesTripDateAndOriginalOrderWithoutBookingInformation() throws {
        let store = makeStore()
        store.data.trip.bookingNumber = "PRIVATE-123"
        let now = try XCTUnwrap(ISO8601DateFormatter().date(from: "2026-10-03T22:30:00Z"))
        let calendar = TripCalendar(trip: store.data.trip, now: { now })
        let result = LocalTravelHelp.reply(to: "Plane den heutigen Tag für uns.", store: store, calendar: calendar)
        XCTAssertTrue(result.answer.contains("1. Brücke · besucht\n2. Café am Park"))
        XCTAssertFalse(result.answer.contains("PRIVATE-123"))
    }

    func testFoodUnknownRequestAndEmptyAlbum() {
        let store = makeStore()
        let food = LocalTravelHelp.reply(to: "Welche Essenstipps aus unseren Ideen passen heute?", store: store)
        XCTAssertTrue(food.answer.contains("Café am Park"))
        XCTAssertFalse(food.answer.contains("Stadtmuseum"))
        store.data.places = []
        XCTAssertTrue(LocalTravelHelp.reply(to: "Regenplan", store: store).answer.contains("Speichere"))
        XCTAssertTrue(LocalTravelHelp.reply(to: "Gibt es Flugangebote?", store: store).answer.contains("Tagesplan"))
    }
}
