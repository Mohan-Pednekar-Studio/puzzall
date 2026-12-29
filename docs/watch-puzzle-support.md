# Watch puzzle support (#280)

Watch practice is a distinct, free local game, never a smaller board substituted into ranked play or the phone difficulty matrix. Existing Latin Square, Binary Puzzle, Magic Square and Five Queens retain their exact seeds and sizes. The icon picker uses the same family palette and symbols as the phone, with spoken names and solve counts. No visible names or dimensions in the picker; rules remain available.

| Family | Watch next implementation |
|---|---|
| Latin Square, Binary Puzzle, Magic Square, Five Queens | Existing proven 3×3, 4×4, 3×3, 5×5 |
| Futoshiki, Skyscrapers | 3×3 puzzle; real edge inequality/outer visibility clues |
| Dots (Kropki) | 4×4 puzzle; actual white/black/no-dot constraints |
| Nonogram | 4×4 puzzle; actual row/column clue runs |
| Light Up | 4×4 puzzle; actual numbered walls and light from current bulbs |
| Lone Numbers | 4×4 puzzle; original visible numbers, shade/circle states |
| Cage Math | Next: compact cage boundaries and operation/target clues |
| Maze | Next: path drawing/removal and undo per edge; not a number grid |
| Sliding Tiles | Next: tile movement, actual shortest path and solved state; no tap-cycle substitute |
| Peg Solitaire | Next: actual peg jumps and selection |
| Tower of Hanoi, Water Jugs | Next: specialized move controls and real goal geometry |
| Sowing, Storehouse Sowing | Next: pit/jug geometry and actual legal moves |
| Knight's Tour | Next: select and extend legal knight path, not arbitrary number cycling |
| Map Colouring | Next: proper region tap/fill rather than changing one square |
| Shape Fit | Next: actual piece selection, rotation/flip and fit controls |
| Sudoku, Jigsaw Sudoku, Sum Cages | Existing phone-size boards are too dense for straightforward Watch targets; investigate genuinely small rule-compatible variants, not arbitrary crop/hidden clues |

Six new clue families are independently generated with existing validators and a Watch-specific size; ordinary phone generation size/difficulty defaults unchanged. A 128-seed per-family test verifies deterministic unique validated puzzles, real tap/cycle solving, undo and persistence. Watch UI tests use visible actual icon buttons and board cells. No paid benefit, new competitive route or cloud data. The dormant canonical relay still supports only the original four types because its projection has no clue schema; new practice families fail closed there rather than presenting incomplete boards. Native compilation and physical screen/Crown verification remain separate.
