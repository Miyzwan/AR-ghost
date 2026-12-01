# AR Ghost

[![Tests](https://github.com/Miyzwan/AR-ghost/actions/workflows/tests.yml/badge.svg)](https://github.com/Miyzwan/AR-ghost/actions/workflows/tests.yml)
![iOS 26.2+](https://img.shields.io/badge/iOS-26.2%2B-black?logo=apple)
![Swift](https://img.shields.io/badge/Swift-SwiftUI%20%C2%B7%20ARKit%20%C2%B7%20RealityKit-F05138?logo=swift&logoColor=white)

An iOS AR party game. A 3D ghost rises from behind your head and fires **"Ghost says"** commands that you answer with your face and hands. Do what it says, and skip the traps.

<p align="center"><img src="docs/cover.webp" width="720" alt="AR Ghost: home screen and a ghost in AR" /></p>

## Gameplay

- **Ten ghosts, ten levels.** Each ghost hops between spots on your body (above your head, beside your face, on your shoulder or palm) and gives timed commands.
- **Ghost says vs. traps.** Real orders carry a crown. Traps look the same but must *not* be done. You have three hearts, a combo multiplier, and a jumpscare when you lose.
- **Progress.** Stars per ghost unlock the next one, and XP from every round raises a player level (1–30) that unlocks titles, photo frames and auras.
- **Face or world mode.** On TrueDepth devices the ghost is anchored to your face. Without TrueDepth it sits on a floor or table, and face gestures swap for hand gestures.
- **Juice.** Hit-stop on every move, per-move particles, sounds and haptics, music that speeds up as the timer runs out, and pitch that rises with your combo.
- Localized in **English and Indonesian**.

## How it works

| Layer | What it does |
| :-- | :-- |
| `AR2/AR/GhostARModel.swift` | The only type that touches ARKit and RealityKit. It runs the frame loop and turns game events into motion, sound and particles. |
| `AR2/AR/*Detector.swift`, `HandPoseProcessor.swift` | Gesture input. Vision hand pose handles clap, punch, wave and hand shapes; ARKit blend shapes and head pose handle expressions, nods and tilts. |
| `AR2/AR/GhostMotion.swift` | A pure, timestamp-driven state machine for the ghost (rise, idle, knocked away, react, lunge…). It uses no timers. |
| `AR2/Game/` | Pure round logic: `RoundEngine`, a seeded `CommandDeck`, `TrackingGate`, `PlayerProgress`, `ProgressRules` and the tuning numbers in `RoundRules`. |
| `AR2/Views/` | SwiftUI screens: Home (level select, with a SceneKit hero), the HUD, results, collection and settings. |

Everything that can be tested without a camera is pure Swift, and it is covered by **176 tests** (Swift Testing) in `AR2Tests/`. Tests run on every push through GitHub Actions.

There are no third-party packages. The app uses SwiftUI, ARKit, RealityKit, Vision, SceneKit and AVAudioEngine.

## Run it

Requirements: Xcode 26.2 or later, and an iPhone or iPad on iOS 26.2+ with a camera. The simulator can build the app and run the tests, but it cannot run AR.

```sh
# build
xcodebuild -project AR2.xcodeproj -scheme AR2 -destination 'generic/platform=iOS Simulator' build

# unit tests
xcodebuild test -project AR2.xcodeproj -scheme AR2 -destination 'platform=iOS Simulator,name=iPhone 17,OS=latest'
```

Debug launch arguments: `-debug.forceWorldMode YES` (world mode on a Face ID device), `-debug.roundSeed <n>` (a repeatable command order) and `-debug.noMiss YES` (keep all hearts).

## How it was built

Each feature starts as a written design spec and an implementation plan, both in [`docs/superpowers`](docs/superpowers). It is then built in small, reviewed commits with an AI-augmented workflow. [`CLAUDE.md`](CLAUDE.md) documents the architecture and conventions in depth.

## Credits

The 3D ghost models are by Kenney, Asset Quest, Nikki Morin and Robin Lamb (CC BY / CC0), converted to USDZ. Cheers and jingles come from Kenney audio packs (CC0). Full attribution is in the app's Credits screen. The privacy policy is in [`docs/privacy-policy.html`](docs/privacy-policy.html).

---

Made by [Dimas Dwi Ismaunnizam](https://miyzwanporto.vercel.app), learner at Apple Developer Academy.
