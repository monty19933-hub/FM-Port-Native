# USA retail main-menu v0.6 contract

Status: source-clean implementation evidence, 2026-07-19. This document
contains no retail image, font, audio, executable, screenshot, or disc bytes.
Every decoded asset named below is generated locally into the user's private
cache and is forbidden from source and release packages.

## Result

Version 0.6 replaces the native title-to-development-hub transition with the
vanilla five-action main-menu topology:

1. `NEW GAME`
2. `LOAD`
3. `2P DUEL`
4. `TRADE`
5. `OPTION`

`NEW GAME` is selected on entry. The labels are rendered from a deterministic
decode of the retail menu atlas in `SU.MRG`, not from project typography or a
copied screenshot. `NEW GAME` enters native campaign creation and `LOAD`
continues a compatible native campaign save. `2P DUEL`, `TRADE`, and the
vanilla `OPTION` screen remain honest not-implemented boundaries. They do not
open unrelated native features. The modern hub is retained as an explicit
developer/setup fallback.

This milestone intentionally makes two different claims:

- `source_exact_page`: the atlas indices and RGB555/STP CLUT come from locked
  source offsets and the decoded PNG is SHA-256 verified;
- `exact_disc_screenshot_measured_topology`: action order, every settled
  selection state, the raw-to-output transform, centered vertical stack, and a
  dimmed title composition were measured on the exact supported disc.

It does **not** claim `gpu_traced_layout` or `screen_exact` for the menu.
The settled label fragment assemblies and output coordinates are now exact
against the five private reference frames. Title dimming, draw order,
transition and selection animation, input cadence, and sound timing remain
screenshot-measured or provisional until a controlled GPU/audio trace supplies
those facts.

## Locked source and private-cache identity

| Property | Value |
| --- | --- |
| Disc executable | `SLUS_014.11` |
| Track | `MODE2/2352` |
| BIN SHA-256 | `6e22494a45bf50fa2d239cd3819a57163a5f9b91e0365babc3e101509b5c3a7c` |
| UI profile | `usa-slus-01411-retail-ui-v1` |
| UI schema | `fm.retail-ui-cache.v1` |
| UI files/assets | 11 files / 9 PNG assets |
| UI manifest SHA-256 | `f0a179f361ea1c4e17e3927ea1cbfd972c31a3aa45865ca3aac17aad8d3e8efe` |

The source BIN/CUE is hashed around cache operations and remains read-only.
The additive UI extension does not change the base cache, its 1,444 card
images, `native_content.json`, or any gameplay/save/replay compatibility hash.

## Source-exact `SU.MRG` menu atlas

The new private page is `pages/main-menu-labels.png`, asset ID
`main-menu-label-page`. It contains selected and unselected retail label
artwork for the vanilla menu and related native game screens.

| Proven field | Locked value |
| --- | --- |
| Cache source | `files/DATA/SU.MRG` |
| Packed format | PS1 P8 indexed, two sequential `128x256` columns |
| Page offset / length | `0x00000000` / `0x00010000` |
| Raw page SHA-256 | `8ff6800b0847f7c8929abef97b3255bcfaf11c1494bcc8bfd11115ce16a1c5c4` |
| Reassembled index SHA-256 | `c76f51359977c7cad847ff3c954ad855d71e352826e95bd910fe89796f6c736f` |
| CLUT offset / length | `0x00030000` / `0x00000200` |
| CLUT SHA-256 | `a830c7dd2ec7a1e157ef28eb5a95313724c167504347865269a29326cdc1a2c5` |
| Output | `256x256` 8-bit RGBA PNG |
| Output SHA-256 | `4656ec5483e9c90abace40c4471b85bae792d3efd0706923eeab946df0c97cb2` |

The importer reassembles each row by taking 128 bytes from the first stored
column and 128 bytes from the second. It expands little-endian PS1 RGB555/STP
colors deterministically, records all raw palette words in the manifest, maps
raw `0x0000` to transparent, and does not invent PS1 blending in the PNG.

No `layouts/main-menu.json` is emitted. That omission is deliberate: a decoded
atlas does not prove how the retail GPU crops, places, orders, modulates, or
animates it.

## Private exact-disc observation

A fresh isolated oracle run produced software-renderer internal `320x240`
captures for all five settled selection states. The private oracle was an
official DuckStation application copy `0.1-11580-ge7f2f101c`; it is never
bundled with FM Port.

