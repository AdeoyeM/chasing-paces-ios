import SwiftUI

struct PulseRings: View {
    let bpm: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60, paused: reduceMotion)) { context in
            let beats = reduceMotion ? 0.35 : context.date.timeIntervalSinceReferenceDate * Double(bpm) / 60
            let phase = beats.truncatingRemainder(dividingBy: 1)
            Canvas { canvas, size in
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                let maxRadius = min(size.width, size.height) / 2

                for ring in 0..<3 {
                    let life = (phase + Double(ring)) / 3
                    let radius = maxRadius * (0.42 + 0.58 * life)
                    canvas.stroke(Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius,
                                                         width: radius * 2, height: radius * 2)),
                                  with: .color(Theme.red.opacity(0.75 * (1 - life))), lineWidth: 2.5 * (1 - life) + 0.5)
                }

                let kick = pow(1 - phase, 3)
                let core = maxRadius * (0.38 + 0.05 * kick)
                var glow = canvas
                glow.addFilter(.blur(radius: 18))
                glow.fill(Path(ellipseIn: CGRect(x: center.x - core, y: center.y - core, width: core * 2, height: core * 2)),
                          with: .color(Theme.red.opacity(0.35 + 0.4 * kick)))
                canvas.fill(Path(ellipseIn: CGRect(x: center.x - core, y: center.y - core, width: core * 2, height: core * 2)),
                            with: .radialGradient(Gradient(colors: [Theme.slate, Theme.night]), center: center,
                                                  startRadius: 0, endRadius: core))
                canvas.stroke(Path(ellipseIn: CGRect(x: center.x - core, y: center.y - core, width: core * 2, height: core * 2)),
                              with: .color(.white.opacity(0.3 + 0.5 * kick)), lineWidth: 1.5)
            }
        }
        .accessibilityHidden(true)
    }
}

struct BeatBars: View {
    let bpm: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion)) { context in
            let beats = reduceMotion ? 0.35 : context.date.timeIntervalSinceReferenceDate * Double(bpm) / 60
            let kick = pow(1 - beats.truncatingRemainder(dividingBy: 1), 2)
            Canvas { canvas, size in
                let count = 36
                let slot = size.width / Double(count)
                for bar in 0..<count {
                    let seed = Double(bar) * 1.618
                    let rest = 0.18 + 0.22 * (sin(seed * 3.1) + 1) / 2
                    let wobble = 0.12 * sin(beats * .pi * 2 * 0.5 + seed * 2.3)
                    let height = size.height * min(1, rest + wobble + 0.5 * kick * (cos(seed * 5.7) + 1) / 2)
                    let rect = CGRect(x: Double(bar) * slot + slot * 0.2, y: size.height - height,
                                      width: slot * 0.6, height: height)
                    canvas.fill(Path(roundedRect: rect, cornerRadius: slot * 0.3),
                                with: .linearGradient(Gradient(colors: [Theme.red, Theme.ice.opacity(0.5)]),
                                                      startPoint: CGPoint(x: 0, y: rect.minY),
                                                      endPoint: CGPoint(x: 0, y: size.height)))
                }
            }
        }
        .accessibilityHidden(true)
    }
}
