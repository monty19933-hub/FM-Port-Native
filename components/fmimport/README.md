# fm-import

`fm-import` is the preservation boundary between a user's legally obtained
*Yu-Gi-Oh! Forbidden Memories* disc and the enhanced/native project. It is a
portable C++20 library plus CLI. It never patches the source image and it
refuses to put extracted game data inside a Git worktree.

The first supported input is the USA `SLUS_014.11` release:

- CUE track: one `MODE2/2352` track at `INDEX 01 00:00:00`
- BIN size: `517872768` bytes (`220184` raw sectors)
- BIN SHA-256: `6e22494a45bf50fa2d239cd3819a57163a5f9b91e0365babc3e101509b5c3a7c`

Other hashes can be inspected, but import and retail decoding are blocked.

## Build and run

```sh
cmake -S components/fmimport -B /tmp/fmimport-build \
  -DCMAKE_BUILD_TYPE=Release -DBUILD_TESTING=ON
cmake --build /tmp/fmimport-build --parallel
ctest --test-dir /tmp/fmimport-build --output-on-failure
```

The executable is `/tmp/fmimport-build/fm-import` in this example.

```sh
fm-import inspect game.cue
fm-import import game.cue --cache /absolute/private/path/fm-cache
fm-import upgrade-native game.cue --cache /absolute/private/path/fm-cache
fm-import upgrade-ui game.cue --cache /absolute/private/path/fm-cache
fm-import verify-ui game.cue --cache /absolute/private/path/fm-cache
fm-import upgrade-ui-v2 game.cue --cache /absolute/private/path/fm-cache
fm-import verify-ui-v2 game.cue --cache /absolute/private/path/fm-cache
fm-import verify game.cue --cache /absolute/private/path/fm-cache
```

All successful commands write one JSON object to stdout. Usage errors exit
with code `64`; validation, import, and verification failures exit with code
`2`. `inspect` is read-only. `import` requires a nonexistent or empty cache
directory outside every Git worktree. It hashes the source before and after
the operation, writes into a sibling staging directory, and only renames that
directory into place after the complete import succeeds.

`upgrade-native` is the safe migration for a previously imported version-1
cache. It first verifies every legacy manifest, catalog, extracted file, raw
extent, and decoded image against the exact source disc. It then writes a
temporary deterministic contract and atomically adds only
`catalog/native_content.json`. It does not rebuild or replace the extracted
disc data. A pre-existing contract is accepted only when byte-identical; an
unexpected one is never overwritten.

`upgrade-ui` independently adds the proven retail presentation pages and
GPU-traced title-screen layout at
`presentation/retail-ui-v1`. It first performs the unchanged full base-cache
verification, then atomically adds nine source-decoded PNGs, one exact title
layout, and their manifest. The ninth page is the source-exact `SU.MRG`
main-menu label atlas; it does not claim an exact menu screen layout. The
migration can safely promote the byte-exact prior four-page or eight-page
extension, is idempotent, and never replaces unexpected files.
`verify-ui` verifies both the complete base cache and that presentation
extension. Plain `verify` keeps the original 19-file/1,444-image contract and
does not require this optional extension.

`upgrade-ui-v2` adds four GPU-traced name-entry page/CLUT variants under
`presentation/retail-ui-v2`, after authenticating the base cache and v1. The
four pages and manifest are staged and committed together. `verify-ui-v2`
verifies all three contracts; it reports five v2 files and four v2 assets.
New disc imports include both UI extensions. Existing v1 bytes and gameplay
contracts remain unchanged. See
[`docs/RETAIL_UI_V2_CONTRACT.md`](docs/RETAIL_UI_V2_CONTRACT.md).

## Cache contract

The version-1 cache is deterministic: there are no timestamps or machine paths
inside its manifests.

```text
disc_manifest.json
assets_manifest.json
catalog/
  cards.json
  duelists.json
  fusions.json
  equips.json
  native_content.json
  summary.json
files/
  SLUS_014.11
  SYSTEM.CNF
  DATA/...
raw/
  DATA/MASTER.XA.raw2352
  DATA/MOVIE.STR.raw2352
images/
  thumbnails/0001.png ... 0722.png
  full/0001.png ... 0722.png
presentation/                 # optional, independently versioned
  retail-ui-v1/
    manifest.json
    pages/
      story-panel-palette-0.png
      story-panel-palette-1.png
      retail-font.png
      general-ui-icons.png
      title-background.png
      title-logo.png
      title-copyright.png
      title-push-start.png
      main-menu-labels.png
    layouts/
      title-screen.json
```

`files/` contains the ISO9660 2048-byte logical projection declared by each
directory record. That projection alone is not sufficient for mixed-mode
media. `MASTER.XA` contains 2,080 Form 2 and 724 Form 1 sectors; `MOVIE.STR`
contains 2,160 Form 2 and 15,140 Form 1 sectors. Their `.raw2352` files are the
authoritative preservation copies: exact sector sync, header, duplicated XA
subheader, the complete Form 1/Form 2 payload, EDC/ECC area, ordering, and
boundaries. `disc_manifest.json` records LBA, sector count, logical and raw
hashes, and Form 1/Form 2 counts.

The catalogs contain:

- 722 namespaced retail cards, packed stats, level, attribute, names,
  descriptions, guardian stars, type, starchip cost, and BCD password;
