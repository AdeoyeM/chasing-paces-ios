import Foundation

struct TrainingZone: Identifiable, Equatable {
    enum Kind: String { case easy, tempo, interval }

    let kind: Kind
    let name: String
    let effort: String
    let description: String
    /// Pace range in seconds per the goal's unit, fastest first.
    let minPace: Double
    let maxPace: Double

    var id: String { kind.rawValue }

    static func zones(for goal: RaceGoal) -> [TrainingZone] {
        let target = goal.targetPace
        return [
            TrainingZone(
                kind: .easy, name: "Easy Run", effort: "60-75",
                description: "Recovery and base building. Build endurance and recover between hard sessions. You should be able to hold a conversation.",
                minPace: target * 1.15, maxPace: target * 1.25),
            TrainingZone(
                kind: .tempo, name: "Tempo Run", effort: "85-90",
                description: "Comfortably hard, sustained effort. Improves lactate threshold and race endurance.",
                minPace: target * 0.95, maxPace: target * 1.05),
            TrainingZone(
                kind: .interval, name: "Interval Training", effort: "95-100",
                description: "High intensity, short bursts with rest between. Builds speed and VO2 max.",
                minPace: target * 0.85, maxPace: target * 0.95),
        ]
    }
}
