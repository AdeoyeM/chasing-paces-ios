import Foundation
import Observation

@MainActor
@Observable
final class AccountStore {
    private(set) var user: User?
    private(set) var isWorking = false
    var errorMessage: String?

    @ObservationIgnored let api: APIClient
    @ObservationIgnored private let tokens: TokenStore

    var isSignedIn: Bool { user != nil }

    init(api: APIClient = APIClient(), tokens: TokenStore = KeychainTokenStore()) {
        self.api = api
        self.tokens = tokens
        api.token = tokens.load()
    }

    func restore() async {
        guard api.token != nil, user == nil else { return }
        do {
            user = try await (api.get("api/me") as UserResponse).user
        } catch let error as APIError where error.status == 401 {
            // The session expired or was revoked.
            forgetSession()
        } catch {
            // Offline at launch: keep the token and try again later.
        }
    }

    @discardableResult
    func signIn(email: String, password: String) async -> Bool {
        await startSession("api/auth/login", Credentials(email: email, password: password))
    }

    @discardableResult
    func register(email: String, password: String, name: String) async -> Bool {
        await startSession("api/auth/register", Credentials(email: email, password: password, name: name))
    }

    func signOut() async {
        try? await api.send("POST", "api/auth/logout")
        forgetSession()
    }

    @discardableResult
    func deleteAccount() async -> Bool {
        let deleted = await attempt { try await self.api.send("DELETE", "api/me") }
        if deleted { forgetSession() }
        return deleted
    }

    func update(_ changes: ProfileUpdate) async {
        await attempt {
            self.user = try await (self.api.send("PATCH", "api/me", body: changes) as UserResponse).user
        }
    }

    func refresh() async {
        await attempt { self.user = try await (self.api.get("api/me") as UserResponse).user }
    }

    private func startSession(_ path: String, _ credentials: Credentials) async -> Bool {
        await attempt {
            let session: SessionResponse = try await self.api.send("POST", path, body: credentials)
            self.tokens.save(session.token)
            self.api.token = session.token
            self.user = session.user
        }
    }

    private func forgetSession() {
        tokens.clear()
        api.token = nil
        user = nil
    }

    @discardableResult
    private func attempt(_ work: @escaping () async throws -> Void) async -> Bool {
        isWorking = true
        errorMessage = nil
        defer { isWorking = false }
        do {
            try await work()
            return true
        } catch {
            if (error as? APIError)?.status == 401, user != nil { forgetSession() }
            errorMessage = error.localizedDescription
            return false
        }
    }
}
