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


### Android development subset

| Family | Lunar (Beginner) | Solar (Easy) | Stellar (Medium) | Galactic | Cosmic | Singular |
| --- | :-: | :-: | :-: | :-: | :-: | :-: |
| Magic Square | ✓ | ✓ | — | — | — | — |
| Sudoku (Number Place in Japan), classic 9×9 | ✓ | ✓ | ✓ | — | — | — |
| Knight's Tour, 5×5–6×6 | ✓ | ✓ | ✓ | ✓ | — | — |
| Latin Square, 5×5–8×8 | ✓ | ✓ | — | — | — | — |
| Binary Puzzle, 6×6–12×12 | ✓ | — | ✓ | — | — | — |
| Futoshiki, 4×4–7×7 | ✓ | ✓ | — | — | — | — |
| Skyscrapers, 4×4/6×6/7×7 | ✓ | ✓ | — | — | — | — |
| Dots, 4×4–7×7 | ✓ | ✓ | — | — | — | — |
| Jigsaw Sudoku, 6×6–8×8 | ✓ | ✓ | — | — | — | — |
| Sum Cages, 6×6/9×9 | ✓ | ✓ | — | — | — | — |
| Cage Math, 4×4–6×6 | ✓ | ✓ | — | — | — | — |
| Nonogram | ✓ | ✓ | ✓ | ✓ | ✓ | — |
| Queens | ✓ | ✓ | ✓ | — | — | — |
| Light Up | — | ✓ | ✓ | — | — | — |
| Lone Numbers | — | ✓ | ✓ | — | — | — |

This is the separate calibrated input-only PuzzleCore Android development
boundary. The four mark-grid families use the same qualified neutral recipes as the Apple/web generation path. Cross-device save parity is not claimed. All other families/bands remain
unrouted. The native catalogue matrix above is unchanged; Android device
proof and a full public Android profile remain pending.

### Apple TV remote practice renderer

| Family | Lunar | Solar | Stellar | Galactic | Cosmic |
| --- | :-: | :-: | :-: | :-: | :-: |
| Sudoku | ✓ | ✓ | ✓ | — | — |
| Binary Puzzle | ✓ | — | ✓ | ✓ | ✓ |
| Nonogram | ✓ | ✓ | ✓ | ✓ | ✓ |
| Latin Square | ✓ | ✓ | — | — | — |
| Magic Square | ✓ | ✓ | ✓ | ✓ | ✓ |
| Queens | ✓ | ✓ | ✓ | — | — |
| Knight's Tour | ✓ | ✓ | ✓ | ✓ | ✓ |
| Light Up | — | ✓ | ✓ | — | — |
| Lone Numbers | — | ✓ | ✓ | — | — |

The TV picker obtains these bands from the same qualified generator as other
Puzzall consumers. This table describes implemented source renderer routes
(31 family-band pairs), not a physical Apple TV or signed build result.
Other released families remain pending suitable remote controls. Prior
validated legacy local TV boards may resume without changing their seeds.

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
