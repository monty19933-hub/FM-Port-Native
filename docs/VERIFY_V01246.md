# 0.12.46 — First blows, labyrinth, reward draws

## 3D impact

[USA reference environment and firmware caveat](VERIFY_V01220.md).
Reference testing uses the supplied image and temporary research states.
The game is native. It reads the originals from the user's private cache.

Use [the targeted checkpoint](VERIFY_V01245.md) with 621 attackers vs 009,
then 558 vs the 620 other defenders. First phase 12 = origin. As in 0.12.45
but include the first strike and the whole reaction up to the counter
turn or the defeat light. For the second set capture 210 ticks; only
the ribbon is used. Include E1-prefixed texture packets 24/26/2C/2E/2F/
34/36/3C/3E (hex), bare 26/36 and opaque textured particles on the
striker's effect pages. **Correction (0.12.47):** E1 + 3E requires 56 bytes including the DMA
header. The 52-byte export truncated the final UV and
zero-filled it. See [recapture](VERIFY_V01247.md). Never substitute the survey rival's halo for another defender.
The draw shown two ticks after the camera belongs to the camera two
ordering-table **swaps** back, including held fields. Model faces at
the divider's near limit are clipped on the directed camera.

Regenerate with research/arena_counter.py TRACE_DIR --strike --apply
and --ribbons --apply (separate runs). As in FMC1, each ID has an
independent zlib stream indexed by a 16-byte record. FMH1 and FMR1 add
a byte of delay per tick at the end of the stream. Bit 7 of the texture
selector marks triangles. Mode bit 2 marks opaque packets except inline
palettes; those use depth bit 14. The old FMC1 counter digest reproduced
without change.

Expanded SHA-256 in card order:

- 621 tracks / 183,708 ticks / 6,318 delayed ticks. 618 have at least one
  non-ambient draw. 7,257,718 non-ambient primitives.
  b32eae002e4ba7f7202574398cf06469a5226f1f18b66d246289b5f46649ac46
- 620 ribbon tracks / 130,184 ticks / 2,354,516 quads.
  614532473cd37188822156164bdb605f1e27260d88364dd353609be0a58127fd

Compare even field 2t+6 after origin, cropped x=14, RGB555.
At ticks 0,16,… before the counter or defeat light: attackers 001, 003,
004, 009, 012, 013, 016, 019, 035, 037, 038, 072, 130, 558, 722 against 009.
352 native resolution() samples at 320×240. 9,370,245 → 188,373 mismatches
out of 27,033,600 pixels (99.303% matched). No relaxed tolerance or
best-frame selection. These are isolated original-vs-native snapshots,
not all matchups. The two dedicated gallery showcases still use their
own timelines. Reconstructed matchups do not have independent particle
positions for every camera. Lens feedback, opaque geometry, dissolution
and lighting still differ on some shots.

For 558 vs 001, 002, 003, 004: same cadence plus tick 75 against 001.
89 frames, 59,135 → 18,349 differences vs the previous extended
particle tracks in this renderer. Tick 75 keeps its full regression
hash. 003 vs 009 at tick 301 changes from 40 to 34 mismatches; the
USA band hash still matches. Only the separate native regression
hash was updated.

## Labyrinth

After the first win the menu at SLUS 1ac341 precedes three additional
choices at 1ac5fa, 1ac630 and 1ac688. Reference script PC 0xeb0f8 minus
0x8000f800. Probe 1ac2f5 (closed mouth), 1ac327, the first menu,
then each junction's dialogue and menu. 22 at the music selector.
Prompt phases 0/0/1/2/1 and selection phases 23/10/60/7. All nine
320×240 RGB8 frames: a971133de89f3d8ba775d492bd06bcdb33b94781e1ed0962ff7f7a337f21281d.
Use actual reward flags for match31, not a made-up node ending in maze-win1.

The new --maze route chooses the wrong option at -1, 0, 1, 2 and
again at -1. Reload at each of the first five victories. Replay the
already defeated Mage, check the fourth repeated greeting and fifth
victory variants saturate, then continue through the rescue and credits.
This is a UI test with the Studio test deck and skipped animations.
It does not establish byte-for-byte story timing.

## Prize draw

