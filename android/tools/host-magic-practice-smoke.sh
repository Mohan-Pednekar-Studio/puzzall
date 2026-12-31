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
test "$(git -C "$engine" rev-parse HEAD)" = 2072da5f31b0ea169ba79ffafb8bb67831aa107c
test -z "$(git -C "$engine" status --porcelain --untracked-files=all)"
test -z "$(find "$out" -mindepth 1 -maxdepth 1 -print -quit)"
# Bind actual reviewed engine and native boundary bytes, not a mutable tag.
test "$(git -C "$engine" hash-object Sources/PuzzleMechanics/PracticeWireV2.swift)" = 0afe6f8614c31cd3524941d3fd17a9ad99d24ec7
test "$(git -C "$engine" hash-object Sources/PuzzleMechanicsC/WireABI.swift)" = 62d1c37fb62a547dd9430abc884ff55dcdaa7872
test "$(git -C "$engine" hash-object interop/jni/puzzle_mechanics_jni.c)" = 75f777d9c098d50a4d4c7bfe2c84d26d3294b0e7
test "$(git -C "$engine" hash-object interop/jni/java/com/mohanpednekar/puzzlemechanics/PuzzleMechanicsNative.java)" = 04d863790e9aefaf2377a1869dd37dc6f12f35b2
test "$(git -C "$engine" hash-object interop/practice_wire_smoke.c)" = a19a815980be20fa76e85f97f766f4af6be94b07
test "$(git -C "$engine" hash-object interop/jni/test/com/mohanpednekar/puzzlemechanics/NativePracticeSmoke.java)" = 4920924460b8ba3781546d3d2c4d62b2f0fbd4a7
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
if command -v javac >/dev/null; then compile=(javac); else compile=(java -m jdk.compiler/com.sun.tools.javac.Main); fi
"${compile[@]}" -d "$out" "$json/JSON.java" "$json/JSONArray.java" "$json/JSONException.java" \
  "$json/JSONObject.java" "$json/JSONStringer.java" "$json/JSONTokener.java" \
  "$engine/interop/jni/java/com/mohanpednekar/puzzlemechanics/PuzzleMechanicsNative.java" \
  "$src/StrictJson.java" "$src/NumericPracticeFamily.java" "$src/NumericPracticeWire.java" "$src/NumericPracticeSession.java" \
  "$src/NumericPracticeRecord.java" "$src/NumericPracticeStore.java" "$src/NumericPracticeController.java" \
  "$android/tools/MagicPracticeHostSmoke.java" "$android/tools/SudokuPracticeHostSmoke.java" "$android/tools/KnightPracticeHostSmoke.java"
java -Xcheck:jni -Djava.library.path="$host" -cp "$out" com.mohanpednekar.puzzall.MagicPracticeHostSmoke

java -Xcheck:jni -Djava.library.path="$host" -cp "$out" com.mohanpednekar.puzzall.SudokuPracticeHostSmoke

java -Xcheck:jni -Djava.library.path="$host" -cp "$out" com.mohanpednekar.puzzall.KnightPracticeHostSmoke
