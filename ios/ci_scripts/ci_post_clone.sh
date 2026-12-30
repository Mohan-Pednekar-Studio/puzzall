#!/usr/bin/env bash
set -euo pipefail
# Xcode Cloud-only pilot bootstrap. Never runs during GitHub CI.
if [[ "${CI_XCODE_CLOUD:-}" != "TRUE" ]]; then
  echo "Not an Xcode Cloud environment; no changes made."
  exit 0
fi
root="${CI_PRIMARY_REPOSITORY_PATH:?Missing Xcode Cloud checkout path}"
[[ "${CI_COMMIT:-}" =~ ^[a-f0-9]{40}$ ]] || { echo "Missing exact source commit"; exit 1; }
test "$(git -C "$root" rev-parse HEAD)" = "$CI_COMMIT"
test -f "$root/ios/project.yml"
test "${CI_BUNDLE_ID:-}" = com.mohanpednekar.pentastellar
# Last proven XcodeGen version from the signed Dev 160 build. Stop if Homebrew
# changes it; deliberately review the new version before accepting new output.
if ! command -v xcodegen >/dev/null; then
  brew install xcodegen
fi
test "$(xcodegen --version)" = "Version: 2.49.1" || { echo "Unexpected XcodeGen version; review required."; exit 1; }
cd "$root/ios"
xcodegen generate
test -f PentaStellar.xcodeproj/project.pbxproj
test -f PentaStellar.xcodeproj/xcshareddata/xcschemes/PentaStellar.xcscheme
test -f PentaStellar.xcodeproj/xcshareddata/xcschemes/PentaStellarWatch.xcscheme
echo "Prepared exact checkout for Xcode Cloud test-only pilot: $CI_COMMIT"
