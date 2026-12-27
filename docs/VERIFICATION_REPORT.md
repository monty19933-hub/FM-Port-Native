# FM Port Native 0.6.1 verification report

FM Port remains a direct-launch native Godot application backed by the
independently written C++20 importer and deterministic gameplay core. Neither
the app nor its package starts RetroArch, DuckStation, a PS1 BIOS, or translated
PlayStation code.

## Current v0.6.1 retail main-menu alignment delta

The current private UI contract contains 11 files and nine deterministic PNG
assets. Its manifest SHA-256 is
`f0a179f361ea1c4e17e3927ea1cbfd972c31a3aa45865ca3aac17aad8d3e8efe`.
The new `main-menu-label-page` is decoded from the supported disc's `SU.MRG`
P8 page and CLUT. Its raw page, reassembled indices, palette, and output PNG
are independently fingerprinted; no retail bytes or decoded images enter the
repository or package.

The native title now continues to the vanilla action topology, in order:
`NEW GAME`, `LOAD`, `2P DUEL`, `TRADE`, `OPTION`, with `NEW GAME` initially
selected. `NEW GAME` and `LOAD` route to native campaign behavior. `2P DUEL`,
`TRADE`, and the vanilla `OPTION` screen return explicit not-implemented
messages, while the modern hub remains a developer/setup fallback.

A fresh isolated exact-disc oracle produced settled software-renderer internal
`320x240` captures for all five highlighted actions. Their hashes are locked in
`research/USA_UI_MENU_V06_CONTRACT.md`; the private images are neither committed
nor packaged.

The old renderer uniformly fitted the title to `(10,8,300,224)` while placing
menu labels in outer coordinates. That compressed Y and moved the copyright
about five pixels upward. The corrected renderer first composes every raw
title/menu fragment in a `320x240` viewport, resamples the completed frame only
across X to `(10,0,299,240)`, and then masks rows `0..7` and `232..239` to black.
The raw center `(160,120)` now maps to the retail axis `(159.5,120)`.

Selected labels render at source size in the raw composition. The gray `LOAD`,
`2P DUEL`, `TRADE`, and `OPTION` labels are now exact discontiguous atlas
fragment assemblies; the provisional grayscale shaders and their spill pixels
were removed. Full-frame SSIM for the five settled states is `0.741806`,
`0.739310`, `0.739668`, `0.740145`, and `0.737926`, up from `0.487213` for the
initial state before this pass. The two fixed framebuffers, horizontal
transform, masks, wrapped fragments, transformed hitboxes, and three control
sizes are now covered by headless assertions.

This is not yet a complete screen-exact menu claim. The atlas pixels are source
exact and the five settled fragment assemblies/output coordinates are exact
against private reference frames, but title dimming, PS1 color/blend/dither,
draw commands, animation, input cadence, and sound timing remain
screenshot-measured or provisional until a GPU/audio trace verifies them. The
importer deliberately emits no `layouts/main-menu.json`. See
`research/USA_UI_MENU_V06_CONTRACT.md` for the full source-clean evidence
boundary.

The existing five-node native campaign remains an explicitly provisional
engineering route. It proves New Game, choices, campaign duels, rewards,
progression, automatic save, quit, and Continue. It is not a claim that the
retail campaign graph, dialogue, starter deck, AI, or full duel rules have
reached parity.

## Retained v0.4/v0.5 baseline evidence

The sections below preserve evidence collected for the earlier campaign,
Free Duel, card-art, and exact-title baselines. The package section has been
refreshed for the v0.6.1 alignment release.

### Exact source and private content contract

| Property | Verified result |
| --- | --- |
| Executable/profile | `SLUS_014.11`, `usa-slus-01411-v1` |
| BIN SHA-256 | `6e22494a45bf50fa2d239cd3819a57163a5f9b91e0365babc3e101509b5c3a7c` |
| CUE SHA-256 | `72467fb3a7ea6053a1925e33b7be716a95f4e99ebb7c66a767b1a551d8bd3dda` |
| BIN bytes/sectors | `517872768` / `220184` |
| Track | `MODE2/2352` |
| Native contract | `fm.native-content.v1`, 3,303,522 bytes |
| Contract SHA-256 | `bb7150bcac85ab685c076dd4a8100f1913ffb2c13244f451879954e69f02ef53` |
| Gameplay payload SHA-256 | `189ac80f314998beebda402838476fa02806be6b88b7d50cf124bb7454380808` |
| Catalog | 722 cards, 39 duelists, 25,131 fusions, 34 equip records |
| Local images | 722 thumbnails and 722 full-art images |

