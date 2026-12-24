import Foundation
import os
import Supabase
import XCTest
@testable import Album

@MainActor
final class AccountDeletionTests: XCTestCase {
    private let me = UUID()
    private let first = UUID()
    private let second = UUID()

    private var preview: String {
        """
        {"status":"preview","account_id":"\(me)",
         "owned":[{"trip_id":"\(first)","title":" Prag "}],
         "joined":[{"trip_id":"\(second)","title":"Prag"}]}
        """
    }

    private func answer(_ status: String, account: UUID? = nil) -> String {
        #"{"status":"\#(status)","account_id":"\#(account ?? me)"}"#
    }

    private func session(_ id: UUID, anonymous: Bool = true) throws -> Data {
        let user = User(id: id, appMetadata: [:], userMetadata: [:], aud: "authenticated",
                        createdAt: Date(), updatedAt: Date(), isAnonymous: anonymous)
        let session = Session(accessToken: "account-test", tokenType: "bearer", expiresIn: 3600,
                              expiresAt: Date().timeIntervalSince1970 + 3600, refreshToken: "refresh-test", user: user)
        return try JSONEncoder().encode(session)
    }

    private func fixture(_ replies: [DeletionReply], anonymous: Bool? = true, allowRemoval: Bool = true)
    throws -> (AccountDeletionService, DeletionFixture) {
        let initial = try anonymous.map { try session(me, anonymous: $0) }
        let fixture = DeletionFixture(session: initial, replies: replies, allowRemoval: allowRemoval)
        let host = UUID().uuidString.lowercased() + ".invalid"
        DeletionStub.fixtures.withLock { $0[host] = fixture }
        addTeardownBlock { DeletionStub.fixtures.withLock { $0[host] = nil } }
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [DeletionStub.self]
        let options = SupabaseClientOptions(
            auth: .init(storage: fixture, storageKey: DeletionFixture.key, autoRefreshToken: false),
            global: .init(session: URLSession(configuration: config))
        )
        let client = SupabaseClient(supabaseURL: URL(string: "https://\(host)")!, supabaseKey: "test", options: options)
        return (AccountDeletionService(client: client), fixture)
    }

    func testDeletionRequiresPreviewAndSendsExactReviewedGroups() async throws {
        let (service, fixture) = try fixture([.init(preview), .init(answer("deleted"))])
        XCTAssertEqual(fixture.calls, 0)
        let plan = try await service.preview()
        XCTAssertEqual(plan, .preview(accountID: me, owned: [.init(id: first, title: " Prag ")],
                                      joined: [.init(id: second, title: "Prag")]))
        XCTAssertEqual(plan.duplicateTitles, ["prag"])
        XCTAssertEqual(fixture.calls, 1)
        XCTAssertEqual(try fixture.request(0), ["action": "preview"] as NSDictionary)
        XCTAssertEqual(fixture.logouts, 0)
        let result = try await service.confirm(plan)
        XCTAssertEqual(result, .deleted(sessionCleared: true))
        XCTAssertEqual(fixture.calls, 2)
        let expected: NSDictionary = [
            "action": "confirm", "confirmed": true, "account_id": me.uuidString.lowercased(),
            "owned": [["trip_id": first.uuidString.lowercased(), "title": " Prag "]],
            "joined": [["trip_id": second.uuidString.lowercased(), "title": "Prag"]]
        ]
        XCTAssertEqual(try fixture.request(1), expected)
        XCTAssertEqual(fixture.logouts, 1)
        XCTAssertNil(service.client.auth.currentSession)
    }

    func testChangedAndPendingDoNotRetryOrSignOut() async throws {
        for (status, expected) in [("changed", AccountDeletionResult.changed), ("pending", .pending)] {
            let (service, fixture) = try fixture([.init(preview), .init(answer(status))])
            let plan = try await service.preview()
            let result = try await service.confirm(plan)
            XCTAssertEqual(result, expected)
            XCTAssertEqual(fixture.calls, 2)
            XCTAssertEqual(fixture.logouts, 0)
            XCTAssertEqual(service.client.auth.currentSession?.user.id, me)
        }
    }

