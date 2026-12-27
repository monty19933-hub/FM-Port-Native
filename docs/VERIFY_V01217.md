# Native 0.12.17 — local verification

[Controls](NATIVE_V012.md) • [3D comparison](VERIFY_V01216.md)

## New Game

This supersedes the missing-input finding in the July research contract.
The native game reads 0x2808 bytes in the private WA_MRG.MRG, offset
0xf92bd4 (file LBA 10102, first data LBA 18075 + 980). SHA-256:
842e022e4a4bb2e5ecf633f5c5d80e3a041ab837cd3bbd65d01b67783a4d45a4.
There are seven little-endian groups with stride 0x5b8: count then
weights indexed by card ID. Each totals 2048, sizes 16/16/4/1/1/1/1,
nonzero counts 42/84/97/86/2/6/28, disjoint union 345. No community
database, new catalog file, cache write or disc modification.

Observed USA overlay: PC 8016a930, pointers at 8016d3dc, groups
8016abd4…8016ce24. The generator reads RNG at 800fe6f8 via 8008e590,
selects with the low 11 bits of rand15 and advances on every scanned ID.
The copy count spans all groups, equivalent to local counts here because
the pools are disjoint. Results at 801d0200. Both observed 80-byte decks
and final states match in fmcore_corridor. First case: user-supplied
image with private software reference (firmware caveat in NATIVE_V011.md).
Second case: controlled RNG input in temporary reference memory only.

| Entry seed | Calls | Exit | Notes |
|---|---:|---|---|
| 638a095f | 14034 | de6bcc25 | Name confirmation, unforced |
| 00000074 | 13727 | 4a9f50a7 | Rejected fourth copy, 210 extra calls |

These are generator inputs, not an exact mapping from a typed name or
time of confirmation to the live random stream. Older saves retain their
original deck. Catalog-only fixtures use the former fallback.

## CPU decisions

A regular field-root search also marks the hand slot of the same index
as used (72bb8). A response search (72dc0) instead tries field monsters
in ascending strength until a qualifying answer. Ties use traversal order
and shorter paths. On a full row a hand-only fusion is applied **after**
the occupied card, which can spoil it. Four controlled opponents intended
467 but produced 272 face down. A fifth produced 613 face up. Both
replay with ordered stock displacement, actual fusion count and guardian.

Separate native regression: 60 fresh arrangements × 39 CPU settings =
2340 decisions; 1371 exchanged stock, 70 multi-material hand plans,
744 field plans and 1526 singles. Matched SHA-256 over destination, plan
flag, five hand selectors and twenty post-exchange IDs. Only the first
probability branch, neutral terrain, monsters and a hidden defending 558.
This does not prove general AI, natural RNG, other branches or attack parity.

## Magic

The card table enables six terrain spells, two clears, ten healing/damage
spells and the 34 equipment records (WA 0xb85000, 0x2800 bytes). The
two clears, terrain replacement, independent equipped copies, setting,
activation, healing, damage and replay are exercised in native tests.
Godot magic_smoke.gd uses a real seeded profile, the mirror challenge,
back-row placement and activation, reload and Raigeki. Sogen: placement,
browsing and full-size reveal match the reference at the three selected
frame phases (230400 RGB555 pixels). These are not animation checks.

Known differences include the effects and their timings, unsupported
mixed chains, non-starter special spells, traps and rituals, equip
edge cases, original AI for Magic and terrain, and exact reward rolls.
The opponent templates still sample monster weights. Do not downgrade
a save using the new actions.

## Local checks

- Full verification with FM_FULL_STORY=1 and the package audit passed.
  Both Mac bundles passed strict signature verification. Both ZIPs
  passed integrity checks. Original BIN/CUE SHA-256 remained unchanged.
- Exported Mac self-test, 39-opponent run (1041 actions) and isolated
  campaign (30 wins, rev 279, identical status) passed. Opened an older
  rev 281 completed test save read-only and rechecked the file digest.
- Exported PCK: assisted early/late rescue runs (38/36 wins, 76 moves,
  9 shops, 100/109 scenes), graphical Studio journey (32 wins, Teana 1:0,
  126 chips), duel raster 104, inventory 30, Magic, 278 world steps and
  monster/credits smoke passed. Not a manual acceptance test.
- Mac ZIP dc3a900435c0bec9028d74d1a4e5b26f45f201c4cec378a29bf9bf010174b343.
  Windows ZIP bdc744d44e0540d6b9da51d32260433bb62f430c3c7da958ae3534ccbf2e5a90.
  No physical Windows test.
