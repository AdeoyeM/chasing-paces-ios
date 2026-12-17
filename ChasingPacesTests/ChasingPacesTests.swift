import CoreLocation
import XCTest
@testable import ChasingPaces

final class GoalCalculatorTests: XCTestCase {
    private func evaluate(_ distance: String, _ unit: DistanceUnit = .km,
                          h: String = "", m: String = "", s: String = "") -> GoalValidation {
        GoalCalculator.evaluate(distance: distance, unit: unit, hours: h, minutes: m, seconds: s)
    }

    func testCalculatesPaceInBothUnits() {
        guard case .valid(let goal) = evaluate("10", m: "50") else { return XCTFail("expected valid goal") }
        XCTAssertEqual(goal.paceSeconds(per: .km), 300, accuracy: 0.001)
        XCTAssertEqual(goal.paceSeconds(per: .mile), 482.802, accuracy: 0.001)
        XCTAssertEqual(goal.targetPace, 300, accuracy: 0.001)
    }

    func testMileGoalUsesMilePaceAsTarget() {
        guard case .valid(let goal) = evaluate("6.21", .mile, m: "50") else { return XCTFail("expected valid goal") }
        XCTAssertEqual(goal.targetPace, 3000 / 6.21, accuracy: 0.001)
    }

    func testAcceptsCommaDecimalSeparator() {
        guard case .valid(let goal) = evaluate("21,1", h: "2") else { return XCTFail("expected valid goal") }
        XCTAssertEqual(goal.distance, 21.1)
    }

    func testRejectsMissingDistanceAndTime() {
        XCTAssertEqual(evaluate("", m: "50"), .invalid("Please enter a valid distance greater than 0"))
        XCTAssertEqual(evaluate("-5", m: "50"), .invalid("Please enter a valid distance greater than 0"))
        XCTAssertEqual(evaluate("10"), .invalid("Please enter a valid goal time greater than 0"))
    }

    func testRejectsUnrealisticPace() {
        // 10 km in 15:00 is 1:30 /km.
        XCTAssertEqual(evaluate("10", m: "15"), .invalid("Pace seems unrealistic. Please check your distance and time"))
    }

    func testVeryFastAndVerySlowPacesNeedConfirmation() {
        guard case .needsConfirmation(_, let fast) = evaluate("10", m: "25") else { return XCTFail("expected confirmation") }
        XCTAssertTrue(fast.contains("very fast"))
        guard case .needsConfirmation(_, let slow) = evaluate("5", h: "2") else { return XCTFail("expected confirmation") }
        XCTAssertTrue(slow.contains("very slow"))
    }

    func testUnitConversion() {
        XCTAssertEqual(GoalCalculator.convert("8", from: .km, to: .mile), "4.97")
        XCTAssertEqual(GoalCalculator.convert("3", from: .mile, to: .km), "4.83")
        XCTAssertEqual(GoalCalculator.convert("", from: .km, to: .mile), "")
    }

    func testUnitConversionKeepsPresets() {
        XCTAssertEqual(GoalCalculator.convert("42.2", from: .km, to: .mile), "26.2")
        XCTAssertEqual(GoalCalculator.convert("13.1", from: .mile, to: .km), "21.1")
    }
}

final class GoalStoreTests: XCTestCase {
    func testGoalPersistsAndClears() throws {
        let suite = "GoalStoreTests"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)
        defer { defaults.removePersistentDomain(forName: suite) }

        let goal = RaceGoal(distance: 21.1, unit: .km, goalSeconds: 7200)
        GoalStore(defaults: defaults).goal = goal
        XCTAssertEqual(GoalStore(defaults: defaults).goal, goal)

        GoalStore(defaults: defaults).goal = nil
        XCTAssertNil(GoalStore(defaults: defaults).goal)
    }
}

final class TrainingZoneTests: XCTestCase {
    func testZonesScaleFromTargetPace() {
        let zones = TrainingZone.zones(for: RaceGoal(distance: 10, unit: .km, goalSeconds: 3000))
        XCTAssertEqual(zones.map(\.name), ["Easy Run", "Tempo Run", "Interval Training"])
        XCTAssertEqual(zones.map { Format.pace($0.minPace) }, ["5:45", "4:45", "4:15"])
        XCTAssertEqual(zones.map { Format.pace($0.maxPace) }, ["6:15", "5:15", "4:45"])
    }
}

