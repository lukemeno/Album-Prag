import Foundation
import os
import Supabase
import XCTest
@testable import Album

@MainActor
final class InvitationAccessTests: XCTestCase {
    private let token = String(repeating: "a", count: 43)

    private func service(_ scenario: String, signedIn: Bool = true) throws -> SupabaseSync {
        SupabaseSync(client: try client(scenario, signedIn: signedIn))
    }

    private func client(_ scenario: String, signedIn: Bool = true, expired: Bool = false) throws -> SupabaseClient {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [InvitationStub.self]
        let user = User(id: InvitationStub.me, appMetadata: [:], userMetadata: [:], aud: "authenticated",
                        createdAt: Date(), updatedAt: Date(), isAnonymous: true)
        let session = Session(accessToken: "test-session", tokenType: "bearer", expiresIn: 3600,
                              expiresAt: Date().timeIntervalSince1970 + (expired ? -60 : 3600),
                              refreshToken: "test-refresh", user: user)
        let storage = InvitationStorage(session: signedIn ? try JSONEncoder().encode(session) : nil)
        let options = SupabaseClientOptions(
            db: SupabaseConfiguration.databaseOptions(),
            auth: .init(storage: storage, storageKey: InvitationStorage.key, autoRefreshToken: false),
            global: .init(session: URLSession(configuration: config))
        )
        return SupabaseClient(supabaseURL: URL(string: "https://\(scenario).invalid")!,
                              supabaseKey: "test", options: options)
    }

    func testParallelFirstRequestsShareOneAnonymousIdentity() async throws {
        let client = try client("signup", signedIn: false)
        let users = try await withThrowingTaskGroup(of: UUID.self) { group in
            for _ in 0..<12 {
                group.addTask { try await SupabaseConfiguration.sessionOrSignIn(for: client).user.id }
            }
            var ids: [UUID] = []
            for try await id in group { ids.append(id) }
            return ids
        }
        let saved = try await client.auth.session
        XCTAssertEqual(users.count, 12)
        XCTAssertEqual(Set(users), [saved.user.id])
        XCTAssertTrue(saved.user.isAnonymous)
        let reused = try await SupabaseConfiguration.sessionOrSignIn(for: client)
        XCTAssertEqual(reused.user.id, saved.user.id)
    }

    func testRefreshFailureNeverSignsInAsSomeoneElse() async throws {
        for scenario in ["refresh-offline", "refresh-rejected"] {
            let client = try client(scenario, expired: true)
            XCTAssertEqual(client.auth.currentSession?.user.id, InvitationStub.me)
            do {
                try await SupabaseConfiguration.sessionOrSignIn(for: client)
                XCTFail("Eine abgewiesene Sitzung darf nicht ersetzt werden.")
            } catch AuthError.sessionMissing {
                XCTAssertEqual(scenario, "refresh-rejected")
            } catch let error as URLError {
                XCTAssertEqual(scenario, "refresh-offline")
                XCTAssertEqual(error.code, .notConnectedToInternet)
                XCTAssertEqual(client.auth.currentSession?.user.id, InvitationStub.me)
            }
        }
    }

    func testOwnPhotosStayManageableOfflineWithExpiredSession() async throws {
        let id = try await SupabaseSync(client: client("refresh-offline", expired: true)).authenticatedUserID()
        XCTAssertEqual(id, InvitationStub.me.uuidString.lowercased())
    }

    func testReadingUserIDDoesNotCreateAnAccount() async throws {
        let service = try service("signed-out", signedIn: false)
        do {
            _ = try await service.authenticatedUserID()
            XCTFail("Die Galerie darf keine neue Identität anlegen.")
        } catch AuthError.sessionMissing {}
    }

    func testSyncCannotRejoinWithSavedInvitationOrLoseLocalChanges() async throws {
        for scenario in ["revoked", "other-user", "other-trip", "signed-out"] {
            let service = try service(scenario, signedIn: scenario != "signed-out")
            let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            defer { try? FileManager.default.removeItem(at: root) }
            let store = AlbumStore(root: root, shareInbox: ShareInbox(root: root.appendingPathComponent("inbox")),
                                   publishesShareContext: false)
            let saved = CollaborationState(tripID: InvitationStub.trip, inviteToken: token)
            let idea = Place(id: "offline", title: "Lokal")
            store.data.collaboration = saved
            store.data.places = [idea]
            store.data.dirty = [idea.id]
            do {
                try await service.sync(store: store)
                XCTFail("Abgleich ohne Mitgliedschaft im Fall \(scenario)")
            } catch AlbumSyncError.membershipLost {
                XCTAssertEqual(store.data.collaboration, saved)
                XCTAssertEqual(store.data.places, [idea])
                XCTAssertEqual(store.data.dirty, [idea.id])
            }
            await store.shutdown()
        }
    }

