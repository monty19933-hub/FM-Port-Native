# USA retail UI and card presentation v0.4 contract

Status: source-clean evidence report, 2026-07-18. This document contains no
retail screenshots, artwork, fonts, executable bytes, audio, or dialogue. Local
paths identify private, temporary evidence only; none of those files may be
committed or packaged.

## Result

Version 0.4 can begin a native retail-faithful UI pass, but the evidence does
not yet support a blanket claim of pixel-perfect or complete 1:1 parity.

- The supported USA disc has been directly observed through the title screen
  and main menu. Their screen structure, action order, initial selection, and
  broad presentation are suitable for an exact-disc-backed native
  reconstruction.
- The private importer cache has complete, verified metadata and two decoded
  illustration crops for each of the 722 retail cards. Those assets can be
  loaded at runtime from the user's cache and presented without an emulator.
- The cache does **not** contain the retail card face, card back, icons, UI
  atlas, font, duel board, or summon models. A card assembled from native
  panels plus exact metadata and illustration art is therefore a provisional
  reconstruction, not a decoded complete retail card.
- No exact-disc duel or card-screen capture has been established in this
  workspace. Public screenshots can guide the first native composition, but
  they remain reference-only until each state is reproduced and measured on
  the exact supported disc.

The v0.4 UI should expose this boundary honestly: `EXACT DISC` for the observed
title/menu behavior, `EXACT CACHE` for decoded card content, and `PROVISIONAL`
for untraced layout or presentation. Native Mode must continue to launch
directly; screenshots and emulator output are oracle evidence, never runtime
dependencies.

## Evidence vocabulary

| Status | Meaning |
| --- | --- |
| `exact_disc_observed` | Directly observed while running the supported USA BIN/CUE. |
| `exact_cache_decoded` | Reproduced from the supported disc by the importer and verified against its versioned private-cache manifest. |
| `public_visual_reference_only` | A public image provides useful layout vocabulary, but its revision, capture settings, timing, and source-disc identity are not verified. |
| `provisional_native` | Independently rendered native behavior that combines verified content with an unverified layout or interaction. |
| `untraced` | Evidence is insufficient to make a parity claim. |

Evidence does not transfer between screens. For example, an exact title-screen
capture does not establish the menu's animation timing, and a decoded card
illustration does not establish the surrounding retail card frame.

## Supported source identity

This contract applies only to the initial supported profile:

| Property | Required value |
| --- | --- |
| Profile | `usa-slus-01411-v1` |
| Executable | `SLUS_014.11` |
| Track format | `MODE2/2352` |
| BIN SHA-256 | `6e22494a45bf50fa2d239cd3819a57163a5f9b91e0365babc3e101509b5c3a7c` |
| Extracted executable SHA-256 | `84a54ed74f3d0edd6d81380839f7e4ef5bfb21ecea18be9a062bd6bfa5a45c88` |

The source BIN/CUE remains immutable. UI work may read the versioned private
cache, but must never patch the disc or turn an oracle screenshot into a game
asset.

## Exact-disc title and main-menu observations

### Title screen

The exact supported disc was observed displaying a centered title composition
over a pale gray/white hieroglyphic field:

- the large red-and-gold title mark and Millennium Eye occupy the upper and
  middle portion of the frame;
- the red/orange subtitle sits below the main title mark;
- a green/yellow italic start prompt appears below the subtitle;
- the copyright line is centered near the bottom edge.

This establishes topology, layering, approximate proportions, color families,
and the presence of the start prompt. It does not yet establish the source
texture records, exact glyph metrics, palette animation, blink cadence, fade
curves, or per-frame timing.

### Main menu

The exact supported disc was observed with the title composition dimmed behind
a centered vertical stack containing, in order:

1. `NEW GAME`
2. `LOAD`
3. `2P DUEL`
4. `TRADE`
5. `OPTION`

`NEW GAME` is the initial selection. The selected entry has a bright luminous
green interior, bright text, and a layered multicolor border. Unselected
entries have dark translucent interiors, fine olive/gold borders, and pale
italic text. The underlying copyright line remains visible. These observations
establish initial state and broad visual hierarchy, but not selection motion,
repeat delay, confirmation cadence, border animation, sound timing, or the
exact retail typeface.

### Private temporary references

These paths are trace notes, not project resources. They may disappear when
temporary storage is cleared and must not be copied into the repository or a
release:

| Private path | Evidence use | Notes |
| --- | --- | --- |
| `/tmp/fm-existing-oracle-hd-later-from-session.png` | Clean exact-disc title reference | Desktop capture, 1979x1280; SHA-256 `7cf5f3df8d13dbb9b6d7184c21a6827442baebddd7d768725ea1f977331920d2`. Window/output scaling means these are not native PS1 pixel dimensions. |
| `/tmp/fm-existing-oracle-title-from-session.png` | Exact-disc title corroboration only | Contains macOS app-switcher chrome; do not use for measurements. |
| `/tmp/fm-existing-oracle.wSb93S/29-call_bdQXtkyXi7xlWoUmRkAuyJtf.jpg` | Exact-disc main-menu reference | 879x748 desktop/window capture with an approximately 879x720 game viewport; exclude window chrome from comparisons. |
| `/tmp/fm-existing-oracle.wSb93S/contact-sheet.jpg` | Exact-disc boot/title/menu sequence index | 1760x2093; SHA-256 `bdc08f33ad7263a669ff9c10ea94df1ae98f8331c03f655397ddc064243c80de`. Use only to locate a state, never as a texture source. |

