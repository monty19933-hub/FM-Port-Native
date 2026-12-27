# 0.12.48–49 — King's Valley and chamber playback

Both packages include [the battle and AI changes](VERIFY_V01247.md).
The 0.12.49 timing fix supersedes 0.12.48. It has the same native core,
cache, saves and replay format. Reference work is local to the supplied
USA disc [with the same firmware limitation](VERIFY_V01220.md).
These are fidelity checks of particular routes, not whole-game parity.

## Map, drawing and return

Start with the two-row choice at SLUS 1abafe, then repeat with the
three-row choices at 1abb26 and 1abdb3. Use Down, confirm, then
release. Record 320x240 in alternating display buffers after four
confirm fields. Retain RGB555 (ignore mask bit), stored row-major as
LE32. Sample the release starting at field 0, through the field
immediately before the first incoming glyph (return: immediately
before the selection bar). Also sample the first 64 fields of each
second line. For a return or line change, use the observed starting
phase in app/tests/chamber_smoke.gd. No reference textures or recorded
frames are needed at runtime.

- 2C glyphs at 16x16, two per step with separate row starts. The last
  corner samples +15,+15, not +8,+12. The first map removes Sadin
  using a 16-field slide. The drawing keeps him until fade-out.
- Apply the 62 subtractive overlay before or after the box according
  to the script. The frame covers y=154..237; y=238..239 is exposed.
  In the empty chamber return use the earlier lit image from field
  16 on the 160-line transfer, then fade to the room. The text appears
  one field before the bar; the first row regains focus.
- Use the speaker's 2E folded inset over the first two pages of the
  drawing. Repeats do not show it. On both two-page transitions keep
  the light advancing under the outgoing 3E text.
- Full field checks: 14 intervals, 1,755 fields / 134,784,000 pixels,
  no differences. The earlier [512 illumination-only frames](VERIFY_V01223.md)
  still match. No tolerance or skipped pixels. The test fixes the
  initial phase, not the time an individual player waits on a page.

## Playback

Reuse the opening's palette-pair renderer, indexed by torch intensity,
and cache the unmoving figure for the menu dismissal. In a headless
M5 Max microbenchmark, 96 fields per page including text and image
upload after setup, the first drawing averaged 54.8 → 10.6 ms/field
and the map 29.7 → 8.0. This is not a live game speed guarantee.

The 0.12.48 package could consume load time as a single animation
delta. The 0.12.49 fix starts the cut at zero, limits it to one new
field per draw and caps excess time. Even the 200 ms stall variant
of chamber_smoke passes. Slow devices may take longer. Confirm skips
only to the first glyph or the choice list. Reload resumes the saved
scene, not the outgoing choice.

Godot 4.6.3 Mac exported PCK at 960x720 in a window, Apple M5 Max,
dummy audio. Attach the configured story after begin_chamber, count
distinct ticks at frame_post_draw, then wait through dialogue tick 112.
No field injection. This checks render submissions, not physical
scanout, live music sync or button latency.

| Cut | 0.12.48 drawn | 0.12.49 drawn | .49 p95 draw interval |
| --- | ---: | ---: | ---: |
| First drawing | 173/189 | 189/189 | 16.1 ms |
| Map | 149/152 | 152/152 | 25.0 ms |
| Later drawing | 123/126 | 126/126 | 15.2 ms |
| Later map | 108/111 | 111/111 | 15.2 ms |

## Campaign checks

Both Mac PCKs: story_journey.gd -- --map-first and --drawing-first
with a fresh private Studio route. Each reached credits with 38 wins,
82 moves, 41 preparations and 9 shops. The scene/marker counts were
170 and 174. Together these visit all 22 valley scenes, both states
of the farewell, and both first-drawing orders. Reload each new
checkpoint without changing the save hash. Check the location,
one-press skip, revisit after declining the map and the completed
profile. As with earlier assisted runs these use a 9,999 ATK test
deck. They do not establish balance. The earlier ordinary earned
route from name entry to credits is documented in
[0.12.45](VERIFY_V01245.md). Only the final ten inputs of that
Godot replay were repeated in each package.