    func testPendingPreviewNeedsExplicitResumeWithoutOldTripLists() async throws {
        let (service, fixture) = try fixture([.init(answer("pending")), .init(answer("deleted"))])
        let plan = try await service.preview()
        XCTAssertEqual(plan, .pending(accountID: me))
        XCTAssertEqual(fixture.calls, 1)
        let result = try await service.confirm(plan)
        XCTAssertEqual(result, .deleted(sessionCleared: true))
        XCTAssertEqual(try fixture.request(1), ["action": "resume", "account_id": me.uuidString.lowercased()] as NSDictionary)
    }

    func testMissingAndNonAnonymousAccountsNeverStartARequest() async throws {
        for anonymous in [nil, false] as [Bool?] {
            let (service, fixture) = try fixture([], anonymous: anonymous)
            do {
                _ = try await service.preview()
                XCTFail("Kein anonymes Konto vorhanden")
            } catch let error as AccountDeletionError {
                XCTAssertEqual(error, anonymous == nil ? .noAccount : .unsupportedAccount)
            }
            XCTAssertEqual(fixture.calls, 0)
            XCTAssertEqual(fixture.logouts, 0)
        }
    }

    func testIncompleteDuplicateAndUnexpectedPreviewsAreRejected() async throws {
        for response in [answer("preview"), answer("deleted"), answer("pending", account: UUID()),
                         preview.replacingOccurrences(of: second.uuidString, with: first.uuidString)] {
            let (service, fixture) = try fixture([.init(response)])
            do {
                _ = try await service.preview()
                XCTFail("Ungültige Vorschau")
            } catch AccountDeletionError.invalidResponse {}
            XCTAssertEqual(fixture.calls, 1)
            XCTAssertEqual(fixture.logouts, 0)
        }
    }

    func testFailedConfirmationNeverReportsSuccessOrClearsSession() async throws {
        for (code, expected) in [(401, AccountDeletionError.unauthorized), (403, .unauthorized),
                                 (404, .unavailable), (503, .unavailable), (200, .invalidResponse)] {
            let (service, fixture) = try fixture([.init(preview), .init(answer("deleted", account: UUID()), code: code)])
            let plan = try await service.preview()
            do {
                _ = try await service.confirm(plan)
                XCTFail("Keine gültige Löschbestätigung")
            } catch let error as AccountDeletionError { XCTAssertEqual(error, expected) }
            XCTAssertEqual(fixture.calls, 2)
            XCTAssertEqual(fixture.logouts, 0)
            XCTAssertEqual(service.client.auth.currentSession?.user.id, me)
        }
    }

    func testLostConfirmationNeverRepeatsDeletionAndPreviewOnlyChecksStatus() async throws {
        let (service, stub) = try fixture([
            .init(preview), .init("", connectionLost: true), .init(answer("pending"))
        ])
        let plan = try await service.preview()
        do {
            _ = try await service.confirm(plan)
            XCTFail("Löschung ohne Bestätigung")
        } catch AccountDeletionError.offline {}
        XCTAssertEqual(stub.calls, 2)
        XCTAssertEqual(stub.logouts, 0)
        XCTAssertEqual(service.currentAccountID, me)
        let refreshed = try await service.preview()
        XCTAssertEqual(refreshed, .pending(accountID: me))
        XCTAssertEqual(try stub.request(2), ["action": "preview"] as NSDictionary)
        XCTAssertEqual(stub.calls, 3)
    }

    func testAccountChangeBeforeConfirmationCancelsDeletion() async throws {
        let (service, fixture) = try fixture([.init(preview)])
        let plan = try await service.preview()
        let other = UUID()
        try fixture.store(key: DeletionFixture.key, value: session(other))
        do {
            _ = try await service.confirm(plan)
            XCTFail("Die Vorschau galt für ein anderes Konto")
        } catch AccountDeletionError.sessionChanged {}
        XCTAssertEqual(fixture.calls, 1)
        XCTAssertEqual(fixture.logouts, 0)
        XCTAssertEqual(service.client.auth.currentSession?.user.id, other)
    }

    func testDelayedDeletionReceiptNeverSignsOutAnotherAccount() async throws {
        let other = UUID()
        let (service, fixture) = try fixture([.init(preview), .init(answer("deleted"), replacement: session(other))])
        let plan = try await service.preview()
        let result = try await service.confirm(plan)
        XCTAssertEqual(result, .deleted(sessionCleared: true))
        XCTAssertEqual(fixture.logouts, 0)
        XCTAssertEqual(service.client.auth.currentSession?.user.id, other)
    }

