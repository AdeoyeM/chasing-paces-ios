import SwiftUI

/// A running track seen at an angle. One lap is the whole race: the white
/// marker is where the goal pace would be, the red one is the runner. The gap
/// between them is how far ahead or behind the runner is.
struct TrackOrbit: View {
    /// Runner's progress through the race, 0...1. Nil plays an idle preview lap.
    var runner: Double?
    /// Where an even goal pace would be by now, 0...1.
    var pacer: Double?
    var runnerColor: Color = Theme.red
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion)) { context in
            let t = reduceMotion ? 0 : context.date.timeIntervalSinceReferenceDate
            Canvas { canvas, size in
                let track = Track(size: size)
                drawLanes(&canvas, track, t)

                // With no run in progress the two markers chase each other round the track.
                let idle = (t * 0.07).truncatingRemainder(dividingBy: 1)
                drawMarker(&canvas, track, at: pacer ?? (idle + 0.04), color: .white, pulse: 0)
                drawMarker(&canvas, track, at: runner ?? idle, color: runnerColor, pulse: sin(t * 4))
            }
        }
        .aspectRatio(1.55, contentMode: .fit)
        .accessibilityHidden(true)
    }

    private func drawLanes(_ canvas: inout GraphicsContext, _ track: Track, _ t: Double) {
        for lane in 0..<4 {
            let inset = Double(lane) * 0.075
            canvas.stroke(track.ellipse(scale: 1 - inset), with: .color(.white.opacity(0.22 - Double(lane) * 0.04)),
                          lineWidth: 1)
        }
        for tick in 0..<48 {
            let progress = Double(tick) / 48 + t * 0.004
            let outer = track.point(at: progress, scale: 1.03)
            let inner = track.point(at: progress, scale: tick.isMultiple(of: 4) ? 0.94 : 0.985)
            var path = Path()
            path.move(to: outer)
            path.addLine(to: inner)
            canvas.stroke(path, with: .color(.white.opacity(0.10 + 0.22 * track.depth(at: progress))), lineWidth: 1)
        }
    }

    private func drawMarker(_ canvas: inout GraphicsContext, _ track: Track, at progress: Double,
                            color: Color, pulse: Double) {
        let progress = min(max(progress, 0), 1.0001).truncatingRemainder(dividingBy: 1.0001)
        for step in stride(from: 24, through: 1, by: -1) {
            let behind = progress - Double(step) * 0.006
            guard behind >= 0 else { continue }
            let radius = track.markerRadius(at: behind) * (1 - Double(step) / 30)
            let point = track.point(at: behind, scale: 0.89)
            canvas.fill(Path(ellipseIn: CGRect(x: point.x - radius, y: point.y - radius,
                                               width: radius * 2, height: radius * 2)),
                        with: .color(color.opacity(0.5 * (1 - Double(step) / 24))))
        }

        let point = track.point(at: progress, scale: 0.89)
        let radius = track.markerRadius(at: progress) * (1.15 + 0.12 * pulse)
        var glow = canvas
        glow.addFilter(.blur(radius: radius * 1.6))
        glow.fill(Path(ellipseIn: CGRect(x: point.x - radius * 2, y: point.y - radius * 2,
                                         width: radius * 4, height: radius * 4)),
                  with: .color(color.opacity(0.8)))
        canvas.fill(Path(ellipseIn: CGRect(x: point.x - radius, y: point.y - radius,
                                           width: radius * 2, height: radius * 2)),
                    with: .color(color))
        canvas.fill(Path(ellipseIn: CGRect(x: point.x - radius * 0.45, y: point.y - radius * 0.45,
                                           width: radius * 0.9, height: radius * 0.9)),
                    with: .color(.white))
    }
}

private struct Track {
    let center: CGPoint
    let radiusX: Double
    let radiusY: Double

    init(size: CGSize) {
        center = CGPoint(x: size.width / 2, y: size.height / 2)
        radiusX = size.width * 0.46
        radiusY = size.height * 0.40
    }

    private func angle(at progress: Double) -> Double {
        .pi / 2 + progress * 2 * .pi
    }

    func point(at progress: Double, scale: Double) -> CGPoint {
        let angle = angle(at: progress)
        return CGPoint(x: center.x + cos(angle) * radiusX * scale, y: center.y + sin(angle) * radiusY * scale)
    }

    func depth(at progress: Double) -> Double {
        (sin(angle(at: progress)) + 1) / 2
    }

    func markerRadius(at progress: Double) -> Double {
        radiusX * (0.022 + 0.022 * depth(at: progress))
    }

    func ellipse(scale: Double) -> Path {
        Path(ellipseIn: CGRect(x: center.x - radiusX * scale, y: center.y - radiusY * scale,
                               width: radiusX * 2 * scale, height: radiusY * 2 * scale))
    }
}
