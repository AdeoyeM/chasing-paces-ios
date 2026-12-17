import Foundation

enum GoalValidation: Equatable {
    case valid(RaceGoal)
    /// The goal is usable but unusual; the message asks the runner to confirm.
    case needsConfirmation(RaceGoal, String)
    case invalid(String)
}

enum GoalCalculator {
    static func parseDistance(_ text: String) -> Double? {
        let cleaned = text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        guard let value = Double(cleaned), value.isFinite, value > 0 else { return nil }
        return value
    }

    static func evaluate(distance: String, unit: DistanceUnit,
                         hours: String, minutes: String, seconds: String) -> GoalValidation {
        guard let dist = parseDistance(distance) else {
            return .invalid("Please enter a valid distance greater than 0")
        }

        let total = (Int(hours) ?? 0) * 3600 + (Int(minutes) ?? 0) * 60 + (Int(seconds) ?? 0)
        guard total > 0 else {
            return .invalid("Please enter a valid goal time greater than 0")
        }

        let goal = RaceGoal(distance: dist, unit: unit, goalSeconds: total)
        let pacePerKm = goal.paceSeconds(per: .km)

        if pacePerKm < 120 {
            return .invalid("Pace seems unrealistic. Please check your distance and time")
        }
        if pacePerKm < 180 {
            return .needsConfirmation(goal, "That's a very fast pace (faster than most competitive runners). Continue anyway?")
        }
        if pacePerKm > 900 {
            return .needsConfirmation(goal, "That's a very slow pace (slower than typical jogging). Continue anyway?")
        }
        return .valid(goal)
    }

    /// Converts the typed distance when the unit changes. A preset distance maps to
    /// the same preset in the new unit; anything else is converted to two decimals.
    static func convert(_ text: String, from: DistanceUnit, to: DistanceUnit) -> String {
        guard from != to, let value = parseDistance(text) else { return text }
        if let preset = RacePreset.common.first(where: { $0.value(in: from) == value }) {
            return Format.distance(preset.value(in: to))
        }
        return String(format: "%.2f", value * from.meters / to.meters)
    }
}