Before a release gate, replace desktop-level measurement with reproducible raw
game-output captures at a fixed original profile. Preserve the capture route,
input sequence, frame number, core/emulator version, aspect mode, and source
hash next to the private trace.

## Exact private-cache card content

The verified private cache currently provides:

| Content | Verified result | Source status |
| --- | --- | --- |
| Card catalog | 722 definitions | `exact_cache_decoded` |
| Full illustration crop | 722 PNG files, 102x96 RGBA | `exact_cache_decoded` |
| Thumbnail illustration crop | 722 PNG files, 40x32 RGBA | `exact_cache_decoded` |
| Metadata | Retail ID, name, line-broken description, ATK, DEF, level, type, attribute, guardian stars, cost, and optional password | `exact_cache_decoded` |
| Password coverage | 698 values and 24 null entries | `exact_cache_decoded` |
| Types | 24 represented values | `exact_cache_decoded` |
| Attributes | IDs 0-5 represented as Light through Wind; packed 6/7 remain unavailable | `exact_cache_decoded` with unavailable values preserved |
| Guardian stars | `None` plus ten named values | `exact_cache_decoded` |

The full and thumbnail sets have no missing IDs, unsafe paths, duplicate IDs,
manifest mismatches, or transparent pixels. Although the PNG container is
RGBA, the importer expands PSX RGB555 color and currently writes alpha as 255.
The art must therefore be treated as an opaque illustration crop, not as a
premultiplied or cut-out sprite.

Relevant verified private-cache identities are:

- `assets_manifest.json` SHA-256
  `99999c79ce6dcea36ecfb6c2dfa14b339f31bd7c489ede77248d1210d4310169`;
- `cards.json` SHA-256
  `6c0bd5b5161a793448c46e5b79299c47809134b60c34652c95946c8081c673dd`;
- `native_content.json` SHA-256
  `bb7150bcac85ab685c076dd4a8100f1913ffb2c13244f451879954e69f02ef53`.

The cache is intentionally user-private. The application may load these files
at runtime after profile/hash verification; installers, archives, tests, and
the repository must not contain them.

### What is not decoded

No evidence in the current cache establishes a retail copy of any of the
following:

- complete card-face frame or card back;
- monster, magic, or trap category frame textures;
- type, attribute, guardian-star, level-star, ATK, or DEF icons;
- retail UI atlas, panel textures, stone/hieroglyph strips, cursors, or arrows;
- retail fonts or glyph-width tables;
- duel field textures, character portraits, or 3D summon assets.

Native-drawn substitutes for these pieces must be classified
`provisional_native` until an exact-disc CD/RAM/VRAM trace identifies their
source records and the importer emits them into a new versioned private cache.

## Duel and card presentation references

There is currently no exact-disc duel/card capture in the research set. The
following public images may be used only to form testable layout hypotheses:

