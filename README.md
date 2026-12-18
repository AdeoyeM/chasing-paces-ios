# Chasing Paces for iOS

Native SwiftUI version of [Chasing Paces](https://github.com/AdeoyeM/chasing-paces): set a race goal, get training paces and playlists at your tempo, and track a live run against that goal.

## Features

| Tab | What it does |
|---|---|
| **Goal** | Enter a distance (km or miles) and goal time. Shows target pace and Easy, Tempo and Interval training zones. The goal is saved on the device. |
| **Splits** | Even-pace split table for the race, per km or per mile, with the elapsed time to expect at each marker. |
| **BPM** | Music tempo that matches step cadence at race pace and at each training zone, with playlists at that tempo from Spotify or Apple Music. |
| **Run** | Records a run with GPS, including with the screen locked, and reports whether you are ahead, on track or behind, your projected finish, and the pace needed for the remaining distance. Lists past runs. |
| **You** | Optional account: saves your goal and run history to the server, sets your music service, and links Strava to import recorded runs. |

The calculator, splits, tempo and run tracking all work without an account. Playlists and Strava need one.

## Requirements

- Xcode 27.3 (the version it was built and tested with; older versions are untested)
- iOS 18 or later
- [XcodeGen](https://github.com/yonaskolb/XcodeGen): `brew install xcodegen`

## Getting started

```sh
xcodegen generate          # creates ChasingPaces.xcodeproj from project.yml
open ChasingPaces.xcodeproj
```

Pick an iPhone simulator and press Run (⌘R).

The Xcode project is generated from `project.yml`. After adding, moving or deleting source files, run `xcodegen generate` again. Change build settings, the bundle identifier and Info.plist keys in `project.yml`, not in Xcode.

### The server

Accounts, playlists and Strava use the server in the [web repo](https://github.com/AdeoyeM/chasing-paces) ([API reference](https://github.com/AdeoyeM/chasing-paces/blob/main/docs/API.md)). The address is set per build configuration by `API_BASE_URL` in `project.yml`:

| Build | Server |
|---|---|
| Debug | `http://localhost:3000`: run `npm run dev` in the web repo. Works in the simulator; a phone cannot reach your Mac's `localhost`. |
| Release | `https://chasing-paces.vercel.app` |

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

Or press ⌘U in Xcode. The unit tests cover goal validation, pace maths, training zones, splits, tempo suggestions, on-track evaluation, GPS distance filtering, goal persistence, the API client, sign-in, and syncing of the goal and run history. Network tests use canned responses, so they need no server.

One end-to-end test runs against a real server and is skipped unless you name one:

```sh
TEST_RUNNER_LIVE_API_URL=http://localhost:3000 xcodebuild test -project ChasingPaces.xcodeproj \
  -scheme ChasingPaces -destination 'platform=iOS Simulator,name=iPhone 17'
```

The SwiftUI screens, the Core Location wiring in `RunTracker` and the Strava sign-in sheet are not covered by automated tests.

## Project layout

```
project.yml                 XcodeGen project definition
ChasingPaces/
  ChasingPacesApp.swift     App entry point; creates the stores and services
  API/
    APIClient.swift         JSON requests to the server, with the session token
    APIModels.swift         User, Playlist, RunRecord and the response shapes
  Models/
    RaceGoal.swift          Goal, distance unit, race presets
    GoalStore.swift         Observable goal, persisted to UserDefaults
    AccountStore.swift      Signed-in user: sign in, register, profile, sign out
    RunHistoryStore.swift   Past runs, saved on the device and synced when signed in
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
    CloudSync.swift         Keeps goal and runs in step with the account; Strava linking
    TokenStore.swift        Session token in the Keychain
  Views/                    One file per tab, plus shared styling in Theme.swift
    Motion/                 Animated graphics (see below)
ChasingPacesTests/          XCTest unit tests
```

## Motion graphics

Every animation is drawn in code with SwiftUI; there are no image or video assets.

| View | Where | What it shows |
|---|---|---|
| `AuroraBackground` | Behind every tab | Drifting fog, tinted per tab |
| `GhostRunner`, `SpeedLines` | Goal | A runner with red and blue motion trails. Faster goal paces give longer trails. |
| `PulseRings`, `BeatBars` | BPM | Rings and bars that pulse at exactly the suggested tempo |
| `TrackOrbit` | Run | A tilted track where one lap is the whole race. The white marker runs your goal pace and the coloured one is you, so the gap between them is how far ahead or behind you are. |

All of them hold still when the **Reduce Motion** accessibility setting is on.

## Accounts and sync

- The session token is stored in the Keychain; the goal in `UserDefaults`; run history in a JSON file in Application Support.
- On sign-in, the account's goal replaces the one on the device. If the account has none, the device's goal is uploaded.
- Runs are saved on the device first and uploaded when signed in and online. Each run carries its own ID, so a retried upload is never duplicated.
- Signing out removes runs that are saved to the account from the device and keeps any not yet uploaded.
- Strava is linked through a system sign-in sheet (`ASWebAuthenticationSession`); the server returns to the app at `chasingpaces://strava`.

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

The app asks for location access **While Using the App**. The `location` background mode keeps a run recording when the phone is locked; iOS shows its location indicator while this is happening. Location is used only to measure distance. Routes are not stored or uploaded; a saved run records its start time, distance and duration.
