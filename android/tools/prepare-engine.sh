#!/usr/bin/env bash
# Requires a clean, exact PuzzleCore checkout and pre-provisioned official SDK/NDK.
# Runs no downloads, license acceptance, remote writes or deployment.
set -euo pipefail
PIN=57761c044c94618c1149097ef8e07bfd18eddcb1
engine="$(realpath "${1:?exact PuzzleCore checkout path required}")"
scratch="$(realpath "${2:?existing scratch directory with swift-sdks required}")"
: "${ANDROID_NDK_HOME:?pre-provisioned matching NDK required}"
ndk="$(realpath "$ANDROID_NDK_HOME")"
android="$(cd "$(dirname "$0")/.." && pwd)"
output="$android/app/build/puzzlecore"
test "$(git -C "$engine" rev-parse HEAD)" = "$PIN"
test -z "$(git -C "$engine" status --porcelain --untracked-files=all)"
test ! -e "$scratch/build" && test ! -e "$scratch/probe" ||
  { echo 'Use a fresh scratch directory with only the verified SDK provisioned.' >&2; exit 1; }
test ! -e "$output" ||
  { echo 'Remove stale generated app/build/puzzlecore after reviewing it, then retry.' >&2; exit 1; }
mkdir -p "$android/app/build"
stage="$(mktemp -d "$android/app/build/.puzzlecore.XXXXXX")"
trap 'rm -rf "$stage"' EXIT
bash "$engine/tools/android-abi-probe.sh" "$engine" "$scratch"
python3 "$android/tools/stage-engine.py" "$engine" "$scratch" "$ndk" "$stage"
mv "$stage" "$output"
echo "Prepared exact two-ABI native closure for local Android build. Not tested on a device."