In a temporary pre-award victory checkpoint against opponent 02, the
next random state at fe6f8 changed from 94e8136a to 0ab6c05b. The
result at 179a14 and profile prize at 9b338 both hold card 393.
For grades g=0..9, duelists d=1..39, tests j=0..15, restore checkpoint.
Use WA e9b000 + 1800*(d−1), length 16d0, destination 1781d8. Set
9b361 to d. Subtract 10*g at 1798aa to exercise scores 97..7.
Set seed j*134701+d*5003+g. Advance one field. Compare resulting LE32
state and LE16 card in this order. 6,240 / 6,240.
SHA-256 13545af9dfd2df7bf4c6bf4503f13faa0fbfa4b6716df84c96403b42ec8aefc9.

Use the first cumulative weight greater than rand15() & 2047.
This verifies the draw given the correct **pre-award** random
state. The original also advances the same generator for visual
effects: a normal attack by 558 on 009 from the private checkpoint
spent 7,799 draws. V1/V2 still derive a seed from the session seed
and action count. Player frame rate or skipping a cut cannot change
a native prize. Whole-duel RNG, AI, encounter and reward equivalence
are not established.

## Build checks

All ten native CTests passed, including fmimport.supported-disc fmcore_corridor and fmcore_journey. Both app signatures, ZIP
integrity, native-only scans and exported Mac self-test passed. Exported
bridge: 39 opponents / 1034 actions, loaner-enabled seed 424242 autoplay
30 wins, revision 241, identical status after reload. Completed 0.12.16
profile read without writes. Exported PCK: 181 raster, 30 inventory,
1,182 palace/city frames, 239 Shrine of Glory frames, 923 additional held travel frames, 512 chamber and 608 pan frames, 278 world steps and 46 zoom steps, magic, 621 monsters,
2,341 shadow samples, 219,494 defender camera records, 621 attack tracks, 620 additional 558 camera tracks, 233,920 exact pixels in four strike bands, 564 counter tracks, 128,960 exact pixels in three counter bands, 13 battle frames and 488,640 matching reference pixels in selected bands,
97,697 pair and 5,178 guard keys, 107,537 entrance and 101,872 battle transforms, 1184 story pages and labels, 684 scene frames,
7,990 timed dialogue fields, 2,669 opening fields, 131 sky positions, 959 seal frames and 31-win Studio campaign. Assisted journeys (early /
late): 38 / 36 wins, 82 / 78 moves, 41 / 39 preparations, 9 shops each,
126 / 125 scenes. Additional assisted guest route: 39 wins, 84 moves, 9 shops, 42 preparations, 130 scenes. Additional --farewell early rescue (decline before unlocking, reload, revisit, give papyrus and complete): 38 wins, 82 moves, 9 shops, 41 preparations, 141 scenes, including the opening Shrine, council reload, guard revisit and Sea Shrine return. Labyrinth --maze: 38 wins, 92 moves, 9 shops, 46 preparations, 145 scenes. Original BIN and CUE hashes unchanged as recorded in
VERIFY_V01221.md. Windows package inspected, not run on a physical PC.

The final ten actions of the [0.12.45 earned ending](VERIFY_V01245.md) and pack tests ran against the exported PCK on Apple M5 Max
with dummy audio. The independent headless smoke also passed.
The separate local preview renders 016 vs 009 and 037 vs 009 from the
exported Mac PCK. 3,368 native frames, 148 offline cue events, H.264
960×720, AAC 44.1 kHz, 112.61 s. Both streams decoded successfully.
It is not a live speed or audio synchronization test.

Original → Modern → Original, actual
Apple M5 Max rendered capture in the 31-win pack test (dummy audio):
the first and last PNGs share SHA-256
f0591723e6a72d12ab6628e364ba26618bc24e344ea680bfc3b01ca20d6dfcfe;
Modern is 147ae31e9ab66fde564781001727f73f7087e03f9ad00899fe86a3374f97d0ab.

ZIP SHA-256:

- Mac 045c84903507b860872e7fa8415efd1b03958ae8caf83e57b10a565d658952b5
- Windows ec0be9a96bda6fb08ace2c1ff5995d3ed941e6002bb5a447b4d886932e85004b
