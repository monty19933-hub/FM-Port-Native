# 0.12.45 — Counterattacks and the earned-deck campaign

## A native route from name entry to credits

Both New Game screens now start story-v2. F6 at a regular story
checkpoint opens the profile menu. The seeded screen → F6 → Campaign
test checks the save hash before and after and still loads a separately
created legacy trial. The opt-in Studio route has its own slot.

Unlike the [previous core-only probes](VERIFY_V01244.md), the solver
no longer submits a lone spell as a field chain. A trace of the regular
board did not allow that selection. The run starts with the disc-derived
starter deck and no loaner, supplied inventory, custom pack, automatic
win, altered CPU or artificial chips. It farms Free Duel, purchases cards
with chips, rebuilds the deck and retries losses. This is a test strategy,
not a required route or a change to difficulty.

| Native engine seed | Wins | Retries | Free Duel wins | Purchases | Edits | Reloads | Final revision |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 424242 | 30 | 153 | 166/170 | 15 | 16 | 652 | 5339 |
| 116 | 30 | 225 | 167/170 | 15 | 16 | 868 | 5981 |

All 10 CTests passed, including the exact-disc integration test. The
new optional Godot replay reads only the inputs, revisions and expected
post-input hashes from the first seed. Started from an isolated blank
slot on the source player and reached the credit scene with 153 rows
and 13 models. All 5,156 checkpoints matched. 9 shop stops, 170 Free
Duels, 184 story preparations, 354 results, 29 travel links, 95 distinct
scenes. Final SHA-256, independently re-read from both saves:
793b3c3c76f118cfebb52974acae16b74bc136f2f1784bac295e294e865eb57e.

This is a headless automated exercise of the native controls and bridge.
It uses control methods and menu callbacks, skips clips and advances text;
it is not a real-time keyboard run or comparison to PS1 save bytes. The
UI run started before the new effects and F6 were added. To repeat,
set FM_FULL_STORY=1 and FM_REPLAY_STORY=1 with the normal private cache
and cue variables when running scripts/verify.sh. Allow time for over
5,000 bridge calls. No test files go in the player's slot.

## Counterattack renderer

[Private measurement environment and firmware limitations](VERIFY_V01220.md).
These are measurements of the supplied USA image, not physical PS1
validation. The player itself uses neither an emulator nor firmware.

From the private targeted battle checkpoint select only the monster
IDs at 1a7e2c/1a7f10; 558 attacks, or 072 for the 35 defenders that
lost before returning. Hold the attack command four fields, release.
Origin = first phase 12 at 9af9a. Record every even field in phases
15–21: phase state at 9af98, transform at fe128, relative and absolute
field. Read the other ordering table (9afa2 == 1 selects a05b4, else
a5714), retaining distance from head, GP0 3E, 2E except stage page 59,
and E1-prefixed 52, 2A, 62, 3A and non-shadow 32. Require 5,184 empty
OT links, check every camera against the existing shot, align to the
next table switch, not a constant offset. Distance plus model depth
equals 5,119. See research/arena_counter.py for the log format and
regeneration with TRACE_DIR --apply.

621 defenders, 136,130 examined ticks. 564 tracks with 63,844 nonempty
ticks: 3,555,330 quads, 728,080 triangles, 956,653 lines, 312,328 sprites.
SHA-256 of expanded tracks in ascending defender order:
9d337c6420bf8c6bdd5a6a268f850712676e468d513848632c678a6be2fd06d3.
FMC1 stores 723 indexed little-endian records of tick count, expanded
size, file offset and compressed size, then individual zlib streams.
Only motion, geometry, draw order and illumination; the player samples
the user's private MODEL and SU data. No captured screenshots are used
for playback. Guards do not counter. Direct 009 extended showcases retain
their dedicated timeline. Reconstructed pairings use the defender's own
camera cut and effect clock.

Compare RGB555 at x=14, 320×240, one sample every 16 ticks during the
return through the start of the defeat light. Read the displayed field
at the second table change after the camera sample. No best-frame fit.
Eight selected pairs; not a whole-roster similarity figure.

