# One product puzzle catalogue

config/puzzle-catalogue.json is the Puzzall product selection manifest. The
stable mechanic IDs and profiles are the historical releasedKindsV1 (frozen
order) and internal-only solo previews; no availability or saved identity is
changed by this migration. The targetPlatform list records the owner's
cross-platform parity objective, not a live release flag, actual adapter
coverage or an entitlement. release-features.json remains the current public
profile contract.

The native Swift and WASM packages use the generated
PuzzleProductCatalogue.generated.swift from the same manifest. Never edit
generated source directly. Use:
    node tools/generate-puzzle-catalogue.mjs
    node tools/generate-puzzle-catalogue.mjs --check
    node --test tools/puzzle-catalogue.test.mjs

The engine remains authoritative for actual qualified difficulty bands.
The manifest does not invent or duplicate calibration, solvers or rules.
The released common catalogue is now 23 families / 72 qualified ordinary
family-band pairs in the platform source. The internal preview catalogue
adds Mine Logic and Sliding Tiles (25 / 76), with one explicit clearance
exception: Watch internal full-board practice remains 24 / 74 until the
existing Sliding Tiles Watch distribution hold is resolved. The shared
renderer is prepared but the Watch admission gate excludes that family.
The target platform list expresses the owner's simultaneous availability
goal, not authorization to override clearance or public-release gates.
Existing legacy solo levels and saves are not removed. Keep Puzzall
distinct from PanchaTarka's selection, story and regional labels.


Android's existing numeric and mark-grid renderer registry now intersects the
same generated released product catalogue with the exact linked engine's
request-free PracticeCapabilities descriptor. Supported difficulty buttons
come from the actual route bands; there is no independently maintained band
list. The response and save boundaries still validate bounded geometry and
symbols before accepting anything. A malformed or missing renderer catalogue
fails closed without classifying a valid existing record as corrupt.
