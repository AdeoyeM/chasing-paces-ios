# Chasing Paces for iOS

Native SwiftUI version of [Chasing Paces](https://github.com/AdeoyeM/chasing-paces): set a race goal, get training paces, and track a live run against that goal.

## Features

| Tab | What it does |
|---|---|
| **Goal** | Enter a distance (km or miles) and goal time. Shows target pace and Easy, Tempo and Interval training zones. The goal is saved on the device. |
| **Splits** | Even-pace split table for the race, per km or per mile, with the elapsed time to expect at each marker. |
| **BPM** | Music tempo that matches step cadence at race pace and at each training zone. |
| **Run** | Records a run with GPS, including with the screen locked, and reports whether you are ahead, on track or behind, your projected finish, and the pace needed for the remaining distance. |

## Requirements

- Xcode 27.3 (the version it was built and tested with; older versions are untested)
- iOS 17 or later
- [XcodeGen](https://github.com/yonaskolb/XcodeGen): `brew install xcodegen`

## Getting started

```sh
xcodegen generate          # creates ChasingPaces.xcodeproj from project.yml
open ChasingPaces.xcodeproj
```

Pick an iPhone simulator and press Run (⌘R).

The Xcode project is generated from `project.yml`. After adding, moving or deleting source files, run `xcodegen generate` again. Change build settings, the bundle identifier and Info.plist keys in `project.yml`, not in Xcode.

### Running on your own iPhone

1. In Xcode, select the **ChasingPaces** target, then **Signing & Capabilities**.
2. Tick **Automatically manage signing** and choose your team (a free Apple ID works for personal devices).
3. If the bundle identifier `com.mistyadeoye.chasingpaces` is taken, change `PRODUCT_BUNDLE_IDENTIFIER` in `project.yml` and regenerate.
4. Connect the phone, select it as the run destination, and press Run.

Live run tracking needs a real device outdoors. In the simulator, use **Features > Location > City Run** to feed it a moving location.

## Tests

```sh
xcodebuild test -project ChasingPaces.xcodeproj -scheme ChasingPaces \
  -destination 'platform=iOS Simulator,name=iPhone 17'
```

Or press ⌘U in Xcode. The unit tests cover goal validation, pace maths, training zones, splits, tempo suggestions, on-track evaluation, GPS distance filtering and goal persistence. The SwiftUI screens and the Core Location wiring in `RunTracker` are not covered by automated tests.

## Project layout

```
project.yml                 XcodeGen project definition
ChasingPaces/
  ChasingPacesApp.swift     App entry point; creates GoalStore and RunTracker
  Models/
    RaceGoal.swift          Goal, distance unit, race presets
    GoalStore.swift         Observable goal, persisted to UserDefaults
  Logic/                    Pure calculations, no UI or system frameworks
    GoalCalculator.swift    Input validation and unit conversion
    TrainingZones.swift     Easy / Tempo / Interval pace ranges
    Splits.swift            Split table
    Tempo.swift             BPM suggestion
    RaceProgress.swift      On-track verdict and advice during a run
    Format.swift            Pace, duration and distance formatting
  Services/
    RunRecorder.swift       GPS fixes to distance, with noise filtering
    RunTracker.swift        Core Location session: start, pause, resume, finish
  Views/                    One file per tab, plus shared styling in Theme.swift
ChasingPacesTests/          XCTest unit tests
```

## How the numbers are calculated

**Target pace** is goal time divided by distance. One mile is taken as 1,609.34 m.

**Goal validation** rejects paces faster than 2:00 /km and asks for confirmation below 3:00 /km or above 15:00 /km.

**Training zones** scale from target pace:

| Zone | Pace range |
|---|---|
| Easy | 15% to 25% slower |
| Tempo | 5% faster to 5% slower |
| Interval | 15% to 5% faster |

**Splits** assume an even pace. A final partial split covers any distance left after the last whole km or mile.

**BPM** estimates step cadence from speed with a straight line from 155 steps/min at 2.0 m/s (8:20 /km) to 185 at 5.5 m/s (3:02 /km), limited to 150–190. The suggested range is that value ±3 BPM. This is a rule of thumb: real cadence varies with height and stride.

**On-track verdict** compares average pace so far with target pace:

- within 2%: on track
- more than 2% slower: behind, with the pace needed for the remaining distance
- more than 2% faster: ahead, with the pace you can ease off to

No verdict is given for the first 100 m, where GPS distance is too noisy.

**GPS filtering** ignores fixes with accuracy worse than 30 m and jumps faster than 12 m/s. Time and distance while paused are not counted.

## Permissions

The app asks for location access **While Using the App**. The `location` background mode keeps a run recording when the phone is locked; iOS shows its location indicator while this is happening. Location data stays on the device.
