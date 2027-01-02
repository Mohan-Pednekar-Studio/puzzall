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
The current Android, Apple TV and Watch subsets are transitional; this
change does not pretend that they render every family or common band.
The next migration is to consume the shared neutral capability descriptor,
link the same reviewed engine in all platforms, drive the board adapters
from the declared catalogue, and produce real supported family/band
coverage reports for the protected parity check. Existing legacy solo levels
and saves are not removed. Keep Puzzall distinct from PanchaTarka's selection,
story and regional labels.

Android's existing numeric and mark-grid renderer registry now intersects the
same generated released product catalogue with the exact linked engine's
request-free PracticeCapabilities descriptor. Supported difficulty buttons
come from the actual route bands; there is no independently maintained band
list. The response and save boundaries still validate bounded geometry and
symbols before accepting anything. A malformed or missing renderer catalogue
fails closed without classifying a valid existing record as corrupt.
