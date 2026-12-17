import SwiftUI

@main
struct ChasingPacesApp: App {
    @State private var store = GoalStore()
    @State private var tracker = RunTracker()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .environment(tracker)
                .preferredColorScheme(.dark)
                .tint(Theme.red)
        }
    }
}
