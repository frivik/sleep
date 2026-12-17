# Frivik Sleep

A free sleep and recovery app for iPhone. It reads what your Apple Watch records in Apple Health and scores it against sleep research and your own normal. No watch app needed.

## Features

- **Sleep score:** duration, efficiency, staying asleep, regularity (Sleep Regularity Index), deep/REM vs age norms, night heart rate. Every part links to the study behind it.
- **Health score:** last night and this week's sleep plus sleeping heart rate, HRV, breathing rate and wrist temperature vs your 60-night baseline; small bonus for a regular sauna habit.
- **Illness warning:** flags nights where two or more vitals leave your normal range, like Oura's Symptom Radar. Tags (alcohol, training, travel, late sauna…) explain or lower a warning.
- **Sauna & cold plunge log:** temperature, rounds and length of each, entered by hand. Weekly minutes, streaks, longest round by temperature, personal bests, effect on your sleep (with confidence ranges), and a long-term view of resting HR, HRV, VO₂max and blood pressure next to sauna minutes.
- **Trends:** sleep score, total sleep, schedule and vitals with your normal range.
- Demo data (Settings, or the welcome screen) for trying it without a watch.

## Privacy

No account, no ads, no analytics, no networking code. Frivik Sleep only reads from Apple Health; everything stays on the iPhone. See the [privacy policy](https://frivik.github.io/sleep/privacy.html).

## Building

Requirements: Xcode 26 or later, iOS 17+.

1. Open `FrivikSleep.xcodeproj`.
2. Set your own team under **Signing & Capabilities** (HealthKit needs a paid developer account on a real device). Change the bundle ID `app.frivik.sleep` if needed.
3. Run the `FrivikSleep` scheme. Launch with `-demoData` to start with demo data.

```bash
xcodebuild test -project FrivikSleep.xcodeproj -scheme FrivikSleep -destination 'platform=iOS Simulator,name=iPhone 17 Pro'
```

| Folder | Contents |
|---|---|
| `FrivikSleep/Logic` | HealthKit reading, night building, scores, illness detection, sauna/cold analytics |
| `FrivikSleep/Models` | Health data types and SwiftData models (sessions, night tags) |
| `FrivikSleep/Data` | Study catalog and demo data |
| `FrivikSleep/Views` | SwiftUI screens |
| `FrivikSleepTests` | Unit tests |

The icon (a bay at night under a crescent moon, from the Frivik family where every app is the same bay at another time of day) is drawn by `swift Project/AppStore/Logo/make_icon.swift sleep <output.png>`.

The research behind the app is in [`Project/Research`](Project/Research): [sleep scores](Project/Research/RESEARCH.md), [what Apple Watch records](Project/Research/APPLE_WATCH.md), [the illness warning](Project/Research/ILLNESS.md) and [sauna and cold plunge](Project/Research/HEAT_COLD.md).

Everything else around the app (Info.plist and entitlements, App Store listing, screenshots and icon script) is in `Project/`.

## License

MIT. See `LICENSE`.
