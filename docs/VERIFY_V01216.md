# Native 0.12.16 — local verification, 2026-12-13

[Controls](NATIVE_V012.md) • [Previous build](VERIFY_V01215.md)

Private USA software reference, same firmware caveat as NATIVE_V011.md.
The native game never loads a reference player or a state snapshot.
The tests use an isolated profile. Source image and game saves are read only.

## Cameras and stage

- Two controlled series: vary attacker against 009 and vary defender
  against 558. The 621 cards on each side have both close-up and
  transition data. 394,628 32-byte records (nine Q12 basis components,
  three translations, eight lighting bytes). SHA-256 of all decompressed
  records in MODEL order: 89bd4aee5313f0984de50af7db8c3be3c25f2159c26300f6a982bd6bdcb1f59b.
  All 621 first contacts agree with the timing table, including 273 and
  637 at 439 ticks. These are observed parameters and not 385,641
  independently captured fights. Combinations splice paths, and the
  first attack still assumes the reference target's position.
- SU.MRG 0x7e000: rigid stage mesh, projected from the original vertices,
  normals, face groups, UVs, lighting, texture window and palette.
  352 textured faces and four 16-point horizon rings. Sort opaque groups
  by quantized depth and reverse insertion order. When given the same
  tint and initial torch phase, 27 stage images match an independent
  raster of the reference GPU stage commands, 2,073,600 pixels. This is
  a test of projection vs the reference draw list, not 27 identical
  complete VRAM frames. The live renderer also cycles three torch cells.
- The eight-triangle shadow uses active joint centres with card offsets
  and bounded projected radii. The PS1 additionally rate-limits changes
  in joint extents; rapid motion can change a shadow's edge. For
  reproducible seeking, this renderer uses instantaneous dimensions.
- Twelve controlled comparisons against alternating original RGB555
  buffers: cards 001, 002 and 003 at two summon points, both banks.
  After matching phase, 19–719 differing pixels per 76,800. These are
  samples, not a full animation equality or real-time performance test.

## First-strike effects

The first contact survey includes 462 IDs with supported on-screen
effects. It covers 126,104 flat and 453,246 shaded textured quads
and 261,519 spark segments. These keys carry coordinates, texture
selectors and vertex colours, not artwork. MODEL and SU texture pages
and palettes are still required from the user's own cache. Of the rest,
134 produced none of the selected primitives, 25 had no supported
visible primitives after filtering. Unsupported does not mean no effect.
The effect layer order relative to the meshes, framebuffer distortion,
some particles, counterattacks, reaction loops and victory shots
are not all faithful. The two complete measured pairs retain their own
specialized paths. See monster_smoke.gd for the digest and skip checks.

## Checks

Source FM_FULL_STORY=1 passed, then particles added and monster_smoke
rerun. On the final packaged Mac build: self-test, 39 CPU opponents
(1,057 actions), 30-win bridge route through identical reload. Exported
PCK tests: 101 duel frames, 30 inventory frames, 278 map steps, 621
models, 394,628 camera records, all 462 effect-table digests combined,
Studio campaign (32 wins), early and late rescue routes (38/36 wins,
100/109 scenes, 76 moves, nine shops each). Routes use an assisted deck
and skip animations. They don't establish unassisted or 1:1 acceptance.

Private preview: 1,111 frames, 37.146 s, 1280×960 nearest scaling,
offline music 42 and 30 audio cues, 44.1 kHz stereo. Cards 035 vs 082,
037 vs 062 through the approach to first contact (second lead-in cut).
This isn't an original console recording or a test of runtime frame pacing.

Both Mac signatures and both archives checked. Windows x64 build only
statically checked. ZIP SHA-256:

- macOS a3a82256c582bcfc21ebaef85aef07567caca6c5e96fcc562392e055dd76e3a6
- Windows 663ca43a02ac1e49c0cbed7c954032e2ca6b3f91d0be0ce1088306ccb2631b9e
