import Foundation

enum DistanceUnit: String, Codable, CaseIterable, Identifiable {
    case km
    case mile

    var id: String { rawValue }

    var meters: Double { self == .km ? 1000 : 1609.34 }

    /// Label for pickers ("km" / "miles").
    var label: String { self == .km ? "km" : "miles" }

    /// Suffix for paces and distances ("km" / "mi").
    var short: String { self == .km ? "km" : "mi" }
}

struct RaceGoal: Codable, Equatable {
    var distance: Double
    var unit: DistanceUnit
    var goalSeconds: Int

    var distanceMeters: Double { distance * unit.meters }

    func paceSeconds(per unit: DistanceUnit) -> Double {
        Double(goalSeconds) / (distanceMeters / unit.meters)
    }

    /// Target pace in seconds per the goal's own unit.
    var targetPace: Double { paceSeconds(per: unit) }
}

struct RacePreset: Identifiable {
    let label: String
    let km: Double
    let miles: Double

    var id: String { label }

    func value(in unit: DistanceUnit) -> Double { unit == .km ? km : miles }

    static let common = [
        RacePreset(label: "5K", km: 5, miles: 3.11),
        RacePreset(label: "10K", km: 10, miles: 6.21),
        RacePreset(label: "Half Marathon", km: 21.1, miles: 13.1),
        RacePreset(label: "Marathon", km: 42.2, miles: 26.2),
    ]
}
