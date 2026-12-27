# 0.12.35 — Animated dialogue

[Reference setup and firmware caveat](VERIFY_V01220.md). Open the
private USA test state immediately before pressing Cross on each
pre-duel dialogue page in the ten shrine encounters. Player name A.
Hold for four fields, release and compare every subsequent field
including the first 13 fade fields, three blank intervals, the incoming
page and prompt. Compare the entire alternating 320x240 display buffer,
mask bit 15 and serialize each pixel as a zero-extended LE32 word.

- Five shrine guards: 154 + 172 + 172 per encounter, 2,490 fields.
- Five High Mages: 21 transitions, 200 fields each except 300 for
  Kepura's fourth transition. 4,300 fields including the four-line page.
- 6,790 / 6,790 exact over 36 transitions. Test: story_frames_smoke.gd.

Fading and incoming text both use the mask / ink pair. Glyphs advance
every two fields, including spaces and newlines. GP0 3E incoming
quads shrink and the left edge rises. The prompt starts before
the final glyph settles. SLUS_014.11 0x1c9802 + 4 × character selects
the mouth motion. Actor update at 8003b378 consumes a random draw
after a blink. Tests set the initial eye timer and face RNG of each
transition from RAM 0xeb04e and 0xfe6f8. Native face timing uses a
local clock, never affecting deck or AI results.

This does not validate whole-session blink phase, alternate poses,
multiple actors, speaker changes, button skip timing, prologue cuts,
shop / choice transitions or frame pacing. No profile format changes.

## Build checks

FM_FULL_STORY=1 scripts/verify.sh passed. Both app signatures, ZIP
integrity, native-only scans and exported Mac self-test passed. Exported
bridge: 39 opponents / 1041 actions, ordinary seed 424242 autoplay
30 wins, revision 231, identical status after reload. Completed 0.12.16
profile read without writes. Exported PCK: 181 raster, 30 inventory,
512 chamber and 608 pan frames, 278 world steps and 46 zoom steps, magic, 621 monsters,
97,697 pair and 5,178 guard keys, 107,537 entrance and 101,872 battle transforms, 1174 story pages and labels, 563 scene frames,
6,790 timed dialogue fields, 131 sky positions, 959 seal frames and 32-win Studio campaign. Assisted journeys (early /
late): 38 / 36 wins, 82 / 78 moves, 41 / 39 preparations, 9 shops each,
126 / 125 scenes. Additional assisted guest route: 39 wins, 84 moves, 9 shops, 42 preparations, 130 scenes. Original BIN and CUE hashes unchanged as recorded in
VERIFY_V01221.md. Windows package inspected, not run on a physical PC.

ZIP SHA-256:

- Mac d6c6538158fb6f6fc6fddcc82f66e0906ab1c86e1cb8d7c0c094097e41b3ee63
- Windows 6f53dbf0a6ddfb5feeaa7f72be58e0c38af12874069437e51d16e3834f8c4bf1

Replaced the old Rex partial-text test (setting shown by hand no longer starts the clock) with independent captured hashes of his portrait at field offsets 0, 6 and 47. The updated test passed on the exported Mac PCK and in the full suite.