    func testLostAccessKeepsLocalChangesAndStopsOfferingOldLink() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = AlbumStore(root: root, shareInbox: ShareInbox(root: root.appendingPathComponent("inbox")),
                               publishesShareContext: false)
        store.data.collaboration = CollaborationState(tripID: InvitationStub.trip, inviteToken: token)
        store.data.dirty = ["offline"]
        store.syncService = try service("revoked")
        XCTAssertNotNil(store.inviteURL)
        let success = await store.sync()
        XCTAssertFalse(success)
        XCTAssertTrue(store.syncStatus.contains("Einladung"))
        XCTAssertNil(store.inviteURL)
        XCTAssertEqual(store.data.collaboration?.inviteToken, token)
        XCTAssertEqual(store.data.dirty, ["offline"])
        await store.shutdown()
    }

    func testMembershipLookupRequiresBothUserAndTrip() async throws {
        let service = try service("member")
        let role = try await service.tripRole(tripID: InvitationStub.trip)
        XCTAssertEqual(role, .member)
    }

    func testInvitationStatusChecksTokenAndExactExpiry() async throws {
        let status = try await service("status").invitationStatus(tripID: InvitationStub.trip)
        XCTAssertEqual(status.tripID, InvitationStub.trip)
        XCTAssertEqual(status.role, .owner)
        XCTAssertTrue(status.supportsRenewal)
        XCTAssertEqual(status.tokenHash, InvitationStub.tokenHash)
        XCTAssertEqual(status.expiresAt.timeIntervalSince1970, 1_798_934_400.123456, accuracy: 0.001)
        let before = status.expiresAt.addingTimeInterval(-1)
        XCTAssertTrue(status.matches(token, now: before))
        XCTAssertFalse(status.matches(token.uppercased(), now: before))
        XCTAssertFalse(status.matches(token, now: status.expiresAt))
        XCTAssertFalse(status.matches(token, now: status.expiresAt.addingTimeInterval(1)))
    }

    func testOwnerRenewalPreservesEditsAndNewLinkAfterRelaunch() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let inbox = ShareInbox(root: root.appendingPathComponent("inbox"))
        let store = AlbumStore(root: root, shareInbox: inbox, publishesShareContext: false)
        store.data.collaboration = CollaborationState(tripID: InvitationStub.trip, inviteToken: token)
        store.data.dirty = ["offline"]
        store.syncService = try service("status")
        let current = try await store.invitationStatus()
        for (role, supported) in [(TripMemberRole.member, true), (.owner, false)] {
            let denied = TripInvitationStatus(tripID: current.tripID, role: role, tokenHash: current.tokenHash,
                                               expiresAt: current.expiresAt, supportsRenewal: supported)
            do {
                try await store.renewInvitation(confirmed: denied)
                XCTFail("Nur Eigentümer auf unterstützten Servern dürfen den Link erneuern")
            } catch AlbumSyncError.invitationRenewalDenied {}
        }
        store.syncService = try service("renew-changed")
        do {
            try await store.renewInvitation(confirmed: current)
            XCTFail("Änderung seit Bestätigung wurde übergangen")
        } catch AlbumSyncError.invitationChanged {}
        XCTAssertEqual(store.inviteURL, InvitationLink.make(token: token))
        store.syncService = try service("renew")
        try await store.renewInvitation(confirmed: current)
        await store.shutdown()
        let reopened = AlbumStore(root: root, shareInbox: inbox, publishesShareContext: false)
        XCTAssertEqual(reopened.inviteURL, InvitationLink.make(token: InvitationStub.replacement))
        XCTAssertEqual(reopened.data.dirty, ["offline"])
        await reopened.shutdown()
    }

    func testOnlyMissingStatusRPCFallsBackToMembershipAndReadOnlyTrip() async throws {
        let status = try await service("legacy").invitationStatus(tripID: InvitationStub.trip)
        XCTAssertEqual(status.role, .member)
        XCTAssertFalse(status.supportsRenewal)
        XCTAssertTrue(status.matches(token, now: status.expiresAt.addingTimeInterval(-1)))
        for scenario in ["legacy-revoked", "status-denied", "status-other-trip", "signed-out"] {
            let service = try service(scenario, signedIn: scenario != "signed-out")
            do {
                _ = try await service.invitationStatus(tripID: InvitationStub.trip)
                XCTFail("Unberechtigte Statusabfrage im Fall \(scenario)")
            } catch AlbumSyncError.membershipLost {}
        }
        do {
            _ = try await service("status-error").invitationStatus(tripID: InvitationStub.trip)
            XCTFail("Ein Serverfehler darf keine andere Abfrage starten.")
        } catch let error as PostgrestError {
            XCTAssertEqual(error.code, "PGRST205")
        }
    }

    func testRenewalRequiresExistingSessionAndMatchingTripAndHash() async throws {
        let trip = InvitationStub.trip
        let hash = InvitationStub.tokenHash
        let result = try await service("renew").renewInvitation(tripID: trip, expectedHash: hash)
        XCTAssertEqual(result, CollaborationState(tripID: trip, inviteToken: InvitationStub.replacement))
        for (scenario, expected) in [("renew-denied", AlbumSyncError.invitationRenewalDenied),
                                     ("renew-changed", .invitationChanged), ("renew-other-trip", .invalidInvitation),
                                     ("signed-out", .membershipLost)] {
            let service = try service(scenario, signedIn: scenario != "signed-out")
            do {
                _ = try await service.renewInvitation(tripID: trip, expectedHash: hash)
                XCTFail("Unerwartete Erneuerung im Fall \(scenario)")
            } catch let error as AlbumSyncError {
                XCTAssertEqual(error.localizedDescription, expected.localizedDescription, scenario)
            }
        }
    }

    func testRenewalDoesNotRetryOnUnavailableServer() async throws {
        let service = try service("renew-unavailable")
        let before = InvitationStub.unavailableRequests.withLock { $0 }
        do {
            _ = try await service.renewInvitation(tripID: InvitationStub.trip, expectedHash: InvitationStub.tokenHash)
            XCTFail("Serverfehler bei der Erneuerung erwartet.")
        } catch let error as PostgrestError {
            XCTAssertEqual(error.code, "PGRST000")
        }
        XCTAssertEqual(InvitationStub.unavailableRequests.withLock { $0 }, before + 1)
    }

    func testOwnerRemovesMemberAndKeepsOnlyTheNewLink() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = AlbumStore(root: root, shareInbox: ShareInbox(root: root.appendingPathComponent("inbox")),
                               publishesShareContext: false, localName: "Lena")
        store.data.collaboration = CollaborationState(tripID: InvitationStub.trip, inviteToken: token)
        store.data.trip.travelers = ["Lena", "Mia"]
        store.syncService = try service("group")
        let loaded = try await store.tripGroup()
        let group = try XCTUnwrap(loaded)
        XCTAssertEqual(group.members.map(\.displayName), ["Mia"])
        XCTAssertEqual(group.blocked.map(\.displayName), ["Person ohne Namen"])
        store.syncService = try service("group-gone")
        do {
            try await store.removeMember(group.members[0])
            XCTFail("Wer schon weg ist, lässt sich nicht entfernen.")
        } catch AlbumSyncError.memberRemovalFailed {}
        XCTAssertEqual(store.inviteURL, InvitationLink.make(token: token))
        XCTAssertEqual(store.data.trip.travelers, ["Lena", "Mia"])
        store.syncService = try service("group")
        try await store.removeMember(group.members[0])
        XCTAssertEqual(store.inviteURL, InvitationLink.make(token: InvitationStub.replacement))
        XCTAssertEqual(store.data.trip.travelers, ["Lena"])
        XCTAssertTrue(store.data.dirty.contains("trip"))
        await store.shutdown()
    }

    func testGroupListIsHiddenForMembersAndOlderServers() async throws {
        for scenario in ["group-denied", "group-legacy"] {
            let group = try await service(scenario).tripGroup(tripID: InvitationStub.trip)
            XCTAssertNil(group, scenario)
        }
    }

    func testExplicitJoinPreservesTheInvitation() async throws {
        let service = try service("join")
        let result = try await service.joinTrip(token: token)
        XCTAssertEqual(result, CollaborationState(tripID: InvitationStub.trip, inviteToken: token))
    }

    func testInvalidExpiredAndOfflineInvitationsHaveDifferentMessages() async throws {
        for (scenario, expected) in [("bad", AlbumSyncError.invalidInvitation), ("expired", .invalidInvitation),
                                     ("offline", .invitationOffline), ("server", .invitationUnavailable)] {
            let service = try service(scenario)
            do {
                _ = try await service.joinTrip(token: token)
                XCTFail("Unerwarteter Beitritt im Fall \(scenario)")
            } catch let error as AlbumSyncError {
                XCTAssertEqual(error.localizedDescription, expected.localizedDescription, scenario)
                XCTAssertFalse(error.localizedDescription.contains(token))
            }
        }
        XCTAssertTrue(AlbumSyncError.invalidInvitation.localizedDescription.contains("abgelaufen"))
        XCTAssertTrue(AlbumSyncError.invitationOffline.localizedDescription.contains("Internetverbindung"))
    }
}

