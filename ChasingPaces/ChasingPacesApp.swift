import SwiftUI

@main
struct ChasingPacesApp: App {
    @State private var services = AppServices()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(services.goals)
                .environment(services.tracker)
                .environment(services.account)
                .environment(services.history)
                .environment(\.cloud, services.cloud)
                .preferredColorScheme(.dark)
                .tint(Theme.red)
        }
    }
}

@MainActor
final class AppServices {
    let goals = GoalStore()
    let tracker = RunTracker()
    let account = AccountStore()
    let history = RunHistoryStore()
    let cloud: CloudSync

    init() {
        cloud = CloudSync(account: account, goals: goals, history: history)
    }
}

extension EnvironmentValues {
    /// Nil only in previews and tests that don't set one up.
    @Entry var cloud: CloudSync?
}
