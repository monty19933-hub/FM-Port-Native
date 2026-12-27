# 0.12.29 — Both monster entrances

[Private reference setup and caveats](VERIFY_V01220.md). 621 attackers
against 009 plus 621 defenders against 558 (one shared pair). Both
actors per run. Compare the generic director, not the dedicated showcases.

The motion descriptor's 0x100 flag selects five-word keys with scale.
39 channels have three words instead (154 mixed, 240 unscaled). Stop at
the end of each branch table. Use stored bases for static parts, Q12
column scaling, per-channel loops, and preserve the preceding idle pose
when a summon command is absent. 32 idle roots needed moving-channel
entry ages. Correct three wrap points and 25 repeated reveal sequences.

## Entrance survey

Read the two private matrix banks at phase 6 + 2 + 2*t fields. Begin
at t=-48 on attack and phase 7 for defense. The length in whole ticks
of command 2 on the first channel determines the summon interval
from phase 6 or 9. End four ticks before the first strike. Check nonzero
matrices, each as nine Q12 int16 and three int32 coordinates.

| Segment | Compared | Previous mismatches | Now |
| --- | ---: | ---: | ---: |
| Before | 1555709 | 72737 | 608 |
| Summoning | 3196076 | 54920 | 1 |
| Idle | 8627073 | 90000 | 174 |
| Total | 13378858 | 217657 | 783 |

No newly divergent transforms. All 783 match one field later with the
same buffer index at 0x9afa2. This is a diagnostic only: they remain
counted as mismatches. No adaptive reference timing in the table.
26 repeatable test spans check 107,537 exact transforms by SHA-256.

## Battles

[Same 19 runs and fixed sampling rule](VERIFY_V01224.md). The explicit
idle-end to hit transition uses the preceding half tick. Exact matches
rose from 384,255 to 386,088 / 397,786 with no regressions in this
sample: idle 205620, attack 67359, hit 44500, defeat 38796, victory
29813. Tests check 35,030 transforms across 16 selected spans (some
overlap). Multi-attacks and transitions remain under investigation.
These comparisons do not establish pixel, sound or campaign parity.

## Build checks

FM_FULL_STORY=1 scripts/verify.sh passed. Both app signatures, ZIP
integrity, native-only scans and exported Mac self-test passed. Exported
bridge: 39 opponents / 1041 actions, ordinary seed 424242 autoplay
30 wins, revision 227, identical status after reload. Completed 0.12.16
profile read without writes. Exported PCK: 181 raster, 30 inventory,
512 chamber and 562 pan frames, 278 world steps, magic, 621 monsters,
34,224 pair and 5,178 guard keys, 107,537 entrance and 35,030 battle transforms, 1170 story pages and labels, 299 scene frames,
131 sky positions and 32-win Studio campaign. Assisted journeys (early /
late): 38 / 36 wins, 82 / 78 moves, 41 / 39 preparations, 9 shops each,
126 / 125 scenes. Original BIN and CUE hashes unchanged as recorded in
VERIFY_V01221.md. Windows package inspected, not run on a physical PC.

ZIP SHA-256:

- Mac 041b104a513a920ba0e807d82441175745aa05fb70135a62b5938334288efeb3
- Windows bec3369b0f7ffe651d2ca111e1dc9bc6b8ca0cab0f58175a2dc7c376846ed9c7
