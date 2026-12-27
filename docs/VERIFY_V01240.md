# 0.12.40 — Shrine council and return trips

[USA test setup / firmware caveat](VERIFY_V01220.md). The test runtime
and its captures are private; the game uses only its own renderer and
the verified local import. Includes [0.12.39](VERIFY_V01239.md).

## Evening Shrine

Start from the opening city, the end of either procession answer, the
post-Seto city and a repeat visit. Compare 0xeb0f8 minus 0x8000f800.
At the guard the first page stops at 1a4ac8; the council stops at
1a4aeb. In isolated copies change the bit at 1d0625 mask 01 (6f)
and the one at 1d0621 mask 04 (4d) independently. The former enables
the council and the latter suppresses it. Other opening wins are not
required. F9 4D 40 at 1a4c1e is after the seven lines. Keep the original
story graph and store council_seen only after completing the meeting,
not on earlier visits. Restore and validate that marker.

WA illustration 39 uses its first 8-bit plane and the additive light
map. Match the GP0 modulation from the local 128-field light cycle.
The inset portraits are 13 through 17. Compare both guard frames and
seven settled council frames (RGB8 expansion). Also hold Cross for
four fields on each council line except the last, then compare the
next 200 fields (RGB555, mask bit 15, little-endian uint32 per pixel)
at initial light phases 110,78,46,14,110,78. 1,200 fields in all.
Three fields separate the outgoing and incoming folds; the next text
starts at field 60 or 16 if the same person continues. Compare a skip
mid-fold. These measurements do not establish entry and exit timing
or a universal speaker transition.

## Location and music

Read track selection from 1ea800 after the new room has settled,
not during the silent loading interval. Opening shop 15, plaza 52
before and during the procession, 12 afterwards, either Shrine visit
12. Ruins, old grounds and old shop 13; Hiding Card Shop 15.
Empty high-mage visits 17, without replacing the active map with a
previously saved camera. Test the five destinations and the return
from the Sea Shrine when the save cursor is at a different shrine.
These comparisons measure track IDs, not reverb or synchronized output.
No claim of all paths, combat, timing or device parity.

## Build checks

All nine native CTests passed, including fmimport.supported-disc and fmcore_corridor. Both app signatures, ZIP
integrity, native-only scans and exported Mac self-test passed. Exported
bridge: 39 opponents / 1034 actions, ordinary seed 424242 autoplay
30 wins, revision 231, identical status after reload. Completed 0.12.16
profile read without writes. Exported PCK: 181 raster, 30 inventory,
1,182 palace/city frames, 923 additional held travel frames, 512 chamber and 608 pan frames, 278 world steps and 46 zoom steps, magic, 621 monsters,
2,341 shadow samples, 219,494 defender camera records, 13 battle frames and 488,640 matching reference pixels in selected bands,
97,697 pair and 5,178 guard keys, 107,537 entrance and 101,872 battle transforms, 1181 story pages and labels, 572 scene frames,
7,990 timed dialogue fields, 2,669 opening fields, 131 sky positions, 959 seal frames and 32-win Studio campaign. Assisted journeys (early /
late): 38 / 36 wins, 82 / 78 moves, 41 / 39 preparations, 9 shops each,
126 / 125 scenes. Additional assisted guest route: 39 wins, 84 moves, 9 shops, 42 preparations, 130 scenes. Additional --farewell early rescue (decline before unlocking, reload, revisit, give papyrus and complete): 38 wins, 82 moves, 9 shops, 41 preparations, 134 scenes, including the opening Shrine, council reload, guard revisit and Sea Shrine return. Original BIN and CUE hashes unchanged as recorded in
VERIFY_V01221.md. Windows package inspected, not run on a physical PC.

The first export shifted the shop prompt by one step. The corrected
export selects the track by room without changing the actor. No
reference hashes changed. Original → Modern → Original, actual
Apple M5 Max rendered capture in the 32-win pack test (dummy audio):
the first and last PNGs share SHA-256
f0591723e6a72d12ab6628e364ba26618bc24e344ea680bfc3b01ca20d6dfcfe;
Modern is 147ae31e9ab66fde564781001727f73f7087e03f9ad00899fe86a3374f97d0ab.

ZIP SHA-256:

- Mac 4ee32416cb5ee0be00e61b237d4312e9efa96ccebd3db1be9fd89e80cd465eb9
- Windows 6841fbe1eb4f03341aac55176179cd39e424872de477063a59c39403bb8b9702
