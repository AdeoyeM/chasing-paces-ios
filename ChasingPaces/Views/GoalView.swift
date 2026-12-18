import SwiftUI

struct GoalView: View {
    @Environment(GoalStore.self) private var store

    var body: some View {
        VStack(spacing: 20) {
            GoalHero(goal: store.goal)
            CalculatorCard()
            if let goal = store.goal {
                ZonesCard(goal: goal)
            }
        }
        .page()
    }
}

private struct GoalHero: View {
    let goal: RaceGoal?

    private var intensity: Double {
        goal.map { MotionTuning.trailIntensity(pacePerKm: $0.paceSeconds(per: .km)) } ?? 0.35
    }

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            SpeedLines(speed: intensity, color: Theme.ice)
            GhostRunner(intensity: intensity, size: 170)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
                .padding(.trailing, 28)
                .padding(.bottom, 30)
            VStack(alignment: .leading, spacing: 4) {
                if let goal {
                    Wordmark(text: "TARGET PACE")
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(Format.pace(goal.targetPace))
                            .font(.system(size: 60, weight: .regular, design: .serif))
                            .monospacedDigit()
                            .contentTransition(.numericText())
                        Text("/\(goal.unit.short)")
                            .font(.system(size: 22, design: .serif)).italic()
                            .foregroundStyle(Theme.muted)
                    }
                    Text("\(Format.distance(goal.distance)) \(goal.unit.short) in \(Format.duration(Double(goal.goalSeconds)))")
                        .font(.subheadline)
                        .foregroundStyle(Theme.muted)
                } else {
                    HeroTitle(plain: "Chasing", accent: "Paces")
                    Text("Train smarter, run faster")
                        .font(.subheadline)
                        .foregroundStyle(Theme.muted)
                }
            }
            .padding(20)
        }
        .frame(height: 260)
        .frame(maxWidth: .infinity)
        .background(.ultraThinMaterial.opacity(0.5), in: RoundedRectangle(cornerRadius: 32, style: .continuous))
        .clipShape(RoundedRectangle(cornerRadius: 32, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 32, style: .continuous).stroke(Theme.border))
        .animation(.smooth, value: goal)
    }
}

private struct PendingGoal {
    let goal: RaceGoal
    let message: String
}

struct CalculatorCard: View {
    @Environment(GoalStore.self) private var store

    @State private var distance = ""
    @State private var unit: DistanceUnit = .km
    @State private var hours = ""
    @State private var minutes = ""
    @State private var seconds = ""
    @State private var errorMessage: String?
    @State private var pending: PendingGoal?
    @FocusState private var keyboardShown: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(spacing: 12) {
                IconBadge(symbol: "target")
                HeroTitle(plain: "Your", accent: "goal", size: 26)
            }
            DistanceSection(distance: $distance, unit: $unit, keyboardShown: $keyboardShown)
            TimeSection(hours: $hours, minutes: $minutes, seconds: $seconds, keyboardShown: $keyboardShown)
            CalculatorActions(calculate: calculate, reset: reset)
        }
        .card()
        .onAppear(perform: loadSavedGoal)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { keyboardShown = false }
            }
        }
        .alert("Check your goal", isPresented: Binding(get: { errorMessage != nil },
                                                       set: { if !$0 { errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
        .alert("Unusual pace", isPresented: Binding(get: { pending != nil },
                                                    set: { if !$0 { pending = nil } }),
               presenting: pending) { pending in
            Button("Continue") { store.goal = pending.goal }
            Button("Cancel", role: .cancel) {}
        } message: { pending in
            Text(pending.message)
        }
    }

    private func calculate() {
        keyboardShown = false
        switch GoalCalculator.evaluate(distance: distance, unit: unit,
                                       hours: hours, minutes: minutes, seconds: seconds) {
        case .valid(let goal):
            store.goal = goal
        case .needsConfirmation(let goal, let message):
            pending = PendingGoal(goal: goal, message: message)
        case .invalid(let message):
            errorMessage = message
        }
    }

    private func reset() {
        distance = ""
        hours = ""
        minutes = ""
        seconds = ""
        store.goal = nil
    }

    private func loadSavedGoal() {
        guard distance.isEmpty, let goal = store.goal else { return }
        distance = Format.distance(goal.distance)
        unit = goal.unit
        hours = String(goal.goalSeconds / 3600)
        minutes = String(goal.goalSeconds % 3600 / 60)
        seconds = String(goal.goalSeconds % 60)
    }
}

// The calculator is split into small views: as one body its view type is large
// enough to stall SwiftUI for several seconds on first render.

private struct DistanceSection: View {
    @Binding var distance: String
    @Binding var unit: DistanceUnit
    var keyboardShown: FocusState<Bool>.Binding

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Target Distance").font(.subheadline).foregroundStyle(Theme.muted)
            HStack(spacing: 8) {
                TextField("0.00", text: $distance)
                    .keyboardType(.decimalPad)
                    .focused(keyboardShown)
                    .modifier(InputField())
                Picker("Unit", selection: unitBinding) {
                    ForEach(DistanceUnit.allCases) { Text($0.label).tag($0) }
                }
                .pickerStyle(.segmented)
                .frame(width: 130)
            }
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                ForEach(RacePreset.common) { preset in
                    PresetButton(preset: preset, unit: unit, distance: $distance)
                }
            }
        }
    }

    private var unitBinding: Binding<DistanceUnit> {
        Binding(get: { unit }, set: { newUnit in
            distance = GoalCalculator.convert(distance, from: unit, to: newUnit)
            unit = newUnit
        })
    }
}

