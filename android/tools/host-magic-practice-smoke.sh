#!/usr/bin/env bash
# Optional host-only schema-2 Puzzall numeric practice JNI smoke. No Android project build,
# network or installations. Supply a clean exact reviewed PuzzleCore ABI
# source checkout, Apache API26 org.json sources and its actual host libraries.
set -euo pipefail
engine="$(realpath "${1:?Reviewed PuzzleCore source required}")"
json="$(realpath "${2:?Original API26 org/json sources required}")"
host="$(realpath "${3:?Existing actual host JNI library directory required}")"
out="$(realpath "${4:?Empty scratch classes directory required}")"
android="$(cd "$(dirname "$0")/.." && pwd)"
consumer="$(cd "$android/.." && pwd)"
test -d "$out" && test -r "$out" && test -w "$out" && test -x "$out"
case "$out/" in
  "$engine/"*|"$consumer/"*|"$json/"*|"$host/"*) echo "Choose separate scratch outside source and host trees" >&2; exit 2 ;;
esac
export GIT_OPTIONAL_LOCKS=0
test "$(git -C "$engine" rev-parse HEAD)" = c21ab1c9ab32df63f1a7a1e0574fb196d45a69d3
engine_status="$(git -C "$engine" -c core.fsmonitor=false status --porcelain --untracked-files=all)"
test -z "$engine_status"
out_entry="$(find "$out" -mindepth 1 -maxdepth 1 -print -quit)"
test -z "$out_entry"
# Bind actual reviewed engine and native boundary bytes, not a mutable tag.
test "$(git -C "$engine" hash-object Sources/PuzzleMechanics/PracticeCheckV1.swift)" = 1e7d73562b566ae557f018b2eeaf080d9efe3d36
test "$(git -C "$engine" hash-object Sources/PuzzleMechanics/PracticeWireV2.swift)" = 88bf9317d9dae067bb1ad71a77309d4eb2373135
test "$(git -C "$engine" hash-object Sources/PuzzleMechanicsC/WireABI.swift)" = e4058c49e3048eaf9094fc11be242ec8dd9e2a9d
test "$(git -C "$engine" hash-object interop/jni/puzzle_mechanics_jni.c)" = 78a5a66599ec8fcabd5877fcaae1d7c50587825a
test "$(git -C "$engine" hash-object interop/jni/java/com/mohanpednekar/puzzlemechanics/PuzzleMechanicsNative.java)" = 994e97f053164c0a7ee88b7b71193bf284f074ae
test "$(git -C "$engine" hash-object interop/practice_wire_smoke.c)" = 99c6df35d45a766034b35d353fc83cc62be7a3ba
test "$(git -C "$engine" hash-object interop/jni/test/com/mohanpednekar/puzzlemechanics/NativePracticeSmoke.java)" = cb4159618aa5eec2f225943d83409d834af12d6e
(
  cd "$json"
  sha256sum --strict -c <<'CHECKSUMS'
a2cc5e4bf64bfe3edd73c6a14409f3200640454051d9947ee79f16a2396a19b1  JSON.java
dd2e3db3deb9cd2b6b2b2d8e945c84a71ae9e353b9da1d3047bf1ea0dca9ea54  JSONArray.java
2c3ef7315003a16886ec43588534c0bac2371e052a30574065afb01579de1faf  JSONException.java
ea0e722f977844ee4c21da140b054150c3300520682dc16ce2332e196d7c6e9b  JSONObject.java
c3e7c8cf9195e01a6851fb9b9fdf1c6c57801778e20400f858def1ac65ebff77  JSONStringer.java
ea70c92288cf8810b3077a68449ebbffdcafbcc28fc5fe20421e5dd3fd956ef7  JSONTokener.java
CHECKSUMS
)
test -s "$host/libPuzzleMechanicsC.so" && test -s "$host/libpuzzle_mechanics_jni.so"
# SwiftPM host C product can statically link PuzzleMechanics; a separate
# libPuzzleMechanics.so is not an ABI requirement.
export LD_LIBRARY_PATH="$host:${LD_LIBRARY_PATH:-}"
src="$android/app/src/main/java/com/mohanpednekar/puzzall"
# Every nested compiler/JVM and the witness temporary save directories stay
# in the explicitly supplied empty output directory, even when run directly.
mkdir "$out/.java-tmp" "$out/.java-home"
export TMPDIR="$out/.java-tmp" TMP="$out/.java-tmp" TEMP="$out/.java-tmp"
unset JAVA_TOOL_OPTIONS _JAVA_OPTIONS JDK_JAVA_OPTIONS JDK_JAVAC_OPTIONS
java_opts=(-Djava.io.tmpdir="$out/.java-tmp" -Duser.home="$out/.java-home" -XX:-UsePerfData)
if command -v javac >/dev/null; then
  compile=(javac "-J${java_opts[0]}" "-J${java_opts[1]}" "-J${java_opts[2]}")
