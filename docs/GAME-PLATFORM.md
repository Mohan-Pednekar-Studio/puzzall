# Modular game platform architecture

Owner direction: separate genuinely reusable functionality or services into repositories so the three games (TENS, PentaStellar, PanchaTarka) can improve independently without repeated infrastructure work.

## Repository boundaries

| Repository / package | Responsibility | Consumers |
| --- | --- | --- |
| `puzzlecore` (created) | Deterministic puzzle rules, generators, solvers, validation, hints, difficulty and versioned seeds. Generic sessions only. | PentaStellar, PanchaTarka |
| `game-platform` (planned) | Platform-neutral contracts and optional modular libraries: save schema/receipts, account-scoped synchronization, notification scheduling policy, achievement primitives, fair commerce and competitive admission invariants. Apple/Android platform adapters kept separate within the package. | All three, as applicable |
| `game-services` (planned only when cross-platform need warrants it) | Minimal authoritative cross-platform account linking, shared saves and competition verification/settlement endpoints. Separate deployment from app builds; native services remain default when they suffice. | Games requiring Android/iOS interoperability |
| `game-ui` (candidate, extract only proven reusable components) | Accessible control primitives, input/gesture helpers, haptic and sound vocabulary, responsive layout and native navigation patterns. Each game's themes, artwork and presentation remain local. | All games using compatible native stacks |
| `.github` (existing) | Game Constitution, shared reusable CI workflows, admission and release policy, agent rules. Extend rather than duplicate. | All repositories |
| `tens`, existing SuTark → PentaStellar, `panchatarka` | Independent product shells, mechanics unique to the game, progression, editorial puzzle catalogs, theme, asset identity, localization, product-specific IAPs and provider configuration. TENS retains its own incremental engine. | Players |

Repository names other than the existing repositories are proposed boundaries, not created infrastructure or release commitments. Packages inside a repo first; split a package into its own repo only when it needs independent ownership, versioning, deployability, technology or reuse. Do not turn every helper into a service.

## Dependency and release contract

- Game applications depend on immutable, reviewed library versions; libraries never depend on a game app. Publish/test each version independently and permit per-app upgrades only after consumer-specific contract and regression tests.
- Keep transport/domain contracts small and language-agnostic; use platform-native adapters and shared fixtures rather than moving all runtime code to a network service. Apple's Game Center, CloudKit and StoreKit, and equivalent Android services, are first choice unless shared cross-platform behavior or authoritative security needs otherwise.
- Keep product identity, saves, entitlement/receipt namespaces, cloud containers, leaderboard IDs, monetization and progression isolated even when implementation code is shared. No cross-game commercial/competitive benefit or new tracking. Cross-promotion is a passive link, not account or data sharing.
- Preserve deterministic generator/scoring versions and historical seed/receipt replay. Never mutate an immutable in-flight build; cheap Linux checks per PR; native archives only in their serialized post-merge lanes. Shared library-only changes never auto-deploy games.
- Services require demonstrable need, threat model, data minimization, fairness, budget and testing gates first. No paid service, live endpoint, public release or account/configuration change is authorized by this architecture note.

## Extraction order

1. Finish neutral PuzzleCore split and verify compatibility against today's pinned SuTark source; do not enable either new consumer prematurely.
2. Identify existing duplicates in TENS and the puzzle apps; extract one genuinely shared contract at a time (save/receipts, fair competition and platform-adapter boundaries first). Keep the old interface behind an adapter until evidence proves migration safe.
3. Extract proven generic UI primitives without common brand, presentation or progression. Keep player-facing design decisions product-specific.
4. Only add deployable cross-platform services when required by actual iOS/Android interoperability or trust boundary. Use the native-first strategy until then.
5. Independently migrate consumers with exact pins, normal review, native signed validation and explicit production approval. Maintain active releases throughout.

The shared Game Constitution governs every library, app and service. No implementation is activated by this document.