final class SplitTests: XCTestCase {
    func testWholeDistanceHasOneSplitPerUnit() {
        let splits = SplitCalculator.splits(for: RaceGoal(distance: 10, unit: .km, goalSeconds: 3000), unit: .km)
        XCTAssertEqual(splits.count, 10)
        XCTAssertEqual(splits[0].cumulativeSeconds, 300, accuracy: 0.001)
        XCTAssertEqual(splits[9].distance, 10, accuracy: 0.001)
        XCTAssertEqual(splits[9].cumulativeSeconds, 3000, accuracy: 0.001)
    }

    func testMarathonEndsWithPartialSplit() throws {
        let goal = RaceGoal(distance: 42.2, unit: .km, goalSeconds: 12600)
        let splits = SplitCalculator.splits(for: goal, unit: .km)
        XCTAssertEqual(splits.count, 43)
        let last = try XCTUnwrap(splits.last)
        XCTAssertEqual(last.distance, 42.2, accuracy: 0.001)
        XCTAssertEqual(last.splitSeconds, goal.targetPace * 0.2, accuracy: 0.01)
        XCTAssertEqual(last.cumulativeSeconds, 12600, accuracy: 0.001)
    }

    func testKmGoalShownAsMileSplits() throws {
        let splits = SplitCalculator.splits(for: RaceGoal(distance: 10, unit: .km, goalSeconds: 3000), unit: .mile)
        XCTAssertEqual(splits.count, 7)
        XCTAssertEqual(splits[0].splitSeconds, 482.802, accuracy: 0.001)
        XCTAssertEqual(try XCTUnwrap(splits.last).cumulativeSeconds, 3000, accuracy: 0.001)
    }

    func testConversionSliverFoldsIntoLastSplit() throws {
        // 3.11 mi is 5.005 km: five splits, not a sixth of five metres.
        let splits = SplitCalculator.splits(for: RaceGoal(distance: 3.11, unit: .mile, goalSeconds: 1500), unit: .km)
        XCTAssertEqual(splits.count, 5)
        XCTAssertEqual(try XCTUnwrap(splits.last).cumulativeSeconds, 1500, accuracy: 0.001)
    }

    func testDistanceShorterThanOneUnit() {
        let splits = SplitCalculator.splits(for: RaceGoal(distance: 0.8, unit: .km, goalSeconds: 240), unit: .km)
        XCTAssertEqual(splits.count, 1)
        XCTAssertEqual(splits[0].cumulativeSeconds, 240, accuracy: 0.001)
    }
}

final class TempoTests: XCTestCase {
    func testFasterPaceMeansHigherTempo() {
        let jog = TempoCalculator.suggestion(paceSecondsPerKm: 420).bpm
        let steady = TempoCalculator.suggestion(paceSecondsPerKm: 300).bpm
        let fast = TempoCalculator.suggestion(paceSecondsPerKm: 210).bpm
        XCTAssertEqual(steady, 166)
        XCTAssertLessThan(jog, steady)
        XCTAssertLessThan(steady, fast)
    }

    func testTempoStaysInRunnableRange() {
        XCTAssertEqual(TempoCalculator.suggestion(paceSecondsPerKm: 900).bpm, 150)
        XCTAssertEqual(TempoCalculator.suggestion(paceSecondsPerKm: 130).bpm, 190)
    }

    func testRangeAndHalfTime() {
        let tempo = TempoSuggestion(bpm: 166)
        XCTAssertEqual(tempo.range, 163...169)
        XCTAssertEqual(tempo.halfTime, 83)
    }
}

final class RaceProgressTests: XCTestCase {
    private let goal = RaceGoal(distance: 10, unit: .km, goalSeconds: 3000)

    func testNoVerdictBeforeMinimumDistance() {
        XCTAssertNil(RaceProgress.evaluate(goal: goal, coveredMeters: 50, elapsed: 20))
    }

    func testOnTrack() throws {
        let progress = try XCTUnwrap(RaceProgress.evaluate(goal: goal, coveredMeters: 5000, elapsed: 1500))
        XCTAssertEqual(progress.status, .onTrack)
        XCTAssertEqual(progress.projectedFinish, 3000, accuracy: 0.001)
        XCTAssertEqual(try XCTUnwrap(progress.requiredPace), 300, accuracy: 0.001)
    }

    func testBehindNeedsFasterPace() throws {
        let progress = try XCTUnwrap(RaceProgress.evaluate(goal: goal, coveredMeters: 5000, elapsed: 1600))
        XCTAssertEqual(progress.status, .behind)
        XCTAssertEqual(progress.averagePace, 320, accuracy: 0.001)
        XCTAssertEqual(progress.projectedFinish, 3200, accuracy: 0.001)
        XCTAssertEqual(progress.secondsAhead, -100, accuracy: 0.001)
        XCTAssertEqual(try XCTUnwrap(progress.requiredPace), 280, accuracy: 0.001)
        XCTAssertEqual(progress.advice(for: goal),
                       "You're 1:40 behind schedule. Speed up to 4:40 /km for the last 5 km to hit your goal.")
    }

