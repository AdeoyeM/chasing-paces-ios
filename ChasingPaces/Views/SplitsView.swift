import SwiftUI

struct SplitsView: View {
    @Environment(GoalStore.self) private var store
    /// Follows the goal's unit until the runner picks one.
    @State private var chosenUnit: DistanceUnit?

    var body: some View {
        Group {
            if let goal = store.goal {
                SplitsTable(goal: goal, unit: chosenUnit ?? goal.unit, chosenUnit: $chosenUnit)
            } else {
                NeedsGoalCard()
            }
        }
        .page(tint: Theme.ice)
    }
}

private struct SplitsTable: View {
    let goal: RaceGoal
    let unit: DistanceUnit
    @Binding var chosenUnit: DistanceUnit?

    var body: some View {
        let splits = SplitCalculator.splits(for: goal, unit: unit)
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Wordmark(text: "SPLIT TIMES")
                HeroTitle(plain: "\(Format.distance(goal.distance)) \(goal.unit.short) in",
                          accent: Format.duration(Double(goal.goalSeconds)), size: 30)
                Text("Even pace of \(Format.pace(goal.paceSeconds(per: unit))) /\(unit.short). Check your watch against the elapsed time at each marker.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.muted)
            }

            Picker("Split unit", selection: Binding(get: { unit }, set: { chosenUnit = $0 })) {
                Text("Per km").tag(DistanceUnit.km)
                Text("Per mile").tag(DistanceUnit.mile)
            }
            .pickerStyle(.segmented)

            Grid(alignment: .trailing, horizontalSpacing: 12, verticalSpacing: 0) {
                GridRow {
                    Text("Split").gridColumnAlignment(.leading)
                    Text("Distance")
                    Text("Split time")
                    Text("Elapsed")
                }
                .font(.caption)
                .foregroundStyle(Theme.muted)
                .padding(.bottom, 8)

                ForEach(splits) { split in
                    SplitRow(split: split, unit: unit, share: split.cumulativeSeconds / Double(goal.goalSeconds))
                }
            }
            .frame(maxWidth: .infinity)
        }
        .card()
    }
}

private struct SplitRow: View {
    let split: Split
    let unit: DistanceUnit
    /// How far through the race this split ends, 0...1.
    let share: Double

    var body: some View {
        GridRow {
            Text("\(split.number)").foregroundStyle(Theme.muted)
            Text("\(Format.distance(split.distance)) \(unit.short)")
            Text(Format.duration(split.splitSeconds))
            Text(Format.duration(split.cumulativeSeconds)).fontWeight(.semibold)
        }
        .monospacedDigit()
        .padding(.vertical, 10)

        Capsule()
            .fill(Theme.border)
            .frame(height: 2)
            .overlay(alignment: .leading) {
                Capsule().fill(Theme.accent).scaleEffect(x: share, anchor: .leading)
            }
            .gridCellColumns(4)
    }
}
