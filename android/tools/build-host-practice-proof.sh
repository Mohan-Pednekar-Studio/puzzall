#!/usr/bin/env bash
# Reproducible Linux host-only consumer proof. No downloads, Android APK,
# device, provider credentials, signing, or release. Existing installed
# Swift, C compiler, JDK and checked API26 JSON/JNI headers are required.
set -euo pipefail
test "$#" -eq 4 || { echo "Usage: $0 ENGINE JSON_SOURCE_DIR JNI_HEADER_DIR EMPTY_SCRATCH" >&2; exit 2; }
engine="$(realpath -e "$1")"
json="$(realpath -e "$2")"
headers="$(realpath -e "$3")"
scratch="$(realpath -e "$4")"
android="$(cd "$(dirname "$0")/.." && pwd)"
consumer="$(cd "$android/.." && pwd)"
test "$(uname -s)" = Linux || { echo "Linux host required" >&2; exit 2; }
for command in git swift swiftc cc java sha256sum ldd; do command -v "$command" >/dev/null; done
test -d "$engine" && test -d "$json" && test -d "$headers" && test -d "$scratch"
test -r "$scratch" && test -w "$scratch" && test -x "$scratch"
# Do not mix build output with engine source or this consumer's source.
case "$scratch/" in
  "$engine/"*|"$consumer/"*|"$json/"*|"$headers/"*) echo "Choose separate scratch outside source trees" >&2; exit 2 ;;
esac
scratch_entry="$(find "$scratch" -mindepth 1 -maxdepth 1 -print -quit)"
test -z "$scratch_entry" || { echo "Scratch must be empty" >&2; exit 2; }
# Git status must not refresh the source index as a side effect of a read.
export GIT_OPTIONAL_LOCKS=0
# Read the existing app pin; do not introduce another independently maintained pin.
pin="$(sed -nE 's/^val enginePin = "([a-f0-9]{40})"$/\1/p' "$android/app/build.gradle.kts")"
test "${#pin}" -eq 40
engine_rev="$(git -C "$engine" rev-parse HEAD)"
test "$engine_rev" = "$pin" || { echo "Engine is not the pinned consumer revision" >&2; exit 2; }
engine_status="$(git -C "$engine" -c core.fsmonitor=false status --porcelain --untracked-files=all)"
test -z "$engine_status" || { echo "Engine checkout must be clean" >&2; exit 2; }
# Checked original API26 JSON sources are verified by the downstream harness.
# Validate the original OpenJDK JNI headers before compiling any native source.
check_headers() (
  cd "$1"
  sha256sum --strict -c <<'CHECKSUMS'
99e64ebbe749e6df284f852f11b3c73f6ea97baf15120428f40f887fe0616e61  jni.h
88cb5c33e306900dd35a78d5a439087123b8e91b0986bb5acb42cc9bd2fcc42e  jni_md.h
CHECKSUMS
)
check_headers "$headers"
# All cache/config/security/temp output is beneath this explicit local scratch.
mkdir "$scratch/headers" "$scratch/home" "$scratch/tmp" "$scratch/xdg-cache" \
  "$scratch/xdg-config" "$scratch/xdg-data" "$scratch/xdg-state" "$scratch/swift-cache" \
  "$scratch/swift-config" "$scratch/swift-security" "$scratch/swift-module-cache" "$scratch/clang-module-cache"
