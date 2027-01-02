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

Play with pencil notes, contextual hints, checks and undo in solo modes. Undo, erasing and overwriting are free in ordinary and new friendly play; timed clocks keep running. Higher difficulties are earned through play. League puzzles have their own rules, without hints or checks; undo carries a time penalty that increases in the higher leagues.

Photons power solo attempts and assistance. The rechargeable Photon Core is what you spend; the Vault holds reserve Photons that can be transferred manually. Eternity is the one-time purchase, which unlocks premium puzzle content permanently. Infinity is the subscription, which includes that content while active and adds ongoing benefits. The annual Infinity purchase retains Eternity after expiry unless refunded. Free, Eternity and Infinity can be compared in one place. TestFlight purchases go through Apple's sandbox and charge nothing; the ad is still a placeholder.

Puzzall is designed for iPhone and iPad, with adaptive layouts, VoiceOver labels, Reduce Motion support, sound and haptic feedback. Home and Lock Screen widgets show today's challenges and your streak, and a Live Activity follows a daily puzzle in progress. The internal native Mac and visionOS windowed practice targets use the same released solo boards. Both keep local practice independent of the phone save; the Mac supports digit shortcuts and the Vision window is intended for standard system look-and-pinch input. Native builds and input still need verification. The full phone app's keyboard support also works on an iPad with a keyboard. The Apple Watch companion offers quick, one-handed mini puzzles, using touch gestures and the Digital Crown. Watch face and Smart Stack complications show the streak, today's progress, Photons and the practice league place the iPhone last sent. The reward sky is there too, turned with the Digital Crown.

## Availability

| Platform | Status |
| --- | --- |
| iPhone and iPad (iOS/iPadOS 26+) | Internal TestFlight (Dev 210 verified 2027-01-01) |
| Apple Watch (watchOS 10+) | Embedded signed companion; independent physical-device validation pending |
| Apple TV (tvOS 18+) | Internal TestFlight (TV 100210 verified 2027-01-01); four remote-play practice families |
| Mac (macOS 26+) | Native windowed practice target; compile, signing and internal upload pending |
| Apple Vision Pro (visionOS 26+) | Native windowed practice target; compile, signing and internal upload pending |
| Web | [Browser/PWA beta](web/README.md); separate minimal solo web profile |
| Android | Ten local native practice families/23 family-band routes; unsigned package proof passed, installable private test build/device proof pending |

The App Store release and public beta are separate from internal TestFlight. Game Center friend features and genuine solo achievements are internal-only; fresh provider setup and validation are required. Unverified legacy League and Daily/streak rankings are disabled; shared native online progress and verified live rankings are still in development.

An optional Watch-only diagnostic uses the same central macOS admission lease. Register a manual task in the central queue with workflow `native-validation.yml` and inputs `{"watch_only":"true"}` (optionally `"capture_watch":"true"` for screenshot export). It pins the newest confirmed signed Dev receipt, reruns the full Watch suite without the iPhone suite, and never promotes Nightly or writes a successful validation receipt. Scheduled Nightly and release candidates keep the full native suite; this diagnostic is not a release gate.

## Native Mac and Vision practice (internal first)

The `PuzzallMac` and `PuzzallVision` schemes are in the existing full project, not the public iOS project. Both reuse all 23 released puzzle families and applicable calibrated bands; practice is untimed (no start/pause/resume clock, elapsed-time award or background time accounting). No daily/league progression, ads, wallet, purchases, achievements, online sync or rewards are mounted. The `puzzall.windowed.practice.v1` local save is intentionally incompatible with the ordinary public or full-Dev save. Native pointer, click, look and pinch accessibility and resizable game windows (Mac 1080×780, Vision 1280×900 with enlarged board for gaze) are to be proved on each native destination. No game-initiated haptics are used on either windowed target.

For the new targets we provisionally use a macOS/visionOS 26 floor, matching our current Apple-platform baseline while avoiding additional older-system support claims. Existing iOS, watchOS and tvOS minima are unchanged. Use the same bundle ID and App Store Connect app for universal purchase, with separate platform property/archives, not a new game identity. Before the first internal upload, verify the exact Xcode 27/SDK 27 combination, generate the existing XcodeGen project, compile and test both schemes (including native asset validation and visible-control tests), then use the standard admitted immutable queue for platform-specific signing/archives and verify actual TestFlight availability. Do not manually dispatch a Mac job or activate a public store version.

The storage witness can run independently on Linux:
```sh
swift build --package-path PuzzallKit
swiftc -static-stdlib -I PuzzleCore/.build/debug/Modules \
  PuzzleCore/.build/debug/PuzzleCore.build/*.swift.o \
  ios/PuzzallPublic/PublicSoloStore.swift tools/windowed-store-proof.swift \
  -o /tmp/puzzall-windowed-proof
/tmp/puzzall-windowed-proof /tmp
```
That witness uses a new temporary directory and verifies actual calibrated play, restore, and isolation. It is not a native UI test.

## Getting started as a developer

Puzzall uses a reusable, platform-neutral Swift puzzle engine and a native SwiftUI app.

### Run the engine tests

From the repository root:

```sh
swift test --package-path PuzzallKit
```

### Run the native app (macOS)

Install Xcode 27 for native product builds and [XcodeGen](https://github.com/yonaskolb/XcodeGen), then generate the project:

```sh
cd ios
xcodegen generate
open Puzzall.xcodeproj
```

Select your development team in Signing & Capabilities and run the iOS, Watch, TV, Mac or Vision target. Mac and Vision use the same canonical bundle ID but a separate native platform archive and platform record. The native targets, project and displayed name use the fresh Puzzall identity. Preproduction state is not imported from the previous app or website.

### Repository

| Directory | Purpose |
| --- | --- |
| [PuzzleCore](PuzzleCore/) | Puzzle generators, solvers, validation, seeds, rules, sessions and tests |
| [ios](ios/) | SwiftUI iPhone/iPad, Watch, TV and windowed Mac/Vision apps, XcodeGen config and native tests |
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