private struct InvitationStorage: AuthLocalStorage {
    static let key = "invitation.test.session"
    private let session: OSAllocatedUnfairLock<Data?>
    init(session: Data?) { self.session = .init(initialState: session) }
    func retrieve(key: String) throws -> Data? { key == Self.key ? session.withLock { $0 } : nil }
    func store(key: String, value: Data) throws {
        if key == Self.key { session.withLock { $0 = value } }
    }
    // Die abgelaufene Test-Sitzung bleibt auch bei einer automatischen SDK-Prüfung reproduzierbar.
    func remove(key: String) throws {}
}

/// Nur diese lokale URLSession erhält die Testantworten. Ein unerwarteter Aufruf ist ein Fehler.
private final class InvitationStub: URLProtocol {
    static let me = UUID()
    static let trip = UUID()
    static let member = UUID()
    static let tokenHash = "66d34fba71f8f450f7e45598853e53bfc23bbd129027cbb131a2f4ffd7878cd0"
    static let replacement = String(repeating: "b", count: 43)
    static let unavailableRequests = OSAllocatedUnfairLock(initialState: 0)

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    private func checkRPC(expectedHash: String? = nil, userID: UUID? = nil) {
        let body: Any?
        if let data = request.httpBody {
            body = try? JSONSerialization.jsonObject(with: data)
        } else if let stream = request.httpBodyStream {
            stream.open()
            defer { stream.close() }
            body = try? JSONSerialization.jsonObject(with: stream, options: [])
        } else {
            return XCTFail("Fehlende RPC-Parameter")
        }
        let params = body as? [String: String]
        XCTAssertEqual(params?["p_trip_id"]?.lowercased(), Self.trip.uuidString.lowercased())
        XCTAssertEqual(params?["p_expected_hash"], expectedHash)
        XCTAssertEqual(params?["p_user_id"]?.lowercased(), userID?.uuidString.lowercased())
        XCTAssertEqual(params?.count, 1 + (expectedHash == nil ? 0 : 1) + (userID == nil ? 0 : 1))
    }