| Public reference | Visible presentation hypothesis | Status |
| --- | --- | --- |
| [IGDB duel view](https://images.igdb.com/igdb/image/upload/t_screenshot_big/misasycq6mqvhoc1qtvg.jpg) | Black surround; perspective gold-toned field; boxed field indicator; stacked COM/YOU LP and deck counters; five-card hand; category-colored card frames; selected-card pointer; stone/hieroglyph information strip with name, combat values, and guardian-star information. | `public_visual_reference_only` |
| [IGDB summon/card view](https://images.igdb.com/igdb/image/upload/t_screenshot_big/scbuft.jpg) | Large complete card face beside a 3D summon stage; gold monster frame, level indicators, art and data region; bottom stone/hieroglyph strip and navigation marker. | `public_visual_reference_only` |

The images are not committed or packaged. Local download paths
`/tmp/fm-retail-ref-1.jpg` and `/tmp/fm-retail-ref-3.jpg` are disposable visual
references only. Their region, revision, emulator settings, crop, scaling, and
capture moment have not been authenticated against the supported image.

The duel reference supports a first composition, not exact dimensions or
behavior. It does not prove empty-field appearance, occupied and face-down
slots, selection order, card tilt, field scroll, input timing, fusion
selection, guardian-star selection, defense position, spell/trap states,
battle transitions, damage presentation, result screens, rank, or reward
screens. The summon reference does not decode a card face, model, animation,
camera, lighting, or timing.

Story/dialogue screenshots are deliberately excluded from this contract. No
retail dialogue needs to be copied to establish UI structure.

## Implementable v0.4 native contract

### Original presentation profile

The first pass should preserve an aspect-safe 4:3 game canvas and integer or
pixel-snapped placement within the host window. Decode-sized card art uses
nearest-neighbor filtering at integer scale. Fractional host-window scaling
may letterbox, but must not stretch the game canvas or alter layout logic.

The title/main menu may implement the exact observed topology now:

- title layers and start prompt in their observed order;
- a dimmed title backdrop when the menu is open;
- the exact five actions in the observed order;
- `NEW GAME` selected on entry;
- selected and unselected states with the observed color hierarchy;
- deterministic keyboard/controller navigation and confirmation;
- a source-status marker available in development/research builds.

Until the title textures, menu atlas, and font are decoded from the user's disc,
use independently rendered geometry and typography. Describe the result as a
"retail-faithful native reconstruction," not a pixel-perfect asset match.

The first card component may combine exact cache content with independent
native framing:

- use `retail:NNNN` as the stable identity and read all displayed retail values
  from the loaded content contract;
- use the 102x96 crop for a focused detail/card view and the 40x32 crop where
  the retail-sized hand or list layout requires a thumbnail;
- keep original decoded pixels selectable and unfiltered at all times;
- preserve importer-provided description line breaks when a retail-style
  information panel is requested;
- distinguish monster, magic, and trap families with native colors, while
  marking the framing as provisional;
- show missing/unavailable metadata honestly rather than inventing a retail
  symbol or value;
- never bake decoded art into `.pck`, application resources, screenshots,
  golden images, or release archives.

The first duel composition may implement the publicly observed high-level
regions: black surround, perspective field, counter cluster, five-card hand,
selection pointer, and lower information strip. Every dimension, texture,
animation, input cadence, and state transition remains provisional until an
exact-disc capture and trace promotes it.

### Faithful HD profile

HD presentation is an opt-in transform of the same native state, not a second
gameplay implementation. It may scale panels, replace independent native
vector edges, and load locally generated higher-resolution illustration
caches. It must preserve the 4:3-safe composition unless a separately tested
aspect-safe layout is enabled, and Original decoded art must remain selectable.
HD filtering, redraws, or animation cannot change card selection, RNG, legal
actions, duel timing, or results.

## Explicit untraced boundaries

The following are outside a v0.4 parity claim until independently traced on the
supported disc:

- title and menu source textures, palettes, font, glyph metrics, fades, prompt
  blink, selection animation, input repeat, and audio timing;
- every menu reached through `NEW GAME`, `LOAD`, `2P DUEL`, `TRADE`, and
  `OPTION`;
- card back, complete card faces, icons, cursors, panel atlases, and retail text
  rasterization;
- Library, Build Deck, card shop/password, duelist selection, result, rank,
  reward, save, and load presentation;
- every duel hand/field state, placement rule, viewpoint transition, effect,
  fusion/equip/ritual/spell/trap prompt, and battle animation;
- story portraits, dialogue boxes, name entry, map/location UI, and their
  timing;
- `MODEL.MRG` models, summon stages, cameras, animation commands, lighting, and
  texture upload formats;
- PS1 memory-card presentation and save-result messages.

The existing deterministic native gameplay remains useful underneath this UI,
but a visually similar screen cannot promote unresolved gameplay, campaign, or
save behavior to retail parity.

## Promotion and acceptance gates

Promote one screen or component at a time. A screen reaches
`exact_disc_observed` or an asset reaches `exact_cache_decoded` only when its
own evidence satisfies the applicable gate:

1. Verify the source profile and BIN hash before launching the oracle.
2. Enter the target state through a written input route using a fresh private
   memory card when state could affect presentation.
3. Capture raw game output with window chrome, desktop overlays, shaders,
   widescreen hacks, texture replacement, and post-processing disabled.
4. Record emulator/core version, renderer, aspect setting, frame number,
   controller inputs, and state identifiers next to the ignored private trace.
5. Repeat the route and confirm stable topology; separately record animations
   and timing rather than averaging different frames.
6. Trace retail textures and glyph data from CD read to RAM/VRAM upload before
   extending the importer. Record offsets, sizes, palettes, consumers, and
   hashes, not copied bytes, in source control.
7. Emit newly decoded retail assets only into a new versioned private cache,
   with profile and source hashes. Never migrate them into repository fixtures.
8. Compare the native Original profile against exact-disc captures at a fixed
   canvas size. Test layout, pixel positions, palette/color conversion,
   transparency, layering, state changes, and frame cadence independently.
9. Add deterministic input tests for every observed selection and transition.
   A screenshot alone is not interaction parity.
10. Retain `PROVISIONAL` labels for every layout, icon, font, state, or timing
    property that has not passed its own gate.

The retail runtime remains the oracle. Public images can nominate the next
trace target, but cannot close an acceptance gate.

## Public visual sources

- [IGDB-hosted Forbidden Memories duel screenshot](https://images.igdb.com/igdb/image/upload/t_screenshot_big/misasycq6mqvhoc1qtvg.jpg), discovered through public Novogamer/IGDB indexing; visual reference only.
- [IGDB-hosted Forbidden Memories summon/card screenshot](https://images.igdb.com/igdb/image/upload/t_screenshot_big/scbuft.jpg); visual reference only.

