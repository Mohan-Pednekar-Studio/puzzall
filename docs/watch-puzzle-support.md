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
| Cage Math | 3×3 genuine arithmetic cages; dashed boundary, target and operator |
| Maze | Genuine 5×5 passage maze; swipe draws and tap removes only existing edges |
| Sliding Tiles | Excluded from all Watch distribution pending the clearance decision in puzzle-clearance.md |
| Peg Solitaire | 5×5 cut-corner holes, real peg jumps and marked goal |
| Tower of Hanoi, Water Jugs | Three pegs with real top-disc moves and ringed target; three measured jugs with real pours/capacity/target |
| Sowing, Storehouse Sowing | Actual 3×3 ring and two-row pits/storehouse, legal pit moves and seed counts |
| Knight's Tour | True 5×5 numbered tour; tap the next missing number's legal chess-knight landing |
| Map Colouring | 5×5 connected regions; one tap/Crown action colours the full region with one Undo |
| Shape Fit | Genuine 5×5 outline and four pieces; rotate/flip and place/remove whole shapes |
| Jigsaw Sudoku, Sum Cages | 4×4 genuine irregular regions and 2×2 boxes with actual cage totals; distinct solid/dashed boundaries |
| Sudoku | Genuine 4×4: four marked 2×2 boxes; same row/column/box rules, separate miniature identity |

Six new clue families are independently generated with existing validators and a Watch-specific size; ordinary phone generation size/difficulty defaults unchanged. A 128-seed per-family test verifies deterministic unique validated puzzles, real tap/cycle solving, undo and persistence. Watch UI tests use visible actual icon buttons and board cells. No paid benefit, new competitive route or cloud data. The dormant canonical relay still supports only the original four types because its projection has no clue schema; new practice families fail closed there rather than presenting incomplete boards. Native compilation and physical screen/Crown verification remain separate.

The second slice adds five cleared move-based families through the real GameSession.make and MoveRules paths: three-peg Hanoi, three Water Jugs, Peg Solitaire, Sowing and Storehouse Sowing. A visible goal marker is game information, never a solver recommendation. A source selection plays select; a confirmed actual move plays move, stuck or solved (one event); Undo continues the existing one-step semantics. Each generated family has a 64-seed real move-path/undo/persistence test and existing unique/solvable validator. Sliding Tiles is excluded from the entire Watch catalog, including internal builds; its isolated phone preview and clearance rules are unchanged. No canonical or competitive activation. The UI tests exercise real visible stacks/pits and selection/undo/resume, not hidden answer injection; actual Watch screen and haptic proof still pending.

Third slice adds 3×3 Cage Math, 4×4 Jigsaw Sudoku and 4×4 Sum Cages. Original phone generators retain defaults; the smaller boards use the actual Latin/region/cage validators and a genuine 2×2 box constraint for Sum Cages. Watch draws cage/region boundaries and targets/operators based on the issued puzzle, with accessible cell clues, real taps and Undo. 128-seed real solve/round-trip tests include all three; extra 64-seed constraint checks compare normal phone sizes and mini rules. The dormant canonical relay remains restricted to the original four. No new public preview family, paid feature or ranked play.

Fourth slice adds true miniature 4×4 Sudoku. Seeded search and singles-only clue removal use the existing Latin/region solver with four 2×2 boxes; no hardcoded puzzles. The validator, conflicts, completed groups, notes and hint cells use the correct size; the native Watch draws box boundaries and names them for VoiceOver. Phone 9×9 generation and calibrated/ranked/relay admission remain unchanged; the tiny board has a separate local ID. The 128-seed full actual tap/undo/round-trip tests now include Sudoku, with explicit box-only conflict and invalid-Latin-grid regressions. Actual native compilation and device legibility remain outstanding.

Fifth slice adds Map Colouring using actual connected procedural maps and existing four-colour validation. Tap or Crown changes a whole region through GameSession.setRegion, one Undo group. Dense gapless map uses public region borders, distinct colour/symbol combinations, accessible region/colour names and a given marker; progress counts regions, not squares. The engine tests 128 seeds for whole-region edit, Undo, solution and save round-trip. No changes to regular phone sizes, canonical relay or ranked gameplay; device visuals remain unverified.

Sixth slice adds Maze using actual generated perfect mazes. The tiny board draws real wall masks and literal traversed edges; swipe traces the legal prefix, duplicate strokes do nothing, a tap removes only an existing edge, and undo/removal accounting comes from GameSession. The board offers equivalent VoiceOver named edge actions and announces actual open directions. 128-seed actual edge-path validation and real visible-coordinate Watch gesture regression are included. Native proof pending.

Seventh slice adds the genuine seeded 5×5 Knight’s Tour. Each turn is the smallest missing number, not a hidden solution step; only chess-knight landings consistent with the visible preceding and immediate succeeding numbers are selectable. Tap places that number, no Crown cycling, Undo restores the prior position. Board highlights geometric legal landings and the previous knight cell, no solution coordinates. 128 seeds exercise actual legal/illegal input, undo, solve and round-trip; visible Watch test taps a legitimate landing. Phone generation and canonical/ranked scope unchanged; native verification remains pending.

Eighth slice adds real Shape Fit. The generated public shape geometry determines rotate/flip and legal anchor dots; no solution positions are consulted. Placement, moving and removal write the whole piece as one Undo group through GameSession; overlaps and out-of-outline placements do nothing. A narrow right rail keeps the four actual piece icons plus rotate/flip/remove accessible while preserving board size. 64-seed real geometry, invalid placement, move/Undo, actual solve and persistence tests plus visible Watch tray/anchor/Undo. Native validation pending; all released phone puzzle families now have genuine Watch source adaptations, apart from the explicit Sliding Tiles clearance exclusion.
