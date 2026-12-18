import SwiftUI

struct AuroraBackground: View {
    var tint: Color = Theme.red
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion)) { context in
            let t = reduceMotion ? 0 : context.date.timeIntervalSinceReferenceDate
            MeshGradient(width: 3, height: 3, points: points(at: t), colors: [
                Theme.slate, Theme.fog.opacity(0.75), Theme.slate,
                Theme.night, Theme.slate, tint.opacity(0.55),
                Theme.night, Theme.ember.opacity(0.6), Theme.night,
            ])
        }
        .overlay(Theme.night.opacity(0.35))
        .ignoresSafeArea()
    }

    private func points(at t: Double) -> [SIMD2<Float>] {
        func drift(_ x: Double, _ y: Double, _ phase: Double) -> SIMD2<Float> {
            SIMD2(Float(x + 0.08 * sin(t * 0.25 + phase)), Float(y + 0.08 * cos(t * 0.2 + phase)))
        }
        return [
            SIMD2(0, 0), drift(0.5, 0, 0).clampedTop, SIMD2(1, 0),
            SIMD2(0, Float(0.5 + 0.1 * sin(t * 0.18))), drift(0.5, 0.5, 2), SIMD2(1, Float(0.5 + 0.1 * cos(t * 0.22))),
            SIMD2(0, 1), drift(0.5, 1, 4).clampedBottom, SIMD2(1, 1),
        ]
    }
}

private extension SIMD2<Float> {
    // Edge points may slide along their edge but must stay on it.
    var clampedTop: SIMD2<Float> { SIMD2(x, 0) }
    var clampedBottom: SIMD2<Float> { SIMD2(x, 1) }
}