The final exact-disc verification reproduced all importer output, verified 19
cache files and 1,444 images, and retained the raw Form 2 XA/STR extents. Direct
post-build hashes confirmed that the source BIN/CUE and `native_content.json`
remained byte-identical.

### Campaign research boundary

An isolated developer-oracle run directly observed the exact disc reaching its
title and main menu with `NEW GAME` selected. This pass did not complete a
controlled post-selection trace, so the opening Simon interaction, location
graph, first required duel, reward timing, story flags, and PS1 save fields
remain unverified.

Pinned public research code strongly supports the seven-fragment starter-deck
algorithm and fragment sizes `[16,16,4,1,1,1,1]`. The inspected tool obtains
the seven 2,048-entry pools from an embedded database and does not identify
their retail-disc offsets. FM Port therefore did not copy those tables or
change `native_content.v1`. The native bridge exposes a future
importer-provided deck boundary and clearly labels its current monster-only
fallback as provisional.

The source-clean evidence report is
`research/USA_CAMPAIGN_V03_CONTRACT.md`. It contains no retail dialogue,
screenshots, audio, artwork, executable bytes, or copied pool tables.

### Deterministic campaign core

`fmcore` 0.3.0 adds:

- a versioned graph with story, duel, reward, failure/retry, and completion
  phases;
- data-driven completed-node, win-count, reward, and integer-flag conditions;
- independent source/parity status and provenance for every node and every
  node-to-node edge;
- explicit provisional evidence for retry and duel-resolution transitions;
- a persistent `FMCORE_CAMPAIGN 1` wire format locked to the source BIN,
  normalized payload, loaded content, and campaign-definition hashes;
- an embedded `FMCORE_FREE_DUEL 1` replay which is rebuilt and checkpoint-
  verified whenever the campaign save is loaded;
- transactional transitions: a rejected choice cannot partially mutate the
  campaign;
- gameplay RNG that remains unchanged when evidence metadata alone is promoted
  from provisional to traced.

The current campaign definition hash is
`fnv1a64:c122144cfcc5bfbc`; the loaded content hash is
`fnv1a64:96b35dfd778ba895`. A representative seed `305419896` lifecycle reached
all five nodes, completed two duels, recorded two rewards, reloaded at
`complete`, and produced deterministic save bytes. The verification pipeline
then recreated the same profile/seed/path and required byte-identical final JSON
and save files.

Normal exact-cache CTest passed 6/6 at the repository level. The independent
ASan/UBSan exact-cache build passed 5/5, including the campaign lifecycle.

### Native application evidence

Godot 4.6.3 now provides:

- New Game profile/name and explicit deterministic seed entry;
- persistent Continue after an application restart;
- bridge-driven campaign locations, choices, edge provenance, campaign duels,
  results, rewards, and progression;
- automatic campaign save after creation, every accepted choice, and every
  accepted duel action;
- the existing 722-card library, 39-opponent Free Duel, native deck view, rank,
  reward, save, and replay UI.
- a fixed, aspect-safe 4:3 duel canvas with a black/gold perspective field,
  retail-style COM/YOU LP and deck cluster, five source-derived hand cards,
  five slots per side, selected-card strip, and card-specific command rail;
- a reusable `FMRetailCardView` which normalizes both catalog and bridge card
  shapes, caches private artwork textures, keeps nearest-neighbor filtering,
  and renders monster, magic, trap, ritual, empty-slot, hand, field, and full
  card states;
- a Card Library full-card face for every retail definition, assembled at
  runtime around the exact 102x96 imported art and original line-broken text;
- deterministic `--capture-duel` and `--capture-card` visual entry points.

