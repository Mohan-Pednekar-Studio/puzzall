# One product puzzle catalogue

`config/puzzle-catalogue.json` is the Puzzall product selection manifest. The
stable mechanic IDs and release profiles are the historical releasedKindsV1
(frozen order) and internal-only solo previews. The target platforms express
the same-catalogue requirement for a cohort, not entitlement or distribution
approval. The existing release-features profile controls product admission.

Native Swift and WASM consume the generated product catalogue, and Android
uses the generated product IDs with the exact linked neutral capability
descriptor. Generate and check the catalogue with:

    node tools/generate-puzzle-catalogue.mjs
    node tools/generate-puzzle-catalogue.mjs --check
    node --test tools/puzzle-catalogue.test.mjs

**One mechanics owner:** PuzzleCore supplies the versioned generator, accepted
seed replay, calibrated difficulty bands, bounded logical and extended
reasoning evidence, validation, legality and completion. The app adapts
stable product save models and visible input/rendering; it does not keep an
independent calibrated recipe table or reference proof engine. New mechanics
belong in PuzzleCore before consumer admission. Different devices may use
different touch, keyboard, remote or Crown controls, but these send the same
legal player inputs to the shared engine.

For a new family or band, add the neutral capability and actual deterministic
witnesses, update the product manifest when it belongs to that release
cohort, reuse a renderer category wherever possible, and verify that every
target's visible catalogue and actual move/replay support agree. A platform
must not silently omit a family admitted by its cohort; any explicit
clearance hold must be documented and fail closed. Same-cohort parity
tests include the shared host catalogue, Android JNI renderer coverage,
native practice registries and browser practice. A novel board geometry may
require one reusable presentation adapter per platform, never another puzzle
solver.

The released common qualified catalogue contains 23 families / 72 ordinary
family-band pairs; internal previews extend it to 25 families / 76 pairs.
Watch is explicitly held at 24 / 74 by the existing Sliding Tiles clearance
restriction (the shared renderer is prepared; Watch admission stays off).
League-only Singular is not an ordinary solo family/band. Existing historical,
unqualified solo extra boards and saves remain separately identified; they
are not falsely counted in the common qualified numbers. Product branding,
progress, commerce and competitive eligibility are independent of neutral
mechanics and remain separate from PanchaTarka.

Host proofs, source parity, package verification, signed distribution and
physical device gameplay are distinct. A coverage report or source parse does
not establish that a native platform build is in TestFlight. Fix the actual
required checks before advancing the cohort. Pure documentation updates
must not trigger game builds.
