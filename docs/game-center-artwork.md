# Game Center artwork
The Game Center catalog is the source of truth for component IDs. The existing [setup script](../tools/game-center-setup.mjs) creates metadata only. Apple also requires images before the achievement localizations and activity/challenge defaults can be attached to a review draft.

Render the local artwork bundle on a machine with Python 3, Pillow and Inkscape installed:

```sh
python3 tools/make_game_center_art.py /tmp/puzzall-game-center-art
python3 tools/make_game_center_art.py /tmp/puzzall-game-center-art --verify-only
```

The generator does not use App Store Connect credentials, network calls or a Mac runner. It does not change scores, review state, release flags, game code or binary assets in the app. Its output is not checked into the repository: the source of truth is the original vector artwork and the existing native brand assets it embeds.

The generated manifest maps each unchanged catalog/vendor ID to its title, output filename, target, dimensions and SHA-256. Files are opaque RGB with an embedded sRGB profile and 96 dpi. There are 22 distinct square achievement images and four widescreen default images at the initial catalog revision:

| Catalog family | File pattern | App Store Connect location |
| --- | --- | --- |
| Achievements | `puzzall.achievement.<identifier>.png` | Achievement localization image (1,024 × 1,024 pixels, each localization) |
| Activities | `puzzall.activity.today.jpg`, `puzzall.activity.league.jpg` | Activity default image (3,840 × 2,160 pixels) |
| Challenges | `puzzall.challenge.lunar.jpg`, `puzzall.challenge.streak.jpg` | Challenge default image (3,840 × 2,160 pixels) |

Artwork follows the native gold achievement badge and space palette with original pictograms rather than exported system symbols. The wide cards use the app's actual constellation mark and league illustrations where relevant. No simulated results or localized text is baked into the art.

Apple reference: [Achievements](https://developer.apple.com/help/app-store-connect/reference/game-center/achievements), [Activities](https://developer.apple.com/help/app-store-connect/reference/game-center/game-activities/), [Challenges](https://developer.apple.com/help/app-store-connect/reference/game-center/challenges), [Game Center design guidance](https://developer.apple.com/design/human-interface-guidelines/game-center).

Adding artwork to the provider is a separate, authorized draft operation. Do not use this guide as authority to publish, submit for App Review or enable score publication. Leave the existing competitive score gates unchanged.

## Protected bulk upload

The manual `Game Center setup` workflow also supports **operation: artwork**. Its permissions and existing ASC credential inputs are unchanged. It runs on Linux and renders the bundle before the credential-bearing step. It defaults to read-only: use `apply: false` and review the generated artwork artifact, the exact source commit SHA, the manifest SHA-256 and the provider preflight plan SHA-256. The preflight only looks at the canonical Puzzall app 6854122195 / `com.mohanpednekar.puzzall`, explicit draft versions, and the catalog's image relationships. It excludes Today's puzzles by default because the initial portal upload may still be processing. Opt in only after that operation is resolved.

For a separate authorized apply, provide the three exact reviewed digests (source commit, artwork manifest, provider plan) and `apply: true`. The workflow refuses all writes if any digest changes. A successful apply only reserves missing art, uploads exact SHA-256-verified bytes to the Apple-provided upload operations, commits the image and polls the exact linked asset for `COMPLETE`, filename, size and dimensions. The provider plan protects existing images, including processing or failed reservations. It never deletes, replaces, submits or releases an item, creates a version or localization, changes scores, or uses a Mac runner. A failed/unknown write or pending processing is a reconciliation blocker, not authority to retry or overwrite. Re-run read-only preflight first.

Apple's image commit schema exposes only `uploaded: true`, not a remote source checksum for these Game Center image resources (unlike some other App Store asset types). The uploader verifies the local SHA-256 and embeds it in the reserved filename; it verifies that complete provider image's matching filename, byte count and dimensions. It does not claim a cryptographically independently verified provider source SHA. See [Apple's upload lifecycle](https://developer.apple.com/documentation/appstoreconnectapi/uploading-assets-to-app-store-connect), [the achievement image API](https://developer.apple.com/documentation/appstoreconnectapi/game-center-achievements-images) and [official OpenAPI specification](https://developer.apple.com/documentation/appstoreconnectapi/).

The dry-run and apply must reproduce exactly the same manifest on the pinned runner generation. Rendering tool updates or provider-state changes invalidate confirmation; rerun preflight and review the new artifact rather than bypassing the digest guards.

## Diagnosing or explicitly recovering one interrupted reservation

If reservation succeeds but the binary upload does not start, **do not reserve
again, delete the image or broaden the allowed upload hosts**. Use a new
read-only artwork preflight on the protected source. Its output now includes
the exact linked asset ID, known delivery state, expected SHA-bearing filename
and whether it matches, the provider filename digest (not raw provider text),
actual/expected size and dimensions, and structural operation diagnostics:
validated operation count, DNS hostnames only, range-layout digest and whether
all hosts pass the existing upload allowlist. It never logs an upload URL,
path, query string, userinfo, header names/values, bearer token or raw error
body. Unknown/malformed hosts are diagnostic evidence only and cannot authorize
a transfer. The sanitized facts and explicit resume choice bind the protected
plan digest; changing them means a fresh preflight and review. There is no
network request to the upload host during preflight.

The optional `resume_asset_id` is blank by default. When blank, the ordinary
missing-only behavior still preserves every existing linked image. To assess
one specific existing reservation, enter its exact asset ID and
`operation: artwork, apply: false`. Review the new exact source, manifest and
provider plan digests, the single matching linked target, and the
`resume.eligible` result. A reservation is eligible only when it is linked
exactly once among the admitted targets, still `AWAITING_UPLOAD`, has the
exact generated SHA-bearing filename and byte length, and has valid permitted
upload operations covering the entire source. Provider dimensions may be
absent before processing. An exact `[0,0]` sentinel was observed on the
authenticated `AWAITING_UPLOAD` reservation; only in that state may it be
treated as unprocessed. Other supplied dimensions must exactly match the
local verified image, and `COMPLETE` must always carry the expected dimensions.

The [Apple Transporter User Guide](https://help.apple.com/itc/transporteruserguide/en.lproj/static.html)
lists `northamerica-1.object-storage.apple.com` as an Apple HTTPS Object Store
server on TCP 443. This exact hostname, returned in the live reservation's
operations, is admitted in addition to the existing one-label blobstore host
pattern, with no wildcard for other Object Store hosts. HTTPS, credential,
port, fragment, upload layout and redirect constraints remain unchanged.
An unknown host remains a blocker.

Only after separate explicit authorization, use the same
`resume_asset_id`, the three exact newly reviewed digests, and
`apply: true`. This is a **single existing reservation recovery**, never a
batch or a missing-image upload. It performs no POST, DELETE, replacement,
submission, or other target writes. The uploader freshly rereads the draft
version, localization (where applicable), linked image, matching metadata
and structural operation facts immediately before PUT, and repeats that check
before the exact asset's PATCH. The original strict host validation still
runs for the actual transfer, without forwarding the ASC token. A mismatch,
unknown host, failed/unknown transfer or processing mismatch stops and requires
reconciliation; there is no automatic retry. Existing processing or complete
images are not recoverable by this operation. Completion still requires the
provider's verified `COMPLETE` reply with exact filename, size and dimensions.

A distinct reviewed scope is required for any future host allowlist change.
A DNS hostname printed by this diagnostic is not in itself proof of its
authorization, ownership, or suitability for an upload.
