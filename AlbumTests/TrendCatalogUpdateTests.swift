import XCTest
@testable import Album

/// Alle Antworten kommen aus dem Test. Nichts geht ins Netz.
final class TrendCatalogUpdateTests: XCTestCase {
    private var roots: [URL] = []

    override func tearDown() {
        for root in roots { try? FileManager.default.removeItem(at: root) }
        roots = []
        super.tearDown()
    }

    private func bundled() throws -> TrendCatalog { try XCTUnwrap(TrendCatalog.bundled) }

    /// Kalendertag relativ zum Stand der mitgelieferten Liste.
    private func date(_ offset: Int) throws -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(secondsFromGMT: 0))
        let parts = try bundled().asOf.rawValue.split(separator: "-").compactMap { Int($0) }
        let start = try XCTUnwrap(calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: 12)))
        return try XCTUnwrap(calendar.date(byAdding: .day, value: offset, to: start))
    }

    private func day(_ offset: Int) throws -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: try date(offset))
    }

    private func makeUpdater() throws -> TrendCatalogUpdater {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("TrendUpdate-\(UUID().uuidString)")
        roots.append(root)
        var updater = TrendCatalogUpdater(directory: root, bundled: try bundled())
        let today = try date(10)
        updater.source = URL(string: "https://album.example/trends.json")
        updater.now = { today }
        updater.transport = { _ in throw URLError(.notConnectedToInternet) }
        return updater
    }

    /// Ohne Web-Adresse wird nie etwas abgerufen, die mitgelieferte Liste bleibt.
    func testWithoutWebAddressNothingIsRequested() async throws {
        var updater = try makeUpdater()
        updater.source = nil
        updater.transport = { _ in
            XCTFail("Es darf keine Anfrage geben")
            throw URLError(.badURL)
        }
        let outcome = await updater.refreshIfDue()
        XCTAssertEqual(outcome, .notConfigured)
        XCTAssertNil(updater.stored())
    }

    /// Die mitgelieferte Liste mit neuem Stand und beliebiger Änderung als JSON.
    private func catalogData(asOf offset: Int = 5, change: (inout [String: Any]) throws -> Void = { _ in }) throws -> Data {
        let encoded = try JSONEncoder().encode(try bundled())
        let object = try JSONSerialization.jsonObject(with: encoded)
        var json = try XCTUnwrap(object as? [String: Any])
        json["asOf"] = try day(offset)
        try change(&json)
        return try JSONSerialization.data(withJSONObject: json)
    }

    private func changeFirstCity(_ json: inout [String: Any], _ change: (inout [String: Any]) throws -> Void) throws {
        var cities = try XCTUnwrap(json["cities"] as? [[String: Any]])
        try change(&cities[0])
        json["cities"] = cities
    }

    private func changeFirst(_ key: String, in json: inout [String: Any], _ change: (inout [String: Any]) -> Void) throws {
        try changeFirstCity(&json) { city in
            var items = try XCTUnwrap(city[key] as? [[String: Any]])
            change(&items[0])
            city[key] = items
        }
    }

    private func answer(_ data: Data, status: Int = 200) -> TrendCatalogUpdater.Transport {
        return { request in
            let url = try XCTUnwrap(request.url)
            let response = try XCTUnwrap(HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil))
            return (data, response)
        }
    }

    func testBundledListPassesTheStrictCheck() throws {
        XCTAssertTrue(try bundled().isConsistent)
    }

    func testNewerListIsStored() async throws {
        var updater = try makeUpdater()
        XCTAssertNil(updater.stored())
        updater.transport = answer(try catalogData())
        let outcome = await updater.refreshIfDue()
        XCTAssertEqual(outcome, .stored)
        XCTAssertEqual(updater.stored()?.asOf.rawValue, try day(5))
    }

    func testBadListsAreRejected() throws {
        let updater = try makeUpdater()
        XCTAssertNotNil(updater.validated(try catalogData()))
        XCTAssertNil(updater.validated(Data("<html></html>".utf8)))
        XCTAssertNil(updater.validated(try catalogData(asOf: 0)), "gleicher Stand")
        XCTAssertNil(updater.validated(try catalogData(asOf: -1)), "älter")
        XCTAssertNil(updater.validated(try catalogData(asOf: 100)), "Zukunft")
        XCTAssertNil(updater.validated(try catalogData { $0["version"] = 99 }))
        XCTAssertNil(updater.validated(try catalogData { $0["cities"] = [[String: Any]]() }))
        XCTAssertNil(updater.validated(try catalogData { json in
            let cities = try XCTUnwrap(json["cities"] as? [[String: Any]])
            json["cities"] = Array(cities.dropFirst())
        }), "Stadt verloren")
        XCTAssertNil(updater.validated(try catalogData { json in
            try self.changeFirst("places", in: &json) { $0["latitude"] = 190.0 }
        }))
        XCTAssertNil(updater.validated(try catalogData { json in
            try self.changeFirst("places", in: &json) { $0["longitude"] = 100.0 }
        }), "weit weg von der Stadt")
        XCTAssertNil(updater.validated(try catalogData { json in
            try self.changeFirstCity(&json) { city in
                var places = try XCTUnwrap(city["places"] as? [[String: Any]])
                places.append(places[0])
                city["places"] = places
            }
        }), "doppelte Kennung")
        XCTAssertNil(updater.validated(try catalogData { json in
            try self.changeFirst("sources", in: &json) { $0["url"] = "http://example.com/liste" }
        }))
        XCTAssertNil(updater.validated(try catalogData { json in
            try self.changeFirst("trips", in: &json) { $0["days"] = [["title": "Tag", "placeIDs": ["gibt-es-nicht"]]] }
        }))
        var tooBig = try catalogData()
        tooBig.append(Data(repeating: 0x20, count: TrendCatalogUpdater.sizeLimit))
        XCTAssertNil(updater.validated(tooBig))
    }

    func testFailuresKeepTheBundledList() async throws {
        var updater = try makeUpdater()
        updater.transport = answer(try catalogData(), status: 404)
        let outcome = await updater.refreshIfDue()
        XCTAssertEqual(outcome, .rejected)
        XCTAssertNil(updater.stored())
    }

    func testAsksAtMostOnceAWeek() async throws {
        var updater = try makeUpdater()
        var calls = 0
        let data = try catalogData()
        let reply = answer(data)
        updater.transport = { request in
            calls += 1
            return try await reply(request)
        }
        let start = try date(10)
        for (days, expected) in [(0, 1), (6, 1), (7, 2)] {
            let moment = start.addingTimeInterval(Double(days) * 24 * 60 * 60)
            updater.now = { moment }
            await updater.refreshIfDue()
            XCTAssertEqual(calls, expected, "Tag \(days)")
        }
    }

    func testOfflineDoesNotUseUpTheWeek() async throws {
        var updater = try makeUpdater()
        let first = await updater.refreshIfDue()
        XCTAssertEqual(first, .unreachable)
        updater.transport = answer(try catalogData())
        let second = await updater.refreshIfDue()
        XCTAssertEqual(second, .stored)
    }

    func testOlderDownloadDoesNotReplaceANewerStoredList() async throws {
        var updater = try makeUpdater()
        updater.transport = answer(try catalogData(asOf: 8))
        await updater.refreshIfDue()
        updater.transport = answer(try catalogData(asOf: 5))
        let later = try date(20)
        updater.now = { later }
        let outcome = await updater.refreshIfDue()
        XCTAssertEqual(outcome, .rejected)
        XCTAssertEqual(updater.stored()?.asOf.rawValue, try day(8))
    }

    func testNeverLoadsInTests() {
        XCTAssertNil(TrendCatalogUpdater.live(environment: ["ALBUM_TEST_STORE": "slot-trend"]))
        XCTAssertNil(TrendCatalogUpdater.live(environment: ["XCTestConfigurationFilePath": "/tmp/x"]))
        XCTAssertNil(TrendCatalogUpdater.live())
        XCTAssertEqual(TrendCatalog.current?.asOf, TrendCatalog.bundled?.asOf)
        XCTAssertNotNil(TrendCatalogUpdater.live(environment: [:]))
    }
}
