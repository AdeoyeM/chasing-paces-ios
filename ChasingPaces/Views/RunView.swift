import SwiftUI

struct RunView: View {
    @Environment(GoalStore.self) private var store
    @Environment(RunTracker.self) private var tracker
    @State private var confirmingFinish = false

    var body: some View {
        @Bindable var tracker = tracker
        return Group {
            if let goal = store.goal {
                content(for: goal)
            } else {
                NeedsGoalCard()
            }
        }
        .page(title: "Track Run")
        .alert("Location access needed", isPresented: $tracker.locationDenied) {
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Chasing Paces needs your location to measure distance during a run. Allow location access in Settings.")
        }
        .confirmationDialog("Finish this run?", isPresented: $confirmingFinish, titleVisibility: .visible) {
            Button("Finish Run", role: .destructive) { tracker.finish() }
            Button("Keep Running", role: .cancel) {}
        }
    }

    @ViewBuilder
    private func content(for goal: RaceGoal) -> some View {
        switch tracker.state {
        case .idle:
            startCard(for: goal)
        case .running, .paused:
            TimelineView(.periodic(from: .now, by: 1)) { context in
                VStack(spacing: 20) {
                    RunDashboard(goal: goal, elapsed: tracker.elapsed(at: context.date),
                                 distanceMeters: tracker.distanceMeters,
                                 recentPacePerKm: tracker.recentPacePerKm,
                                 paused: tracker.state == .paused)
                    controls
                }
            }
        case .finished:
            VStack(spacing: 20) {
                RunDashboard(goal: goal, elapsed: tracker.elapsed(),
                             distanceMeters: tracker.distanceMeters,
                             recentPacePerKm: nil, paused: false)
                bigButton("New Run", symbol: "arrow.counterclockwise") { tracker.reset() }
            }
        }
    }

    private func startCard(for goal: RaceGoal) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                IconBadge(symbol: "figure.run")
                Text("Race against your goal").font(.title3.weight(.semibold))
            }
            Text("Goal: \(Format.distance(goal.distance)) \(goal.unit.short) in \(Format.duration(Double(goal.goalSeconds))) at \(Format.pace(goal.targetPace)) /\(goal.unit.short)")
                .font(.subheadline)
            Text("Start when you set off. The app tracks your distance with GPS, keeps going with the screen locked, and tells you whether to speed up, hold, or ease off to hit your goal time.")
                .font(.subheadline)
                .foregroundStyle(Theme.muted)
            bigButton("Start Run", symbol: "play.fill") { tracker.start() }
        }
        .card()
    }

    private var controls: some View {
        HStack(spacing: 12) {
            if tracker.state == .paused {
                bigButton("Resume", symbol: "play.fill") { tracker.resume() }
            } else {
                Button { tracker.pause() } label: {
                    Label("Pause", systemImage: "pause.fill")
                        .fontWeight(.semibold)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Theme.card, in: RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.2)))
                }
            }
            Button { confirmingFinish = true } label: {
                Label("Finish", systemImage: "flag.checkered")
                    .fontWeight(.semibold)
                    .foregroundStyle(Theme.red)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(Theme.red.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.red.opacity(0.4)))
            }
        }
    }

    private func bigButton(_ title: String, symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: symbol)
                .fontWeight(.semibold)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(Theme.accent, in: RoundedRectangle(cornerRadius: 12))
        }
    }
}

private struct RunDashboard: View {
    let goal: RaceGoal
    let elapsed: TimeInterval
    let distanceMeters: Double
    let recentPacePerKm: Double?
    let paused: Bool

    private var progress: RaceProgress? {
        RaceProgress.evaluate(goal: goal, coveredMeters: distanceMeters, elapsed: elapsed)
    }

    var body: some View {
        let unit = goal.unit
        VStack(spacing: 20) {
            statusCard

            VStack(spacing: 16) {
                VStack(spacing: 2) {
                    Text(Format.duration(elapsed))
                        .font(.system(size: 56, weight: .bold))
                        .monospacedDigit()
                    Text(paused ? "Paused" : "Time").font(.caption).foregroundStyle(Theme.muted)
                }
                ProgressView(value: min(distanceMeters, goal.distanceMeters), total: goal.distanceMeters)
                    .tint(Theme.red)
                HStack(alignment: .top) {
                    stat("Distance", "\(Format.distance(distanceMeters / unit.meters)) \(unit.short)")
                    stat("Avg pace", progress.map { Format.pace($0.averagePace) } ?? "--:--")
                    stat("Now", recentPacePerKm.map { Format.pace($0 * unit.meters / 1000) } ?? "--:--")
                }
                Divider().overlay(Theme.border)
                HStack(alignment: .top) {
                    stat("Target pace", Format.pace(goal.targetPace))
                    stat("Projected", progress.map { Format.duration($0.projectedFinish) } ?? "--:--")
                    stat("Goal", Format.duration(Double(goal.goalSeconds)))
                }
            }
            .card()
        }
    }

    private var statusCard: some View {
        let color = progress?.status.color ?? Theme.muted
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: progress?.status.symbol ?? "location.fill")
                Text(progress?.headline ?? "Finding your pace")
            }
            .font(.title2.bold())
            .foregroundStyle(color)
            Text(progress?.advice(for: goal)
                 ?? "Keep running. Pacing guidance starts after the first \(Int(RaceProgress.minimumMeters)) m.")
                .font(.body)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(color.opacity(0.12), in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(color.opacity(0.4)))
    }

    private func stat(_ title: String, _ value: String) -> some View {
        VStack(spacing: 4) {
            Text(value).font(.title3.weight(.semibold)).monospacedDigit()
            Text(title).font(.caption).foregroundStyle(Theme.muted)
        }
        .frame(maxWidth: .infinity)
    }
}

private extension RaceProgress.Status {
    var color: Color {
        switch self {
        case .ahead: .cyan
        case .onTrack, .finished: .green
        case .behind: .orange
        case .outOfReach: Theme.red
        }
    }

    var symbol: String {
        switch self {
        case .ahead: "hare.fill"
        case .onTrack: "checkmark.circle.fill"
        case .behind: "exclamationmark.triangle.fill"
        case .outOfReach: "clock.badge.exclamationmark"
        case .finished: "flag.checkered"
        }
    }
}
