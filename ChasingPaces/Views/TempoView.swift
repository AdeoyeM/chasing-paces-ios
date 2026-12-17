import SwiftUI

struct TempoView: View {
    @Environment(GoalStore.self) private var store

    var body: some View {
        Group {
            if let goal = store.goal {
                content(for: goal)
            } else {
                NeedsGoalCard()
            }
        }
        .page(title: "BPM Suggestions")
    }

    private func content(for goal: RaceGoal) -> some View {
        let race = TempoCalculator.suggestion(paceSecondsPerKm: goal.paceSeconds(per: .km))
        let perKm = 1000 / goal.unit.meters
        return VStack(spacing: 20) {
            VStack(spacing: 8) {
                IconBadge(symbol: "music.note")
                Text("Race pace tempo").font(.subheadline).foregroundStyle(Theme.muted)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("\(race.bpm)").font(.system(size: 64, weight: .bold)).monospacedDigit()
                    Text("BPM").font(.title3).foregroundStyle(Theme.muted)
                }
                Text("Look for songs between \(race.range.lowerBound) and \(race.range.upperBound) BPM to match \(Format.pace(goal.targetPace)) /\(goal.unit.short).")
                    .font(.subheadline)
                    .foregroundStyle(Theme.muted)
                    .multilineTextAlignment(.center)
                Text("Songs around \(race.halfTime) BPM also work: one beat every other step.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .card()

            VStack(alignment: .leading, spacing: 12) {
                Text("Training run tempos").font(.title3.weight(.semibold))
                ForEach(TrainingZone.zones(for: goal)) { zone in
                    let tempo = TempoCalculator.suggestion(
                        paceSecondsPerKm: (zone.minPace + zone.maxPace) / 2 * perKm)
                    HStack {
                        IconBadge(symbol: zone.kind.symbol, gradient: zone.kind.gradient)
                        VStack(alignment: .leading) {
                            Text(zone.name)
                            Text("\(Format.pace(zone.minPace)) - \(Format.pace(zone.maxPace)) /\(goal.unit.short)")
                                .font(.caption)
                                .foregroundStyle(Theme.muted)
                        }
                        Spacer()
                        Text("\(tempo.range.lowerBound)-\(tempo.range.upperBound)")
                            .font(.title3.bold())
                            .monospacedDigit()
                        Text("BPM").font(.caption).foregroundStyle(Theme.muted)
                    }
                }
            }
            .card()

            Text("Tempos are estimated from typical step cadence at each pace. Your own cadence depends on height and stride, so adjust a few BPM either way until the beat lands on your footstrike.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}