else
  compile=(java "${java_opts[@]}" -m jdk.compiler/com.sun.tools.javac.Main)
fi
"${compile[@]}" -proc:none -classpath "$out" -sourcepath "$out" -d "$out" "$json/JSON.java" "$json/JSONArray.java" "$json/JSONException.java" \
  "$json/JSONObject.java" "$json/JSONStringer.java" "$json/JSONTokener.java" \
  "$engine/interop/jni/java/com/mohanpednekar/puzzlemechanics/PuzzleMechanicsNative.java" \
  "$src/StrictJson.java" "$src/PuzzleProductCatalogue.java" "$src/NumericPracticeCapabilities.java" "$src/NumericPracticeFamily.java" "$src/NumericPracticeWire.java" "$src/NumericPracticeCheckWire.java" "$src/NumericPracticeSession.java" \
  "$src/NumericPracticeRecord.java" "$src/NumericPracticeStore.java" "$src/NumericPracticeController.java" "$src/MovePracticeWire.java" "$src/MovePracticeStore.java" \
  "$android/tools/MagicPracticeHostSmoke.java" "$android/tools/SudokuPracticeHostSmoke.java" "$android/tools/KnightPracticeHostSmoke.java" "$android/tools/LatinPracticeHostSmoke.java" "$android/tools/BinaryPracticeHostSmoke.java" "$android/tools/FutoshikiPracticeHostSmoke.java" "$android/tools/SkyscrapersPracticeHostSmoke.java" "$android/tools/DotsPracticeHostSmoke.java" "$android/tools/JigsawSudokuPracticeHostSmoke.java" "$android/tools/SumCagesPracticeHostSmoke.java" "$android/tools/CageMathPracticeHostSmoke.java" "$android/tools/ExpandedNumericPracticeHostSmoke.java" "$android/tools/MovePracticeHostSmoke.java"
java "${java_opts[@]}" -Xcheck:jni -Djava.library.path="$host" -cp "$out" com.mohanpednekar.puzzall.MagicPracticeHostSmoke

java "${java_opts[@]}" -Xcheck:jni -Djava.library.path="$host" -cp "$out" com.mohanpednekar.puzzall.SudokuPracticeHostSmoke

java "${java_opts[@]}" -Xcheck:jni -Djava.library.path="$host" -cp "$out" com.mohanpednekar.puzzall.KnightPracticeHostSmoke

java "${java_opts[@]}" -Xcheck:jni -Djava.library.path="$host" -cp "$out" com.mohanpednekar.puzzall.LatinPracticeHostSmoke

java "${java_opts[@]}" -Xcheck:jni -Djava.library.path="$host" -cp "$out" com.mohanpednekar.puzzall.BinaryPracticeHostSmoke

java "${java_opts[@]}" -Xcheck:jni -Djava.library.path="$host" -cp "$out" com.mohanpednekar.puzzall.FutoshikiPracticeHostSmoke

java "${java_opts[@]}" -Xcheck:jni -Djava.library.path="$host" -cp "$out" com.mohanpednekar.puzzall.SkyscrapersPracticeHostSmoke

java "${java_opts[@]}" -Xcheck:jni -Djava.library.path="$host" -cp "$out" com.mohanpednekar.puzzall.DotsPracticeHostSmoke

java "${java_opts[@]}" -Xcheck:jni -Djava.library.path="$host" -cp "$out" com.mohanpednekar.puzzall.JigsawSudokuPracticeHostSmoke

java "${java_opts[@]}" -Xcheck:jni -Djava.library.path="$host" -cp "$out" com.mohanpednekar.puzzall.SumCagesPracticeHostSmoke

java "${java_opts[@]}" -Xcheck:jni -Djava.library.path="$host" -cp "$out" com.mohanpednekar.puzzall.CageMathPracticeHostSmoke

java "${java_opts[@]}" -Xcheck:jni -Djava.library.path="$host" -cp "$out" com.mohanpednekar.puzzall.ExpandedNumericPracticeHostSmoke

java "${java_opts[@]}" -Xcheck:jni -Djava.library.path="$host" -cp "$out" com.mohanpednekar.puzzall.MovePracticeHostSmoke
