#!/usr/bin/env bash
set -euo pipefail
if [[ "${CI_XCODE_CLOUD:-}" != "TRUE" ]]; then exit 0; fi
# Pilot is test-only until real onboarding, unique build-number allocation,
# signing and actual compute usage have been proved. Fail closed on archive.
case "${CI_XCODEBUILD_ACTION:-}" in
  build|build-for-testing|test-without-building|analyze) ;;
  *) echo "Only test/build actions are allowed during Xcode Cloud pilot."; exit 1 ;;
esac
