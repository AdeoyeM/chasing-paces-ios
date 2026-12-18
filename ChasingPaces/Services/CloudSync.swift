import AuthenticationServices
import Foundation
import UIKit

@MainActor
final class CloudSync {
    private let account: AccountStore
    private let goals: GoalStore
    private let history: RunHistoryStore

    init(account: AccountStore, goals: GoalStore, history: RunHistoryStore) {
        self.account = account
        self.goals = goals
        self.history = history
    }

    private var api: APIClient? { account.isSignedIn ? account.api : nil }

    /// After signing in or launching: the account's goal wins if it has one,
    /// otherwise the goal already on this device is saved to the account.
    func pullEverything() async {
        guard let api else { return }
        if let response = try? await api.get("api/goal") as GoalResponse {
            if let remote = response.goal {
                if goals.goal != remote { goals.goal = remote }
            } else {
                await pushGoal()
            }
        }
        await history.sync(api: api)
    }

    func pushGoal() async {
        guard let api else { return }
        if let goal = goals.goal {
            _ = try? await api.send("PUT", "api/goal", body: goal) as GoalResponse
        } else {
            try? await api.send("DELETE", "api/goal")
        }
    }

    func syncRuns() async {
        guard let api else { return }
        await history.sync(api: api)
    }

    func delete(_ run: RunRecord) async {
        await history.delete(run, api: api)
    }

    func signedOut() {
        history.removeSyncedRuns()
    }

    // MARK: Strava

    enum StravaOutcome: Equatable {
        case connected(imported: Int)
        case denied
        case cancelled
        case failed(String)
    }

    /// Opens Strava's approval page in a secure browser sheet. The server finishes
    /// the link, then redirects to chasingpaces://strava?status=..., which closes the sheet.
    func linkStrava() async -> StravaOutcome {
        guard let api else { return .failed("Sign in first.") }
        do {
            let link: LinkResponse = try await api.get("api/strava/connect", query: ["client": "ios"])
            let callback = try await WebLogin().open(link.url, callbackScheme: "chasingpaces")
            let status = URLComponents(url: callback, resolvingAgainstBaseURL: false)?
                .queryItems?.first { $0.name == "status" }?.value
            switch status {
            case "connected":
                await account.refresh()
                return await importFromStrava()
            case "denied":
                return .denied
            default:
                return .failed("Strava couldn't be linked. Try again.")
            }
        } catch let error as ASWebAuthenticationSessionError where error.code == .canceledLogin {
            return .cancelled
        } catch {
            return .failed(error.localizedDescription)
        }
    }

    func importFromStrava() async -> StravaOutcome {
        guard let api else { return .failed("Sign in first.") }
        do {
            let result: ImportResponse = try await api.send("POST", "api/strava/sync", body: [String: String]())
            await history.sync(api: api)
            return .connected(imported: result.imported)
        } catch {
            return .failed(error.localizedDescription)
        }
    }

    func unlinkStrava() async {
        guard let api else { return }
        try? await api.send("DELETE", "api/strava")
        await account.refresh()
    }
}

@MainActor
private final class WebLogin: NSObject, ASWebAuthenticationPresentationContextProviding {
    func open(_ url: URL, callbackScheme: String) async throws -> URL {
        try await withCheckedThrowingContinuation { continuation in
            let session = ASWebAuthenticationSession(url: url, callbackURLScheme: callbackScheme) { callback, error in
                if let callback {
                    continuation.resume(returning: callback)
                } else {
                    continuation.resume(throwing: error ?? APIError.unexpected)
                }
            }
            session.presentationContextProvider = self
            session.start()
        }
    }

    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        return scenes.flatMap(\.windows).first(where: \.isKeyWindow) ?? ASPresentationAnchor()
    }
}