- 39 duelists with 722-entry deck, S/A POW, B/C/D POW, and S/A TEC weight
  arrays;
- exactly 25,131 retail fusion triples;
- all equipment compatibility records;
- 722 `40x32` thumbnail PNGs decoded from 8bpp/64-color RGB555 records;
- 722 `102x96` full-art PNGs decoded from 8bpp/256-color RGB555 records.

The optional retail UI extension adds nine exact `256x256` texture-page
decodes from proven `WA_MRG.MRG` and `SU.MRG` offsets: two story-panel CLUT
variants, the retail font page, the general UI/icon page, four title-screen
palette variants, and the P8 main-menu label atlas. Its manifest stores each
cache source, index format and layout, page and palette hashes, all raw
RGB555/STP values, and output hashes. The title page is accompanied by a
separately hashed `320x240` GPU-trace layout containing the original
rectangles, UVs, CLUTs, draw order, subtractive gradient, and observed
prompt-pulse step. The menu atlas proves label pixels only: crops, placement,
dimming, draw order, selection animation, and sound timing remain observed or
provisional until a menu GPU trace exists. See
[`docs/RETAIL_UI_CACHE_CONTRACT.md`](docs/RETAIL_UI_CACHE_CONTRACT.md).

For the locked source, the extension contains 11 files, nine PNG assets, and
one exact title layout. Its deterministic manifest SHA-256 is
`f0a179f361ea1c4e17e3927ea1cbfd972c31a3aa45865ca3aac17aad8d3e8efe`.

## Native retail contract

Native Mode consumes `catalog/native_content.json`, whose schema is
`fm.native-content.v1`. It is a compact, deterministic document containing the
complete normalized gameplay payload rather than an emulator launch recipe:

- `source` locks the CUE and BIN hashes, disc serial, byte/sector counts, and
  `MODE2/2352` track mode;
- `cache_files` records relative paths and SHA-256 hashes for every supporting
  manifest and legacy catalog;
- `content.cards` contains 722 `retail:0001` through `retail:0722` definitions,
  including original text, integral stats, lower-case type/attribute/guardian
  identifiers, shop data, and cache-relative artwork paths;
- `content.duelists` contains 39 stable `retail:duelist:01` through
  `retail:duelist:39` definitions. Every deck table and each S/A POW, B/C/D POW,
  and S/A TEC drop table has exactly 722 unsigned integral weights totaling
  2,048, in retail card-ID order;
- `content.fusion_rules` has 25,131 stable ordered rules and
  `content.equipment_rules` has all 34 equipment records;
- `normalized_payload_sha256` fingerprints the exact compact `content` object.
  For the locked USA version-1 contract it is
  `189ac80f314998beebda402838476fa02806be6b88b7d50cf124bb7454380808`.

The native-content file deliberately records what is not decoded so callers do
not infer gameplay parity from catalog availability: ritual recipes and card
effects, AI strategy, campaign/story state, retail save bytes, native 3D and
animation, semantic audio maps, overlays, and presentation timelines remain
research work. See [`docs/NATIVE_CONTENT_CONTRACT.md`](docs/NATIVE_CONTENT_CONTRACT.md)
for the exact field contract and integrity procedure.

The PNG writer is dependency-free and emits standard 8-bit RGBA images that
Godot can load directly. The PS1 palettes are expanded without substituting
external card art.

## Private full-disc integration test

The integration test is opt-in so a disc path is never embedded in normal
builds:

```sh
cmake -S components/fmimport -B /tmp/fmimport-build \
  -DBUILD_TESTING=ON \
  -DFM_IMPORT_INTEGRATION_CUE="/absolute/path/to/game.cue"
cmake --build /tmp/fmimport-build --parallel
ctest --test-dir /tmp/fmimport-build --output-on-failure
```

It checks the locked SHA-256, the 9-file ISO inventory, all retail counts and
the Blue-Eyes acceptance record, performs a complete import into the system
temporary directory, verifies every extracted file and all 1,444 PNGs against
a fresh source decode, confirms both raw media extents, exercises the legacy
cache-to-native atomic migration without changing representative legacy bytes,
checks the native payload fingerprint, rehashes the source, and deletes the
temporary cache. It also upgrades and verifies the optional retail UI cache,
checks its nine locked PNG hashes, title layout, and manifest hash, proves
idempotency, and confirms representative base files and the native payload
remain byte-identical.
It also corrupts a temporary extension PNG, proves a repeated upgrade rejects
and does not overwrite those unexpected bytes, restores the fixture, and
verifies the exact extension again.

## Current boundary

This component inventories and safely extracts every ISO file. It decodes only
the proven `SLUS_014.11`, `WA_MRG.MRG`, and `SU.MRG` retail tables, card
images, nine presentation page/CLUT variants, and the GPU-traced title-screen
layout. The source-exact menu atlas is decoded, but its screen layout and
runtime selection behavior remain untraced. Complete title timing,
`MODEL.MRG`, wider `SU.MRG` behavior, `SD_SE.DAT`, campaign state, and saves remain research
inputs; they are not labeled as decoded. See
[`docs/FORMAT_NOTES.md`](docs/FORMAT_NOTES.md).

No BIOS, BIN/CUE, extracted file, image, palette, or generated cache belongs in
source control. Only the user-selected private cache receives copyrighted disc
content.
