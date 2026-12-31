# Puzzle difficulty support matrix

**Catalogue:** proof-calibrated V2. This is the qualified recipe used for Puzzall’s internal native rollout; public/authoritative competition remains on its existing recipe until separately enabled. The table describes actual reasoning bands, not board size or solve duration.

✓ = supported and independently qualified; — = not offered at that difficulty. Singular is an exclusive sixth League challenge, not ordinary Cosmic or a selectable solo difficulty.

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
| **Families supported** | 21 | 23 | 16 | 9 | 5 | 1 |

¹ Singular is currently qualified only for Nonogram, generated procedurally with a deeper proof certificate. It is not part of the ordinary five-level catalogue. The V5 League preview remains isolated/internal.

² Sliding Tiles is currently internal solo-only; it does not enter Today or League. Ordinary band counts include it.

**Maintenance rule:** This table must mirror [CalibratedPuzzleGenerator.swift](../PuzzleCore/Sources/PuzzleCore/CalibratedPuzzleGenerator.swift) and [CalibratedSingularGenerator.swift](../PuzzleCore/Sources/PuzzleCore/CalibratedSingularGenerator.swift). Update this document in the same change that adds, removes, or requalifies a puzzle family or difficulty band. Never infer support from nominal legacy difficulty labels. A family needs at least two genuine bands unless an exceptional one-band case is documented and approved. Purely documentary edits must not cause a game build.

The current qualification and methodology are documented in [logical difficulty calibration](logical-difficulty-calibration.md).


### Android development subset

The initial local Android development scaffold admits only the cleared
Magic Square family at Lunar (neutral V2 Beginner) and Solar (neutral V2
Easy). This is a separate input-only PuzzleCore practice boundary, not
iOS/web seed or save parity. All other families and bands remain unrouted
on Android. The native catalogue matrix above is unchanged; package/device
proof and a full public Android profile remain pending.
