import SwiftUI

enum Theme {
    static let background = Color(red: 0.06, green: 0.06, blue: 0.06)
    static let card = Color(red: 0.10, green: 0.10, blue: 0.10)
    static let field = Color.black.opacity(0.4)
    static let border = Color.white.opacity(0.1)
    static let red = Color(red: 0.94, green: 0.27, blue: 0.27)
    static let pink = Color(red: 0.93, green: 0.28, blue: 0.60)
    static let muted = Color(white: 0.64)

    static let accent = LinearGradient(colors: [Color(red: 0.86, green: 0.15, blue: 0.15), pink],
                                       startPoint: .leading, endPoint: .trailing)
}

extension View {
    func card() -> some View {
        self
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(Theme.border))
    }

    /// Standard page chrome for each tab: scrolling content on the app background.
    func page(title: String) -> some View {
        ScrollView {
            self.padding(16)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Theme.background)
        .navigationTitle(title)
        .toolbarBackground(Theme.background, for: .navigationBar)
    }
}

struct IconBadge: View {
    let symbol: String
    var gradient = Theme.accent

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: 36, height: 36)
            .background(gradient, in: RoundedRectangle(cornerRadius: 8))
    }
}

/// Shown on tabs that need a goal before they have anything to display.
struct NeedsGoalCard: View {
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "figure.run")
                .font(.system(size: 28))
                .foregroundStyle(Theme.red)
                .frame(width: 64, height: 64)
                .background(Theme.red.opacity(0.15), in: Circle())
            Text("Enter your goal")
                .font(.title3)
            Text("Set your target distance and goal time on the Goal tab to get personalized pacing guidance.")
                .font(.subheadline)
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
        .card()
    }
}