| Pair | Frames | Different pixels before | After |
| --- | ---: | ---: | ---: |
| 558/001 | 23 | 40349 | 29348 |
| 558/003 | 22 | 7217 | 7030 |
| 558/004 | 8 | 84214 | 7488 |
| 558/009 | 20 | 589409 | 42416 |
| 558/037 | 22 | 443403 | 5092 |
| 558/035 | 19 | 330366 | 8456 |
| 072/017 | 9 | 171848 | 79627 |
| 558/558 | 16 | 106672 | 2329 |
| Total | 139 | 1773478 | 181786 |

10,675,200 pixels; 98.30% match in this sample, 89.75% fewer differences.
The indexed version reproduces all 139 prior visible renders. The
regression test also checks 128,960 exact reference pixels in three
bands, guard exclusion, replay seeks and composed returns.

Known gaps: attacker-specific overlays (notably 072), 119's use of the
other model's pages, line rasterization, geometry, lens feedback, timing
on unmeasured pairings and the 57 returns without a mapped effect.
This does not certify every summon, world-map transition, story branch,
AI decision, rank, reward, soundtrack or physical Windows behavior.

## Build checks

All ten native CTests passed, including fmimport.supported-disc fmcore_corridor and fmcore_journey. Both app signatures, ZIP
integrity, native-only scans and exported Mac self-test passed. Exported
bridge: 39 opponents / 1034 actions, loaner-enabled seed 424242 autoplay
30 wins, revision 241, identical status after reload. Completed 0.12.16
profile read without writes. Exported PCK: 181 raster, 30 inventory,
1,182 palace/city frames, 239 Shrine of Glory frames, 923 additional held travel frames, 512 chamber and 608 pan frames, 278 world steps and 46 zoom steps, magic, 621 monsters,
2,341 shadow samples, 219,494 defender camera records, 564 counter tracks, 128,960 exact pixels in three counter bands, 13 battle frames and 488,640 matching reference pixels in selected bands,
97,697 pair and 5,178 guard keys, 107,537 entrance and 101,872 battle transforms, 1184 story pages and labels, 677 scene frames,
7,990 timed dialogue fields, 2,669 opening fields, 131 sky positions, 959 seal frames and 31-win Studio campaign. Assisted journeys (early /
late): 38 / 36 wins, 82 / 78 moves, 41 / 39 preparations, 9 shops each,
126 / 125 scenes. Additional assisted guest route: 39 wins, 84 moves, 9 shops, 42 preparations, 130 scenes. Additional --farewell early rescue (decline before unlocking, reload, revisit, give papyrus and complete): 38 wins, 82 moves, 9 shops, 41 preparations, 141 scenes, including the opening Shrine, council reload, guard revisit and Sea Shrine return. Original BIN and CUE hashes unchanged as recorded in
VERIFY_V01221.md. Windows package inspected, not run on a physical PC.

The final ten actions of the earned
ending and pack tests ran against the exported PCK on Apple M5 Max
with dummy audio. The independent headless smoke also passed.
The separate local preview renders 558 vs 037 and 558 vs 035 from the
exported Mac PCK. 3,313 native frames, 152 offline cue events, H.264
960×720, AAC 44.1 kHz, 110.77 s. Both streams decoded successfully.
It is not a live speed or audio synchronization test.

Original → Modern → Original, actual
Apple M5 Max rendered capture in the 31-win pack test (dummy audio):
the first and last PNGs share SHA-256
f0591723e6a72d12ab6628e364ba26618bc24e344ea680bfc3b01ca20d6dfcfe;
Modern is 147ae31e9ab66fde564781001727f73f7087e03f9ad00899fe86a3374f97d0ab.

ZIP SHA-256:

- Mac 78919146d918626d15181002655781a061bb2d0339189a8cdf3f6ac049bd26f5
- Windows 6488a1e9516c95da903ae93887f59fe1a5716136d995ddc3c491845c2f5c45fc
