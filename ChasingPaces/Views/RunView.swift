import SwiftUI

struct RunView: View {
    @Environment(GoalStore.self) private var store
    @Environment(RunTracker.self) private var tracker
    @Environment(RunHistoryStore.self) private var history
    @Environment(\.cloud) private var cloud
    @State private var confirmingFinish = false

    var body: some View {
        @Bindable var tracker = tracker
        return VStack(spacing: 20) {
            if let goal = store.goal {
                RunStage(goal: goal, finish: { confirmingFinish = true })
            } else {
                NeedsGoalCard()
            }
            if tracker.state == .idle || tracker.state == .finished {
                RunHistoryCard()
            }
        }
        .page(tint: tracker.state == .running ? Theme.red : Theme.ice)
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
            Button("Finish Run", role: .destructive, action: finishRun)
            Button("Keep Running", role: .cancel) {}
        }
    }

    private func finishRun() {
        tracker.finish()
        let seconds = Int(tracker.elapsed().rounded())
        guard let startedAt = tracker.startedAt, seconds >= 1 else { return }
        history.add(RunRecord(startedAt: startedAt, distanceMeters: tracker.distanceMeters, durationSeconds: seconds,
                              goalDistanceMeters: store.goal?.distanceMeters, goalSeconds: store.goal?.goalSeconds))
        Task { await cloud?.syncRuns() }
    }
}

private struct RunStage: View {
    let goal: RaceGoal
    let finish: () -> Void
    @Environment(RunTracker.self) private var tracker

    var body: some View {
        switch tracker.state {
        case .idle:
            StartCard(goal: goal)
        case .running, .paused:
            TimelineView(.periodic(from: .now, by: 1)) { context in
                RunDashboard(goal: goal, elapsed: tracker.elapsed(at: context.date),
                             distanceMeters: tracker.distanceMeters,
                             recentPacePerKm: tracker.recentPacePerKm,
                             paused: tracker.state == .paused)
            }
            RunControls(finish: finish)
        case .finished:
            RunDashboard(goal: goal, elapsed: tracker.elapsed(), distanceMeters: tracker.distanceMeters,
                         recentPacePerKm: nil, paused: false)
            GlowButton(title: "New Run", symbol: "arrow.counterclockwise") { tracker.reset() }
        }
    }
}

private struct StartCard: View {
    let goal: RaceGoal
    @Environment(RunTracker.self) private var tracker

    var body: some View {
        VStack(spacing: 16) {
            Wordmark(text: "RACE YOUR GOAL")
            ZStack {
                TrackOrbit(runner: nil, pacer: nil)
                VStack(spacing: 0) {
                    Text(Format.duration(Double(goal.goalSeconds)))
                        .font(.system(size: 40, weight: .regular, design: .serif))
                        .monospacedDigit()
                    Text("\(Format.distance(goal.distance)) \(goal.unit.short) at \(Format.pace(goal.targetPace)) /\(goal.unit.short)")
                        .font(.caption)
                        .foregroundStyle(Theme.muted)
                }
            }
            Text("The white marker runs your goal pace. Stay with it and you finish on time. Tracking continues with the screen locked.")
                .font(.subheadline)
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
            GlowButton(title: "Start Run", symbol: "play.fill") { tracker.start() }
        }
        .card()
    }
}

private struct RunControls: View {
    let finish: () -> Void
    @Environment(RunTracker.self) private var tracker

