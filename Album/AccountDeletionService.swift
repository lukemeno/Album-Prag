import Foundation
import Supabase

struct AccountDeletionTrip: Codable, Equatable, Identifiable {
    let id: UUID
    let title: String

    enum CodingKeys: String, CodingKey {
        case id = "trip_id", title
    }

    func encode(to encoder: Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(id.uuidString.lowercased(), forKey: .id)
        try values.encode(title, forKey: .title)
    }

    var displayTitle: String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Reise ohne Titel" : trimmed
    }
}

enum AccountDeletionPlan: Equatable {
    case preview(accountID: UUID, owned: [AccountDeletionTrip], joined: [AccountDeletionTrip])
    case pending(accountID: UUID)

    var accountID: UUID {
        switch self {
        case .preview(let id, _, _), .pending(let id): id
        }
    }

    var duplicateTitles: Set<String> {
        guard case .preview(_, let owned, let joined) = self else { return [] }
        let groups = Dictionary(grouping: owned + joined) { $0.displayTitle.lowercased() }
        return Set(groups.filter { $0.value.count > 1 }.keys)
    }
}

enum AccountDeletionResult: Equatable {
    case changed
    case pending
    case deleted(sessionCleared: Bool)
}

enum AccountDeletionError: LocalizedError, Equatable {
    case noAccount, unsupportedAccount, sessionChanged, unauthorized, offline, unavailable, invalidResponse

    var errorDescription: String? {
        switch self {
        case .noAccount:
            "Auf diesem iPhone ist keine Sitzung gespeichert. Ohne die ursprüngliche Sitzung kann Album das Konto nicht löschen."
        case .unsupportedAccount:
            "Hier kannst du nur ein anonymes Album-Konto löschen."
        case .sessionChanged:
            "Die Sitzung hat sich geändert. Bitte öffne die Kontoeinstellungen erneut."
        case .unauthorized:
            "Der Server hat die Sitzung abgelehnt. Album konnte nicht prüfen, ob das Konto noch besteht."
        case .offline:
            "Der Server ist nicht erreichbar. Prüfe deine Internetverbindung."
        case .unavailable:
            "Die Kontolöschung ist auf dem Server derzeit nicht verfügbar."
        case .invalidResponse:
            "Die Serverantwort passt nicht zur Anfrage. Der Stand der Löschung ist unklar."
        }
    }
}

@MainActor
struct AccountDeletionService {
    let client: SupabaseClient
    var currentAccountID: UUID? { client.auth.currentSession?.user.id }

    static func configured() throws -> Self {
        #if DEBUG
        let env = ProcessInfo.processInfo.environment
        guard env["ALBUM_TEST_STORE"] == nil, env["XCTestConfigurationFilePath"] == nil else {
            throw AccountDeletionError.noAccount
        }
        #endif
        return Self(client: try SupabaseConfiguration.client())
    }

    func preview() async throws -> AccountDeletionPlan {
        let response = try await request(Request(action: .preview))
        guard client.auth.currentSession?.user.id == response.account_id else {
            throw AccountDeletionError.sessionChanged
        }
        switch response.status {
        case .preview:
            guard let owned = response.owned, let joined = response.joined,
                  Set((owned + joined).map(\.id)).count == owned.count + joined.count else {
                throw AccountDeletionError.invalidResponse
            }
            return .preview(accountID: response.account_id, owned: owned, joined: joined)
        case .pending:
            return .pending(accountID: response.account_id)
        default:
            throw AccountDeletionError.invalidResponse
        }
    }

    func confirm(_ plan: AccountDeletionPlan) async throws -> AccountDeletionResult {
        let payload: Request
        switch plan {
        case .preview(let accountID, let owned, let joined):
            payload = Request(action: .confirm, account_id: accountID.uuidString.lowercased(),
                              owned: owned, joined: joined, confirmed: true)
        case .pending(let accountID):
            payload = Request(action: .resume, account_id: accountID.uuidString.lowercased())
        }
        let response = try await request(payload)
        switch response.status {
        case .changed: return .changed
        case .pending: return .pending
        case .preview: throw AccountDeletionError.invalidResponse
        case .deleted:
            // Ein anderer Nutzer kann während der Serveranfrage die Sitzung übernommen haben.
            if let current = client.auth.currentSession?.user, current.id == plan.accountID, current.isAnonymous {
                // Das SDK entfernt die lokale Sitzung vor dem Logout-Aufruf. Dessen Antwort
                // kann nach der Kontolöschung ausbleiben, maßgeblich ist der lokale Zustand.
                try? await client.auth.signOut(scope: .local)
            }
            return .deleted(sessionCleared: client.auth.currentSession?.user.id != plan.accountID)
        }
    }

    private struct Request: Encodable {
        enum Action: String, Encodable { case preview, confirm, resume }
        let action: Action
        var account_id: String?
        var owned: [AccountDeletionTrip]?
        var joined: [AccountDeletionTrip]?
        var confirmed: Bool?
    }

    private struct Response: Decodable {
        enum Status: String, Decodable { case preview, pending, changed, deleted }
        let status: Status
        let account_id: UUID
        let owned: [AccountDeletionTrip]?
        let joined: [AccountDeletionTrip]?
    }

    private func request(_ payload: Request) async throws -> Response {
        guard let user = client.auth.currentSession?.user else { throw AccountDeletionError.noAccount }
        guard user.isAnonymous else { throw AccountDeletionError.unsupportedAccount }
        if let expected = payload.account_id, user.id.uuidString.lowercased() != expected {
            throw AccountDeletionError.sessionChanged
        }
        do {
            let session = try await client.auth.session
            guard session.user.id == user.id, session.user.isAnonymous else { throw AccountDeletionError.sessionChanged }
            try Task.checkCancellation()
            let reply: Response = try await client.functions.invoke(
                "delete-account", options: FunctionInvokeOptions(body: payload)
            ) { data, http in
                guard http.statusCode == 200 else { throw AccountDeletionError.invalidResponse }
                return try JSONDecoder().decode(Response.self, from: data)
            }
            guard reply.account_id == user.id else { throw AccountDeletionError.invalidResponse }
            return reply
        } catch let error as AccountDeletionError {
            throw error
        } catch is CancellationError {
            throw CancellationError()
        } catch FunctionsError.httpError(let code, _) where code == 401 || code == 403 {
            throw AccountDeletionError.unauthorized
        } catch is AuthError {
            throw AccountDeletionError.unauthorized
        } catch is URLError {
            throw AccountDeletionError.offline
        } catch is DecodingError {
            throw AccountDeletionError.invalidResponse
        } catch {
            throw AccountDeletionError.unavailable
        }
    }
}
