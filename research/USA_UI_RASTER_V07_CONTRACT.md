# USA title and main-menu raster correction

Evidence date: 2026-10-26. All source textures, GPU traces, reference frames,
and generated images remain in private local storage. The source BIN is the
locked `SLUS_014.11` image with SHA-256
`6e22494a45bf50fa2d239cd3819a57163a5f9b91e0365babc3e101509b5c3a7c`.

## Verified result

Fresh GPU captures from the exact disc exposed errors in the earlier visual
reconstruction. The corrected Godot renderer reproduces the raw 320x240 title
at the captured prompt shade and all five settled main-menu selections with **zero
different RGB channels across all 76,800 pixels** compared with their original
VRAM framebuffers. Actual Godot OpenGL-on-Metal render targets were read back
for this comparison; a separate Python model was only used to investigate the
integer raster rules.

This supersedes the v0.6 claim that a 299-pixel horizontal squeeze and two
eight-row masks belonged to the game. Those values reproduced the old oracle's
display framing. The fresh GP1 stream spans horizontal clocks 600..3160 at
eight clocks per pixel and vertical lines 16..256, establishing a full
320x240 game image. Window letterboxing now happens after this framebuffer is
composed, and mouse coordinates are inverted through the same fitted frame.

## Private evidence identities

Oracle: official DuckStation `0.1-12080-g9cb25f7e9`, software renderer,
native resolution, no enhancements, uncropped output. DuckStation is used only
as a developer reference and is absent from native packages.

| Capture | Decompressed GPU dump SHA-256 |
| --- | --- |
| Title, `2026-10-26-17-49-12` | `67c0139ccf7610a2971321be65ce7303b8612cf99bcef4ebe3479fa61e2c7937` |
| NEW GAME menu, `2026-10-26-17-49-19` | `3f7a2a2033e75f9c7fc525f521734f1aebffe1ff006fd4b6d5697da8770101a4` |
| LOAD menu, `2026-10-26-17-53-50` | `f5b846b9f9034a38511b04e02957da668891ed166993fb352162b6274577d268` |
| 2P DUEL menu, `2026-10-26-17-53-55` | `6a877a0202b8b3ae889ecbb156b56ec5af52dfa1889bd3aaa94922be6a3b0c8a` |
| TRADE menu, `2026-10-26-17-54-00` | `9488f6a69116e19214018c2d3e25b9750628748a7d1d5648b59d4d1494d7b3cf` |
| OPTION menu, `2026-10-26-17-54-04` | `c562e7c1cb1ef2fa4e7ee49010f6d28e123d1877cd106d2024b8630b08ef2fd5` |
| Title 359-frame pulse, `2026-10-26-17-55-53` | `20cb29a707a20af5cfa135ca349ddafd7641f66613f35c1ebb7fcd6e5324703b` |

The title Godot raw-frame PNG SHA-256 is
`cf63168fd465c4004960a5d73dffbe617f8f02a78c1298a874ae0da3780d5256`;
the NEW GAME menu PNG SHA-256 is
`d28caea8b678c08612ebfe465856128f2a340ec4e64438d5ee3f23e46f5c7c7d`.
PNG encoding can differ between tools; equality was measured on decoded RGB,
not by assuming identical file hashes.

## Corrected rendering

The five background FT4 quads cover 64x240 destination pixels with endpoint
UV spans of 63x239. Drawing them as ordinary cropped sprites was wrong. The
native base compositor now uses 12-bit affine stepping, a half-texel starting
offset, and the captured triangle split. U advances by 4032/4096; V advances
by 4078/4096. The lower triangle's V anchor contributes the 224-unit remainder
from `239*4096 - 240*4078`. This small distinction fixes the last 67 mismatched
background pixels after ordinary nearest-neighbor sampling was corrected.

Draw mode enables dithering. The modulated background quads use the console's
4x4 dither matrix and five-bit channels. The following Gouraud quad subtracts
its quantized gradient before logo and copyright sprites are drawn. Sprite
modulation happens in five-bit color, and the final RGB555 output expands to
eight bits by bit replication. The decoded PNG transport remains unchanged;
the renderer converts back to the source's five-bit values before arithmetic.

The menu then draws one flat `GP0 0x2A808080` quad in subtractive mode
(`GP0 E1 = 0x0240`) over the completed title, including copyright. This packet
starts at dump offset `0x100352`. It subtracts 16 from each five-bit channel;
it does not use the earlier invented alpha bands or a separate 30-percent
copyright tint. Menu labels are drawn afterward at their raw coordinates.

The new trace also replaces guessed TRADE tail strips with its actual three
8-row sprites: `(140,150,16,8) <- (112,56)`,
`(156,150,16,8) <- (112,120)`, and `(172,150,8,8) <- (120,0)`.

