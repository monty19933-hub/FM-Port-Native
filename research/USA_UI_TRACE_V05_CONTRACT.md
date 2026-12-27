# USA retail UI trace v0.5 contract

Status: source-clean implementation evidence, 2026-07-18. This document
contains no retail image, font, dialogue, audio, executable, or disc bytes.
Every decoded presentation asset named below is generated locally into the
user's private cache and is forbidden from source and release packages.

## Result

The first native retail presentation slice no longer relies on a visual
approximation. The supported USA title and story-dialogue overlay have direct
GPU-command evidence tying their texture pages, CLUTs, UVs, screen coordinates,
draw order, and native 320x240 canvas back to exact source ranges in the
user-owned disc image.

The implementation deliberately separates three claims:

- `source_exact_page`: packed pixels and RGB555/STP palettes are decoded from
  a proven disc-file offset and verified by SHA-256;
- `gpu_traced_layout`: draw mode, destination rectangle, UV rectangle, CLUT,
  ordering, and modulation were captured from the supported retail runtime;
- `screen_exact`: every required source page and traced layout element for a
  named screen is present and verified.

No other screen inherits one of these claims by resemblance. In particular,
the main menu, full card face/back, duel board, deck builder, card shop, and
campaign scene composition remain untraced until each receives its own GPU
capture.

## Locked source

| Property | Value |
| --- | --- |
| Disc executable | `SLUS_014.11` |
| Track | `MODE2/2352` |
| BIN SHA-256 | `6e22494a45bf50fa2d239cd3819a57163a5f9b91e0365babc3e101509b5c3a7c` |
| UI profile | `usa-slus-01411-retail-ui-v1` |
| UI schema | `fm.retail-ui-cache.v1` |

The source BIN/CUE is hashed before and after the UI-cache operation and remains
read-only.

## Private cache contract

`fm-import upgrade-ui` creates an independent additive extension:

```text
retail-cache-v1/
  presentation/
    retail-ui-v1/
      manifest.json
      pages/*.png
```

`fm-import verify-ui` regenerates the deterministic expectations from the
locked disc source and rejects a missing, changed, additional, or symlinked
file. The UI extension does not change the 19-file gameplay cache, its 1,444
card images, `native_content.json`, or save/replay compatibility hash.

The initial shared-page set proves:

- the P4 story-frame page with both runtime CLUTs;
- the P4 retail bitmap-font page and its runtime CLUT;
- the P4 shared HUD/icon page and prompt CLUT.

The title set additionally proves:

- the P4 hieroglyph background page and its CLUT;
- the reassembled P8 title/logo index page;
- the logo, copyright, and Push Start P8 CLUTs.

PNG is only the private decoded transport. Raw palette entries and source
provenance remain in the manifest so future renderers do not mistake PNG alpha
for complete PS1 STP/semitransparency behavior.

## Exact title trace

The title trace establishes a 320x240 logical viewport and two physical
320x240 framebuffers. It records:

- five background quads that tile one 256x240 hieroglyph page across 320
  pixels;
- the intervening GP0 Gouraud quad using ABR2/subtractive blending;
- seven logo sprites;
- three copyright sprites;
- three Push Start sprites;
- the first observed prompt modulation and its next-frame change.

The native player executes those rectangles in the traced order. It selects
the exact title only when all four title page variants pass the private-cache
hash and dimension checks. A missing or altered page fails closed to the native
setup/development hub; the player does not substitute a handmade logo or
nearby texture.

The subtractive fade is represented as a separate blend layer between the
background and title sprites, matching the captured ordering. Pixel-level
differential snapshots remain a release gate because host-canvas rounding and
PS1 five-bit color/dither behavior must still be compared across the complete
frame.

## Exact story-dialogue overlay trace

The story trace establishes:

- eleven frame/interior sprites from two CLUT interpretations of one P4 page;
- 8x12 retail bitmap glyphs at eight-pixel advances and twelve-pixel line
  spacing;
- the exact prompt sprite from the shared UI/icon page;
- a frame origin at native Y 154, text origin at `(16,174)`, and prompt
  destination at `(288,208)`.

The native proof screen supplies only project-authored diagnostic text to the
retail bitmap renderer. Original dialogue is not embedded in source. Campaign
dialogue can use the same control only after a separate private text/story
contract decodes and validates it.

## Evidence handling

GPU dumps and screenshots used for reverse engineering remain private
temporary evidence. Their hashes and packet offsets may be recorded, but the
files themselves must not enter Git or a release archive. The package audit
explicitly rejects private-cache and `presentation/retail-ui-v1` paths.

Primary tooling references:

- [PCSX-Redux](https://github.com/grumpycoders/pcsx-redux) for PS1 runtime and
  GPU tracing workflows;
- [PS1 GPU dump standard](https://github.com/ps1dev/standards/blob/main/GPUDUMP.md)
  for the replayable packet-stream format.

## Remaining parity gates

1. Capture and decode the retail main menu, including selection animation and
   sound timing.
2. Capture full monster, spell, trap, and face-down card states before replacing
   the provisional native card chrome.
3. Capture the duel HUD/field, deck builder, shop, rank/reward, and save screens.
4. Differential-render native and retail frames at 320x240, including PS1
   color quantization, dither, STP, semitransparency, clipping, and prompt
   timing.
5. Repeat the exact-screen lifecycle on Apple Silicon macOS and physical
   Windows x64 before a cross-platform parity claim.

## v0.6 follow-up

The first gate has advanced: the main-menu label atlas is now a source-exact
private-cache decode and the vanilla five-action topology is implemented
natively. Menu rectangles, UV/state sequence, dimming, draw order, animation,
and sound timing are still untraced. The superseding boundary and fresh
private exact-disc observation are recorded in
[`USA_UI_MENU_V06_CONTRACT.md`](USA_UI_MENU_V06_CONTRACT.md).
