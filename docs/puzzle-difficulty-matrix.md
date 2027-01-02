# Puzzle difficulty support matrix

**Catalogue:** proof-calibrated V2. This is the qualified recipe used for Puzzall’s internal native rollout; public/authoritative competition remains on its existing recipe until separately enabled. The table describes actual reasoning bands, not board size or solve duration.

✓ = supported and independently qualified; — = not certified at that difficulty. Solo play still offers a — level as an extra board from the historic generator (`SoloLevels`: bigger, sparser or tighter, not harder reasoning); certified selection (Today, League V5, Worlds, Expedition) never uses it. Singular is an exclusive sixth League challenge, not ordinary Cosmic or a selectable solo difficulty.

| Puzzle | Lunar | Solar | Stellar | Galactic | Cosmic | Singular¹ |
|---|:---:|:---:|:---:|:---:|:---:|:---:|
| Binary Puzzle | ✓ | — | ✓ | ✓ | ✓ | — |
| Cage Math | ✓ | ✓ | ✓ | ✓ | — | — |
| Dots | ✓ | ✓ | ✓ | — | — | — |
| Eight Queens | ✓ | ✓ | ✓ | — | — | — |
| Futoshiki | ✓ | ✓ | ✓ | ✓ | — | — |
| Jigsaw Sudoku | ✓ | ✓ | ✓ | ✓ | — | — |
| Knight's Tour | ✓ | ✓ | ✓ | ✓ | ✓ | — |
| Latin Square | ✓ | ✓ | — | — | — | — |
| Light Up | — | ✓ | ✓ | — | — | — |
| Lone Numbers | — | ✓ | ✓ | — | — | — |
| Magic Square | ✓ | ✓ | ✓ | ✓ | ✓ | — |
| Map Colouring | ✓ | ✓ | — | — | — | — |
| Maze | ✓ | ✓ | — | — | — | — |
| Mine Logic³ | ✓ | ✓ | — | — | — | — |
| Nonogram | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| Peg Solitaire | ✓ | ✓ | ✓ | — | — | — |
| Shape Fit | — | ✓ | ✓ | — | — | — |
| Skyscrapers | ✓ | ✓ | ✓ | ✓ | ✓ | — |
| Sliding Tiles² | ✓ | ✓ | — | — | — | — |
| Sowing | ✓ | ✓ | — | — | — | — |
| Storehouse Sowing | ✓ | ✓ | — | — | — | — |
| Sudoku | ✓ | ✓ | ✓ | — | — | — |
| Sum Cages | ✓ | ✓ | ✓ | ✓ | — | — |
| Tower of Hanoi | ✓ | ✓ | — | — | — | — |
| Water Jugs | ✓ | ✓ | — | — | — | — |
| **Families supported** | 22 | 24 | 16 | 9 | 5 | 1 |

¹ Singular is currently qualified only for Nonogram, generated procedurally with a deeper proof certificate. It is not part of the ordinary five-level catalogue. The V5 League preview remains isolated/internal.

² Sliding Tiles is currently internal solo-only; it does not enter Today or League. Ordinary band counts include it.

³ Mine Logic is internal solo-only, like Sliding Tiles; its deeper generator tiers are solo extras until they are calibrated. Ordinary band counts include it.

**Maintenance rule:** This table must mirror [CalibratedPuzzleGenerator.swift](../PuzzallKit/Sources/PuzzallKit/CalibratedPuzzleGenerator.swift) and [CalibratedSingularGenerator.swift](../PuzzallKit/Sources/PuzzallKit/CalibratedSingularGenerator.swift). Update this document in the same change that adds, removes, or requalifies a puzzle family or difficulty band. Never infer support from nominal legacy difficulty labels. A family needs at least two genuine bands unless an exceptional one-band case is documented and approved. Purely documentary edits must not cause a game build.

The current qualification and methodology are documented in [logical difficulty calibration](logical-difficulty-calibration.md).


### Android and Apple TV qualified practice renderers

| Family | Lunar | Solar | Stellar | Galactic | Cosmic |
| --- | :-: | :-: | :-: | :-: | :-: |
| Binary Puzzle | ✓ | — | ✓ | ✓ | ✓ |
| Cage Math | ✓ | ✓ | ✓ | ✓ | — |
| Dots | ✓ | ✓ | ✓ | — | — |
| Queens | ✓ | ✓ | ✓ | — | — |
| Futoshiki | ✓ | ✓ | ✓ | ✓ | — |
| Jigsaw Sudoku | ✓ | ✓ | ✓ | ✓ | — |
| Knight's Tour | ✓ | ✓ | ✓ | ✓ | ✓ |
| Latin Square | ✓ | ✓ | — | — | — |
| Light Up | — | ✓ | ✓ | — | — |
| Lone Numbers | — | ✓ | ✓ | — | — |
| Magic Square | ✓ | ✓ | ✓ | ✓ | ✓ |
| Nonogram | ✓ | ✓ | ✓ | ✓ | ✓ |
| Skyscrapers | ✓ | ✓ | ✓ | ✓ | ✓ |
| Sudoku | ✓ | ✓ | ✓ | — | — |
| Sum Cages | ✓ | ✓ | ✓ | ✓ | — |

Each platform has **15 source-supported families / 55 qualified ordinary
family-band pairs**. Android obtains the bands from the pinned engine's neutral
capabilities and generated product manifest. Apple TV uses the same qualified
generator and reuses NumberGridBoard for the six additional numeric families
with native focusable buttons. Rules, generation, checks and completion come
from PuzzleCore, not secondary solvers. Actual Android APK/device and Apple TV
native SDK/remote interaction verification remain separate checks. Other
released families still need suitable renderer controls; prior legacy local
boards can resume without changing their seeds.

### Apple Watch full-board local practice

The full-board Watch source exposes **23 released families / 72 qualified
ordinary family-band pairs** from the same calibrated catalogue above
(excluding internal-only Sliding Tiles and Mine Logic, and League-only
Singular). The Watch uses the same accepted-seed generation, Session reducer,
rules, completion and replay, with scrollable native controls and a separate
local practice save. The existing miniature mode remains available in its own
unchanged save namespace. Verified by host tests with actual accepted boards,
edits, undo and persisted replay for each family; native Watch compilation and
physical viewport, Crown and gesture verification remain required.