    func testAheadCanEaseOff() throws {
        let progress = try XCTUnwrap(RaceProgress.evaluate(goal: goal, coveredMeters: 5000, elapsed: 1400))
        XCTAssertEqual(progress.status, .ahead)
        XCTAssertEqual(progress.secondsAhead, 100, accuracy: 0.001)
        XCTAssertEqual(try XCTUnwrap(progress.requiredPace), 320, accuracy: 0.001)
    }

    func testGoalTimePassedBeforeFinish() throws {
        let progress = try XCTUnwrap(RaceProgress.evaluate(goal: goal, coveredMeters: 9000, elapsed: 3100))
        XCTAssertEqual(progress.status, .outOfReach)
        XCTAssertNil(progress.requiredPace)
    }

    func testFinishedReportsMarginAgainstGoal() throws {
        let progress = try XCTUnwrap(RaceProgress.evaluate(goal: goal, coveredMeters: 10_020, elapsed: 2950))
        XCTAssertEqual(progress.status, .finished)
        XCTAssertEqual(progress.secondsAhead, 50, accuracy: 0.001)
        XCTAssertEqual(progress.advice(for: goal), "You covered the distance 0:50 under your goal time.")
    }

    func testMileGoalReportsPerMile() throws {
        let mileGoal = RaceGoal(distance: 10, unit: .mile, goalSeconds: 4800)
        let progress = try XCTUnwrap(RaceProgress.evaluate(goal: mileGoal, coveredMeters: 5 * 1609.34, elapsed: 2400))
        XCTAssertEqual(progress.status, .onTrack)
        XCTAssertEqual(progress.averagePace, 480, accuracy: 0.001)
    }
}

final class RunRecorderTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 1_800_000_000)

    /// A fix `north` thousandths of a degree of latitude from the origin (about 111 m each).
    private func fix(north: Double, after seconds: TimeInterval, accuracy: Double = 5) -> CLLocation {
        CLLocation(coordinate: CLLocationCoordinate2D(latitude: 51.5 + north / 1000, longitude: -0.1),
                   altitude: 0, horizontalAccuracy: accuracy, verticalAccuracy: 5,
                   timestamp: start.addingTimeInterval(seconds))
    }

    func testAccumulatesDistanceBetweenFixes() {
        var recorder = RunRecorder()
        recorder.add(fix(north: 0, after: 0))
        recorder.add(fix(north: 1, after: 30))
        recorder.add(fix(north: 2, after: 60))
        XCTAssertEqual(recorder.distanceMeters, 222.5, accuracy: 1)
    }

    func testIgnoresInaccurateFixes() {
        var recorder = RunRecorder()
        recorder.add(fix(north: 0, after: 0))
        recorder.add(fix(north: 5, after: 30, accuracy: 80))
        recorder.add(fix(north: 5, after: 31, accuracy: -1))
        recorder.add(fix(north: 1, after: 32))
        XCTAssertEqual(recorder.distanceMeters, 111.2, accuracy: 1)
    }

    func testIgnoresImpossibleJumps() {
        var recorder = RunRecorder()
        recorder.add(fix(north: 0, after: 0))
        recorder.add(fix(north: 10, after: 5))
        XCTAssertEqual(recorder.distanceMeters, 0)
    }

    func testPauseGapIsNotCounted() {
        var recorder = RunRecorder()
        recorder.add(fix(north: 0, after: 0))
        recorder.add(fix(north: 1, after: 30))
        recorder.breakSegment()
        recorder.add(fix(north: 9, after: 600))
        recorder.add(fix(north: 10, after: 630))
        XCTAssertEqual(recorder.distanceMeters, 222.5, accuracy: 1)
    }

    func testRecentPace() throws {
        var recorder = RunRecorder()
        XCTAssertNil(recorder.recentPace(per: .km))
        recorder.add(fix(north: 0, after: 0))
        recorder.add(fix(north: 0.5, after: 15))
        recorder.add(fix(north: 1, after: 30))
        // About 111 m in 30 s is roughly 4:30 /km.
        XCTAssertEqual(try XCTUnwrap(recorder.recentPace(per: .km)), 269.7, accuracy: 2)
    }
}