private struct PresetButton: View {
    let preset: RacePreset
    let unit: DistanceUnit
    @Binding var distance: String

    var body: some View {
        let value = preset.value(in: unit)
        let selected = GoalCalculator.parseDistance(distance) == value
        Button {
            distance = Format.distance(value)
        } label: {
            Text(preset.label)
                .font(.subheadline)
                .foregroundStyle(selected ? .white : Theme.muted)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(selected ? AnyShapeStyle(Theme.accent) : AnyShapeStyle(Theme.field),
                            in: Capsule())
                .overlay(Capsule().stroke(selected ? .clear : Theme.border))
        }
    }
}

private struct TimeSection: View {
    @Binding var hours: String
    @Binding var minutes: String
    @Binding var seconds: String
    var keyboardShown: FocusState<Bool>.Binding

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Goal Time").font(.subheadline).foregroundStyle(Theme.muted)
            HStack(spacing: 12) {
                TimeField(placeholder: "HH", caption: "Hours", text: $hours, keyboardShown: keyboardShown)
                TimeField(placeholder: "MM", caption: "Minutes", text: $minutes, keyboardShown: keyboardShown)
                TimeField(placeholder: "SS", caption: "Seconds", text: $seconds, keyboardShown: keyboardShown)
            }
        }
    }
}

private struct TimeField: View {
    let placeholder: String
    let caption: String
    @Binding var text: String
    var keyboardShown: FocusState<Bool>.Binding

    var body: some View {
        VStack(spacing: 4) {
            TextField(placeholder, text: $text)
                .keyboardType(.numberPad)
                .multilineTextAlignment(.center)
                .focused(keyboardShown)
                .modifier(InputField())
                .accessibilityLabel(caption)
            Text(caption).font(.caption).foregroundStyle(.secondary)
        }
    }
}

private struct CalculatorActions: View {
    let calculate: () -> Void
    let reset: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            GlowButton(title: "Calculate", action: calculate)
            Button(action: reset) {
                Image(systemName: "arrow.counterclockwise")
                    .foregroundStyle(Theme.muted)
                    .padding(16)
                    .background(Theme.field, in: Circle())
                    .overlay(Circle().stroke(Theme.border))
            }
            .accessibilityLabel("Reset form")
        }
    }
}

struct ZonesCard: View {
    let goal: RaceGoal

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 8) {
                HeroTitle(plain: "Training", accent: "zones", size: 26)
                (Text("Target Pace: ").foregroundStyle(Theme.muted)
                 + Text(Format.pace(goal.targetPace)).fontWeight(.semibold)
                 + Text(" /\(goal.unit.short)").foregroundStyle(Theme.muted))
                    .font(.subheadline)
                Text("Train at different intensities to build endurance, speed, and race readiness. Each zone serves a specific purpose in your training.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.muted)
            }

            ForEach(TrainingZone.zones(for: goal)) { zone in
                ZoneRow(zone: zone, unit: goal.unit)
            }
        }
        .card()
    }
}

private struct ZoneRow: View {
    let zone: TrainingZone
    let unit: DistanceUnit

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            IconBadge(symbol: zone.kind.symbol, gradient: zone.kind.gradient)
            VStack(alignment: .leading, spacing: 4) {
                Text(zone.name).font(.headline)
                Text("\(zone.effort)% Effort").font(.subheadline).foregroundStyle(Theme.muted)
                Text(zone.description).font(.caption).foregroundStyle(Theme.muted)
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(Format.pace(zone.minPace)).font(.title2.bold())
                    Text("-").foregroundStyle(.secondary)
                    Text(Format.pace(zone.maxPace)).font(.title2.bold())
                    Text("/\(unit.short)").font(.subheadline).foregroundStyle(Theme.muted)
                }
                .monospacedDigit()
                .padding(.top, 6)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(zone.kind.color.opacity(0.12), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(zone.kind.color.opacity(0.35)))
    }
}

extension TrainingZone.Kind {
    var symbol: String {
        switch self {
        case .easy: "gauge.with.dots.needle.33percent"
        case .tempo: "chart.line.uptrend.xyaxis"
        case .interval: "bolt.fill"
        }
    }

    var color: Color {
        switch self {
        case .easy: Theme.ice
        case .tempo: .orange
        case .interval: Theme.red
        }
    }

    var gradient: LinearGradient {
        switch self {
        case .easy: LinearGradient(colors: [Theme.ice, Theme.fog], startPoint: .topLeading, endPoint: .bottomTrailing)
        case .tempo: LinearGradient(colors: [.orange, .yellow], startPoint: .topLeading, endPoint: .bottomTrailing)
        case .interval: Theme.accent
        }
    }
}
