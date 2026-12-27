# 0.12.34 — Opponent openings and spell responses

[Reference setup and firmware caveat](VERIFY_V01220.md). All probes
ran against temporary USA states. The native tests synthesize the
inputs and compare SHA-256 digests, not packaged saved states.

## Opening decisions

The 0.12.7 varied-hand recordings had an exposed #475, not an empty
opposing row. Restoring that monster reproduces their digest. Recheck
the original 624 window edges and 1,170 varied openings.

In new cases, initialize the hand (0x1a7c88, stride 28) and the
underlying cards (0x1a7f10, stride 6) before the AI builds its working
copy. Read the five selectors and destination / plan flags at 0xeae88
and the 20 resulting deck entries, each value serialized as LE16.
Compare the committed native actions, not just card IDs.

- 3,159 = 3 RNG states × 3 opposing rows × 9 deals × 39 profiles.
  The rows are empty, face-up #475, face-down #475. 188 two-material
  fusions, 36 direct casts, 588 sets in the back row. Trace WA hand
  (0xbbf000) offsets 24c, 31d, ba5, fdb, 1042, 10e0 and 113e.
- 780 additional all-special deals against exposed #475. 651 immediate
  casts including 332 exchanges, 129 sets. Check trap precedence and
  verify Raigeki's zero-destination meaning in the running reference.
  StockCast appends action code 16; precheck the unmodified state on
  rejected draw positions, target and non-spell types. Round-trip
  selected fusions, casts, exchanges and checkpoints through replay.
- 6,786 set-card decisions: 34 equipment and 24 rituals × 3 setups
  × 39 profiles. Match both source and target (two bytes per probe).
  1,949 no activation. WA field 0xbc0800 / opcodes 26 and 27. The
  live monster row at 0x1a7ad8 uses 28-byte records, distinct from
  the AI's 12-byte working records at 0x1ab00c. Set both. Include
  missing and duplicate materials, priority conflicts and slot order.

This is not full AI equivalence. The field decision now inherits hand
draws in the same turn, but the random offset between turns is still
provisional. Finishing damage, terrain, hand equipment chains, later
rounds, timing, special effects and physical Windows play need further
comparison. No changes to disc files, private cache format or existing
saved decisions.

## Build checks

FM_FULL_STORY=1 scripts/verify.sh passed. Both app signatures, ZIP
integrity, native-only scans and exported Mac self-test passed. Exported
bridge: 39 opponents / 1041 actions, ordinary seed 424242 autoplay
30 wins, revision 231, identical status after reload. Completed 0.12.16
profile read without writes. Exported PCK: 181 raster, 30 inventory,
512 chamber and 608 pan frames, 278 world steps and 46 zoom steps, magic, 621 monsters,
97,697 pair and 5,178 guard keys, 107,537 entrance and 101,872 battle transforms, 1174 story pages and labels, 563 scene frames,
131 sky positions, 959 seal frames and 32-win Studio campaign. Assisted journeys (early /
late): 38 / 36 wins, 82 / 78 moves, 41 / 39 preparations, 9 shops each,
126 / 125 scenes. Additional assisted guest route: 39 wins, 84 moves, 9 shops, 42 preparations, 130 scenes. Original BIN and CUE hashes unchanged as recorded in
VERIFY_V01221.md. Windows package inspected, not run on a physical PC.

ZIP SHA-256:

- Mac a07c51aacd06bc41a9d22d065d7482b28bc712417dd8cddbf7d90a1e45069873
- Windows f44f908415525e9142946f7ac7a3a902731c99fff6a1d8f4e75f8cf10ed70426

Mirror smoke seed 49: empty board, opponent 39, AI entry f5b87c6c. The original sets #659 from slot 10. Updated the external Godot test to require the face-down card, end again, check the opposing summon, and only then play Raigeki. Reran successfully against the exported Mac PCK.