    func testServerDeletionAndLocalSessionCleanupAreSeparateResults() async throws {
        let (service, fixture) = try fixture([.init(preview), .init(answer("deleted"))], allowRemoval: false)
        let plan = try await service.preview()
        let result = try await service.confirm(plan)
        XCTAssertEqual(result, .deleted(sessionCleared: false))
        XCTAssertEqual(fixture.logouts, 1)
        XCTAssertEqual(service.client.auth.currentSession?.user.id, me)
    }
}

private struct DeletionReply: Sendable {
    let json: String
    let code: Int
    let replacement: Data?
    let connectionLost: Bool
    init(_ json: String, code: Int = 200, replacement: Data? = nil, connectionLost: Bool = false) {
        self.connectionLost = connectionLost
        self.json = json
        self.code = code
        self.replacement = replacement
    }
}

private struct DeletionFixture: AuthLocalStorage {
    static let key = "test.account.session"
    private let session: OSAllocatedUnfairLock<Data?>
    private let allowRemoval: Bool
    private let replies: [DeletionReply]
    private let requests = OSAllocatedUnfairLock(initialState: [Data]())
    let logoutCount = OSAllocatedUnfairLock(initialState: 0)

    init(session: Data?, replies: [DeletionReply], allowRemoval: Bool) {
        self.session = .init(initialState: session)
        self.replies = replies
        self.allowRemoval = allowRemoval
    }

    func retrieve(key: String) throws -> Data? { key == Self.key ? session.withLock { $0 } : nil }
    func store(key: String, value: Data) throws {
        if key == Self.key { session.withLock { $0 = value } }
    }
    func remove(key: String) throws {
        if key == Self.key, allowRemoval { session.withLock { $0 = nil } }
    }

    var calls: Int { requests.withLock { $0.count } }
    var logouts: Int { logoutCount.withLock { $0 } }
    func request(_ index: Int) throws -> NSDictionary {
        let data = try XCTUnwrap(requests.withLock { $0.indices.contains(index) ? $0[index] : nil })
        return try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? NSDictionary)
    }

    func record(_ data: Data) -> DeletionReply {
        let index = requests.withLock { $0.append(data); return $0.count - 1 }
        guard replies.indices.contains(index) else {
            XCTFail("Unerwartete zusätzliche Kontolöschungsanfrage")
            return DeletionReply("{}", code: 500)
        }
        let reply = replies[index]
        if let replacement = reply.replacement { session.withLock { $0 = replacement } }
        return reply
    }
}

private final class DeletionStub: URLProtocol {
    static let fixtures = OSAllocatedUnfairLock(initialState: [String: DeletionFixture]())
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        guard let url = request.url, let host = url.host, let fixture = Self.fixtures.withLock({ $0[host] }) else {
            XCTFail("Keine lokale Testantwort eingerichtet")
            client?.urlProtocol(self, didFailWithError: URLError(.badURL))
            return
        }
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer account-test")
        let reply: DeletionReply
        switch url.path {
        case "/functions/v1/delete-account":
            if let data = request.httpBody {
                reply = fixture.record(data)
            } else if let stream = request.httpBodyStream {
                stream.open()
                defer { stream.close() }
                let json = try? JSONSerialization.jsonObject(with: stream, options: [])
                reply = fixture.record((try? JSONSerialization.data(withJSONObject: json ?? [:])) ?? Data())
            } else {
                XCTFail("Anfrage ohne Inhalt")
                reply = DeletionReply("{}", code: 400)
            }
        case "/auth/v1/logout":
            XCTAssertEqual(url.query, "scope=local")
            fixture.logoutCount.withLock { $0 += 1 }
            reply = DeletionReply("{}")
        default:
            XCTFail("Unerwartete Anfrage an \(url.path)")
            reply = DeletionReply("{}", code: 400)
        }
        if reply.connectionLost {
            client?.urlProtocol(self, didFailWithError: URLError(.networkConnectionLost))
            return
        }
        let response = HTTPURLResponse(url: url, statusCode: reply.code, httpVersion: nil,
                                       headerFields: ["Content-Type": "application/json"])!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(reply.json.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }
}
