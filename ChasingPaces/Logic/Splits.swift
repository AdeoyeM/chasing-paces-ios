import Foundation

struct Split: Identifiable, Equatable {
    let number: Int
    /// Cumulative distance at the end of this split, in the table's unit.
    let distance: Double
    let splitSeconds: Double
    let cumulativeSeconds: Double

    var id: Int { number }
}

enum SplitCalculator {
    /// Even-pace splits for the goal, one per whole km or mile plus a final
    /// partial split for whatever distance is left.
    static func splits(for goal: RaceGoal, unit: DistanceUnit) -> [Split] {
        let total = goal.distanceMeters / unit.meters
        let pace = goal.paceSeconds(per: unit)
        let goalTime = Double(goal.goalSeconds)

        var whole = Int((total + 1e-9).rounded(.down))
        var remainder = total - Double(whole)
        // A sliver left over from unit conversion (5K entered as 3.11 mi) belongs to the last split.
        if remainder <= 0.01, whole > 0 {
            whole -= 1
            remainder += 1
        }

        var splits = (0..<whole).map { index in
            Split(number: index + 1, distance: Double(index + 1),
                  splitSeconds: pace, cumulativeSeconds: pace * Double(index + 1))
        }
        if remainder > 0 {
            splits.append(Split(number: whole + 1, distance: total,
                                splitSeconds: goalTime - pace * Double(whole), cumulativeSeconds: goalTime))
        }
        return splits
    }
}
