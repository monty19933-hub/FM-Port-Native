# 0.12.26 — Field AI

Same reference setup and firmware caveat as [0.12.20](VERIFY_V01220.md).
No emulator is required by the game. Use disposable pre-dispatch states,
not user saves. No hand choices or game outcomes forced in native play.

## Comparison

Populate two monster rows and their working stats, stars, types and
stance flags in the reference, set CPU ID and seed just before dispatch.
Hold LP and other state fixed. Read slots and stance from the chosen
instruction and LE32 from the post-decision random state. Slot 0 is a
hold when used as a target. Convert native direct attacks to reference
target 58; use zero source for no instruction.

The corridor test regenerates these boards, including exhausted monsters,
and compares SHA-256 of the seven bytes per decision in order:

- 3,600 boards with CPU 02: 524ac31d9ed74311a9e7c3045716e5c177a52ada9ce8ee15e6654f0afcc77290
- First 144 of those boards with CPUs 01 through 39 in order (5,616 decisions):
  adaf6dff09542eb6f8e00091c84fd7f01d96ae843cebcc7f17e5ef4626a3e23f

The first 144 Teana instructions overlap; these aren't 9,216 distinct boards.
Random board generator uses IDs 001–290. Additional probes used 558,
duplicate monsters, zero ATK and the 9999 cheapest-winner sentinel.

## Rules and limits

Use SLUS 81ff0 + 9*opponent + 8 and the already checked field slice
at WA bc0800. Preserve table order for blockers, slot order for tied
targets, and the special C9D hold-in-attack list. Compare known cards
by stance and stat with guardian corrections. BE3 uses one roll per
unknown target until a success. A turn-local mask records holds; changing
stance to strike doesn't give a second random decision. The public save
and replay format hasn't changed.

This establishes individual instructions with matching input state.
It does not establish that hand, field, reward and other consumers have
advanced the original global RNG by the same amount in a real duel.
The native field stream uses the same provisional per-turn starting
offset as hand play. Back-row effects, arbitrary hand combinations,
sparse row layout, late story branches and physical Windows play remain
outside these checks.

## Build checks

FM_FULL_STORY=1 scripts/verify.sh passed. Both app signatures, ZIP
integrity, native-only scans and exported Mac self-test passed. Exported
bridge: 39 opponents / 1041 actions, ordinary seed 424242 autoplay
30 wins, revision 227, identical status after reload. Completed 0.12.16
profile read without writes. Exported PCK: 181 raster, 30 inventory,
512 chamber and 562 pan frames, 278 world steps, magic, 621 monsters,
27,225 pose transforms, 1156 story pages and labels, 244 scene frames,
131 sky positions and 32-win Studio campaign. Assisted journeys (early /
late): 38 / 36 wins, 82 / 78 moves, 41 / 39 preparations, 9 shops each,
115 / 113 scenes. Original BIN and CUE hashes unchanged as recorded in
VERIFY_V01221.md. Windows package inspected, not run on a physical PC.

ZIP SHA-256:

- Mac 40fd24efe8867d99799311867a4f4c1da4dfa1ceaa2af68840c999988edd18a3
- Windows 7ed3a014ce6f05709fc4fe6d46db5ee985202a1038dc9a08c5cf6387e8a5a68e
