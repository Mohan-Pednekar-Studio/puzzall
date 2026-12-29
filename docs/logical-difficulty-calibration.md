# Shared logical difficulty calibration (shadow V1)

Issue #255 / Constitution Articles I, III and VI. This is a measurement scaffold, not a release-level difficulty remap, an eligibility rule, or a completed calibration. It does not change puzzle generation, existing labels, progression, ranking, saves, commerce, timers or scoring.

## Baseline and evidence

Lunar is direct rule application by a player who understands the rules. Solar combines clues/constraints. Stellar introduces bounded hypothetical elimination. Galactic/Cosmic require increasingly intertwined deductions; a certified Singular puzzle must exceed the actual Cosmic reasoning standard, not just be longer. A solver's runtime, number of moves, cells, givens, or repetitions cannot increase the reasoning band. A large basic puzzle may have a long completion effort. Record effort separately.

`LogicalDifficultyCalibration` V1 is a shadow constraint proof for Sudoku, Latin Square, Futoshiki, Dots, Jigsaw Sudoku, Skyscrapers, Sum Cages, Cage Math, Eight Queens, Map Colouring, Binary Puzzle, Nonogram, Light Up, Lone Numbers, Magic Square and Knight’s Tour. It uses actual row-column and region variables, binary clue forcing, and grid masks. It solves from the givens, starting from scratch at each level: direct singleton elimination and clue-local consequences; combined hidden singles / domain intersections (small line or cage checks at up to three unresolved cells); then depth 1–3 bounded failed-literal contradiction proofs. A still-viable hypothetical branch is never committed. Results include the weakest adequate provisional strategy, decisive cells, top-level eliminations, independent empty-cell effort and bounded operation count. An exhausted search or absent adapter produces no provisional band. A valid proof is a reasoning certificate for this fixed reference strategy, not a claim that all humans use the same techniques or that no other strategy is easier.

The CI shadow corpus derives independent procedural seeds from family/tier; it prints evidence rows, not player-facing fixed boards. Test positions are derived from generated material. Additional curated, non-spoiler anchors and stratified corpus repetitions are needed to align the proof strategy across all families. Candidate bands must be confirmed against actual necessary techniques in independently reviewed examples, not family-specific percentiles or runtime. Preserve a separate endurance/size dimension where useful.

## Expansion checklist (not yet completed)

| Group | Next proof adapter |
| --- | --- |
| Richer Magic Square, Skyscrapers/Cages tactics | distinguish simple arithmetic/visibility deductions from interacting candidate sets; don't equate exhaustive line/cage enumeration with an elementary deduction |
| Richer Binary Puzzle, Nonogram, Light Up, Lone Numbers tactics | rule-scoped forcing and interacting-state elimination with bounded contradictions |
| Richer Knight's Tour, Queens/Map Colouring tactics | constrained placement/path dependencies; preserve validity and distinct logical decisions |
| Shape Fit | forced placements versus interacting orientation/placement alternatives |
| Maze | corridor traversal is effort, actionable branch discrimination and nonlocal choices are reasoning; no tier promotion by route length |
| Peg Solitaire, Sowing, Storehouse Sowing, Water Jugs, Sliding Tiles | family-aware planning proof; avoid mistaking shortest path length or raw graph searches for logical complexity |
| Tower of Hanoi | direct vs prerequisite planning; repeated recursive moves cannot raise a band just by adding discs |

Every playable family must ultimately have at least two measured and genuinely distinct global ordinary difficulty bands, with a single band allowed only if a core-rule-preserving generator cannot produce two. Uninstrumented is **not** a single-tier exception. The supported tier table must be based on sufficiently broad procedural proof/anchor evidence, not arbitrary assumptions. A family can start and stop at any ordinary band. No family is forced to fill all five.

## Rollout gate

Existing V1 generators and V4 weekly league attempt identities remain unchanged. Today/Atlas/Odyssey and League must only consume a new versioned selector once the real supported bands and missing-tier progression have been validated. Existing issued puzzles/active weeks, earned progress and prior rankings remain immutable. High leagues must use certified eligible, feasible distinct-family assignments; no unsuitable or fabricated fallback. Current V4 Singular generation uses move/reference-length ratios in Hanoi/Jugs; this cannot establish the new Singular reasoning standard. Do not activate ranked service, change scoring, or alter public release settings as part of the shadow tests. No monetized advantage or player data in the engineering corpus.
