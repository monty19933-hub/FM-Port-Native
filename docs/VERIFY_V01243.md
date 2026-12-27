# 0.12.43 — Monster-specific summon cameras, seals and sound

[Private USA measurement setup and caveats](VERIFY_V01220.md).
[Campaign routes and ordinary inventory](VERIFY_V01242.md).

## Approach, seal and reveal

For each of 621 attackers, restore the private targeted checkpoint,
change LE16 at 1a7e2c, retain defender 009 and request 3D (pad 2
for four fields, then release). Number fields from zero including
the four button fields. S is the first phase 6 at 9af9a. From
field 465 through S+8 inclusive, geom43_ID.raw contains 633 bytes
per field. Concatenate in order (hex offset, decimal size):

- FX = LE32[f3a2c] & 1fffff, use scratch 136000 if outside 100000..13f000.
  FX+0:56, +c38:8, +d80:36, +cc0:64, +da0:132.
- f3a08:16, FX+438:256, fe128:32, 9af90:24, 94708:1, 8 ignored bytes.
- Separate burst43_ID.raw: three 3,632-byte FX records at fields
  680, 900, 978; only the first supplies seeds.

Run research/arena_summon.py PRIVATE_DIR (dry-run by default).
Five shared patterns. Shift = floor((S−1018)/2), range −11..20.
167,810 ticks including the initial summon poses. SHA-256 of the
uncompressed parameters and seeds in ID order, with LE32 headers
(ID, shift, merge, pattern):
4b5728d97ec665672f172c8d37a6448567e68f6a31060c9c66fe28d41bc7ede8.
Twenty-five entrances include three-field holds. Track changes
in FX+4 rather than assuming a fixed field count per command.
The projected camera at 485+2t feeds the displayed frame three
fields later. Account for odd S on the last 48 ticks.
The renderer projects the rotating folded grids, flares, fire
and sparks and interleaves them with the model in quarter-Z order
(8006cd78 and 8005b260). Texture data stays in the private import.

## Reference comparisons

Private captures vs exported PCK. Directed [id,9], automatic
finish, not the two special shot tracks. Ticks 19 36 73 79 83 90
119 124 128 131 140 158 190 218 220 235 250 251 253 255 265 267,
adding the individual shift from 190 onward. Compare crop x=14
320×240, channels >> 3 packed R + 32G + 1024B as LE32.

| Attacker | Shift | Different pixels over 22 frames |
| --- | ---: | ---: |
| 558 | 0 | 462 |
| 003 | 4 | 662 |
| 001 | 4 | 675 |
| 102 | −11 | 553 |
| 701 | 2 | 645 |

2,997 of 8,448,000 pixels different, maximum 49 of 76,800 on
an individual frame. Native and reference SHA-256 respectively:
625db9d78129dc8c72dce044d5bc3dd2cfe49e9d3e343bb43b5e6b04a608fa83,
b06215ff89bb245c322a62f99b7292f86a4a1fef71a0e6c9642d53a188281b06.
Source-only additional sweeps (overlap): 701 ticks 214..255,
1,601 differences in 42 frames; 003 ticks 0..15, 4–16 per frame.
monster_smoke.gd locks 19 native frames and the parameter digest.

## Sound

108 models have idle events (173 markers). Against 009 and defending
against 558, track SPU sample starts for 216 runs. The voice log
uses f=0 on the first field after the four button fields. Deduplicate
adjacent starts on the same voice/address, keeping the second;
filter offset >=512, pitch >=4096, and the overlapping Pot call
at 26810, pitch 1186, level 11519 before 1110 on the defender runs.
Window S−120 through contact phase 12 minus two fields. In MODEL
order, attack then defend, sort LE32 tuples by tick, address and pitch:
(ID + 1000×side, 267 + ceil((f−S)/2), sound address, pitch).
All 2,717 timed starts match after removing opening shift:
d0e595529feadc3651b7b45ad0db42548813cdf60b3dd24b1b2753faec09e78b.
This is a relative cue test, not output latency or bit-perfect mixing.

The private preview uses 2,828 exported native frames (003 vs 009,
701 vs 009), 132 scheduled effects, and an offline mix. Neither the
preview nor reference data ships. This does not certify live frame
rate, arbitrary matchups, rotated previews, all effects, hardware
audio or campaign parity.

## Build checks

All ten native CTests passed, including fmimport.supported-disc fmcore_corridor and fmcore_journey. Both app signatures, ZIP
integrity, native-only scans and exported Mac self-test passed. Exported
bridge: 39 opponents / 1034 actions, loaner-enabled seed 424242 autoplay
30 wins, revision 231, identical status after reload. Completed 0.12.16
profile read without writes. Exported PCK: 181 raster, 30 inventory,
1,182 palace/city frames, 923 additional held travel frames, 512 chamber and 608 pan frames, 278 world steps and 46 zoom steps, magic, 621 monsters,
2,341 shadow samples, 219,494 defender camera records, 13 battle frames and 488,640 matching reference pixels in selected bands,
97,697 pair and 5,178 guard keys, 107,537 entrance and 101,872 battle transforms, 1182 story pages and labels, 632 scene frames,
7,990 timed dialogue fields, 2,669 opening fields, 131 sky positions, 959 seal frames and 31-win Studio campaign. Assisted journeys (early /
late): 38 / 36 wins, 82 / 78 moves, 41 / 39 preparations, 9 shops each,
126 / 125 scenes. Additional assisted guest route: 39 wins, 84 moves, 9 shops, 42 preparations, 130 scenes. Additional --farewell early rescue (decline before unlocking, reload, revisit, give papyrus and complete): 38 wins, 82 moves, 9 shops, 41 preparations, 134 scenes, including the opening Shrine, council reload, guard revisit and Sea Shrine return. Original BIN and CUE hashes unchanged as recorded in
VERIFY_V01221.md. Windows package inspected, not run on a physical PC.

The earned
ending and pack tests ran against the exported PCK on Apple M5 Max
with dummy audio. The independent headless smoke also passed.

Original → Modern → Original, actual
Apple M5 Max rendered capture in the 31-win pack test (dummy audio):
the first and last PNGs share SHA-256
f0591723e6a72d12ab6628e364ba26618bc24e344ea680bfc3b01ca20d6dfcfe;
Modern is 147ae31e9ab66fde564781001727f73f7087e03f9ad00899fe86a3374f97d0ab.

ZIP SHA-256:

- Mac 98c04c43a13f12394e0ae7c44303ef1f1f30666e3abe679b02537a6cd0e5df0d
- Windows 8777a0c6e48b8dac6df9d6ece192aacfc893e7bf6d212b9e9236c1f8bcfc4abe
