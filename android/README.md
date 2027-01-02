# Puzzall Android local solo practice

This independent Android local practice app exposes the entire released
Puzzall puzzle catalogue (23 families, 72 calibrated family/band pairs).
It is not the public production app: no accounts, syncing, advertising,
commerce, rewards, timers, competitive actions or provider credentials.
The generated product catalogue and linked neutral engine choose eligible
bands. Number/mark, move and spatial screens present actual generated puzzles
through the same input-only mechanics. Debug builds additionally admit Mine
Logic and Sliding Tiles via the existing internal-preview flag (25 families,
76 qualified ordinary family/band routes). Release excludes both previews;
League-only Singular is not admitted by either ordinary practice profile.

The app-owned namespace and application ID are `com.mohanpednekar.puzzall`,
consistent with the current owner prefix; not a Play Store registration.
Branding is English Puzzall and a dark native practice surface. The board
uses actual engine geometry (3×3–5×5 Magic, 9×9 Sudoku, 5×5–6×6 Knight, 5×5–8×8 Latin, 6×6–12×12 Binary, 4×4–7×7 Futoshiki, 4×4/6×6/7×7 Skyscrapers, 4×4–7×7 Dots, 6×6–8×8 Jigsaw Sudoku, 6×6/9×9 Sum Cages, 4×4–7×7 Cage Math), 52dp-wide/56dp-high touch cells on
a horizontally scrollable surface with four-column Magic or three-column
nine-digit Sudoku keypad. Knight’s Tour has the real 25/36-number keypad,
marks already placed numbers as Used (visually and spoken), and uses the
shared editable-square chooser and genuine rule conflicts. Latin Square uses
the actual 5×5 to 8×8 board, 5–8-symbol keypad, visible horizontal scrollbar
and editable-square chooser; the rule is exactly one of each symbol per row
and column. Binary Puzzle uses genuine 0 and 1 entries, null as blank and Clear to empty a square.
Easy is not admitted. The visible two-symbol keypad and editable-square chooser precede the tall
board, which uses horizontal board and normal page vertical scrolling. Futoshiki adds the engine-owned directed adjacent signs between real 52×56dp cells, with an accessible spoken relation on both adjoining squares and in the editable-square chooser. The apex points to the smaller value in horizontal and vertical signs; every same-size new puzzle replaces prior signs. The keypad and editable-square chooser remain before the tall scrollable board. Skyscrapers displays each actual nonzero sightline clue on the corresponding left, right, top or bottom board edge and in the spoken square label and chooser. Zero means no clue, not a displayed number. Every new board refreshes every edge; controls precede the scrollable board. Dots places hollow and filled circles in the same real adjacent grid gaps, with full spoken left/right/above/below relations on each cell and the editable chooser. No dot means neither consecutive nor double; 1–2 is hollow. The keypad and chooser stay before the scrollable board; each new board refreshes all edges. Jigsaw Sudoku displays true connected irregular regions using thick edge strokes and region fills on a fixed aligned grid, with region IDs in each spoken square and chooser; its keypad precedes the scrollable board. Sum Cages preserves solid box borders and independent dashed cage borders with the actual sum at its anchor, including cage ID, total and member coordinates in each spoken square and editable chooser. Actual Sudoku box boundaries have wider gaps and
spoken box labels. Normal
Select square offers named editable alternatives for accessibility.
Visible Magic target, filled count, clue/selection/conflict markers, rule
explanation, clear, bounded transient undo, explicit restart/new puzzle
and reload are genuine controller inputs. No hidden fixture controls.
The haptic/sound decision for this barebones stage is no app-initiated
feedback for select, place, clear, undo, restart, solve, opening/reloading,
rule inspection and non-actions; results stay visible and accessible.
System dialogs retain their normal platform feedback settings.
No new vocabulary, native API call, permission or shared preference copy.

## Reviewed native engine inputs

