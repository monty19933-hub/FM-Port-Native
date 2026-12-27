# 0.12.53 — Display timing and full impact checks

Use this build, which includes the [0.12.52 AI, shading, campaign and
sound changes](VERIFY_V01252.md). As before this is private USA disc
comparison via an offline software renderer, not hardware acceptance.
No emulator or firmware runs in the native app.

## Regular battles

Capture **display** and VRAM separately. The 350×240 display callback
starts the 320-pixel view at column 14. Field zero is one callback
after [the prior VRAM origins](VERIFY_V01250.md). Heavy impacts have
a two-field cadence at ages 9–22: the first half of each pair shows
the previous complete image while the GPU is still drawing. An early
read from the new VRAM bank gives the wrong phase. Check all 40 burst
fields and the complete 191-field clip, seeds 556074f4 and c0decafe.
Both match every displayed RGB555 pixel. The two 228-field counters
(556074f4 and abba) also match throughout, including flames that extend
across the other face.

Triangle interpolation: last vertex of a tied left edge for colored
effects, independent light origins for the two triangles of a 28×28
burn tile, and the row rule for the return board. Separate the local
player's surviving attacker path from the rival's. Rebuild the private
geometry using research/card_impact.py with --player pointing at a
complete controlled 558 win log (field return at packet field 182).
The mutual KO includes the first field cursor. An equal-DEF block has
a shorter pause, cutting on 89, not 103.

app/tests/card_impact_smoke.gd compares ten sequences, **1,841 fields**
in addition to 159 selected checks, using completed buffer data for
split scanlines. The 184-field light strike (12345678), 169-field
defense win, 169-field block, 257-field tie and 110-field equal block
each differ from scanout only on two rows: the top 640 pixels are
still the preceding flash on field 32 (light) or 46 (others). No
artificial tearing is applied. The 114-field direct hit is checked
against VRAM. These are controlled positions and outcomes, not all
combinations, field slots, terrains, card types or seeds.

## 3D and sound

In the same 143 frames as .52, 352,604 mismatched RGB555 pixels
(357,935 in .51). 003 vs 009 at 64: 99 → 66 and 558 vs 009 at
1090: 7,086 → 7,024. No old disc reference hash was replaced.
The other two updated snapshots were native-only output locks.
The six full counter frames and nine bands remain in the test.

The clock test requires exact cue fields on two counters (29, 74,
134) and two heavy attacks (29, 96). It tests requested playback
against the presented image with dummy audio. Neither audio-device
latency, 3D lighting across the roster, exhaustive AI and story
branches, nor physical Windows operation has been certified.