The compositor generates its base texture from the user's verified private
pages each time the screen is built. It contains no captured framebuffer,
retail pixels, or embedded font in source. No gameplay, importer contract,
save format, or content hash changes are required.

## Input and display checks

Title and menu fit a centered 4:3 framebuffer inside landscape, portrait, and
wide windows, with nearest-neighbor filtering. Their minimum layout is 320x240
rather than a hard-coded 640x480 or 960x720 stage. Focused keyboard and
controller events share the same handlers; controller Start now advances the
title and confirms menu selection. The title emits its transition once even
when another confirm event arrives before the old control is freed.

Focused checks covered 320x240, 1440x900, 700x1000, and 3840x2160 control
sizes, centered frame geometry, letterbox rejection, menu hit inversion,
five-bit sprite modulation, controller Start, and single title confirmation.
Godot 4.6.3 source import completed without script errors.

The original top-level menu ignored Circle in the fresh runtime check. The
native controller Cancel/B action now does the same. Escape remains an
explicit desktop-only escape hatch to the development hub.

## Traced title animation

A 359-frame GPU capture records all three prompt sprites at identical shades.
The cycle is 124 frames: shade 128 for 61 frames, descend by two for 32 frames
through 126..64, ascend by two for 31 frames through 66..126, then repeat.
The implementation's formula matches every one of the 359 recorded shade
values after phase alignment (capture begins 20 frames into the cycle).
Presentation runs at the NTSC timing `53693175 / (3413 * 263)` Hz; VSync
timestamps independently measure 59.81732796 Hz. This animation clock does not
affect gameplay outcomes. All 33 shade textures are prepared once from the
private 128x32 prompt region using integer RGB555 modulation.

The native screen starts at the full-bright plateau. The exact phase on entry
from the uncaptured title fade-in is not yet established. This is a matched
steady-state cycle, not a claim that the startup sequence is complete.

## Reproduce the pixel comparison

Use Godot 4.6.3 with a real renderer, not `--headless`. The capture harness
requires an absolute private output directory outside the source project:

```sh
FM_IMPORT_CACHE="/path/to/private/retail-cache-v1" Godot --path app \
  --script res://tests/retail_frame_capture.gd -- \
  --output-dir=/private/tmp/fm-retail-frames
python3 scripts/compare_gpu_frame.py \
  --dump "/path/to/private/settled-new-game.psxgpu.zst" \
  --native /private/tmp/fm-retail-frames/menu-new_game.png
```

The comparator requires Pillow, plus `zstd` for compressed dumps. It reads the
dump's initial VRAM and active display origin, expands RGB555 by bit
replication, and compares every RGB channel. It exits nonzero on a mismatch
or unsupported container/mode. GPU traces and native PNGs stay private.

The new harness was executed on macOS Apple Silicon using OpenGL-on-Metal.
All six comparisons returned `match: true`, zero differing pixels, and
zero mean/max error. Stable SHA-256 values over decoded 320x240 RGB bytes:

| Frame | RGB pixel SHA-256 |
| --- | --- |
| Title, shade 128 | `cc2463b88bfcdfe5edd2783fd4eaa1abb3a90b1f5f95c73ea65b20186983dde8` |
| NEW GAME | `b779785afd7d3767603d002fc4216992deac112e07b8c03610f88f3fcfc40fae` |
| LOAD | `25b9348f608819d71cf8cd880ff1dec1b363f787cf92093ed87877b3a3c82d83` |
| 2P DUEL | `08e891107268670eb348ed3a6198a63bdf1bf3ada414dcb7739f8ad639a625b0` |
| TRADE | `3ec37aeb899b5f24e0192232e2411c1ee090d84454e91d57d8c1bbb1b8e26cbb` |
| OPTION | `de134aaeaa2158420c197c2ed209dec108cf12f58f448ea75d44ed9bfc206b5c` |

## Remaining boundaries

The static title comparison uses prompt shade `0x80`, exactly as captured.
The default native title now animates the traced pulse instead of freezing
the earlier `0x50` phase. Title/menu transitions, held-input repeat cadence,
selection animation, and audio timing remain untraced. Holding Down for 1.4
seconds visibly repeated navigation, but its frame-level cadence was not
recorded and is not claimed. These results do not imply parity for campaign,
duels, shop, save/load, other screens, or physical Windows rendering.

Primary format and hardware references:

- [PS1 GPU dump format](https://github.com/ps1dev/standards/blob/main/GPUDUMP.md)
- [PS1 GPU rendering attributes and raster rules](https://psx-spx.consoledev.net/graphicsprocessingunitgpu/)