The Android consumer independently pins public neutral PuzzleCore
`1f4d63cfadb98377d0e2b22ca76c75fe942601b2`. It calls
`PuzzleMechanicsNative.handlePracticeV2(byte[])` for numeric recipe 2 (Magic Square, Sudoku, Knight’s Tour, Latin Square, Binary Puzzle, Futoshiki, Skyscrapers, Dots, Jigsaw Sudoku, Sum Cages and Cage Math),
using bounded typed canonical identity, accepted unsigned seed and actual
entry vector, plus the separate `handlePracticeCheckV1(byte[])` for confirmed Cage Math Check as described below. Sudoku includes only nine symbols and the actual 81-cell
classic region map, with no target. Knight’s Tour carries the complete
actual symbol set, no target or region metadata, and no solver output. Latin Square carries 1...size symbols and no target or region metadata. Binary Puzzle carries exactly [0,1] symbols and no target or region metadata. Futoshiki carries 1...size symbols and only its actual directed adjacent inequality clues; no target or region metadata. Skyscrapers carries only 1...size symbols and the actual paired row/column sightline clues; no target, region, or inequality metadata. Dots uses the existing two calibrated bands (Beginner 4×4/5×5; Easy 4×4 through 7×7) and the actual edge layout, with no target, region, inequality or sightline metadata. Jigsaw Sudoku exposes the existing region layout, not an image-piece jigsaw, Beginner 6×6 and Easy 6×6–8×8; its regions must be connected with exactly size cells each. Sum Cages carries 6×6 or 9×9 engine box IDs and connected, non-overlapping public cages with distinct feasible totals, always addition. Strict bounded JSON rejects duplicate/unknown/trailing fields,
including answer-bearing fields. Matching replay and authoritative
conflict/solved state are required before display. No Java puzzle solver
or historic square reproduction is bundled. The test-only completion witnesses stay in host tooling.

The local build reuses the already proven neutral Android engine staging
and ELF/native closure validation pattern from the Studio's other consumer;
no product saves, family names, activity identity, assets or rules are
shared. The staging script checks the exact clean engine checkout, uses its
own reviewed ABI probe and dependency/16KiB ELF audit, copies only audited
two-ABI libraries and exact Java binding, and stages hashes. Gradle preBuild
rejects missing, extra, changed or wrong-revision inputs. No binaries
are committed.

With the already provisioned official Linux Swift 6.4.4 Android SDK and
NDK r30 (30.0.16248370, API26), Android SDK platform 35, Java17 and compatible
Gradle 8.9/AGP 8.7.3:

```sh
export ANDROID_NDK_HOME=/path/to/installed/ndk/30.0.16248370
bash android/tools/prepare-engine.sh /path/to/exact/PuzzleCore /path/to/fresh-scratch-with-swift-sdks
cd android
gradle :app:assembleDebug
```

No downloads or license acceptance are initiated by the prepare script.
The Android consumer package proof workflow runs only for source/tooling PRs
from this repository, or deliberate manual dispatch. Android Markdown-only
and non-Android changes do not start this proof. The workflow uses the
same official Ubuntu 24.04 pre-installed SDK35/NDK r30/JDK17 and verified
Swift Android SDK/container as the established Studio Android proof. It
requires the runner's tools before downloading the checksummed Swift SDK or
the official exact Gradle 8.9 distribution if required. No additional
SDK/NDK installations or license acceptance are performed. The actual
engine build is network-isolated with the engine and NDK mounted read-only.
It verifies exact consumer and neutral revisions, audits the native closure,
runs unsigned Gradle without signing, validates package identity, Android
SDK levels, Puzzall label, no manifest permissions or APK signatures, ELF
closure and 16KiB ZIP alignment. No APK upload, install, deployment or
release action is performed.

To reproduce the isolated unsigned static package proof locally, use
`gradle :app:assembleDebug -PunsignedConsumerProof=true` and
`python3 tools/check-consumer-apk.py ENGINE APK app/build/puzzlecore NDK`
plus official zipalign 16KiB validation and package identity verification.
The opt-in Gradle property allows only this task, disables debug signing
for that invocation, and selects the existing verified NDK. The workflow is read-only and has no signing identity, credentials, artifact
upload or publishing automation.
Normal development signing remains local and separate.

## Durable Puzzall-only record and proof

