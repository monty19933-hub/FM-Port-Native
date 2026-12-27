# Data-contract schemas

`disc-manifest`, `retail-catalog-summary`, `content-pack`, `fmcore-bridge`,
`manifest-validation`, and `trace-event` describe implemented JSON files. The
normalized private-cache schema is `native-content.schema.json`; its normative
field and integrity rules are in
`components/fmimport/docs/NATIVE_CONTENT_CONTRACT.md`.
The optional private presentation extension uses
`retail-ui-cache.schema.json`; its exact static page/CLUT and integrity boundary
is documented in
`components/fmimport/docs/RETAIL_UI_CACHE_CONTRACT.md`.
The additive name-entry pages use `retail-ui-cache-v2.schema.json`, with
source/VRAM evidence in `components/fmimport/docs/RETAIL_UI_V2_CONTRACT.md`.
The separately hashed `retail-screen-layout.schema.json` describes exact
GPU-traced native-resolution screen geometry. The first implemented layout is
the USA title screen; an asset page is not promoted to this schema until its
rectangles, UVs, CLUTs, draw order, and GPU blend state are trace-backed.
`save-profile` and `replay` describe exact logical projections of the matching
C++20 types; their implemented on-disk encodings are the deterministic
`FMCORE_SAVE 1` and `FMCORE_REPLAY 1` text formats documented in
`components/fmcore/README.md`.

`fmcore-bridge.schema.json` covers the original Draft preview plus the native
retail catalog and stateful Free Duel responses. The dedicated
`retail-campaign.schema.json` covers New Game, choices, an embedded duel view,
rewards, progression, provenance labels, and persistent Continue. Free Duel and
campaign saves are stored outside the immutable cache and bind the supported
source hash, normalized payload hash, generated starting decks, ordered
actions, and state checkpoints.

The `.fmpack` `content_hash` is an outer canonical-JSON SHA-256. `fmcore`
separately computes a canonical `fnv1a64:` loaded pack-lock hash used in match,
replay, and save compatibility locks. The verified outer digest participates in
that loaded hash. Both are surfaced by the manifest adapter so portable
manifest integrity and loaded dependency/content identity remain inspectable.

Every licensed archive asset carries its own lowercase SHA-256 inside the
manifest. Because that digest participates in the outer manifest hash, changing
artwork also changes the loaded pack lock and blocks stale saves until the exact
pack is restored.
