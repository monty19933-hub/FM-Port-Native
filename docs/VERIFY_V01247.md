# 0.12.47 — Return timing, battle effects and hand AI

[USA reference environment and firmware limitation](VERIFY_V01220.md).
All reference work used the locally supplied disc. The native game uses
no emulator, disc code or distributed artwork. These are selected
differential checks, not a claim of whole-game equivalence.

## Counterattacks

Retake the 621 [return shots](VERIFY_V01245.md) from 14 fields before
the return cut until 24 fields past the defeat light, even fields only.
Use the [first strike](VERIFY_V01246.md) packet filter on the other
monster's pages (23, 151 instead of 19, 147). Save as ret47_PAIR.raw.
When the camera data contains no sky and stage brightness 168, take
the entire ordering table instead (whole47_PAIR.raw). This is needed for
18 shots each way. Use the actual E2 + 3C floor packets to decide
whether the floor is visible, not the sky's default brightness.
For 366, include E2 + 2C/2E backdrop tiles with a 64×64 texture
window, plus the E1 + 42 line commands. For 072 keep the translucent
geometry on page 146, palette 15360 for that attacker only.

E1 + 3E spans **56** bytes from the DMA header. The old 52-byte
capture read only through the last XY, zero-padding the final UV.
Repeat the 97 affected first blows and 97 returns at 56 bytes
(fxuv47_PAIR.raw and uv47_PAIR.raw respectively). Require a match
on the field, depth and entire previous packet prefix. Regenerate
with research/arena_counter.py TRACE_DIR --apply and again with
--strike --apply. Ribbons unchanged. FMC2 stores the return time
window even with no effects. As with FMH1, append one delay byte
per tick; the high bit means do not draw the ordinary stage.
Delays apply to camera, pose and effects without advancing audio
or gameplay twice. Expanded streams, SHA-256 in numeric ID order:

- Strike: 621 / 183,708 ticks, 6,318 delayed, 3,313 without stage,
  7,387,795 non-ambient primitives.
  24b293972f90284749121f1f04f7e1b7238f25ffa34824d2cfe57ff23e587554
- Return: 621 / 136,130 ticks, 7,958 delayed, 3,334 without stage.
  619 contain effects. 448 and 563 have no separate effect packets
  in the survey. 4,618,138 quads, 2,539,024 triangles, 958,682 lines,
  312,328 sprites. 35e442d1017547fe6abccaf6bbde65603763f5169b376dcdd6ef1a40c1068671

374: before the first held cluster the command clock is one pose
ahead of the visible defender. Apply the preceding pose for the first
248 return ticks. Compare ticks 458–704 inclusive, 21 joints per tick
at offset 36 in each 80-byte block, starting at the pointer at F3A68.
Sample at field 2t+2. Tick 457 excluded (one empty transform).
Use the [same matrix digest](VERIFY_V01224.md) as the other clips.

## Pixel survey

Compare the native 320×240 RGB555 image before scaling to the displayed
field at 2t+6 from phase 12, x=14. Step by 16 starting with the first
multiple at or after the start of each cut. Exclude the next cut.
Compare to the previous build at the **same** presentation ticks.
The former 037 band at pose 528 now displays at 529 (field 1064).
Same band digest. Keep 337,920 and 254,400 reference pixels in the
14 exact strike and return bands, respectively.

- First strikes vs 009: 005, 012, 042, 051, 073, 223, 247, 251, 373, 494, 566, 626, 719.
  257 frames: 7,323,597 → 246,599 differing pixels.
- Counters (attacker × 1000 + defender):
  558005 558042 558051 72058 558080 558095 558151 558209 558264
  558382 558633 558119 558003 558004 558009 558001 558037 558035
  72017 558558 558129 558722 558448 558563 558073 558213 558223
  558247 558251 72366 558373 558374 558400 558432 558435 558442
  558494 558566 558624 558626 558719.
  663 frames: 18,427,023 → 720,611 differing pixels.
- Total 920 frames, 70,656,000 pixels. 63.555% → 98.631% matched.
  This is deliberately weighted toward the previously broken effects.
  366's backdrop, 072's lighting, 119's opponent geometry, frame holds
  and reconstructed matchups still differ. No relaxed tolerance.

## AI

[Second-turn setup](VERIFY_V01244.md), using the 20 boards and ten
hands in retail_corridor.cpp. Repeat for all 39 profiles. Live
equipment adjustments +500 / +1000. For the friendly row use
1a7d14 + 28 × slot. Compare the settled instruction eight fields
after the first nonzero selector (the first one can be incomplete).
As before serialize destination, flag, five selectors, and 20
post-exchange cards in order, each LE16. Stock starts at hand slot 0.
Rebuild the same native decision with legal play and equip chains,
two rounds of placement, then the third opponent turn with RNG 1.

3,648 mismatches before, zero after. 2,043 immediate casts, 1,764
back-row sets, 22 field fusions. 660 stock exchanges. SHA-256:
e6c89637614f2450983cc01ad1c61ece7602ce319c5efc334af169af09452d41.
The script picks the strongest and weakest units using live power,
retaining the first equal slot. The comparison uses the chosen ID's
card stats, not the extra equipment. When the row is full, replace
the weakest live slot. This checks hand decisions on neutral terrain,
not RNG between turns, deck generation across all encounters, or all
AI decisions. The native replay wire format is unchanged.

Ordinary earned campaign seed 424242: 30 wins, revision 5339, 153
retries, 166 wins in 170 rematches, 15 purchases, 16 deck edits,
652 core reloads. Regenerated route and save checkpoints identical to
[0.12.45](VERIFY_V01245.md). SHA-256 of route.txt:
7d1be8555f67442202c83cf9b62b5c452f82b65738aaf7b23cae87faf27625e0.

## Build checks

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
The separate local preview renders 073 vs 009 and 558 vs 374 from the
exported Mac PCK. 3,384 native frames, 104 offline cue events, H.264
960×720, AAC 44.1 kHz, 113.14 s. Both streams decoded successfully.
It is not a live speed or audio synchronization test.

Original → Modern → Original, actual
Apple M5 Max rendered capture in the 31-win pack test (dummy audio):
the first and last PNGs share SHA-256
f0591723e6a72d12ab6628e364ba26618bc24e344ea680bfc3b01ca20d6dfcfe;
Modern is 147ae31e9ab66fde564781001727f73f7087e03f9ad00899fe86a3374f97d0ab.

ZIP SHA-256:

- Mac 1040629a87d45e5729a12be2366288580cccc29f8a20195f6106dfe1ee1c14d1
- Windows dedc60e666fad4039c057b1057ae62a7c56cd9dc06c011f1733ec290af9b6bcf
