import SwiftUI

/// A runner trailed by red and blue motion-blur ghosts, like a long-exposure
/// photograph. `intensity` (0...1) sets how far the ghosts stretch behind.
struct GhostRunner: View {
    var intensity: Double
    var size: CGFloat = 150
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let ghostCount = 7

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion)) { context in
            let t = reduceMotion ? 0 : context.date.timeIntervalSinceReferenceDate
            let spread = size * (0.05 + 0.13 * intensity)
            ZStack {
                // Furthest ghost first, so nearer ones draw over it.
                ForEach(0..<Self.ghostCount, id: \.self) { index in
                    ghost(step: Double(Self.ghostCount - index), spread: spread, time: t)
                }
                figure
                    .foregroundStyle(.white)
                    .shadow(color: Theme.red.opacity(0.7), radius: size * 0.08, x: -size * 0.04)
                    .offset(y: sin(t * 10) * size * 0.012)
            }
            .offset(x: spread * 2)
        }
        .frame(height: size)
        .accessibilityHidden(true)
    }

    private func ghost(step: Double, spread: CGFloat, time: Double) -> some View {
        let stretch: Double = 1 + 0.3 * sin(time * 2.4 + step * 0.9)
        let x: CGFloat = -step * spread * stretch
        let y: CGFloat = sin(time * 5 + step) * size * 0.012
        let color: Color = Int(step).isMultiple(of: 2) ? Theme.ice : Theme.red
        return figure
            .foregroundStyle(color)
            .opacity(0.42 - step * 0.045)
            .blur(radius: step * size * 0.014)
            .offset(x: x, y: y)
    }

    private var figure: some View {
        Image(systemName: "figure.run")
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
    }
}

struct SpeedLines: View {
    /// 0...1: how fast the streaks travel.
    var speed: Double
    var color: Color = .white
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion)) { context in
            let t = reduceMotion ? 0 : context.date.timeIntervalSinceReferenceDate
            Canvas { canvas, size in
                for line in 0..<26 {
                    let seed = Double(line) * 12.9898
                    let lane = (sin(seed) * 43758.5453).truncatingRemainder(dividingBy: 1).magnitude
                    let pace = 0.35 + (cos(seed * 1.7) * 9631.77).truncatingRemainder(dividingBy: 1).magnitude
                    let length = size.width * (0.08 + 0.22 * pace) * (0.5 + speed)
                    let travel = size.width + length
                    let x = size.width - (t * travel * pace * (0.25 + speed) + lane * travel)
                        .truncatingRemainder(dividingBy: travel)
                    let rect = CGRect(x: x, y: lane * size.height, width: length, height: 1 + pace)
                    canvas.fill(
                        Path(roundedRect: rect, cornerRadius: 1),
                        with: .linearGradient(Gradient(colors: [color.opacity(0.5 * pace), .clear]),
                                              startPoint: CGPoint(x: rect.minX, y: 0),
                                              endPoint: CGPoint(x: rect.maxX, y: 0)))
                }
            }
        }
        .accessibilityHidden(true)
    }
}