Independent private no-backup atomic files are `puzzall-magic-practice-v1`
(256-byte bound, `PUZZALL-MAGIC/1`, unchanged original bytes) and
`puzzall-sudoku-practice-v1` (320-byte bound, `PUZZALL-SUDOKU/1`), and
`puzzall-knight-practice-v1` (320-byte bound, `PUZZALL-KNIGHT/1`), and
Latin file `puzzall-latin-practice-v1` (320-byte bound, `PUZZALL-LATIN/1`), Binary file
`puzzall-binary-practice-v1` (512-byte bound, `PUZZALL-BINARY/1`), and Futoshiki file
`puzzall-futoshiki-practice-v1` (320-byte bound, `PUZZALL-FUTOSHIKI/1`), Skyscrapers file `puzzall-skyscrapers-practice-v1` (320-byte bound, `PUZZALL-SKYSCRAPERS/1`), Dots file `puzzall-dots-practice-v1` (320-byte bound, `PUZZALL-DOTS/1`), Jigsaw Sudoku file `puzzall-jigsaw-sudoku-practice-v1` (320-byte bound, `PUZZALL-JIGSAW-SUDOKU/1`), and Sum Cages file `puzzall-sum-cages-practice-v1` (320-byte bound, `PUZZALL-SUM-CAGES/1`). All non-Binary records remain positive-only;
only Binary admits the canonical zero token, with the existing dash token for null in all families. Each stores
its family, recipe, band, accepted unsigned decimal seed and exact numeric
entry vector; family switching reopens only the selected file. SHA-256
detects accidental corruption, not deliberate tampering. No iOS/web or
other-product record, answer, outcome or provider identifier is imported
or exported. Restore regenerates the accepted seed and checks locked clues
and identity through JNI before enabling input.

The store compares exact observed bytes, syncs and atomically completes
the platform file, then verifies exact read-back. A stale observation,
interrupted write or uncertain readback requires fresh successful reload
before editing. Oversized/unreadable records and unavailable/refused engine
replay are fenced, not treated as absent. Only genuinely malformed bounded
bytes may be replaced by explicit player confirmation after a new board
is verified. Restart resets to the same accepted root by a genuine durable
input commit, while new puzzle changes identity only after explicit
replacement. No solved board edits/undo; restart is explicit local
replay, with no rewards to duplicate. Undo history is bounded to 128
committed edits and session-local, not restored after departure/reload.

For an independently rebuilt, exact-pinned Linux host proof, supply the
already installed Swift/C/JDK tools, original API26 JSON sources, original
checksummed OpenJDK JNI headers (`jni.h`, `jni_md.h`), and an existing empty
scratch outside the source trees. No network or Android build is initiated.

```sh
bash android/tools/build-host-practice-proof.sh ENGINE JSON_SOURCE_DIR JNI_HEADER_DIR EMPTY_SCRATCH
```

It checks the app pin and clean engine checkout without refreshing Git's
index, stages only the two verified JNI headers, and confines tool caches,
configuration, build, compiler and JVM temporary files to the supplied
scratch. It builds the actual native C product and JNI wrapper, verifies
the exact loaded C library, then invokes
the same real route tests. Alternatively, use existing freshly built pinned
PuzzleCore C and JNI host libraries (the SwiftPM C product can include the
mechanics statically),
original six checksummed AOSP API26 org/json sources and an empty scratch:

```sh
bash android/tools/host-magic-practice-smoke.sh ENGINE JSON_SOURCE_DIR HOST_JNI_LIB_DIR EMPTY_SCRATCH
```

The host tests cover all fifteen admitted family/band routes (twenty-two board witnesses), actual conflict/edit/clear/undo/
restart, 3×3 Magic, 9×9 Sudoku, Knight’s Tour, Latin Square, Binary Puzzle, Futoshiki, Skyscrapers, Dots, Jigsaw Sudoku and Sum Cages terminal solve, exact record/replay, stale CAS, uncertain
prior/post-rename and no-write failure, malformed/oversized data, changed
locked clue, unavailable engine and strict response rejection. Host atomic
rename is not Android AtomicFile runtime proof. Node source guards verify
route, identity, absence of permissions and ordinary control wiring.
API35 stub Java source compilation is not APK or device evidence.