## Build checks — 0.12.49

No C++ changes from 0.12.48. Repeated native-only package audit, both
signature and ZIP tests, original BIN/CUE hashes, exported self-test,
39-opponent bridge check (1,034 actions), 0.12.16 read-only load,
30-win loaner autoplay / reload (revision 231), headless game smoke,
Studio workshop, 512 + 1,755 chamber checks, both valley routes,
guest journey (39 wins), ten-action earned ending, and 31-win Studio
campaign. Original / Modern / restored PNG hashes match 0.12.48.
Windows x64 is cross-built, not played on hardware. Live audio and
the remaining retail differences in [Native](NATIVE_V012.md) are
not certified by these tests.

ZIP SHA-256:

- Mac ffd54e7763b26903f99763d95b3b702d26826d33d251e06dd67542f1e4c64d5f
- Windows afa8ea2e631c767a8b004bfd87ac068a67abe5e55217c6a16dc47da61df60bc4

## Build checks — 0.12.48

All ten native CTests passed, including fmimport.supported-disc fmcore_corridor and fmcore_journey. Both app signatures, ZIP
integrity, native-only scans and exported Mac self-test passed. Exported
bridge: 39 opponents / 1034 actions, loaner-enabled seed 424242 autoplay
30 wins, revision 231, identical status after reload. Completed 0.12.16
profile read without writes. Exported PCK: 181 raster, 30 inventory,
1,182 palace/city frames, 239 Shrine of Glory frames, 923 additional held travel frames, 512 chamber and 608 pan frames, 278 world steps and 46 zoom steps, magic, 621 monsters,
2,341 shadow samples, 219,494 defender camera records, 621 attack tracks, 620 additional 558 camera tracks, 337,920 exact pixels in seven strike bands, 621 counter timelines, 254,400 exact pixels in seven counter bands, 13 battle frames and 488,640 matching reference pixels in selected bands,
97,697 pair and 5,178 guard keys, 107,537 entrance and 107,059 battle transforms, 1184 story pages and labels, 684 scene frames,
7,990 timed dialogue fields, 2,669 opening fields, 131 sky positions, 959 seal frames and 31-win Studio campaign. Assisted journeys (early /
late): 38 / 36 wins, 82 / 78 moves, 41 / 39 preparations, 9 shops each,
126 / 125 scenes. Additional assisted guest route: 39 wins, 84 moves, 9 shops, 42 preparations, 130 scenes. Additional --farewell early rescue (decline before unlocking, reload, revisit, give papyrus and complete): 38 wins, 82 moves, 9 shops, 41 preparations, 141 scenes, including the opening Shrine, council reload, guard revisit and Sea Shrine return. Labyrinth --maze: 38 wins, 92 moves, 9 shops, 46 preparations, 145 scenes. Original BIN and CUE hashes unchanged as recorded in
VERIFY_V01221.md. Windows package inspected, not run on a physical PC.

The final ten actions of the [0.12.45 earned ending](VERIFY_V01245.md) and pack tests ran against the exported PCK on Apple M5 Max
with dummy audio. The independent headless smoke also passed.
The separate [0.12.47 preview](VERIFY_V01247.md) renders 073 vs 009 and 558 vs 374 from the
exported Mac PCK. 3,384 native frames, 104 offline cue events, H.264
960×720, AAC 44.1 kHz, 113.14 s. Both streams decoded successfully.
It is not a live speed or audio synchronization test.

Original → Modern → Original, actual
Apple M5 Max rendered capture in the 31-win pack test (dummy audio):
the first and last PNGs share SHA-256
f0591723e6a72d12ab6628e364ba26618bc24e344ea680bfc3b01ca20d6dfcfe;
Modern is 147ae31e9ab66fde564781001727f73f7087e03f9ad00899fe86a3374f97d0ab.

ZIP SHA-256:

- Mac 6523e34aa35e9ea6666acff7e9c61928d5699fb9f4bb5be938cc1507f3f3198b
- Windows 95b32b5afda60f929feac250647f3168a2d77f72ace249fcd77dcbeae16ab15b