The strict Godot smoke created a campaign, traversed choices into a native
duel, applied an interactive action, completed the two-duel route, destroyed
and recreated the application, and used Continue to recover the completed
profile. It additionally required a rendered 4:3 retail duel surface, exactly
five slots per field, source-derived `FMRetailCardView` hand children, selected
card metadata matching the bridge, exact filtering to two guardian choices plus
End Turn, and a rendered full card in the library. The source-clean title/setup
smoke also passed with no explicit retail cache. The packaged application
self-test returned `ok=true`, two campaign duels, two rewards, verified reload,
and the unchanged Free Duel oracle:

```text
rank=A-POW reward=retail:0516
replay_verified=true save_reloaded=true
state_hash=fnv1a64:149881539279295e
campaign_phase=complete campaign_duels=2 campaign_rewards=2
```

The final packaged duel screen rendered at 1440x900 through OpenGL-on-Metal and
retained an exact 4:3 game surface beside its native command rail. A separate
card capture rendered Blue-eyes White Dragon using the exact imported retail
definition and art. The reusable UI research contract explicitly marks the
native frame/board/card-back/icon/font layer as provisional.

The source and final packaged duel capture were byte-identical at SHA-256
`78d2014762e0d820c4fac852e2aa9f10a695ab581437e64737c554726dc879b5`.
The Card Library capture SHA-256 is
`333e0823e5d98a0c0f23b7da04a880d302e67dd1fbdfffa4b07991e2d770e006`.

### Package evidence

| Artifact | Result |
| --- | --- |
| macOS app | Ad-hoc-signed Universal 2; app, importer, and bridge each contain `arm64` + `x86_64` |
| macOS ZIP | SHA-256 `c3ef043995b318c11da73b1c7aeb5cd2db5f1e79d7d1ecdbb4ebe609477807cf`, 62 MB |
| Windows ZIP | SHA-256 `49cdf4856eb6dc141b38275c485131967fe8ba1a38c406fe02d68757ce814d8d`, 38 MB |

Both v0.6.1 ZIP integrity tests passed. Strict deep code-signature verification
passed for the macOS app. The app, importer, and bridge each contain `arm64`
and `x86_64`. A fresh extraction of the final macOS ZIP completed the exact-cache
native self-test using only the helpers inside that extracted app. The packaged
menu capture was byte-identical to the source-run capture at SHA-256
`056bfe1442d552f905a88eb5484bad27219e361b9f686f9a6fda56bdb6b23d85`.

The package audit rejects disc images, BIOS files, emulator runtimes, memory
cards, raw XA/STR sectors, private-cache paths, and symlinks. Both package trees
passed and contain the campaign schema, bridge contract, and source-clean
research report. Imported art/data remain in the user's private cache and are
absent from both archives.

The Windows export is structurally complete but its C++ helpers still require a
native Windows build, and New Game through Continue must still be exercised on
a physical Windows 10/11 x64 PC. The macOS app is ad-hoc signed and not
notarized.

## Explicitly open parity work

The shipped campaign graph, starter deck, seed handoff, opponent AI, and rank
thresholds are deterministic native approximations, not reconstructed retail
routines. The immediate campaign-parity gate is a controlled exact-disc trace
through New Game confirmation, name/deck generation, the first controllable
scene, every Simon choice, win/loss/retry/reward edges, and the earliest retail
save/reload mutation.

Fusion input, defense position, terrain, equipment, rituals, spells/traps,
retail AI/rank parity, deck builder/shop, full campaign/story state, PS1 save
bytes, FMV/XA/audio, animations, and native 3D summons also remain open. The
original runtime remains the behavioral oracle until each path passes
action-by-action differential tests.

Visual parity remains screen-specific. The exact supported disc has directly
established the title and main-menu topology, while the first duel composition
uses a [public IGDB-hosted retail screenshot](https://images.igdb.com/igdb/image/upload/t_screenshot_big/misasycq6mqvhoc1qtvg.jpg)
only as a layout hypothesis. Before the duel/card UI can be called 1:1, the
supported disc must be captured in controlled target states and its frame,
back, icon, font, cursor, panel, board, animation, and timing data must be traced
from CD reads through RAM/VRAM and emitted only into a new private cache.
