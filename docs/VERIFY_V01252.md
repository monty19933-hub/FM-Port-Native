# 0.12.52 — Seeded effects, terrain decisions and the secret door

[Previous comparison](VERIFY_V01250.md) · [Reference setup and caveat](VERIFY_V01220.md)

## Regular battles

Use the reported pre-effect battle_seed, never the wall clock. The
velocity pass (8014fc08) consumes three signed differences per particle,
each reduced modulo 4096, divided by 256 toward zero. Then 64 triples of
angle differences (8014fb04), even for the small effect. Use two UV
draws per particle per simulation step. Emitters and their callers
include 801543a4, 8015459c and 80147fd8. Heavy damage draws two scales
per axis, separately culled. Preserve ordering-table holds. Fixed spokes
and core timing remain in FMI2; random packets are no longer replayed.
Textures are from the private import.

The smoke test checks 151 selected US fields, including 30 new checks
with 12345678 (small), 0000abba (counter), c0decafe (heavy), as LE32
RGB555, 320 x 240. Across all 40 fields [30,70) of the alternate
heavy capture, changing the RGB interpolation anchor after implementing
dynamic rays reduced differing pixels from 3,981 to 587. This is total
difference to the nearer double-buffer bank, not an exact frame pass.
Differences remain at edges, burn and field return, especially after
the heavy cut.

## 3D

Use the hardware UV origin for Gouraud channels after slope truncation.
Compare every 16th counter tick from the next multiple of 16 at or
after meta[3] to before meta[6], using [the .47 captures](VERIFY_V01247.md).
143 full RGB555 frames: mismatched pixels 357,935 → 353,001. Pairs:
558 vs 374, 494, 119, 009, 719 and 072 vs 366, 017, 058. No pair
worsened in aggregate. Six newly exact frames (374 at 560, 624, 656,
672, 736 and 494 at 544) plus nine older bands: 728,640 exact pixels.

Five native-only regression hashes were updated **after** checking
the same frames against independent original-game captures. 003 vs 009
at 64: 161 → 99 differences; 558 vs 001 at 75: 34 → 15. 558 vs 009
at 1090, 1349, 1370: 7,089 → 7,086; 1,645 → 1,537; 2,284 → 2,098.
Original band hashes unchanged. Other differences include model light,
camera, pose and compositing. No blanket normal adjustment.

## Simulation and campaign

Repeat the [field setup](VERIFY_V01231.md), setting terrain at 9b364,
live values with the corresponding type bonus, CPU IDs 1..39, 1000
vs 8000 LP, one visible body each. Source and target IDs and seven
spells in fmcore_corridor. Compare the first self-targeting activation
slot, or zero. Original: 711 activations / 1,911 cases, SHA-256
d3c96569cfd782002c5e43b2bd53f0b313c2292c634e1d33a732368749f96ef8.
8002cbf4 adds 8002497c after looking up the selected ID. 75 decisions
change from v3; v4 agrees on all in this corpus. Old duel versions
keep the previous lookup on reload. No claim of whole-turn identity.

Follow FD AE C9 at both 1ad0d3 and 1ad1ab. Both routes show illustration
26 with three Seto lines, keeping music 22 until the guard cut (23).
Test the door and guards against the same reference hashes on both
paths. The late route declines once, reloads the renewed offer and then
continues to credits. Story journeys use boosted test inventory and
skip animations, separate from fmcore_journey.

## Playback

Force a late worker, a missing frame, multiple five-second stalls and
a final-field cue. Check the displayed tick, delivery order, duplicate
suppression and manual skip. Graphical battle_clock now requires exact
cue fields, not a four-field tolerance. This tests cue dispatch, not
actual device latency. Not a complete audiovisual or campaign match.
