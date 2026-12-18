import XCTest
@testable import ChasingPaces

final class StubServer: URLProtocol {
    struct Reply {
        var status = 200
        var json = "{}"
    }

    static var respond: (URLRequest) -> Reply? = { _ in Reply() }
    static var requests: [URLRequest] = []

    static func reset() {
        respond = { _ in Reply() }
        requests = []
    }

    static func client() -> APIClient {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubServer.self]
        return APIClient(baseURL: URL(string: "https://stub.test")!, session: URLSession(configuration: configuration))
    }

    static func requests(to path: String) -> [URLRequest] {
        requests.filter { $0.url?.path == path }
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        Self.requests.append(request)
        guard let reply = Self.respond(request) else {
            client?.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet))
            return
        }
        let response = HTTPURLResponse(url: request.url!, statusCode: reply.status, httpVersion: nil, headerFields: nil)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(reply.json.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }
}

extension URLRequest {
    /// The JSON body. URLSession hands bodies to URLProtocol as a stream.
    var jsonBody: [String: Any] {
        guard let stream = httpBodyStream else { return [:] }
        stream.open()
        defer { stream.close() }
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 4096)
        while stream.hasBytesAvailable {
            let count = stream.read(&buffer, maxLength: buffer.count)
            guard count > 0 else { break }
            data.append(buffer, count: count)
        }
        return (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
    }
}

// Responses copied from the real server.
private let userJSON = """
{"id":"b3eddb5a-38aa-4159-a4ce-adcd9c33704a","email":"misty@example.com","name":"Misty","preferredUnit":"km",\
"musicProvider":null,"stravaConnected":false,"createdAt":"2026-12-17T18:05:19.025Z"}
"""
private let sessionJSON = #"{"token":"token-123","user":\#(userJSON)}"#
private let runJSON = """
{"id":"afa90713-cc45-4ee0-af3b-fd9a400ce985","startedAt":"2026-12-17T07:00:00.000Z","distanceMeters":5000,\
"durationSeconds":1500,"name":null,"source":"app","goalDistanceMeters":null,"goalSeconds":null}
"""

final class APIClientTests: XCTestCase {
    override func setUp() { StubServer.reset() }