| Selected action | Private screenshot filename | SHA-256 |
| --- | --- | --- |
| `NEW GAME` | `...15-50-36.png` | `3c11bfe6fa29eb007f87ec2df3c9d3394df5ab76616903e3e66224fda3225c98` |
| `LOAD` | `...17-03-22.png` | `6c8fe98cb1df38e37fd8558f89b19a260db6c6e085fa668f8580187e91ab8410` |
| `2P DUEL` | `...17-03-23.png` | `4fa89c927c7fbaf7f4dba1d80bc1857932e04875ee26cd45b476cbbeaa1f1d62` |
| `TRADE` | `...17-03-24.png` | `2305b71c2a037e4713ce3bb18c872bedbe13a1d44a3e6e936fee6411093c195d` |
| `OPTION` | `...17-03-25.png` | `39ff3d214ce8e4b0cd5997051308cd8a27e0ab00080311dcb76745b07673c1db` |

These captures corroborate settled placement, dimmed-title composition, every
selected/unselected label state, and the five-action topology on the locked
disc. They are private measurement/reference images only and must not be copied
into the repository or release. A screenshot is not a GPU command dump: it
cannot by itself promote draw packets, CLUT selection, blending, animation, or
sound timing to traced facts.

The decisive output rule is horizontal-only:

```text
output_x = 10 + raw_x * 299 / 320
output_y = raw_y
```

The completed raw `320x240` composition is resampled once to `(10,0,299,240)`.
Opaque black masks then cover rows `0..7` and `232..239`, leaving the observed
visible aperture `(10,8,299,224)`. The raw center `(160,120)` therefore lands
at the retail axis `(159.5,120)`. A uniform fit was the old centering bug: it
incorrectly moved raw copyright Y `200` to approximately Y `195`.

Screenshot correlation fixes these raw destinations before the single output
transform:

| Action | Selected raw rect | Unselected panel raw rect |
| --- | --- | --- |
| `NEW GAME` | `(108,34,104,32)` | `(112,34,96,32)` |
| `LOAD` | `(124,66,72,32)` | `(128,66,64,32)` |
| `2P DUEL` | `(124,98,72,32)` | `(128,98,64,32)` |
| `TRADE` | `(124,130,72,32)` | `(128,130,64,32)` |
| `OPTION` | `(116,162,88,32)` | `(116,162,88,32)` |

All row starts remain the raw integer cadence `34,66,98,130,162`; no vertical
translation or compression is applied. The current native dim profile still
uses four raw-title bands: alpha `0.55` to `0.70` over Y `0..80`, alpha `0.70`
through Y `137`, a fade to black through Y `163`, then black through Y `240`.
Copyright is drawn after that provisional fade at `0.30` modulation.

Across the five settled states, full-frame SSIM against the private references
is `0.741806`, `0.739310`, `0.739668`, `0.740145`, and `0.737926`. The initial
`NEW GAME` state was `0.487213` before the transform/fragment correction. SSIM
is regression evidence, not a claim that the remaining PS1 blend/dither state
is exact.

## Native implementation boundary

The Godot menu now uses two nearest-neighbour `320x240` framebuffers. The raw
viewport composes the independently GPU-traced title pieces, provisional dim
profile, copyright, and every menu fragment at raw coordinates. The output
viewport resamples that completed texture once across X and applies the two
black row masks. This prevents separate sprites from rounding to different
horizontal edges. Up/down navigation wraps deterministically, and keyboard,
controller, and mouse activation feed the same action IDs. Mouse coordinates
are inverted through the same output transform before testing raw action
hitboxes.

Selected labels use these source-exact fragment assemblies (`destination <-
source`, all in raw coordinates):

| Action | Selected fragment assembly |
| --- | --- |
| `NEW GAME` | `(108,34,104,32) <- (0,160,104,32)` |
| `LOAD` | `(124,66,12,32) <- (0,0,12,32)`; `(136,66,48,32) <- (64,32,48,32)`; `(184,66,12,32) <- (60,0,12,32)` |
| `2P DUEL` | `(124,98,8,32) <- (0,0,8,32)`; `(132,98,56,32) <- (0,64,56,32)`; `(188,98,8,32) <- (64,0,8,32)` |
| `TRADE` | `(124,130,4,32) <- (0,0,4,32)`; `(128,130,64,32) <- (56,64,64,32)`; `(192,130,4,32) <- (68,0,4,32)` |
| `OPTION` | `(116,162,4,32) <- (0,0,4,32)`; `(120,162,80,32) <- (128,64,80,32)`; `(200,162,4,32) <- (156,0,4,32)` |

