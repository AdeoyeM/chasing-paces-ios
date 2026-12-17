import SwiftUI

struct RootView: View {
    @AppStorage("selectedTab") private var selectedTab = "goal"

    var body: some View {
        TabView(selection: $selectedTab) {
            NavigationStack { GoalView() }
                .tabItem { Label("Goal", systemImage: "target") }
                .tag("goal")
            NavigationStack { SplitsView() }
                .tabItem { Label("Splits", systemImage: "list.number") }
                .tag("splits")
            NavigationStack { TempoView() }
                .tabItem { Label("BPM", systemImage: "music.note") }
                .tag("bpm")
            NavigationStack { RunView() }
                .tabItem { Label("Run", systemImage: "figure.run") }
                .tag("run")
        }
    }
}
