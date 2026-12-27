# 0.12.50–51 — Impact, returns, turn continuity and the Valley

Use 0.12.51. Its card renderer solves the left and right scanline
limits for long impact rays and modulates the framebuffer with packed
integer operations. This supersedes the slower 0.12.50 preview without
changing saves or game logic. With the local M5 Max test game and
dummy audio, development runs of 558 vs 009 measured 3.82 s for a
228-field counter and 3.19–3.20 s for a 191-field controlled heavy
hit. See app/tests/battle_clock.gd. These are wall times at one
resolution, not a guarantee that every field will reach a display.

Local USA SLUS_014.11 comparison only. See the [firmware caveat](NATIVE_V011.md).
These are sampled comparisons on the supplied disc, not console certification.
No state, private packet log, disc file or raster capture is needed in the build.

## Battle checks

In app/tests/card_impact_smoke.gd the 23 initial checks and 98 additional
checks include overlapping times; compare RGB555 in little-endian 32-bit
words, discarding the mask bit. For the local logs, field zero is the
first full, undimmed two-card view. Origins in the two-buffer trace:

| Capture | Field zero | Condition |
| --- | ---: | --- |
| small | 10 | 009 into 475, 200 damage |
| counter | 12 | 558 into 009, 100 returned |
| direct | 7 | 009 with empty opposing field |
| heavy | 12 | 558 set to 3000 ATK in the comparison state |
| defeated | 11 | 475 defending |
| blocked | 12 | 475 defending, both stats set to 600 |
| mutual | 12 | 475 set to 500/500 |

In private trace copies only, record both display buffers and the DMA
chains at 9b4a8 and a0608. The reducer in research/card_impact.py reads
the .cmd streams and emits geometry/UV/light keys for card_impact.fmfx
and card_return.fmfx. Frames with a held ordering table do not move the
simulation. Apply fade to each card layer before the subtractive text.
Reveal the LP panel with its numbers one field behind. The second burn
of a tie returns to the field before the counters reappear. Card art
and all actual textures still come from the private import or Studio.

Hit sample offsets in SD_SE.DAT: 17cd0 and 15a90 (pitch 1024);
destruction 31960 (645). On the 558 return the SPU starts are at
29, 74 and 134. Test the presentation cursor with a late frame, an
empty queue, a duplicated tick and a skip. This checks scheduling, not
the latency of the speaker, audio device or display.

Square uses a single arena sequence. The 494 and 719 defender pose
queues lag the camera by one tick within measured intervals. In
monster_smoke.gd the new RGB555 bands are rows [141,164) at 448
and [61,80) at 608 respectively, against 558. Coverage is now 267,840
pixels in nine selected counter bands, not whole scenes.

## Simulation

Retail v3: use the dealt LCG for the next computer action, continue
through accepted actions and effect draws and re-run the decisions on
load. For Teana seed f8a08c46: 6745e39d after 1,987 calls, 556074f4
after another 2,943 and 0368dc6a after another 2,954. Compare the
second turn uninterrupted and after reload. For a controlled heavy
win fd5c4ed9 advances 14 times to c288f413 before the prize draw
(024 S-POW, final 285fe650). See fmcore_corridor for the setups.
The generic match checkpoint is separate from the retail session
cursor. Prior duel formats retain their own rules.

## King's Valley

In valley3, check USA script 1ab724 through 1aba4e. Seto enters
at page 7, Sadin speaks at the inset changes (12, 13, 18, 19), then
Seto leaves and Sadin returns (21, 22). Compare 525 transition fields
and each incoming text start. Track 25 stops at 103, 24 starts at
225; on the final exchange 24 stops at 15, 25 starts at 59. The
two story_journey routes check skipping each transition without
answering a question or advancing a save. They use a test pack.
The earned-inventory native route and earned ending are separate tests.

## Exported 0.12.51 checks

- Apple M5 Max, Godot 4.6.3, exported Mac game data with the packaged
  helpers. Both Mac signatures and ZIP integrity checks passed, as did
  the native-only package audit. Windows x64 compiled and was inspected
  here, not executed on physical Windows.
- All 10 native tests passed on the same core and importer. Their
  packaged Mac binaries are byte-identical between .50 and .51.
  All 39 opponents autoplayed and reloaded (994 actions). The Mac
  self-test, headless game, 121 card checks, 181 duel raster checks,
  inventory, magic, music and 621-monster tests passed. This includes
  2,717 scheduled starts and 5,316 sample checks. Workshop passed;
  a Godot ObjectDB exit warning was intermittent and did not reproduce
  in the verbose rerun.
- 960x720 graphical runs with the dummy driver. The 558 vs 009 counter
  took 3,804 / 3,823 ms with 224 / 228 distinct ticks seen out of 228.
  Both heavy runs took 3,200 ms with 190 of 191 ticks seen. Requests
  landed on fields 29, 74, 134 and 29, 96 respectively. This is not a
  guarantee of all frames presented or a measurement of acoustic sync.
- Both Valley orders reached credits (38 wins each, 177 / 181 scenes),
  512 light and 2,280 chamber fields passed. The Studio route had 31
  wins. Original → Modern → Original rendered the same three hashes as
  0.12.49. Separate native earned-inventory journey: seed 424242,
  30 wins, 227 retries, 874 reloads; the exported 17-action ending
  produced the expected profile SHA-256
  0dfa984d6e9ad50cd4d5a738b049a9ad10cd19546c2d21286eaf9db751a9de08.
- Additional .50 coverage before the scanline optimization: guest,
  early/late rescue, farewell and labyrinth routes to credits; 684
  dialogue frames, 7,990 dialogue fields, 2,669 opening fields,
  131 sky positions, 959 seal frames, 608 pan frames, 1,182 city
  frames, 239 Glory frames and 923 held travel frames. Navigation
  routes use a strengthened test deck and skip animations.
- The supplied BIN and CUE retained the original hashes. No user
  profile was used as a test fixture.

ZIP SHA-256:

- Mac 8cb07421a9565c9d3df7048f46156642deac8fee78c7c544be29eb405f69ae3a
- Windows 0b82dabbcaeb6153d337d3fdd8d0540cfbb7d166d5b766a6c78cc51914a82d86

## Outstanding

Remaining differences include parts of the particle spread and dither,
field return edges and placement outside the measured slots, 3D lighting,
some choices and RNG consumption outside the traced encounters (including
alternate effects), physical playback timing, and unsurveyed campaign
branches. The deterministic simulation uses the regular card-view budget
even for Square and skipped playback. The AI and campaign are not certified
as equivalent for all states. A cross-build is not a Windows hardware run.