    var body: some View {
        HStack(spacing: 12) {
            if tracker.state == .paused {
                GlowButton(title: "Resume", symbol: "play.fill") { tracker.resume() }
            } else {
                Button { tracker.pause() } label: {
                    Label("Pause", systemImage: "pause.fill")
                        .fontWeight(.semibold)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(.ultraThinMaterial, in: Capsule())
                        .overlay(Capsule().stroke(Theme.border))
                }
            }
            Button(action: finish) {
                Label("Finish", systemImage: "flag.checkered")
                    .fontWeight(.semibold)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(Theme.red.opacity(0.25), in: Capsule())
                    .overlay(Capsule().stroke(Theme.red.opacity(0.6)))
            }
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
        let color = progress?.status.color ?? Theme.ice
        VStack(spacing: 20) {
            VStack(spacing: 14) {
                StatusPill(progress: progress, color: color)
                ZStack {
                    TrackOrbit(runner: min(1, distanceMeters / goal.distanceMeters),
                               pacer: min(1, elapsed / Double(goal.goalSeconds)),
                               runnerColor: color)
                    VStack(spacing: 0) {
                        Text(Format.duration(elapsed))
                            .font(.system(size: 46, weight: .regular, design: .serif))
                            .monospacedDigit()
                            .contentTransition(.numericText())
                        Text(paused ? "Paused" : "Time").font(.caption).foregroundStyle(Theme.muted)
                    }
                }
                Text(progress?.advice(for: goal)
                     ?? "Keep running. Pacing guidance starts after the first \(Int(RaceProgress.minimumMeters)) m.")
                    .font(.body)
                    .multilineTextAlignment(.center)
            }
            .card()

            VStack(spacing: 16) {
                HStack(alignment: .top) {
                    RunStat(title: "Distance", value: "\(Format.distance(distanceMeters / unit.meters)) \(unit.short)")
                    RunStat(title: "Avg pace", value: progress.map { Format.pace($0.averagePace) } ?? "--:--")
                    RunStat(title: "Now", value: recentPacePerKm.map { Format.pace($0 * unit.meters / 1000) } ?? "--:--")
                }
                Divider().overlay(Theme.border)
                HStack(alignment: .top) {
                    RunStat(title: "Target pace", value: Format.pace(goal.targetPace))
                    RunStat(title: "Projected", value: progress.map { Format.duration($0.projectedFinish) } ?? "--:--")
                    RunStat(title: "Goal", value: Format.duration(Double(goal.goalSeconds)))
                }
            }
            .card()
        }
    }
}

private struct StatusPill: View {
    let progress: RaceProgress?
    let color: Color

    var body: some View {
        Label(progress?.headline ?? "Finding your pace", systemImage: progress?.status.symbol ?? "location.fill")
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(color)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(color.opacity(0.15), in: Capsule())
            .overlay(Capsule().stroke(color.opacity(0.5)))
    }
}

private struct RunStat: View {
    let title: String
    let value: String

    var body: some View {
        VStack(spacing: 4) {
            Text(value).font(.title3.weight(.semibold)).monospacedDigit()
            Text(title).font(.caption).foregroundStyle(Theme.muted)
        }
        .frame(maxWidth: .infinity)
    }
}

private struct RunHistoryCard: View {
    @Environment(RunHistoryStore.self) private var history
    @Environment(GoalStore.self) private var store
    @Environment(\.cloud) private var cloud

    var body: some View {
        let unit = store.goal?.unit ?? .km
        VStack(alignment: .leading, spacing: 14) {
            HeroTitle(plain: "Run", accent: "history", size: 26)
            if history.runs.isEmpty {
                Text("Runs you track appear here. Link Strava on the You tab to bring in runs recorded elsewhere.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.muted)
            }
            ForEach(history.runs.prefix(20)) { run in
                RunHistoryRow(run: run, unit: unit)
                    .contextMenu {
                        Button("Delete", systemImage: "trash", role: .destructive) {
                            Task { await cloud?.delete(run) }
                        }
                    }
            }
        }
        .card()
    }
}

private struct RunHistoryRow: View {
    let run: RunRecord
    let unit: DistanceUnit

    var body: some View {
        HStack(spacing: 12) {
            IconBadge(symbol: run.isFromStrava ? "arrow.triangle.2.circlepath" : "figure.run",
                      gradient: run.isFromStrava
                          ? LinearGradient(colors: [.orange, Theme.red], startPoint: .top, endPoint: .bottom)
                          : Theme.accent)
            VStack(alignment: .leading, spacing: 2) {
                Text(run.name ?? run.startedAt.formatted(date: .abbreviated, time: .shortened)).lineLimit(1)
                Text(run.isFromStrava ? "Strava · \(run.startedAt.formatted(date: .abbreviated, time: .omitted))"
                                      : (run.needsUpload ? "On this device" : "Saved to your account"))
                    .font(.caption)
                    .foregroundStyle(Theme.muted)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text("\(Format.distance(run.distanceMeters / unit.meters)) \(unit.short)").monospacedDigit()
                Text("\(Format.duration(Double(run.durationSeconds))) · \(run.pace(per: unit).map(Format.pace) ?? "--:--") /\(unit.short)")
                    .font(.caption)
                    .foregroundStyle(Theme.muted)
                    .monospacedDigit()
            }
        }
    }
}

private extension RaceProgress.Status {
    var color: Color {
        switch self {
        case .ahead: Theme.ice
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
