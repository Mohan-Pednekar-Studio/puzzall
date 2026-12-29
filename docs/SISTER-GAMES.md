# PentaStellar and PanchaTarka

Owner decision: two independently developed mobile puzzle games, both worldwide. PentaStellar is the evolution of this cosmic SuTark game, with a broad international catalog and a deliberately smaller selection of Indian-origin puzzles. PanchaTarka (पंचतर्क) is India-focused with stronger Indian puzzle content and a distinct living-banyan world, story, progress and presentation. They cross-promote only through optional, unobtrusive links when real listings exist.

## Repositories

- [PuzzleCore](https://github.com/mohanpednekar/puzzlecore): private shared engine extraction, pinned source preserved in [PR #1](https://github.com/mohanpednekar/puzzlecore/pull/1).
- This repository: current SuTark source; future PentaStellar product. Retain repository history and ongoing work.
- [PanchaTarka](https://github.com/mohanpednekar/panchatarka): independent native product shell and distinct product direction ([PR #1](https://github.com/mohanpednekar/panchatarka/pull/1)).

## Shared modules and services

See [modular platform architecture](GAME-PLATFORM.md). Extract independently reusable responsibilities behind small, versioned contracts, preserving independent game identities, saves, release schedules and deployment boundaries. Do not create a repository for every small helper.

## PentaStellar language and branding

PentaStellar uses plain English as its default source terminology throughout. Remove Sanskrit-derived branding, transliterated marketing or membership names, Devanagari alternate wordmarks and locale-dependent Sanskrit branding from app screens, splash, Watch, widgets, notifications, site, store metadata, IAP display names, help and promotional assets. Display Eternity and Infinity directly instead of Nirantar and Anant, preserving product IDs, prices, duration, entitlements and receipts. Other supported languages may naturally localize the English interface; do not reuse PanchaTarka's Indian identity in PentaStellar. Keep the sister game's proper name in optional cross-promotion, and factual cultural credits only where needed. Indian-origin puzzles remain a smaller, selected part of the worldwide catalog; PanchaTarka receives the fuller Indian collection. No puzzle mechanics or provenance claims change just because the branding changes.

## Cutover sequence

1. Do not change current SuTark or TENS release queue, in-flight builds, app IDs, existing saves, receipts, or flags during scaffolding.
2. Separate neutral deterministic puzzle generation, solving, validation, and calibrated difficulty from product-specific progression, commerce, identities, and catalogs in the shared engine. Preserve every pinned generator version, seed, fingerprint and interface until verified. Both apps independently pin exact reviewed engine revisions, never a floating branch.
3. Complete brand clearance and migration mapping, including all store records, signing, developer configurations, Watch/widget identifiers, site, repo links, provider IDs and isolated state. Validate on-device. The current SuTark release pipeline remains operational until a coordinated cutover is ready.
4. Establish independent Game Center/Play Games, competitive ranking and data/commerce namespaces. No live activation from this scaffold. Each product has unique identity and distinct gameplay content; satisfy Apple 4.3 and Google Play repetitive content requirements.
5. Add reciprocal, passive discovery links once both actual listings are verified; no forced installs, intrusive prompts or rewards contingent on cross-promotion. Both products follow the shared Game Constitution.

PentaStellar is the intended brand, not a public announcement or completed rename. No app or provider operations are performed here.
