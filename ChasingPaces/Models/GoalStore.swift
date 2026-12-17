import Foundation
import Observation

@Observable
final class GoalStore {
    static let storageKey = "runningAppData"

    var goal: RaceGoal? {
        didSet { save() }
    }

    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let json = defaults.string(forKey: Self.storageKey),
           let saved = try? JSONDecoder().decode(RaceGoal.self, from: Data(json.utf8)) {
            goal = saved
        }
    }

    private func save() {
        guard let goal, let data = try? JSONEncoder().encode(goal) else {
            defaults.removeObject(forKey: Self.storageKey)
            return
        }
        defaults.set(String(decoding: data, as: UTF8.self), forKey: Self.storageKey)
    }
}
