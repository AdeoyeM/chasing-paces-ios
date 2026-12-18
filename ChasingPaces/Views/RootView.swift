import SwiftUI

struct RootView: View {
    @AppStorage("selectedTab") private var selectedTab = "goal"
    @Environment(GoalStore.self) private var goals
    @Environment(AccountStore.self) private var account
    @Environment(\.cloud) private var cloud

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
            NavigationStack { AccountView() }
                .tabItem { Label("You", systemImage: "person.crop.circle") }
                .tag("you")
        }
        .task {
            await account.restore()
            await cloud?.pullEverything()
        }
        // Every change to the goal on this device is copied to the account.
        .onChange(of: goals.goal) {
            Task { await cloud?.pushGoal() }
        }
    }
}