The integrated `LatinPracticeHostSmoke` exercises the exact pinned neutral engine. Actual roots
1, 9 and 42 (Beginner) and 42 (Easy) cover 5×5, 6×6, 7×7 and 8×8
respectively, including an advanced accepted seed. The witness checks genuine
row/column conflicts, highest palette value, terminal completion, durable
replay, restart/undo, recovery and untouched records of the other three
families.

The integrated `BinaryPracticeHostSmoke` exercises the exact pinned neutral engine. Roots 1 and 3
(Beginner), 1 and 314 (Medium) cover 6×6, 8×8, 10×10 and 12×12, including an advanced
accepted seed. The witness covers zero versus blank, locked zero, genuine conflicts,
terminal solve from visible rules, durable replay, recovery and unchanged earlier family records.

The integrated `FutoshikiPracticeHostSmoke` exercises the exact pinned neutral engine. Roots 1 and 3
(Beginner), 1, 9 and 51 (Easy) cover 4×4, 5×5, 5×5, 6×6 and 7×7, including an advanced
accepted seed. The witness covers actual directed clues and all four orientations, spoken
relations, real conflicts, terminal solve from visible rules, malformed clue/replay rejection,
durable replay, recovery and unchanged earlier family records.

The Skyscrapers host witness uses Beginner root 1 and Easy roots 1, 23 and 26 to exercise actual 4×4, 6×6 and 7×7 boards, accepted-seed replay, four clue directions, mathematical solve from public clues, restart, malformed clue rejection and six earlier family records. It is host proof only.

Before distributing an isolated Android development build, validate the
complete actual unsigned APK then exercise the visible route on a supported
signed development device: launch, all 23 released families and 72 qualified
ordinary family/band routes (25 families and 76 routes for debug, excluding
League-only Singular), compact/large text/landscape/
wide layout, scrolling and square selection, TalkBack, actual conflict and
solved state, clear/undo/restart/explicit replacement, rotation/Force stop/
relaunch, and recovery after a real write interruption using isolated
test data. Do not infer device reliability, cross-platform save parity,
release eligibility or public availability from this scaffold.

Dots host witnesses use Beginner roots 1, 3, 23 and Easy roots 1, 10, 23, 66; all six band/geometry combinations, accepted-seed replay, every edge relation including absent, visible-rule solve, malformed outward-edge rejection and seven earlier family records. Host proof only.

Jigsaw Sudoku host witnesses use Beginner roots 1 and 3 and Easy roots 1, 3, 9, 37: actual 6×6–8×8 irregular geometry, advanced accepted seed, connected-region rejection, region-only conflict, visible-rule solve, storage replay, and eight earlier records. Host proof only.

Sum Cages host witnesses use Beginner roots 1 and 3 and Easy roots 1, 3, 25: actual 6×6 or 9×9 box/cage geometry, advanced accepted seed, wrong-operation rejection, real sum conflict, visible-rule solve, storage replay and nine earlier records. Host proof only.


### Cage Math practice
Cage Math uses the neutral engine's calibrated Beginner and Easy boards (4×4,
5×5, 6×6, 7×7), with real arithmetic cages and row/column uniqueness. The title
offers repeatable How to play and confirmed Restart; tools follow the board.
The separate practice Check V1 endpoint previews only a count of wrong player
entries. Check and Keep do not write a record or charge time in untimed local
practice. Remove requires explicit confirmation and the same accepted replay
tuple and exact current record bytes, preserves givens and correct entries, and
is one undoable edit batch. Other families and existing record formats are
unchanged. The Android source pins the protected neutral Check engine. Actual Android APK
packaging and device testing remain independent validation, not implied by host proof.


### Spatial and shared catalogue parity
Map Colouring, Shape Fit and Maze add six qualified bands. Whole-region
colouring, piece orientation/anchors/placement/removal, literal open maze
edges and completion are decided in the exact pinned neutral engine.
Separate private no-backup input histories are checked against accepted
seed replay and stale/corrupt-record fences. Actual Android JNI host
witnesses exercise all six bands, including undo and removal. The host
test compares the union of Android renderer families and each qualified
band to the generated released product catalogue and exact linked engine.
The Android source/package and physical UI tests remain distinct proof
levels; no device shipment or cross-device save sync is implied.