    override func startLoading() {
        guard let url = request.url, let host = url.host else {
            client?.urlProtocol(self, didFailWithError: URLError(.badURL))
            return
        }
        let status: Int
        let body: String
        switch (request.httpMethod, url.path) {
        case ("POST", "/auth/v1/signup"):
            XCTAssertEqual(host, "signup.invalid", "Keine Neuanmeldung bei Sitzungsfehlern oder lesenden Zugriffen")
            status = 200
            // Jede tatsächliche Neuanmeldung liefert eine andere ID.
            body = """
                {"access_token":"test-session","token_type":"bearer","expires_in":3600,
                 "expires_at":\(Int(Date().timeIntervalSince1970) + 3600),"refresh_token":"test-refresh",
                 "user":{"id":"\(UUID())","aud":"authenticated","is_anonymous":true,
                         "created_at":"2026-01-01T00:00:00Z","updated_at":"2026-01-01T00:00:00Z"}}
                """
        case ("POST", "/auth/v1/token"):
            if host == "refresh-offline.invalid" {
                client?.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet))
                return
            }
            XCTAssertEqual(host, "refresh-rejected.invalid")
            status = 400
            body = #"{"error_code":"session_not_found","message":"Session expired"}"#
        case ("POST", "/rest/v1/rpc/trip_invitation_status"):
            checkRPC()
            switch host {
            case "legacy.invalid", "legacy-revoked.invalid":
                status = 404
                body = #"{"code":"PGRST202","message":"Unknown RPC"}"#
            case "status-denied.invalid":
                status = 403
                body = #"{"code":"42501","message":"ALBUM_INVITATION_DENIED"}"#
            case "status-error.invalid":
                status = 404
                body = #"{"code":"PGRST205","message":"Unknown table"}"#
            default:
                XCTAssertTrue(["status.invalid", "status-other-trip.invalid"].contains(host))
                let trip = host == "status.invalid" ? Self.trip : UUID()
                status = 200
                body = """
                    {"trip_id":"\(trip)","role":"owner","invite_token_hash":"\(Self.tokenHash)",
                     "invite_expires_at":"2027-01-03T00:00:00.123456+00:00"}
                    """
            }
        case ("POST", "/rest/v1/rpc/renew_trip_invitation"):
            checkRPC(expectedHash: Self.tokenHash)
            switch host {
            case "renew-denied.invalid":
                status = 403
                body = #"{"code":"42501","message":"ALBUM_INVITATION_DENIED"}"#
            case "renew-changed.invalid":
                status = 400
                body = #"{"code":"P0001","message":"ALBUM_INVITATION_CHANGED"}"#
            case "renew-unavailable.invalid":
                Self.unavailableRequests.withLock { $0 += 1 }
                status = 503
                body = #"{"code":"PGRST000","message":"Unavailable"}"#
            default:
                XCTAssertTrue(["renew.invalid", "renew-other-trip.invalid"].contains(host))
                let trip = host == "renew.invalid" ? Self.trip : UUID()
                status = 200
                body = """
                    {"trip_id":"\(trip)","invite_token":"\(Self.replacement)"}
                    """
            }
        case ("POST", "/rest/v1/rpc/trip_group"):
            checkRPC()
            switch host {
            case "group-denied.invalid":
                status = 403
                body = #"{"code":"42501","message":"ALBUM_MEMBERS_DENIED"}"#
            case "group-legacy.invalid":
                status = 404
                body = #"{"code":"PGRST202","message":"Unknown RPC"}"#
            default:
                XCTAssertEqual(host, "group.invalid")
                status = 200
                body = """
                    {"members":[{"user_id":"\(Self.member)","name":"Mia"}],"blocked":[{"user_id":"\(UUID())","name":" "}]}
                    """
            }
        case ("POST", "/rest/v1/rpc/remove_trip_member"):
            checkRPC(userID: Self.member)
            if host == "group-gone.invalid" {
                status = 500
                body = #"{"code":"P0002","message":"ALBUM_MEMBER_GONE"}"#
            } else {
                XCTAssertEqual(host, "group.invalid")
                status = 200
                body = """
                    {"trip_id":"\(Self.trip)","invite_token":"\(Self.replacement)"}
                    """
            }
        case ("GET", "/rest/v1/trips"):
            XCTAssertEqual(host, "legacy.invalid")
            let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
            XCTAssertEqual(items.first { $0.name == "id" }?.value?.lowercased(), "eq.\(Self.trip.uuidString.lowercased())")
            XCTAssertEqual(items.first { $0.name == "select" }?.value, "trip_id:id,invite_token_hash,invite_expires_at")
            status = 200
            body = """
                [{"trip_id":"\(Self.trip)","invite_token_hash":"\(Self.tokenHash)","invite_expires_at":"2027-01-03T00:00:00Z"}]
                """
        case ("GET", "/rest/v1/trip_members"):
            XCTAssertFalse(host.hasPrefix("status-"), "Nur PGRST202 erlaubt den Rückgriff auf das alte Schema")
            let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
            func filter(_ name: String) -> String? { items.first { $0.name == name }?.value?.lowercased() }
            XCTAssertEqual(filter("user_id"), "eq.\(Self.me.uuidString.lowercased())")
            XCTAssertEqual(filter("trip_id"), "eq.\(Self.trip.uuidString.lowercased())")
            let user = host == "other-user.invalid" ? UUID() : Self.me
            let trip = host == "other-trip.invalid" ? UUID() : Self.trip
            status = 200
            body = ["revoked.invalid", "legacy-revoked.invalid"].contains(host) ? "[]" : """
                [{"trip_id":"\(trip)","user_id":"\(user)","role":"member"}]
                """
        case ("POST", "/functions/v1/join-trip"):
            switch host {
            case "join.invalid": status = 200
            case "bad.invalid": status = 400
            case "expired.invalid": status = 404
            case "server.invalid": status = 500
            case "offline.invalid":
                client?.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet))
                return
            default:
                XCTFail("Ein Abgleich darf die gespeicherte Einladung nicht einlösen.")
                status = 403
            }
            body = status == 200 ? "{\"trip_id\":\"\(Self.trip)\"}" : "{}"
        default:
            XCTFail("Unerwarteter Aufruf im Test für Einladungen: \(url.path)")
            status = 400
            body = "{}"
        }
        let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: nil,
                                       headerFields: ["Content-Type": "application/json"])!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(body.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }
}
