import Foundation

struct TempoSuggestion: Equatable {
    /// Music tempo matching one beat per step.
    let bpm: Int

    var range: ClosedRange<Int> { (bpm - 3)...(bpm + 3) }

    /// Songs at half the tempo also line up, with one beat every other step.
    var halfTime: Int { bpm / 2 }
}

enum TempoCalculator {
    /// Estimates step cadence from pace. Cadence rises roughly linearly with speed:
    /// about 155 steps/min at an easy jog (8:20 /km) up to about 185 at 3:00 /km.
    /// Individual cadence varies with height and stride, so this is a starting point.
    static func suggestion(paceSecondsPerKm: Double) -> TempoSuggestion {
        let speed = 1000 / paceSecondsPerKm
        let cadence = 155 + (speed - 2.0) * (30 / 3.5)
        return TempoSuggestion(bpm: Int(min(190, max(150, cadence)).rounded()))
    }
}
