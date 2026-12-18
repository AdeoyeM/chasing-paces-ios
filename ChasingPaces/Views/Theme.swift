import SwiftUI

enum Theme {
    static let night = Color(red: 0.03, green: 0.04, blue: 0.06)
    static let slate = Color(red: 0.13, green: 0.17, blue: 0.22)
    static let fog = Color(red: 0.42, green: 0.51, blue: 0.60)
    static let ice = Color(red: 0.62, green: 0.83, blue: 1.0)
    static let red = Color(red: 1.0, green: 0.23, blue: 0.21)
    static let ember = Color(red: 0.55, green: 0.07, blue: 0.10)
    static let muted = Color(white: 0.72)
    static let field = Color.white.opacity(0.07)
    static let border = Color.white.opacity(0.14)

    static let accent = LinearGradient(colors: [red, Color(red: 0.93, green: 0.28, blue: 0.60)],
                                       startPoint: .leading, endPoint: .trailing)
}

extension View {
    func card() -> some View {
        self
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .stroke(LinearGradient(colors: [.white.opacity(0.28), .white.opacity(0.04)],
                                           startPoint: .topLeading, endPoint: .bottomTrailing))
            )
    }

    func page(tint: Color = Theme.red) -> some View {
        ScrollView {
            self.padding(.horizontal, 16).padding(.bottom, 24)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(AuroraBackground(tint: tint))
        .toolbar {
            ToolbarItem(placement: .principal) { Wordmark() }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
    }
}

struct Wordmark: View {
    var text = "CHASING PACES"

    var body: some View {
        Text(text)
            .font(.caption2.weight(.semibold))
            .tracking(4)
            .foregroundStyle(.white.opacity(0.7))
    }
}

struct HeroTitle: View {
    let plain: String
    let accent: String
    var size: CGFloat = 40

    var body: some View {
        (Text(plain + " ") + Text(accent).italic())
            .font(.system(size: size, weight: .regular, design: .serif))
            .foregroundStyle(.white)
            .minimumScaleFactor(0.6)
            .lineLimit(1)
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
            .background(gradient, in: Circle())
            .overlay(Circle().stroke(.white.opacity(0.25)))
    }
}

struct GlowButton: View {
    let title: String
    var symbol: String?
    var isBusy = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if isBusy {
                    ProgressView().tint(.white)
                } else if let symbol {
                    Image(systemName: symbol)
                }
                Text(title).fontWeight(.semibold)
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(Theme.accent, in: Capsule())
            .shadow(color: Theme.red.opacity(0.5), radius: 16, y: 6)
        }
        .disabled(isBusy)
    }
}

struct InputField: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(Theme.field, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Theme.border))
    }
}

struct NeedsGoalCard: View {
    var body: some View {
        VStack(spacing: 12) {
            GhostRunner(intensity: 0.4, size: 72)
                .frame(height: 90)
            HeroTitle(plain: "Set your", accent: "goal", size: 28)
            Text("Enter a target distance and goal time on the Goal tab to get personalized pacing guidance.")
                .font(.subheadline)
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        .card()
    }
}
