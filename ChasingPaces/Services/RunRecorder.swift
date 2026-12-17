import CoreLocation

/// Turns a stream of GPS fixes into distance covered, discarding fixes that
/// are too inaccurate or imply an impossible jump.
struct RunRecorder {
    static let maxAccuracyMeters = 30.0
    static let maxSpeedMetersPerSecond = 12.0
    static let recentWindow: TimeInterval = 30

    private(set) var distanceMeters: Double = 0
    private var last: CLLocation?
    private var recent: [(time: Date, distance: Double)] = []

    mutating func add(_ location: CLLocation) {
        guard location.horizontalAccuracy >= 0,
              location.horizontalAccuracy <= Self.maxAccuracyMeters else { return }

        if let last {
            let dt = location.timestamp.timeIntervalSince(last.timestamp)
            guard dt > 0 else { return }
            let step = location.distance(from: last)
            guard step / dt <= Self.maxSpeedMetersPerSecond else { return }
            distanceMeters += step
        }
        last = location

        recent.append((location.timestamp, distanceMeters))
        recent.removeAll { location.timestamp.timeIntervalSince($0.time) > Self.recentWindow }
    }

    /// Ends the current segment so the gap across a pause isn't counted as distance.
    mutating func breakSegment() {
        last = nil
        recent.removeAll()
    }

    /// Pace over the last 30 seconds, in seconds per `unit`.
    func recentPace(per unit: DistanceUnit) -> Double? {
        guard let first = recent.first, let latest = recent.last else { return nil }
        let meters = latest.distance - first.distance
        let seconds = latest.time.timeIntervalSince(first.time)
        guard meters >= 10, seconds > 0 else { return nil }
        return seconds / (meters / unit.meters)
    }
}