mkdir -m 700 "$scratch/xdg-runtime"
export XDG_RUNTIME_DIR="$scratch/xdg-runtime"
export HOME="$scratch/home" TMPDIR="$scratch/tmp" TMP="$scratch/tmp" TEMP="$scratch/tmp"
export XDG_CACHE_HOME="$scratch/xdg-cache" XDG_CONFIG_HOME="$scratch/xdg-config"
export XDG_DATA_HOME="$scratch/xdg-data" XDG_STATE_HOME="$scratch/xdg-state"
export SWIFTPM_MODULECACHE_OVERRIDE="$scratch/swift-module-cache" CLANG_MODULE_CACHE_PATH="$scratch/clang-module-cache"
# Copy only the verified headers and verify those exact staged bytes again.
cp -- "$headers/jni.h" "$headers/jni_md.h" "$scratch/headers/"
check_headers "$scratch/headers"
unset CPATH C_INCLUDE_PATH CPLUS_INCLUDE_PATH OBJC_INCLUDE_PATH
# The pinned package has no external dependencies. Disable automatic resolution
# and remote updates; do not substitute previously compiled mechanics binaries.
build=(--package-path "$engine" --scratch-path "$scratch/build" --cache-path "$scratch/swift-cache" \
  --config-path "$scratch/swift-config" --security-path "$scratch/swift-security" --manifest-cache local \
  --disable-dependency-cache -c release --disable-automatic-resolution --skip-update)
swift build "${build[@]}" --product PuzzleMechanicsC -j 2
host="$(swift build "${build[@]}" --show-bin-path)"
host="$(realpath -e "$host")"
case "$host/" in "$scratch/"*) ;; *) echo "Unexpected Swift output path" >&2; exit 2;; esac
test -s "$host/libPuzzleMechanicsC.so"
cc -std=c11 -Wall -Wextra -Werror -fPIC -shared -I"$scratch/headers" \
  "$engine/interop/jni/puzzle_mechanics_jni.c" -L"$host" -lPuzzleMechanicsC \
  "-Wl,-rpath,$host" -o "$host/libpuzzle_mechanics_jni.so"
# Prove the fresh JNI wrapper resolves the C ABI built by this invocation,
# not an older library with the same soname found in another directory.
export LD_LIBRARY_PATH="$host${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
resolved="$(ldd "$host/libpuzzle_mechanics_jni.so" | sed -nE 's/^[[:space:]]*libPuzzleMechanicsC\.so => (.*) \(0x[0-9a-f]+\)$/\1/p')"
test "$resolved" = "$host/libPuzzleMechanicsC.so" || { echo "JNI resolved unexpected C library" >&2; exit 2; }
mkdir "$scratch/classes"
printf 'Exact engine %s; fresh C/JNI host hashes:\n' "$pin"
sha256sum "$host/libPuzzleMechanicsC.so" "$host/libpuzzle_mechanics_jni.so"
# Existing real input-only route tests verify source hashes, JSON inputs,
# exact native responses, and durable CAS/recovery. No hidden app controls.
bash "$android/tools/host-magic-practice-smoke.sh" "$engine" "$json" "$host" "$scratch/classes"

# Exactly the same freshly compiled neutral module and native closure power
# the marked routes. Temporary typed fixtures are host-only, never APK input.
test -d "$host/Modules" && test -d "$host/PuzzleMechanics.build"
fixture="$scratch/mark-grid-fixture"
swiftc -O -I "$host/Modules" "$android/tools/MarkGridPracticeFixtures.swift" \
  "$host/PuzzleMechanics.build/"*.o -o "$fixture"
"$fixture" > "$scratch/mark-grid-fixtures.tsv"
java_opts=(-Djava.io.tmpdir="$scratch/tmp" -Duser.home="$scratch/home" -XX:-UsePerfData)
if command -v javac >/dev/null; then
  compile=(javac "-J${java_opts[0]}" "-J${java_opts[1]}" "-J${java_opts[2]}")
else
  compile=(java "${java_opts[@]}" -m jdk.compiler/com.sun.tools.javac.Main)
fi
"${compile[@]}" -proc:none -classpath "$scratch/classes" -sourcepath "$scratch/classes" -d "$scratch/classes" \
  "$android/tools/MarkGridPracticeHostSmoke.java"
java "${java_opts[@]}" -Xcheck:jni -Djava.library.path="$host" -cp "$scratch/classes" \
  com.mohanpednekar.puzzall.MarkGridPracticeHostSmoke "$scratch/mark-grid-fixtures.tsv"
