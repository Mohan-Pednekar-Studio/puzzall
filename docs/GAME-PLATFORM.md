# Modular game platform architecture

Owner direction: separate genuinely reusable functionality or services into repositories so the growing portfolio of games can improve independently without repeated infrastructure work. TENS, PentaStellar and PanchaTarka are the first consumers, not a closed set.

## Repository boundaries

| Repository / package | Responsibility | Consumers |
| --- | --- | --- |
| `puzzlecore` (created) | Deterministic puzzle rules, generators, solvers, validation, hints, difficulty and versioned seeds. Generic sessions only. | Any logic-puzzle game |
| `game-platform` (planned) | Platform-neutral contracts and optional modular libraries: save schema/receipts, account-scoped synchronization, notification scheduling policy, achievement primitives, fair commerce and competitive admission invariants. Apple/Android platform adapters kept separate within the package. | Any game, by capability |
| `game-services` (planned only when cross-platform need warrants it) | Minimal authoritative cross-platform account linking, shared saves and competition verification/settlement endpoints. Separate deployment from app builds; native services remain default when they suffice. | Games requiring Android/iOS interoperability |
| `game-ui` (candidate, extract only proven reusable components) | Accessible control primitives, input/gesture helpers, haptic and sound vocabulary, responsive layout and native navigation patterns. Each game's themes, artwork and presentation remain local. | All games using compatible native stacks |
| `.github` (existing) | Game Constitution, shared reusable CI workflows, admission and release policy, agent rules. Extend rather than duplicate. | All repositories |
| `tens`, existing SuTark → PentaStellar, `panchatarka` | Independent product shells, mechanics unique to the game, progression, editorial puzzle catalogs, theme, asset identity, localization, product-specific IAPs and provider configuration. TENS retains its own incremental engine. | Players |

Repository names other than the existing repositories are proposed boundaries, not created infrastructure or release commitments. Packages inside a repo first; split a package into its own repo only when it needs independent ownership, versioning, deployability, technology or reuse. Do not turn every helper into a service.

## Design for an open-ended portfolio

Adding the fourth, tenth or twentieth game must be an additive registration, not a rewrite of the platform or changes to other game code.

- Each product declares an immutable internal product key (independent from its display brand), owned repository, supported platforms, privacy visibility, enabled capability modules and independently named save/provider/purchase/ranking identities. Display names and localization can change without changing this key.
- Keep onboarding declarative. A reviewed product registration supplies exact CI workflow identities, required jobs, release lane, pinned package versions, app/extension identifiers and permitted capabilities. Unknown projects, missing declarations, private metadata in public configuration or undeclared privileges fail closed. A new project never receives credentials or release rights automatically.
- Existing public `.github` controller continues to use its reviewed public project registry. Private repositories require a segregated private admission/state domain and a coordinated single global Mac capacity constraint; never expose their names, runs, source SHAs, tokens or proprietary config on a public branch. Design the public/private coordination before onboarding them, without creating a second concurrent Mac lane.
- Games opt in to the engine/platform modules they actually need. Support puzzle, incremental, arcade, and other genres without forcing unrelated engines, monetization, multiplayer or services into every consumer.
- Shared contracts are versioned and backward-compatible or explicitly migrated. CI validates shared modules against representative consumer contract fixtures, rather than rebuilding every game for every library change. Consumer upgrades are deliberate PRs; releasing one title must not rebuild, migrate or deploy all others.
- A common optional portfolio catalog can describe released games and platform-appropriate verified store links. Cross-promotion chooses relevant titles rather than hardcoding one-to-one partner pairs; respect the individual game's context, privacy, safety and no-pressure constitution.
- Shared services, if justified later, enforce per-product namespaces, authorization, version, budget and failure isolation. A failure or entitlement in one title must not affect any unrelated game. Scale resource allocations and monitoring by measured usage, not speculation.
- Common repo templates, tests and onboarding documentation provide the standard starting point; exceptions are declared per product and reviewed, not implemented as branches for each new title.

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
