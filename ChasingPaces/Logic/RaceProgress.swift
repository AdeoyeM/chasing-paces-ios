import Foundation

/// Where a run in progress stands against the race goal.
struct RaceProgress: Equatable {
    enum Status { case ahead, onTrack, behind, outOfReach, finished }

    let status: Status
    /// Average pace so far, in seconds per the goal's unit.
    let averagePace: Double
    /// Finish time if the average pace so far is held to the end.
    let projectedFinish: Double
    /// Time in hand against the goal schedule at this distance; negative when behind.
    let secondsAhead: Double
    let remainingMeters: Double
    /// Pace needed over the remaining distance to hit the goal time, in seconds per the goal's unit.
    let requiredPace: Double?

    /// GPS distance is too noisy to judge pace before this.
    static let minimumMeters = 100.0
    /// Average pace within this fraction of target counts as on track.
    static let tolerance = 0.02

    static func evaluate(goal: RaceGoal, coveredMeters: Double, elapsed: TimeInterval) -> RaceProgress? {
        guard coveredMeters >= minimumMeters, elapsed > 0 else { return nil }

        let unit = goal.unit.meters
        let target = goal.targetPace
        let total = goal.distanceMeters
        let goalTime = Double(goal.goalSeconds)
        let average = elapsed / (coveredMeters / unit)
        let remaining = max(0, total - coveredMeters)

        if remaining == 0 {
            return RaceProgress(status: .finished, averagePace: average, projectedFinish: elapsed,
                                secondsAhead: goalTime - elapsed, remainingMeters: 0, requiredPace: nil)
        }

        let projected = elapsed / coveredMeters * total
        let secondsAhead = coveredMeters / unit * target - elapsed

        guard elapsed < goalTime else {
            return RaceProgress(status: .outOfReach, averagePace: average, projectedFinish: projected,
                                secondsAhead: secondsAhead, remainingMeters: remaining, requiredPace: nil)
        }

        let status: Status
        if average > target * (1 + tolerance) {
            status = .behind
        } else if average < target * (1 - tolerance) {
            status = .ahead
        } else {
            status = .onTrack
        }
        return RaceProgress(status: status, averagePace: average, projectedFinish: projected,
                            secondsAhead: secondsAhead, remainingMeters: remaining,
                            requiredPace: (goalTime - elapsed) / (remaining / unit))
    }

    var headline: String {
        switch status {
        case .ahead: "Ahead of goal"
        case .onTrack: "On track"
        case .behind: "Behind goal"
        case .outOfReach: "Goal time passed"
        case .finished: "Distance covered"
        }
    }

    func advice(for goal: RaceGoal) -> String {
        let unit = goal.unit.short
        let left = "\(Format.distance(remainingMeters / goal.unit.meters)) \(unit)"
        let gap = Format.duration(secondsAhead)

        switch status {
        case .ahead:
            guard let requiredPace else { return "" }
            return "You're \(gap) ahead of schedule. You can ease off to \(Format.pace(requiredPace)) /\(unit) for the last \(left) and still make it."
        case .onTrack:
            guard let requiredPace else { return "" }
            return "Hold this pace. \(Format.pace(requiredPace)) /\(unit) for the last \(left) gets you there on time."
        case .behind:
            guard let requiredPace else { return "" }
            return "You're \(gap) behind schedule. Speed up to \(Format.pace(requiredPace)) /\(unit) for the last \(left) to hit your goal."
        case .outOfReach:
            return "Your goal time has passed with \(left) to go. At this pace you'll finish in \(Format.duration(projectedFinish))."
        case .finished:
            return secondsAhead >= 0
                ? "You covered the distance \(gap) under your goal time."
                : "You covered the distance \(gap) over your goal time."
        }
    }
}
