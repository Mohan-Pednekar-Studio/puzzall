# Puzzall

**A universe of logic puzzles.**

Puzzall brings classic logic, number, spatial and strategy puzzles together in one cosmic journey. Explore puzzle worlds, build a daily streak, discover new star systems and practice for weekly League play. New puzzles are generated from seeds, so there is always another challenge waiting.

## What you can play

- **Atlas** — endless practice and themed collections inspired by the history and origins of puzzles around the world. Unlock higher difficulties by solving the previous one.
- **Today** — a fresh daily ladder of five difficulty tiers: Lunar, Solar, Stellar, Galactic and Cosmic. Collect Stardust, build constellations and watch your personal sky grow.
- **Journey / Odyssey** — progress from Inception through nested planets, star systems, galaxies, clusters and Cosmoi. Earn relics, skins, badges and cosmic honors, discover optional anomalies, and revisit earlier maps in the Atlas.
- **League** — ten leagues from Asteroid to Singularity. Local practice uses clearly labeled simulated opponents and grants no competitive rewards. Weekly score-only V4 is being tested internally; live rankings remain unavailable until fairness and provider evidence are verified.
- **Profile** — streaks, achievements, puzzle records, the daily archive and your personal sky.

### A growing puzzle universe

The native game features 23 puzzle types:

| Numbers and logic | Space and movement |
| --- | --- |
| Sudoku, Jigsaw Sudoku, Latin Square, Futoshiki | Maze, Shape Fit, Peg Solitaire, Eight Queens |
| Binary Puzzle, Nonogram, Skyscrapers, Dots | Map Colouring, Knight’s Tour, Light Up, Lone Numbers |
| Magic Square, Sum Cages, Cage Math | Sowing, Storehouse Sowing, Tower of Hanoi, Water Jugs |

Puzzles are generated and validated on-device. Grid puzzles are checked for a unique solution; move puzzles are checked for a valid route to the goal. Seeded challenges retain their identity across app updates.

## Progress and accessibility

Play with pencil notes, contextual hints, checks and undo in solo modes. Higher difficulties are earned through play. League puzzles have their own rules, without hints or checks; undo carries a time penalty that increases in the higher leagues.

Photons power solo attempts and assistance. The rechargeable Photon Core is what you spend; the Vault holds reserve Photons that can be transferred manually. Eternity is the one-time purchase, which unlocks premium puzzle content permanently. Infinity is the subscription, which includes that content while active and adds ongoing benefits. The annual Infinity purchase retains Eternity after expiry unless refunded. Free, Eternity and Infinity can be compared in one place. TestFlight purchases go through Apple's sandbox and charge nothing; the ad is still a placeholder.

Puzzall is designed for iPhone and iPad, with adaptive layouts, VoiceOver labels, Reduce Motion support, sound and haptic feedback. Home and Lock Screen widgets show today's challenges and your streak, and a Live Activity follows a daily puzzle in progress. On a Mac with Apple silicon it runs in a resizable window, and number puzzles play from the keyboard, there and on an iPad with one. The Apple Watch companion offers quick, one-handed mini puzzles, using touch gestures and the Digital Crown. Watch face and Smart Stack complications show the streak, today's progress, Photons and the practice league place the iPhone last sent. The reward sky is there too, turned with the Digital Crown.

## Availability

| Platform | Status |
| --- | --- |
| iPhone and iPad (iOS/iPadOS 26+) | Fresh identity; internal TestFlight pending first signed Puzzall build |
| Apple Watch (watchOS 10+) | Companion included in source; first signed Puzzall delivery pending |
| Web | [Browser/PWA beta source](web/README.md); new domain deployment pending verified release |
| Android | Local Magic Square, Sudoku, Knight’s Tour and Latin Square development source; Binary Puzzle source staged pending protected neutral pin; device proof pending, not released |

The App Store release and public beta are separate from internal TestFlight. Game Center friend features and genuine solo achievements are internal-only; fresh provider setup and validation are required. Unverified legacy League and Daily/streak rankings are disabled; shared native online progress and verified live rankings are still in development.

An optional Watch-only diagnostic uses the same central macOS admission lease. Register a manual task in the central queue with workflow `native-validation.yml` and inputs `{"watch_only":"true"}` (optionally `"capture_watch":"true"` for screenshot export). It pins the newest confirmed signed Dev receipt, reruns the full Watch suite without the iPhone suite, and never promotes Nightly or writes a successful validation receipt. Scheduled Nightly and release candidates keep the full native suite; this diagnostic is not a release gate.

## Getting started as a developer

Puzzall uses a reusable, platform-neutral Swift puzzle engine and a native SwiftUI app.

### Run the engine tests

From the repository root:

```sh
swift test --package-path PuzzleCore
```

### Run the native app (macOS)

Install Xcode 16 or later and [XcodeGen](https://github.com/yonaskolb/XcodeGen), then generate the project:

```sh
cd ios
xcodegen generate
open Puzzall.xcodeproj
```

Select your development team in Signing & Capabilities and run the iOS or Watch target. The native targets, project and displayed name use the fresh Puzzall identity. Preproduction state is not imported from the previous app or website.

### Repository

| Directory | Purpose |
| --- | --- |
| [PuzzleCore](PuzzleCore/) | Puzzle generators, solvers, validation, seeds, rules, sessions and tests |
| [ios](ios/) | SwiftUI iPhone/iPad and Apple Watch apps, XcodeGen config and native tests |
| [android](android/) | Independent local numeric practice with pinned input-only PuzzleCore JNI |
| [web](web/) | Shared-engine WebAssembly preview |
| [site](site/) | Project landing site |
| [tools](tools/) | Development and validation tooling |
| [.github/workflows](.github/workflows/) | Linux CI, serialized macOS builds, TestFlight and release automation |

## Project documentation

- [Development and release workflow](docs/DEVELOPMENT.md)
- [Odyssey and procedural cosmos progression](docs/ODYSSEY.md)
- [Puzzle names, origins and clearance](docs/puzzle-clearance.md)
- [Haptics](HAPTICS.md) and [sound](SOUND.md)
- [Contributor guidelines](CLAUDE.md) and [coding agent guidelines](AGENTS.md)

---

Created by [Mohan Pednekar](https://github.com/mohanpednekar).

### Hosted PWA integrity

Every offline-shell file, including the canonical `/web/` HTML, is verified against an exact digest. Serve `/web/*` without intermediary script injection or HTML rewriting and respect its `Cache-Control: no-cache, no-transform` policy. In particular, exclude this path from automatic Cloudflare Web Analytics injection; an injected beacon will deliberately prevent the new worker from installing, while an older installed worker remains active. Check both the custom hostname and the equivalent Pages origin after deployment. Do not ask players to delete the installed app or its local save to recover a worker update.
