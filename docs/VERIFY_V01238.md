# 0.12.38 — Battle lighting, shadows and camera returns

[Private USA setup and firmware caveat](VERIFY_V01220.md).
Reference captures only; playback uses the native renderer with the
local MODEL and SU archives. No change to combat decisions or saves.

## Camera and lighting

Use research/arena_light.py TRACE_DIR on the private 136-byte field
logs; --apply regenerates the tables. At the last field of the same
ordering buffer (selector 0x9afa2), check that the camera is unchanged
and the three 0x38 quads were emitted. If so, take their tint bytes
and the 0x34 stage brightness, capped at 168. Keep the prior sample
when unfinished. No substitution from the next buffer.

| Set | Samples | Lighting changes | Incomplete |
| --- | ---: | ---: | ---: |
| Resolutions | 999111 | 295786 | 6495 |
| Motion | 394628 | 44644 | 1786 |
| Pair openings and resolutions | 97697 | 39176 | 357 |
| Guards | 5178 | 2670 | 0 |

Rebuilding changed no existing camera coordinates. A second pass made
zero changes. For each of the 621 defenders vs 558, verify the first
138 samples and the defender pan and close-up against their existing
tracks, then append the two measured return phases (81–93 ticks).
Reuse the full 558 vs 009 track. 52,216 new keys, all complete.
The combined 219,494 opening records hash to
4ea9a0599f48373415859c1e75203a8505b904ef2b0f174fa4c189963f245c98.
Torch cycling continues from the actual opening duration. For example,
558 vs 001 enters contact at 648 instead of 638.

## Shadows

Mask off the high flag bit of the joint's rigid-group count. A joint
can still contribute via skin links. This changes 616 caster lists and
leaves none empty. At 0x80054ac0 the X and Z spans track range + 50
by at most 20 units per tick before the per-card minima and 300–800
limits. Centres move without damping. Workers reconstruct any missing
pose history and retain spans privately, including across the transition
from the pan to the strike. No shared renderer clock.

monster_smoke.gd compares five continuous spans (2,341 pairs of
signed LE32 extents) against RAM 0xf2c40 + 3616*slot + 0xdc8,
offsets 0 and 4. Use the last field of the selected ordering table
for the entrance, two fields later for the attack. These are selected
matching spans, not evidence for every transition or all monsters.

## Visual checks

Keep the [previous probe ticks](VERIFY_V01224.md) and buffer choice,
320×240 RGB555. No relaxed pixel tolerance. The native tick offsets
are −1 for 65, 302, 463, 569 and 838 and −2 for the others.

| Pair | Ticks | Different pixels per frame |
| --- | --- | --- |
| 003 vs 009 | 65, 302, 463, 569, 635, 766 | 161, 40, 6495, 6, 5, 12 |
| 558 vs 001 | 77, 291, 570, 661, 762, 838, 959 | 34, 40, 22, 111, 8, 12, 14 |

29,729 → 6,960 differences across 998,400 pixels, including 11 newly
different pixels. The legacy 463 capture includes an unfinished buffer.
Running forward independently from checkpoints 65 and 302 gives the
same completed buffer (stable fields 7–10): 3,429 → 798 on that shot,
25,329 → 1,263 for the full set with that one replacement.
Tests check 488,640 pixels in matching full-width bands against the
reference and record separate complete-frame hashes for regression.
Neither figure represents a full sequence. Particle overlap, subpixel
rasterization, hidden joints, timing under load, arbitrary matchups,
audio and campaign fidelity still need comparison.

## Build checks

FM_FULL_STORY=1 scripts/verify.sh passed. Both app signatures, ZIP
integrity, native-only scans and exported Mac self-test passed. Exported
bridge: 39 opponents / 1041 actions, ordinary seed 424242 autoplay
30 wins, revision 231, identical status after reload. Completed 0.12.16
profile read without writes. Exported PCK: 181 raster, 30 inventory,
1,182 palace/city frames, 512 chamber and 608 pan frames, 278 world steps and 46 zoom steps, magic, 621 monsters,
2,341 shadow samples, 219,494 defender camera records, 13 battle frames and 488,640 matching reference pixels in selected bands,
97,697 pair and 5,178 guard keys, 107,537 entrance and 101,872 battle transforms, 1174 story pages and labels, 563 scene frames,
6,790 timed dialogue fields, 2,669 opening fields, 131 sky positions, 959 seal frames and 32-win Studio campaign. Assisted journeys (early /
late): 38 / 36 wins, 82 / 78 moves, 41 / 39 preparations, 9 shops each,
126 / 125 scenes. Additional assisted guest route: 39 wins, 84 moves, 9 shops, 42 preparations, 130 scenes. Original BIN and CUE hashes unchanged as recorded in
VERIFY_V01221.md. Windows package inspected, not run on a physical PC.

ZIP SHA-256:

- Mac 24376a16469551fb23a28be152a8f95b4e03880d52e877acf2e54c5e929d9c85
- Windows a17dc30d554026ea03754cd20824a43b6d6799bd198796bcb602dfe5a1dc3c0c