Unselected `NEW GAME` uses the directly decoded `(128,160,96,32)` source. The
three narrow frames use `(0,32,64,32)`. The wider `OPTION` frame is assembled
as `(116,162,56,32) <- (0,32,56,32)` plus `(172,162,32,32) <-
(160,0,32,32)`. Gray text is reconstructed without a color-conversion shader
from these exact atlas fragments (`destination <- source`, all in raw
coordinates):

| Action | Exact fragment assembly |
| --- | --- |
| `LOAD` | `(136,70,48,24) <- (48,96,48,24)` |
| `2P DUEL` | `(132,102,32,24) <- (96,96,32,24)`; `(164,102,8,24) <- (120,8,8,24)`; `(172,102,16,24) <- (112,32,16,24)` |
| `TRADE` | `(132,134,56,8) <- (0,120,56,8)`; `(132,142,56,8) <- (56,120,56,8)`; seven exact `8x1` tail fragments cover raw `(132,150,56,1)` |
| `OPTION` | `(124,166,40,24) <- (216,24,40,24)`; `(164,166,32,24) <- (208,48,32,24)` |

Each fragment registered at RGB MAE `0.0` against its settled oracle region.
The discontiguous pieces reflect the wrapped/reused retail atlas layout; broad
crops included neighboring labels and caused the old off-center horizontal
spill. The renderer switches complete selected and unselected layers; it does
not darken an entire selected label through modulation.

These fragments, masks, destinations, dim alpha, and layer choices are the
current screenshot-correlated native reconstruction. They remain
screenshot-measured/provisional retail claims until the menu GPU stream
establishes the actual UV/state sequence, draw order, modulation/blending, and
any border or pulse behavior.

The runtime refuses to present the menu as disc-backed unless both the exact
title contract and `main-menu-label-page` pass private-cache verification. A
missing or changed required file fails closed to the native developer/setup
route; it never triggers a handmade retail substitute. The stricter
`fm-import verify-ui` filesystem contract additionally rejects unexpected and
symlinked extension entries.

## Verification contract

For the locked disc, `fm-import upgrade-ui` and `verify-ui` require:

- 19 unchanged base-cache files and 1,444 unchanged card images;
- 11 UI-extension files and nine verified UI PNG assets;
- the unchanged exact title layout SHA-256
  `a56ba1375dfe233124a0696a7a315e51a488008e4fe0ba0631f84d102b8dfc69`;
- the main-menu page, decoded-index, CLUT, PNG, and complete-manifest hashes
  listed above;
- idempotent upgrade behavior and rejection of unexpected existing bytes.

The test contract also asserts that no main-menu layout file is present, so a
screenshot-measured composition cannot accidentally be promoted to an exact
traced screen through schema or documentation drift. Headless UI checks now
lock both `320x240` viewports, the `(10,0,299,240)` output transform, the two
eight-row masks, the raw center mapping, transformed hit targets for all five
actions, and gutter/masked-row rejection at `320x240`, `640x480`, and
`960x720` control sizes. `--capture-menu-index=0..4` supports deterministic
visual regression captures of every settled selection state.

## Remaining parity gates

1. Capture the exact menu GPU stream and promote only verified UVs,
   destinations, CLUT selection, draw order, modulation, blending, and clipping.
2. Trace the title-to-menu transition and animated selection states frame by
   frame, including repeat delay, cursor/border motion, confirmation cadence,
   and return behavior. The five settled states are already captured.
3. Trace XA/SPU sound IDs, channel behavior, and input-to-audio timing for menu
   movement, rejection, and confirmation.
4. Differential-render retail and native menu frames at `320x240`, including
   PS1 five-bit color, dither, STP, semitransparency, and complete animation
   timing.
5. Implement and separately validate `2P DUEL`, `TRADE`, and the vanilla
   `OPTION` screen before enabling those actions.
6. Repeat the lifecycle on Apple Silicon macOS and a physical Windows x64
   machine before making a cross-platform menu-parity claim.

## Asset handling

Private decoded pages, GPU dumps, screenshots, audio captures, and extracted
disc files must never enter Git or a release archive. Source control contains
only decoder code, hashes, layouts whose evidence is explicit, independent
native behavior, and this source-clean contract. The package audit continues
to reject disc images, BIOS files, private-cache paths, raw XA/STR sectors, and
`presentation/retail-ui-v1` content.
