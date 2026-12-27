# 0.12.39 — World travel, Sadin and finishing attacks

[Private USA comparison setup and firmware caveat](VERIFY_V01220.md).
Includes the [3D corrections and comparisons](VERIFY_V01238.md).

## World travel

In world_pan_smoke.gd check live panning jobs and settled frames. Hash
the RGBA8 viewport before upscale. Reference: hold for four fields,
sample every second field starting with the source label without
arrows; alternate horizontal VRAM buffers. At each junction, keep the
new label, hide arrows for one tick when continuing, and check the
current direction against the actual links. Do not auto-confirm.

- 181 + 181 ticks for both circuits, including the return to Metropolis.
- 33 ticks to the Vast Shrine and back with vertical inputs held.
- 116 each way between Metropolis and King's Valley, before unlocking
  the ring. The unavailable onward direction restores animated arrows.
- 56 ticks for a single move, including idle with confirm held.
- 60 ticks each for zoom out with Left, and zoom in with no direction,
  Left or Up. Inside Metropolis one tick on the shop precedes movement.

923 full frames. Timing stalls if a worker misses a deadline. This
checks presentation order, not real-time latency or every simultaneous
button combination. Job cancellation on exit is also exercised.

## King's Valley

The FB 80 tables at SLUS 1a912b and 1a9243 both have second destination
89c5 (+1a0800). Compare script cursor 0xeb0f8 after choosing the second
row: both private runs advance through 1a91c5 to 1a91fe. Reuse valley
checkpoint 17 for this line; require the papyrus but not the opened
flag. The other return-visit checkpoints still require opened. The
corridor restores each selection, including leaving before giving
the map, returning, and entering the chamber. No definition hash change.
An older build cannot load the new pre-unlock farewell checkpoint.

## Field policy

[0.12.26 setup](VERIFY_V01226.md). Set LP in 0xea002, 0xea004 and
0xa1e7c before field dispatch. Reproduce the 5,616-decision digest at
7,800 LP first. Then use the identical 144 × 39 inputs at 1 and 101 LP.
1,092 and 1,047 decisions change, respectively. The low-LP branch uses
the strongest ready attacker and weakest known attack-position target,
by working stats; compare their printed ATK difference to LP inclusively,
without the guardian bonus. Respect prior blockers, holds and information
restrictions. An additional 150 checks cover boundaries and equipment
adjustments. Compare source, target, stance and RNG in retail_corridor.cpp.

These tests do not establish whole-duel RNG synchronization, hand and
spell policies, exact event coverage, the entire retail campaign, live
audio synchronization or physical Windows acceptance.

## Build checks

All eight targeted native CTests passed, including fmcore_corridor. The unchanged supported-disc CTest ran in 0.12.38. Both app signatures, ZIP
integrity, native-only scans and exported Mac self-test passed. Exported
bridge: 39 opponents / 1034 actions, ordinary seed 424242 autoplay
30 wins, revision 231, identical status after reload. Completed 0.12.16
profile read without writes. Exported PCK: 181 raster, 30 inventory,
1,182 palace/city frames, 923 additional held travel frames, 512 chamber and 608 pan frames, 278 world steps and 46 zoom steps, magic, 621 monsters,
2,341 shadow samples, 219,494 defender camera records, 13 battle frames and 488,640 matching reference pixels in selected bands,
97,697 pair and 5,178 guard keys, 107,537 entrance and 101,872 battle transforms, 1174 story pages and labels, 563 scene frames,
6,790 timed dialogue fields, 2,669 opening fields, 131 sky positions, 959 seal frames and 32-win Studio campaign. Assisted journeys (early /
late): 38 / 36 wins, 82 / 78 moves, 41 / 39 preparations, 9 shops each,
126 / 125 scenes. Additional assisted guest route: 39 wins, 84 moves, 9 shops, 42 preparations, 130 scenes. Additional --farewell early rescue (decline before unlocking, reload, revisit, give papyrus and complete): 38 wins, 82 moves, 9 shops, 41 preparations, 128 scenes. Original BIN and CUE hashes unchanged as recorded in
VERIFY_V01221.md. Windows package inspected, not run on a physical PC.

ZIP SHA-256:

- Mac e14e4bfe498b449f17a54e4c6f0003815ab77903647c038e4349ea3a94670a8d
- Windows c7e09dd831850995d84a4ab7c83ec9ebc4839cd83d88991b46c72042f682dfe1
