import Foundation

enum MotionTuning {
    /// 0...1 for how long the runner's motion trail should be at a given pace:
    /// a gentle 8:00 /km jog barely blurs, a 3:00 /km race pace streaks.
    static func trailIntensity(pacePerKm: Double) -> Double {
        let slowest = 480.0, fastest = 180.0
        return min(1, max(0.15, (slowest - pacePerKm) / (slowest - fastest)))
    }
}
