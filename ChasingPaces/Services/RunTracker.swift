import CoreLocation
import Observation
import UIKit

/// Records a live run with GPS, including while the screen is locked.
@Observable
final class RunTracker: NSObject, CLLocationManagerDelegate {
    enum State { case idle, running, paused, finished }

    private(set) var state: State = .idle
    private(set) var distanceMeters: Double = 0
    /// Pace over the last 30 seconds, in seconds per km.
    private(set) var recentPacePerKm: Double?
    var locationDenied = false

    @ObservationIgnored private let manager = CLLocationManager()
    @ObservationIgnored private var recorder = RunRecorder()
    @ObservationIgnored private var segmentStart: Date?
    @ObservationIgnored private var bankedElapsed: TimeInterval = 0
    @ObservationIgnored private var pendingStart = false

    override init() {
        super.init()
        manager.delegate = self
        manager.activityType = .fitness
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.distanceFilter = 5
        manager.pausesLocationUpdatesAutomatically = false
    }

    /// Moving time, excluding pauses.
    func elapsed(at date: Date = Date()) -> TimeInterval {
        bankedElapsed + (segmentStart.map { max(0, date.timeIntervalSince($0)) } ?? 0)
    }

    func start() {
        switch manager.authorizationStatus {
        case .notDetermined:
            pendingStart = true
            manager.requestWhenInUseAuthorization()
        case .denied, .restricted:
            locationDenied = true
        default:
            begin()
        }
    }

    func pause() {
        guard state == .running else { return }
        bankSegment()
        recorder.breakSegment()
        recentPacePerKm = nil
        manager.stopUpdatingLocation()
        state = .paused
    }

    func resume() {
        guard state == .paused else { return }
        segmentStart = Date()
        manager.startUpdatingLocation()
        state = .running
    }

    func finish() {
        guard state == .running || state == .paused else { return }
        bankSegment()
        manager.stopUpdatingLocation()
        manager.allowsBackgroundLocationUpdates = false
        UIApplication.shared.isIdleTimerDisabled = false
        state = .finished
    }

    func reset() {
        guard state == .finished else { return }
        state = .idle
    }

    private func begin() {
        recorder = RunRecorder()
        distanceMeters = 0
        recentPacePerKm = nil
        bankedElapsed = 0
        segmentStart = Date()
        manager.allowsBackgroundLocationUpdates = true
        manager.showsBackgroundLocationIndicator = true
        manager.startUpdatingLocation()
        UIApplication.shared.isIdleTimerDisabled = true
        state = .running
    }

    private func bankSegment() {
        bankedElapsed = elapsed()
        segmentStart = nil
    }

    // MARK: CLLocationManagerDelegate

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        guard pendingStart else { return }
        switch manager.authorizationStatus {
        case .notDetermined:
            break
        case .denied, .restricted:
            pendingStart = false
            locationDenied = true
        default:
            pendingStart = false
            begin()
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard state == .running, let segmentStart else { return }
        // Core Location can deliver a cached fix from before the run started.
        for location in locations where location.timestamp >= segmentStart {
            recorder.add(location)
        }
        distanceMeters = recorder.distanceMeters
        recentPacePerKm = recorder.recentPace(per: .km)
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        if (error as? CLError)?.code == .denied {
            locationDenied = true
        }
    }
}
