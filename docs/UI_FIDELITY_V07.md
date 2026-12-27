# v0.7.0 native fidelity correction — 2026-10-26

This pass replaces incorrect presentation assumptions with fresh evidence from
the supported USA disc. It is not full-game parity or release acceptance.
The application still executes independently written Godot/C++ code, without
an emulator, BIOS, or generated retail executable in its runtime path.

## Corrected

- Removed the old 299-pixel horizontal squeeze and eight-row black masks.
  Those reproduced emulator display framing, not the game's 320x240 output.
- Reconstructed title background FT4 texture interpolation, PS1 dithering,
  RGB555 quantization, copyright draw order, and main-menu subtractive dimming.
- Corrected the discontiguous TRADE label fragments and all five menu states.
- Added the real name-entry background, large alphabet, orange arrows/END,
  six-slot name buffer, red caret, additive green cursor, and opening prompt.
  This uses an additive, hash-locked private cache extension, not a screenshot.
- NEW GAME enters that native name screen. Confirming END starts the existing
  native campaign; replacing an existing profile still requires confirmation.
  Canceling replacement preserves the save and resumes name editing.
- Preserved the illustration proportions of all 722 card artworks and
  thumbnails; replaced host-font card text with the imported retail bitmap
  font; fixed selection geometry and guardian metadata normalization.
- Kept each traced screen at 4:3 with nearest-neighbor scaling and letterboxing
  in wide, portrait, and small windows. Mouse coordinates use the fitted frame.
- Windows packages now contain both x64 native helpers. Windows paths/arguments
  support Unicode and save replacement does not delete the old save on failure.
- Test settings, logs, and saves are isolated from normal player files.

## Evidence and reproducibility

The original disc BIN remains locked to
`6e22494a45bf50fa2d239cd3819a57163a5f9b91e0365babc3e101509b5c3a7c`.
The CUE hash is
`72467fb3a7ea6053a1925e33b7be716a95f4e99ebb7c66a767b1a551d8bd3dda`.

Fresh GPU-command captures were taken in an isolated, unmodified DuckStation
copy with software rendering, native resolution, no PGXP, and no true color.
The emulator is a development oracle only and is not bundled. Comparisons use
raw displayed VRAM, never the scaled emulator-window screenshot.

| Screen/state | Evidence boundary |
| --- | --- |
| Title | Native OpenGL raw frame equals original at matched PUSH START shade; static geometry/color proof is separate from timing |
| NEW GAME, LOAD, 2P DUEL, TRADE, OPTION | Each settled native OpenGL frame has zero differing pixels/channels over 320x240 |
| Name-entry opening prompt | Zero differing pixels/channels; frozen prompt-arrow animation phase |
| Blank name editor, selected A | Zero differing pixels/channels including cursor blending and dither |
| Cards | Exact disc artwork and bitmap glyphs, complete 722-card checks; surrounding card-frame geometry remains provisional |

The source-clean comparison utility is `scripts/compare_gpu_frame.py` (Pillow
and zstd). It accepts `--dump` with a private v1 GPU dump and `--native` with a raw native PNG, reports
hashes and pixel errors, and exits nonzero on any difference. The name screen
also has regression hashes in `app/tests/retail_name_entry_smoke.gd`:

- Prompt RGBA8: `b6af9348209fdfdefdbe5cf748bc97a0920aa09f39b447146ae6dd151ed1864f`
- Editor RGBA8: `e547cc2be9daf6540dc58bf297c1e7b60edaa3d44403e39c532a2fc9e864ce92`

Private captures and comparison outputs are stored locally at
`~/Library/Application Support/FM Port/research/2026-10-26-ui-v07/`.
They must not be added to the repository or distributable packages.

The v1 cache is unchanged. The v2 name-entry extension adds four pages and a
manifest with SHA-256
`41645f368f7682cbd903d386ea17600811fd1060d5c1db4b08487a96a831d6b7`.
Missing or modified v2 assets disable that screen while retaining valid v1
screens. Source offsets and provenance are in
`components/fmimport/docs/RETAIL_UI_V2_CONTRACT.md`.

## Still not 1:1

The following are open work, not hidden behind the exact front-end captures:

- Full original campaign, dialogue/state sequence, decks, AI, ranks, and drops.
- Original duel board, card-frame/chrome geometry, deck/shop screens, and all
  remaining in-game UI. The developer hub deliberately remains a utility UI.
- Complete menu/name transitions, every input-navigation/repeat case, all
  animation phases, sound effects, music, XA/FMV timing, and original 3D.
- Native 2P DUEL, TRADE, and OPTION actions. Their current notices are explicit.
- Physical Windows 10/11 testing, Intel Mac execution, controller playthrough,
  full campaign completion, and long-run acceptance. A cross-built PE or a
  Universal 2 binary is not runtime proof on those machines.

The known native six-slot behavior is traced: input replaces the selected slot,
advances up to slot six, and further input replaces slot six. Circle moves the
caret left without deleting; Start selects END. Mouse selection and Escape to
the main menu are desktop conveniences, not claims about PS1 input behavior.
