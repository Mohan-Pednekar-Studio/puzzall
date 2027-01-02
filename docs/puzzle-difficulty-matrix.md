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

The numeric and mark-grid subset has **15 source-supported families / 55
qualified ordinary family-band pairs** on both platforms. Android obtains the bands from the pinned engine's neutral
capabilities and generated product manifest. Apple TV uses the same qualified
generator and reuses NumberGridBoard for the six additional numeric families
with native focusable buttons. Rules, generation, checks and completion come
from PuzzleCore, not secondary solvers. Actual Android APK/device and Apple TV
native SDK/remote interaction verification remain separate checks. Other
released families still need suitable renderer controls; prior legacy local
boards can resume without changing their seeds.

Apple TV additionally reuses the same native move board used on Watch for
Peg Solitaire (Lunar, Solar, Stellar), Sowing, Storehouse Sowing, Tower of
Hanoi and Water Jugs (Lunar, Solar each). The TV focusable buttons drive
actual shared GameSession legal moves and reducer, with shared accepted-board
and input-history restore validation. Actual host evidence for all 11
additional family-band pairs verifies generation, edit, replay and undo.
Android likewise provides five move families through one move-practice
screen, using the linked capability descriptor and the exact engine legal-move
and replay contract. All 11 additional bands passed actual JNI history,
undo/restart, input-only durable record and stale/corrupt-save fences.
Map Colouring (Lunar, Solar), Shape Fit (Solar, Stellar) and Maze (Lunar,
Solar) use the shared spatial reducer and literal maze-edge contract. Android
uses the descriptor and shared placement/anchor commands; TV and Watch share
native maze artwork and piece controls. Both Android and Apple TV source
coverage is now **23 families / 72 released ordinary qualified bands**.
The Android host gate verifies the full generated product catalogue against
the linked engine and renderer bands; TV and Watch registry tests require
all released family IDs. Native SDK/package and physical device or remote
interaction remain separate verification. Internal previews and League-only
Singular still have separate admission and proof requirements.

### Apple Watch full-board local practice

The full-board Watch source exposes the same **23 released families / 72 qualified
ordinary family-band pairs**. Internal Watch admits Mine Logic (24 families / 74 pairs); Sliding Tiles
remains held off Watch following the existing legal clearance requirement.
Public builds and the legacy miniature mode do not admit these previews. League-only Singular remains
separate. The Watch uses the same accepted-seed generation, Session reducer,
rules, completion and replay, with scrollable native controls and a separate
local practice save. The existing miniature mode remains available in its own
unchanged save namespace. Verified by host tests with actual accepted boards,
edits, undo and persisted replay for each family; native Watch compilation and
physical viewport, Crown and gesture verification remain required.

### One internal and released qualified catalogue across platforms

The internal cohort admits both Mine Logic and Sliding Tiles at Lunar and
Solar on Android debug, native full-board iPhone/iPad, TV, Watch, Mac and
Vision, and the internal web profile. The released cohort continues to omit
these two previews. Both cohorts consume the same neutral engine
qualification and input/replay contract; there is no platform-local
difficulty table or separate proof solver.

| Cohort | Native iPhone/iPad | Android | Apple TV | Apple Watch | Mac | Vision | Web |
|---|---|---|---|---|---|---|---|
| Released qualified practice | 23/72 | 23/72 | 23/72 | 23/72 | 23/72 | 23/72 | 23/72 |
| Internal qualified practice | 25/76 | 25/76 | 25/76 | 24/74¹ | 25/76 | 25/76 | 25/76 |

¹ Sliding Tiles remains excluded from Watch by the existing clearance hold.

Numbers mean family/qualified ordinary band source coverage. Historical
unqualified extra solo boards, League-only Singular, device-specific
miniature play and public production activation are separate. Host/JNI
proof, package or signed native build, and physical device gameplay are
distinct evidence and must not be conflated.
