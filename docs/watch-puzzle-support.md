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
| Sliding Tiles | Excluded from all Watch distribution pending the clearance decision in puzzle-clearance.md |
| Peg Solitaire | 5×5 cut-corner holes, real peg jumps and marked goal |
| Tower of Hanoi, Water Jugs | Three pegs with real top-disc moves and ringed target; three measured jugs with real pours/capacity/target |
| Sowing, Storehouse Sowing | Actual 3×3 ring and two-row pits/storehouse, legal pit moves and seed counts |
| Knight's Tour | Next: select and extend legal knight path, not arbitrary number cycling |
| Map Colouring | Next: proper region tap/fill rather than changing one square |
| Shape Fit | Next: actual piece selection, rotation/flip and fit controls |
| Sudoku, Jigsaw Sudoku, Sum Cages | Existing phone-size boards are too dense for straightforward Watch targets; investigate genuinely small rule-compatible variants, not arbitrary crop/hidden clues |

Six new clue families are independently generated with existing validators and a Watch-specific size; ordinary phone generation size/difficulty defaults unchanged. A 128-seed per-family test verifies deterministic unique validated puzzles, real tap/cycle solving, undo and persistence. Watch UI tests use visible actual icon buttons and board cells. No paid benefit, new competitive route or cloud data. The dormant canonical relay still supports only the original four types because its projection has no clue schema; new practice families fail closed there rather than presenting incomplete boards. Native compilation and physical screen/Crown verification remain separate.

The second slice adds five cleared move-based families through the real GameSession.make and MoveRules paths: three-peg Hanoi, three Water Jugs, Peg Solitaire, Sowing and Storehouse Sowing. A visible goal marker is game information, never a solver recommendation. A source selection plays select; a confirmed actual move plays move, stuck or solved (one event); Undo continues the existing one-step semantics. Each generated family has a 64-seed real move-path/undo/persistence test and existing unique/solvable validator. Sliding Tiles is excluded from the entire Watch catalog, including internal builds; its isolated phone preview and clearance rules are unchanged. No canonical or competitive activation. The UI tests exercise real visible stacks/pits and selection/undo/resume, not hidden answer injection; actual Watch screen and haptic proof still pending.