    func testSendsTokenAndJSONBody() async throws {
        StubServer.respond = { _ in .init(json: #"{"user":\#(userJSON)}"#) }
        let api = StubServer.client()
        api.token = "token-123"

        let response: UserResponse = try await api.send("PATCH", "api/me", body: ProfileUpdate(name: "Misty"))

        let request = try XCTUnwrap(StubServer.requests.first)
        XCTAssertEqual(request.url?.absoluteString, "https://stub.test/api/me")
        XCTAssertEqual(request.httpMethod, "PATCH")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer token-123")
        XCTAssertEqual(request.jsonBody as? [String: String], ["name": "Misty"])
        XCTAssertEqual(response.user.email, "misty@example.com")
        XCTAssertNil(response.user.musicProvider)
    }

    func testSendsQueryAndNoTokenWhenSignedOut() async throws {
        StubServer.respond = { _ in .init(json: #"{"playlists":[]}"#) }
        let _: PlaylistsResponse = try await StubServer.client().get("api/music/playlists", query: ["bpm": "165"])

        let request = try XCTUnwrap(StubServer.requests.first)
        XCTAssertEqual(request.url?.query, "bpm=165")
        XCTAssertNil(request.value(forHTTPHeaderField: "Authorization"))
    }

    func testDecodesRunsWithTheServersDateFormat() async throws {
        StubServer.respond = { _ in .init(json: #"{"runs":[\#(runJSON)]}"#) }
        let response: RunsResponse = try await StubServer.client().get("api/runs")

        let run = try XCTUnwrap(response.runs.first)
        XCTAssertEqual(run.startedAt, Date(timeIntervalSince1970: 1_797_490_800))
        XCTAssertEqual(run.distanceMeters, 5000)
        XCTAssertFalse(run.needsUpload)
        XCTAssertEqual(try XCTUnwrap(run.pace(per: .km)), 300, accuracy: 0.001)
    }

    func testTurnsServerErrorsIntoAPIErrors() async {
        StubServer.respond = { _ in
            .init(status: 409, json: #"{"error":{"code":"email_taken","message":"An account with this email already exists"}}"#)
        }
        do {
            let _: SessionResponse = try await StubServer.client().send(
                "POST", "api/auth/register", body: Credentials(email: "a@b.co", password: "password"))
            XCTFail("expected an error")
        } catch {
            XCTAssertEqual(error as? APIError, APIError(status: 409, code: "email_taken",
                                                        message: "An account with this email already exists"))
        }
    }

    func testReportsBeingOffline() async {
        StubServer.respond = { _ in nil }
        do {
            try await StubServer.client().send("POST", "api/auth/logout")
            XCTFail("expected an error")
        } catch {
            XCTAssertEqual(error as? APIError, .offline)
        }
    }
}

@MainActor
final class AccountStoreTests: XCTestCase {
    override func setUp() { StubServer.reset() }

    func testSigningInKeepsTheTokenAndUser() async {
        StubServer.respond = { _ in .init(json: sessionJSON) }
        let tokens = InMemoryTokenStore()
        let account = AccountStore(api: StubServer.client(), tokens: tokens)

        let signedIn = await account.signIn(email: "misty@example.com", password: "correct horse")

        XCTAssertTrue(signedIn)
        XCTAssertEqual(account.user?.name, "Misty")
        XCTAssertEqual(tokens.load(), "token-123")
        XCTAssertEqual(account.api.token, "token-123")
        XCTAssertEqual(StubServer.requests.first?.url?.path, "/api/auth/login")
    }

    func testFailedSignInShowsTheServersMessage() async {
        StubServer.respond = { _ in
            .init(status: 401, json: #"{"error":{"code":"invalid_credentials","message":"Incorrect email or password"}}"#)
        }
        let account = AccountStore(api: StubServer.client(), tokens: InMemoryTokenStore())

        let signedIn = await account.signIn(email: "misty@example.com", password: "wrong")

        XCTAssertFalse(signedIn)
        XCTAssertNil(account.user)
        XCTAssertEqual(account.errorMessage, "Incorrect email or password")
    }

    func testRestoreSignsBackInWithASavedToken() async {
        StubServer.respond = { _ in .init(json: #"{"user":\#(userJSON)}"#) }
        let account = AccountStore(api: StubServer.client(), tokens: InMemoryTokenStore(token: "saved"))

        await account.restore()

        XCTAssertTrue(account.isSignedIn)
        XCTAssertEqual(StubServer.requests.first?.value(forHTTPHeaderField: "Authorization"), "Bearer saved")
    }

    func testRestoreForgetsAnExpiredToken() async {
        StubServer.respond = { _ in .init(status: 401, json: #"{"error":{"code":"unauthorized","message":"Sign in to continue"}}"#) }
        let tokens = InMemoryTokenStore(token: "expired")
        let account = AccountStore(api: StubServer.client(), tokens: tokens)

        await account.restore()

        XCTAssertFalse(account.isSignedIn)
        XCTAssertNil(tokens.load())
    }

    func testRestoreKeepsTheTokenWhenOffline() async {
        StubServer.respond = { _ in nil }
        let tokens = InMemoryTokenStore(token: "saved")
        let account = AccountStore(api: StubServer.client(), tokens: tokens)

        await account.restore()

        XCTAssertEqual(tokens.load(), "saved")
    }

    func testSigningOutClearsEverything() async {
        StubServer.respond = { _ in .init(json: sessionJSON) }
        let tokens = InMemoryTokenStore()
        let account = AccountStore(api: StubServer.client(), tokens: tokens)
        await account.signIn(email: "misty@example.com", password: "correct horse")

        await account.signOut()

        XCTAssertNil(account.user)
        XCTAssertNil(tokens.load())
        XCTAssertNil(account.api.token)
        XCTAssertEqual(StubServer.requests.last?.url?.path, "/api/auth/logout")
    }
}

@MainActor
final class RunHistoryStoreTests: XCTestCase {
    private var fileURL: URL!

    override func setUp() {
        StubServer.reset()
        fileURL = FileManager.default.temporaryDirectory.appendingPathComponent("runs-\(UUID().uuidString).json")
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: fileURL)
    }

    private func run(daysAgo: Double, id: UUID = UUID(), source: String = "app") -> RunRecord {
        RunRecord(id: id, startedAt: Date(timeIntervalSince1970: 1_797_000_000 - daysAgo * 86_400),
                  distanceMeters: 5000, durationSeconds: 1500, source: source)
    }

    func testNewRunsWaitForUploadAndSurviveRelaunch() {
        let store = RunHistoryStore(fileURL: fileURL)
        store.add(run(daysAgo: 2))
        store.add(run(daysAgo: 1))

        let relaunched = RunHistoryStore(fileURL: fileURL)
        XCTAssertEqual(relaunched.runs.count, 2)
        XCTAssertTrue(relaunched.runs.allSatisfy(\.needsUpload))
        XCTAssertGreaterThan(relaunched.runs[0].startedAt, relaunched.runs[1].startedAt)
    }

    func testMergeKeepsServerRunsAndUnsentLocalOnes() {
        let shared = UUID()
        var unsent = run(daysAgo: 1)
        unsent.needsUpload = true
        var sentButStale = run(daysAgo: 3, id: shared)
        sentButStale.needsUpload = true
        let deletedElsewhere = run(daysAgo: 4)

        let merged = RunHistoryStore.merge(remote: [run(daysAgo: 3, id: shared), run(daysAgo: 5, source: "strava")],
                                           local: [unsent, sentButStale, deletedElsewhere])

        XCTAssertEqual(merged.count, 3)
        XCTAssertEqual(merged.filter { $0.id == shared }.count, 1)
        XCTAssertFalse(merged.contains { $0.id == deletedElsewhere.id })
    }

    func testSyncUploadsPendingRunsThenAdoptsTheServersList() async throws {
        let store = RunHistoryStore(fileURL: fileURL)
        let local = run(daysAgo: 1)
        store.add(local)
        StubServer.respond = { request in
            request.httpMethod == "POST" ? .init(status: 201, json: #"{"run":\#(runJSON)}"#)
                                         : .init(json: #"{"runs":[\#(runJSON)]}"#)
        }

        await store.sync(api: StubServer.client())

        let upload = try XCTUnwrap(StubServer.requests(to: "/api/runs").first { $0.httpMethod == "POST" })
        XCTAssertEqual((upload.jsonBody["id"] as? String)?.lowercased(), local.id.uuidString.lowercased())
        XCTAssertEqual(upload.jsonBody["distanceMeters"] as? Double, 5000)
        XCTAssertEqual(store.runs.map(\.id.uuidString), ["AFA90713-CC45-4EE0-AF3B-FD9A400CE985"])
        XCTAssertFalse(store.runs[0].needsUpload)
    }

    func testRunsStayQueuedWhenOffline() async {
        let store = RunHistoryStore(fileURL: fileURL)
        store.add(run(daysAgo: 1))
        StubServer.respond = { _ in nil }

        await store.sync(api: StubServer.client())

        XCTAssertEqual(store.runs.count, 1)
        XCTAssertTrue(store.runs[0].needsUpload)
    }

    func testSigningOutKeepsOnlyUnsentRuns() async {
        let store = RunHistoryStore(fileURL: fileURL)
        StubServer.respond = { _ in .init(json: #"{"runs":[\#(runJSON)]}"#) }
        await store.sync(api: StubServer.client())
        StubServer.respond = { _ in nil }
        store.add(run(daysAgo: 0))

        store.removeSyncedRuns()

        XCTAssertEqual(store.runs.count, 1)
        XCTAssertTrue(store.runs[0].needsUpload)
    }
}

@MainActor
final class CloudSyncTests: XCTestCase {
    private var defaults: UserDefaults!
    private var fileURL: URL!

    override func setUp() {
        StubServer.reset()
        defaults = UserDefaults(suiteName: "CloudSyncTests")
        defaults.removePersistentDomain(forName: "CloudSyncTests")
        fileURL = FileManager.default.temporaryDirectory.appendingPathComponent("runs-\(UUID().uuidString).json")
    }

    private func signedIn(goal: RaceGoal?) async -> (CloudSync, GoalStore) {
        let account = AccountStore(api: StubServer.client(), tokens: InMemoryTokenStore())
        let previous = StubServer.respond
        StubServer.respond = { _ in .init(json: sessionJSON) }
        await account.signIn(email: "misty@example.com", password: "correct horse")
        StubServer.respond = previous
        StubServer.requests = []

        let goals = GoalStore(defaults: defaults)
        goals.goal = goal
        return (CloudSync(account: account, goals: goals, history: RunHistoryStore(fileURL: fileURL)), goals)
    }

    func testTheAccountsGoalReplacesTheDevicesGoal() async {
        StubServer.respond = { request in
            request.url?.path == "/api/goal"
                ? .init(json: #"{"goal":{"distance":10,"unit":"km","goalSeconds":3000,"updatedAt":"2026-12-17T18:05:19.197Z"}}"#)
                : .init(json: #"{"runs":[]}"#)
        }
        let (cloud, goals) = await signedIn(goal: RaceGoal(distance: 5, unit: .km, goalSeconds: 1500))

        await cloud.pullEverything()

        XCTAssertEqual(goals.goal, RaceGoal(distance: 10, unit: .km, goalSeconds: 3000))
    }

    func testTheDevicesGoalIsUploadedToAnAccountWithoutOne() async throws {
        StubServer.respond = { request in
            request.url?.path == "/api/goal" ? .init(json: #"{"goal":null}"#) : .init(json: #"{"runs":[]}"#)
        }
        let (cloud, goals) = await signedIn(goal: RaceGoal(distance: 21.1, unit: .km, goalSeconds: 7200))

        await cloud.pullEverything()

        let upload = try XCTUnwrap(StubServer.requests(to: "/api/goal").first { $0.httpMethod == "PUT" })
        XCTAssertEqual(upload.jsonBody["distance"] as? Double, 21.1)
        XCTAssertEqual(upload.jsonBody["unit"] as? String, "km")
        XCTAssertEqual(upload.jsonBody["goalSeconds"] as? Int, 7200)
        XCTAssertEqual(goals.goal?.distance, 21.1)
    }

    func testClearingTheGoalClearsItOnTheAccount() async {
        let (cloud, _) = await signedIn(goal: nil)
        await cloud.pushGoal()
        XCTAssertEqual(StubServer.requests.last?.httpMethod, "DELETE")
        XCTAssertEqual(StubServer.requests.last?.url?.path, "/api/goal")
    }
}

final class MotionTuningTests: XCTestCase {
    func testFasterPacesLeaveLongerTrails() {
        let jog = MotionTuning.trailIntensity(pacePerKm: 450)
        let race = MotionTuning.trailIntensity(pacePerKm: 240)
        XCTAssertLessThan(jog, race)
        XCTAssertEqual(MotionTuning.trailIntensity(pacePerKm: 900), 0.15)
        XCTAssertEqual(MotionTuning.trailIntensity(pacePerKm: 120), 1)
    }
}

/// End-to-end check against a running server. Skipped unless one is named:
///   TEST_RUNNER_LIVE_API_URL=http://localhost:3000 xcodebuild test ...
@MainActor
final class LiveServerTests: XCTestCase {
    func testAccountGoalAndRunHistoryRoundTrip() async throws {
        guard let address = ProcessInfo.processInfo.environment["LIVE_API_URL"], let url = URL(string: address) else {
            throw XCTSkip("Set TEST_RUNNER_LIVE_API_URL to run against a real server")
        }
        let suite = "LiveServerTests"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)
        let fileURL = FileManager.default.temporaryDirectory.appendingPathComponent("live-\(UUID().uuidString).json")

        let account = AccountStore(api: APIClient(baseURL: url), tokens: InMemoryTokenStore())
        let goals = GoalStore(defaults: defaults)
        let history = RunHistoryStore(fileURL: fileURL)
        let cloud = CloudSync(account: account, goals: goals, history: history)

        let email = "ios-\(UUID().uuidString.lowercased())@example.com"
        let registered = await account.register(email: email, password: "correct horse", name: "Live Test")
        XCTAssertTrue(registered, account.errorMessage ?? "")

        goals.goal = RaceGoal(distance: 21.1, unit: .km, goalSeconds: 7200)
        history.add(RunRecord(startedAt: Date(timeIntervalSince1970: 1_797_490_800), distanceMeters: 5012.4,
                              durationSeconds: 1505, goalDistanceMeters: 21_100, goalSeconds: 7200))
        await cloud.pullEverything()
        XCTAssertEqual(history.runs.map(\.needsUpload), [false])

        await account.update(ProfileUpdate(preferredUnit: .mile, musicProvider: .spotify))
        XCTAssertEqual(account.user?.preferredUnit, .mile)
        XCTAssertEqual(account.user?.musicProvider, .spotify)

        let otherAccount = AccountStore(api: APIClient(baseURL: url), tokens: InMemoryTokenStore())
        let otherGoals = GoalStore(defaults: try XCTUnwrap(UserDefaults(suiteName: suite + "-other")))
        otherGoals.goal = nil
        let otherHistory = RunHistoryStore(
            fileURL: FileManager.default.temporaryDirectory.appendingPathComponent("live-\(UUID().uuidString).json"))
        let signedIn = await otherAccount.signIn(email: email, password: "correct horse")
        XCTAssertTrue(signedIn)
        await CloudSync(account: otherAccount, goals: otherGoals, history: otherHistory).pullEverything()
        XCTAssertEqual(otherGoals.goal, goals.goal)
        XCTAssertEqual(otherHistory.runs.map(\.id), history.runs.map(\.id))
        XCTAssertEqual(otherHistory.runs.first?.distanceMeters, 5012.4)

        let deleted = await account.deleteAccount()
        XCTAssertTrue(deleted)
        XCTAssertFalse(account.isSignedIn)
    }
}
