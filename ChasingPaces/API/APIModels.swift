import Foundation

enum MusicProvider: String, Codable, CaseIterable, Identifiable {
    case spotify
    case apple

    var id: String { rawValue }
    var label: String { self == .spotify ? "Spotify" : "Apple Music" }
}

struct User: Codable, Equatable {
    let id: String
    var email: String
    var name: String
    var preferredUnit: DistanceUnit
    var musicProvider: MusicProvider?
    var stravaConnected: Bool
}

struct Playlist: Codable, Equatable, Identifiable {
    let id: String
    let provider: MusicProvider
    let name: String
    let description: String
    let owner: String?
    let imageUrl: String?
    let url: String
}

struct RunRecord: Codable, Equatable, Identifiable {
    var id: UUID
    var startedAt: Date
    var distanceMeters: Double
    var durationSeconds: Int
    var name: String?
    var source: String
    var goalDistanceMeters: Double?
    var goalSeconds: Int?
    /// True until the server has confirmed it saved this run. Kept on the device only.
    var needsUpload = false

    var isFromStrava: Bool { source == "strava" }

    /// Average pace in seconds per `unit`, or nil for a run with no distance.
    func pace(per unit: DistanceUnit) -> Double? {
        distanceMeters > 0 ? Double(durationSeconds) / (distanceMeters / unit.meters) : nil
    }

    init(id: UUID = UUID(), startedAt: Date, distanceMeters: Double, durationSeconds: Int, name: String? = nil,
         source: String = "app", goalDistanceMeters: Double? = nil, goalSeconds: Int? = nil, needsUpload: Bool = false) {
        self.id = id
        self.startedAt = startedAt
        self.distanceMeters = distanceMeters
        self.durationSeconds = durationSeconds
        self.name = name
        self.source = source
        self.goalDistanceMeters = goalDistanceMeters
        self.goalSeconds = goalSeconds
        self.needsUpload = needsUpload
    }

    // Written out because the server's JSON has no needsUpload field.
    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decode(UUID.self, forKey: .id)
        startedAt = try values.decode(Date.self, forKey: .startedAt)
        distanceMeters = try values.decode(Double.self, forKey: .distanceMeters)
        durationSeconds = try values.decode(Int.self, forKey: .durationSeconds)
        name = try values.decodeIfPresent(String.self, forKey: .name)
        source = try values.decode(String.self, forKey: .source)
        goalDistanceMeters = try values.decodeIfPresent(Double.self, forKey: .goalDistanceMeters)
        goalSeconds = try values.decodeIfPresent(Int.self, forKey: .goalSeconds)
        needsUpload = try values.decodeIfPresent(Bool.self, forKey: .needsUpload) ?? false
    }
}

struct SessionResponse: Decodable {
    let token: String
    let user: User
}

struct UserResponse: Decodable { let user: User }
struct GoalResponse: Decodable { let goal: RaceGoal? }
struct RunsResponse: Decodable { let runs: [RunRecord] }
struct RunResponse: Decodable { let run: RunRecord }
struct PlaylistsResponse: Decodable { let playlists: [Playlist] }
struct LinkResponse: Decodable { let url: URL }
struct ImportResponse: Decodable { let imported: Int }

struct Credentials: Encodable {
    let email: String
    let password: String
    var name: String?
}

struct ProfileUpdate: Encodable {
    var name: String?
    var preferredUnit: DistanceUnit?
    var musicProvider: MusicProvider?
}
