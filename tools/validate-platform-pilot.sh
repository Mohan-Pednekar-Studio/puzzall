#!/usr/bin/env bash
# Source-only, unsigned compile probe for one explicitly selected platform.
# Invoke only inside an existing, separately reviewed and centrally admitted
# post-merge Mac job, never from PR CI or a new direct dispatch. The caller
# authenticates admission; the source check here does not grant queue authority.
# Use a disposable clean checkout: XcodeGen writes its ignored project/plists here.
set -euo pipefail
if [[ $# != 3 ]]; then
  echo 'Usage: validate-platform-pilot.sh <macos|visionos> <admitted-sha> <empty-output-directory>' >&2
  exit 2
fi
platform="$1"
expected="$2"
output="$3"
case "$platform" in
  macos) scheme=PuzzallMac; sdk=macosx; destination='generic/platform=macOS'; product_dir=Release; executable_suffix=Contents/MacOS/Puzzall ;;
  visionos) scheme=PuzzallVision; sdk=xrsimulator; destination='generic/platform=visionOS Simulator'; product_dir=Release-xrsimulator; executable_suffix=Puzzall ;;
  *) echo 'Unsupported platform' >&2; exit 2 ;;
esac
[[ "$expected" =~ ^[0-9a-f]{40}$ ]] || { echo 'Exact admitted SHA required' >&2; exit 2; }
root="$(cd "$(dirname "$0")/.." && pwd -P)"
[[ "$(git -C "$root" rev-parse HEAD)" == "$expected" ]] || { echo 'Checkout differs from admitted SHA' >&2; exit 1; }
[[ -z "$(git -C "$root" status --porcelain --untracked-files=normal)" ]] || { echo 'Clean admitted checkout required' >&2; exit 1; }
project="$root/ios/Puzzall.xcodeproj"
# Ignored generated files are invisible to the ordinary clean-checkout guard.
# Reject even a dangling symlink instead of consuming stale generation output.
if [[ -e "$project" || -L "$project" ]]; then
  echo 'Disposable checkout must not contain a pre-existing pilot project' >&2; exit 1
fi
for plist in "$root/ios/Puzzall/Info.plist" "$root/ios/PuzzallWidgets/Info.plist" "$root/ios/PuzzallWatchWidgets/Info.plist" "$root/ios/PuzzallMessages/Info.plist" "$root/ios/PuzzallWindowed/VisionInfo.plist"; do
  if [[ -e "$plist" || -L "$plist" ]]; then
    echo 'Disposable checkout must not contain generated pilot Info.plists' >&2; exit 1
  fi
done
[[ "$(uname -s)" == Darwin ]] || { echo 'Apple SDK compile requires existing admitted Mac job' >&2; exit 1; }
[[ "$output" == /* && -d "$output" ]] || {
  echo 'Existing absolute empty output directory required' >&2; exit 2;
}
output="$(cd "$output" && pwd -P)"
# Bash glob includes dotfiles, works on the stock macOS shell as well as Linux.
shopt -s nullglob dotglob
for entry in "$output"/*; do
  echo 'Output directory is not empty' >&2; exit 2
done
shopt -u nullglob dotglob
# Keep compiled output outside the disposable admitted source checkout.
# XcodeGen itself will create the ignored project and Info.plists inside it.
case "$output/" in "$root/"*) echo 'Output directory must be outside source' >&2; exit 2 ;; esac
command -v xcodegen >/dev/null
version="$(xcodebuild -version)"
printf '%s\n' "$version"
[[ "$(printf '%s\n' "$version" | head -n 1)" =~ ^Xcode\ 27([.][0-9]+)*$ ]] || { echo 'Xcode 27 is required' >&2; exit 1; }
sdk_version="$(xcrun --sdk "$sdk" --show-sdk-version)"
[[ "$sdk_version" =~ ^27([.][0-9]+)*$ ]] || { echo "SDK 27 unavailable for $platform" >&2; exit 1; }
(
  cd "$root/ios"
  xcodegen generate --spec project.yml
)
[[ -f "$project/project.pbxproj" && ! -L "$project" && ! -L "$project/project.pbxproj" ]] || {
  echo 'Fresh XcodeGen project not produced' >&2; exit 1;
}
# Deliberately build, do not archive, sign, export, install, upload or promote.
# One path per invocation, with a separately visible platform-specific result.
xcodebuild -project "$project" -scheme "$scheme" \
  -configuration Release -sdk "$sdk" -destination "$destination" \
  -derivedDataPath "$output/DerivedData" -resultBundlePath "$output/platform-compile.xcresult" \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO build | tee "$output/platform-compile.log"
# The full project WindowedPractice template explicitly sets PRODUCT_NAME:
# Puzzall for its Mac and Vision targets. The product
# is therefore Puzzall.app, not the scheme/target's name. A future spec
# change requires updating this exact product contract, never globbing apps.
# An apparently successful compiler exit alone is not build evidence.
# The output directory was empty at admission, and every expected output
# component must still be contained beneath its original physical path.
[[ -d "$output" && ! -L "$output" && "$(cd "$output" && pwd -P)" == "$output" ]] || {
  echo 'Compile output root changed' >&2; exit 1;
}
require_real_path() {
  local relative="$1" current="$output" component
  # All inputs to this helper are fixed, platform-mapped relative paths.
  local IFS='/'
  local -a segments
  read -r -a segments <<< "$relative"
  for component in "${segments[@]}"; do
    current="$current/$component"
    [[ ! -L "$current" ]] || { echo "Unexpected symlink in compile output: $relative" >&2; exit 1; }
  done
}
result=platform-compile.xcresult
log=platform-compile.log
app="DerivedData/Build/Products/$product_dir/Puzzall.app"
binary="$app/$executable_suffix"
require_real_path "$result"
require_real_path "$log"
require_real_path "$binary"
[[ -d "$output/$result" ]] || { echo 'Fresh result bundle required' >&2; exit 1; }
result_files="$(find -P "$output/$result" -type f -size +0c -print)" || { echo 'Could not inspect result bundle' >&2; exit 1; }
result_links="$(find -P "$output/$result" -type l -print)" || { echo 'Could not inspect result bundle links' >&2; exit 1; }
[[ -n "$result_files" && -z "$result_links" ]] || { echo 'Fresh nonempty non-symlink result bundle required' >&2; exit 1; }
[[ -f "$output/$log" && -s "$output/$log" ]] || { echo 'Fresh nonempty compile log required' >&2; exit 1; }
[[ -d "$output/$app" && -f "$output/$binary" && -s "$output/$binary" && -x "$output/$binary" ]] || {
  echo 'Expected nonempty app executable missing' >&2; exit 1;
}
case "$(file -b "$output/$binary")" in
  *Mach-O*executable*) ;;
  *) echo 'Expected Mach-O executable missing' >&2; exit 1 ;;
esac
printf 'Unsigned %s compile only: %s (%s SDK %s). No delivery or device claim.\n' "$platform" "$expected" "$sdk" "$sdk_version"
