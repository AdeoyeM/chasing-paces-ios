import SwiftUI

struct SplitsView: View {
    @Environment(GoalStore.self) private var store
    /// Follows the goal's unit until the runner picks one.
    @State private var chosenUnit: DistanceUnit?

    var body: some View {
        Group {
            if let goal = store.goal {
                table(for: goal, unit: chosenUnit ?? goal.unit)
            } else {
                NeedsGoalCard()
            }
        }
        .page(title: "Split Times")
    }

    private func table(for goal: RaceGoal, unit: DistanceUnit) -> some View {
        let splits = SplitCalculator.splits(for: goal, unit: unit)
        return VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text("\(Format.distance(goal.distance)) \(goal.unit.short) in \(Format.duration(Double(goal.goalSeconds)))")
                    .font(.title3.weight(.semibold))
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
                    Divider().overlay(Theme.border)
                    GridRow {
                        Text("\(split.number)").foregroundStyle(Theme.muted)
                        Text("\(Format.distance(split.distance)) \(unit.short)")
                        Text(Format.duration(split.splitSeconds))
                        Text(Format.duration(split.cumulativeSeconds)).fontWeight(.semibold)
                    }
                    .monospacedDigit()
                    .padding(.vertical, 10)
                }
            }
            .frame(maxWidth: .infinity)
        }
        .card()
    }
}
