import XCTest
import CoreLocation
import Supabase
@testable import Album

@MainActor
final class ForecastIntegrationTests: XCTestCase {
    #if DEBUG
    func testPersonalRequestContainsOnlyRoundedDestinationCoordinates() throws {
        let url = try PersonalForecast.url(for: .init(latitude:50.087711,longitude:14.419342))
        let items = try XCTUnwrap(URLComponents(url:url,resolvingAgainstBaseURL:false)?.queryItems)
        XCTAssertEqual(items.first { $0.name == "latitude" }?.value, "50.09")
        XCTAssertEqual(items.first { $0.name == "longitude" }?.value, "14.42")
        XCTAssertFalse(url.absoluteString.contains("Prag"))
        XCTAssertThrowsError(try PersonalForecast.url(for:.init(latitude:100,longitude:14)))
    }

    func testRainWindowAndSnow() throws {
        let json = """
        {"current":{"time":100,"temperature_2m":2.1,"weather_code":3},"hourly":{"time":[0,3600,7200,25300],"weather_code":[61,71,3,61],"precipitation_probability":[90,100,10,90]}}
        """
        func forecast(_ source:String) throws -> AlbumWeather {
            try PersonalForecast.decode(Data(source.utf8),timeZone:nil,city:"Island")
        }
        let base = try forecast(json)
        XCTAssertFalse(base.isRaining)
        XCTAssertFalse(base.rainExpected)
        XCTAssertTrue(try forecast(json.replacingOccurrences(of:"100,10,90",with:"100,55,90")).rainExpected)
        XCTAssertTrue(try forecast(json.replacingOccurrences(of:"71,3,61",with:"71,61,61")).rainExpected)
        XCTAssertThrowsError(try forecast(json.replacingOccurrences(of:"[61,71,3,61]",with:"[61]")))
    }

    func testLiveDestinationForecast() async throws {
        guard ProcessInfo.processInfo.environment["ALBUM_LIVE_TRAVEL_CHECK"] != nil else {
            throw XCTSkip("Opt-in für die Wetterabfrage mit einem öffentlichen Reiseziel")
        }
        let result = try await AlbumWeather.fetch(city:"Prag")
        XCTAssertEqual(result.city, "Prag")
        XCTAssertFalse(result.summary.isEmpty)
        XCTAssertTrue(result.temperature.isFinite)
        XCTAssertNotNil(result.timeZone)
    }
    #endif

    func testGuestPageIsConfiguredInApp() throws {
        let page = try XCTUnwrap(TravelMatchLink.guestPageBase())
        XCTAssertEqual(page.scheme, "https")
        XCTAssertNotNil(page.host)
        XCTAssertNil(page.fragment)
    }

    private final class TemporaryAuth: AuthLocalStorage, @unchecked Sendable {
        private var values: [String:Data] = [:]
        private let lock = NSLock()
        func store(key:String,value:Data) throws { lock.withLock { values[key] = value } }
        func retrieve(key:String) throws -> Data? { lock.withLock { values[key] } }
        func remove(key:String) throws { lock.withLock { values[key] = nil } }
    }

    func testOptInBallotThroughAppClient() async throws {
        guard let marker = ProcessInfo.processInfo.environment["ALBUM_LIVE_TRAVEL_CHECK"],
              UUID(uuidString:marker) != nil else { throw XCTSkip("Opt-in mit eigener Testkennung erforderlich") }
        let config = try XCTUnwrap(Bundle.main.object(forInfoDictionaryKey:"SupabaseURL") as? String)
        let url = try XCTUnwrap(URL(string:config))
        let key = try XCTUnwrap(Bundle.main.object(forInfoDictionaryKey:"SupabaseAnonKey") as? String)
        let client = SupabaseClient(supabaseURL:url, supabaseKey:key,
                                    options:.init(auth:.init(storage:TemporaryAuth(),storageKey:marker,autoRefreshToken:false)))
        _ = try await client.auth.signInAnonymously(data:["album_guest_qa":.string(marker)])
        let service = try SupabaseTravelMatchService(client:client)
        let session = try await service.create(.init(title:"Album Live-Test",expiresInHours:1,maxVoters:2,showAddress:false,
                                                      tripID:nil,places:[Place(id:"a",title:"Park"),Place(id:"b",title:"Theater")]))
        do {
            let page = try XCTUnwrap(TravelMatchLink.guestPageBase())
            let link = try XCTUnwrap(TravelMatchLink.make(base:page,token:session.token))
            let (html, _) = try await URLSession.shared.data(from:link)
            XCTAssertTrue(String(decoding:html,as:UTF8.self).contains("travel-match-api"))
            var request = URLRequest(url:url.appendingPathComponent("functions/v1/travel-match"))
            request.httpMethod = "POST"
            request.setValue("application/json",forHTTPHeaderField:"Content-Type")
            request.httpBody = try JSONSerialization.data(withJSONObject:["action":"guest.vote","token":session.token,
                                                                          "voter_key":UUID().uuidString,"votes":["a":true]])
            let (_, response) = try await URLSession.shared.data(for:request)
            XCTAssertEqual((response as? HTTPURLResponse)?.statusCode,200)
            let result = try await service.results(sessionID:session.sessionID)
            XCTAssertEqual(result.candidates.first { $0.placeID == "a" }?.yes,1)
        } catch {
            try? await service.revoke(sessionID:session.sessionID)
            throw error
        }
        try await service.revoke(sessionID:session.sessionID)
        let ended = try await service.results(sessionID:session.sessionID)
        XCTAssertEqual(ended.status,"revoked")
    }
}
