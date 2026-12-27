# 0.12.44 — Shrine of Glory, palace search and defensive AI

[Private reference setup and firmware caveats](VERIFY_V01220.md) ·
[Summon and audio checks](VERIFY_V01243.md)

## Returning to the world

In a private chapter checkpoint, accept the last line of the empty
ruins (1a8649). The cursor lands on Shrine of Glory (3); Left to
King's Valley (5), Right to Metropolis (0). Re-entering plays the
empty location again. Store this cursor on the new transition only.

Reference crop: x=14, 320×240, RGB555 as LE32 without bit 15. Compare
the 158 outgoing/transfer fields then 81 incoming ticks (identical
field pairs). SHA-256:
61da56d0d2f97122c54758cfdb3a20c1ec528e7dbc3db0e82d8b252d34e3d9ef.
Fields 156 and 157 show a 16×7 transfer at (64,0) from WA 101196c.
The music selector 1ea800 changes from 13 to 255 at field 153, then 11
at 208. The test needs its own freshly initialized temple state: reusing
the initial city left the test playing track 10. This checks cue changes,
not audio latency.

At the ruined palace, 1a869c targets 1a8906, before the switch to
the Old Card Shop at 1a8909. Declining does not begin the search.
Follow guard, clue and papyrus states 31/50/51. Check 19 palace pages,
including 1a886e before F7 05 24 01. Rendering of the won branch was
isolated via the choice pointer to 1a8769, not a measured guard fight.
Digest: 6b7e52148423b0c33cbd6210d2023879a7d5a982666ed6ac746715009d2d34e4.

At Old Duel Ground, Jono's origin is 104 instead of 120 on nine pages.
All 26 settled reunion scenes match; track 13 changes to 15. Original
RGB555 SHA-256:
414d4be0c428f771e5eb6af5b99f9a5f228b499df578ba254090b822d28d5ce4;
after RGB8 expansion:
42e6ee772587396f0717ed640f1f55ead2d5338d6394d7b19836a78c2c0feffe.
These are selected checks of portraits, text and prompts, not every field.

## AI defense in hand

Using the isolated second-turn checkpoint in VERIFY_V01234.md, keep
009 on the AI board. Change duelist byte 9b361, opposing units at
1a7b64 + 28h × i (8000 visible, 9000 hidden; +12h / +14h / +16h for
ID / ATK / DEF), hand 1a7c88 and stock 1a7f10 + 6 × (1+j).
Set RNG fe6f8 to 1. Read the first decision at eae88 before playing
the turn. Compare destination, flag, five selectors and post-exchange
20-card window as LE16, not the next RNG word. See retail_corridor.cpp
for all 18 boards × 10 hands × 39 opponents. Combined SHA-256:
cb09b1735a195607f9a6b1810118ab97fb1669c64070ba2b48c0c8aced717bd8.
3,450 casts (204 Dark Hole, 405 Crush Card), 1,426 back-row,
2,120 monster sets, 24 field fusion attempts and 1,169 hand exchanges.

WA bbf000 + 24c / 10e0 / 113e. When single cards cannot beat a
known threat and the occupied row cannot beat it, consult type-specific
removal, mass removal, traps, lock and board counts before fusion.
Example: against visible 001 with 009 already present and hand
337/686/685/475/475, cast 337. This does not verify all field,
equipment, lock, attack or random decisions.

## Ordinary campaign

Same automated, state-aware player as VERIFY_V01242.md, no loaner,
synthetic inventory or packs. Both reached the epilogue.

**Later correction (0.12.45):** These two runs were core-level tests. The
solver could submit a lone spell as a field chain through the bridge that
the normal board could not initiate. Do not use these numbers as evidence
of a UI-playable route. Re-run the updated journey and earned-route test.

| Seed | Wins | Retries | Free Duel wins | Purchases | Edits | Reloads | Final revision |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 424242 | 30 | 112 | 128/170 | 13 | 18 | 527 | 5072 |
| 116 | 30 | 288 | 110/170 | 13 | 16 | 1053 | 6803 |

The exported Mac PCK ran the ten last winning actions of the first
seed, result, epilogue, credits, title and reload. Final profile hash
matches C++: 259009888fcc2e7709ec8443aad2298d7038f9a4353d1ea9bbd315eef623abd2.

## Build checks

All ten native CTests passed, including fmimport.supported-disc fmcore_corridor and fmcore_journey. Both app signatures, ZIP
integrity, native-only scans and exported Mac self-test passed. Exported
bridge: 39 opponents / 1034 actions, loaner-enabled seed 424242 autoplay
30 wins, revision 241, identical status after reload. Completed 0.12.16
profile read without writes. Exported PCK: 181 raster, 30 inventory,
1,182 palace/city frames, 239 Shrine of Glory frames, 923 additional held travel frames, 512 chamber and 608 pan frames, 278 world steps and 46 zoom steps, magic, 621 monsters,
2,341 shadow samples, 219,494 defender camera records, 13 battle frames and 488,640 matching reference pixels in selected bands,
97,697 pair and 5,178 guard keys, 107,537 entrance and 101,872 battle transforms, 1184 story pages and labels, 677 scene frames,
7,990 timed dialogue fields, 2,669 opening fields, 131 sky positions, 959 seal frames and 31-win Studio campaign. Assisted journeys (early /
late): 38 / 36 wins, 82 / 78 moves, 41 / 39 preparations, 9 shops each,
126 / 125 scenes. Additional assisted guest route: 39 wins, 84 moves, 9 shops, 42 preparations, 130 scenes. Additional --farewell early rescue (decline before unlocking, reload, revisit, give papyrus and complete): 38 wins, 82 moves, 9 shops, 41 preparations, 141 scenes, including the opening Shrine, council reload, guard revisit and Sea Shrine return. Original BIN and CUE hashes unchanged as recorded in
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

- Mac d31cff465f3cf1b9b75f1bfb67b4dd08b3258c87f421406cefb42f1cafb5303e
- Windows f8d94896004d920990873c8aab31d91e7cd177c362d835afa62a0d9b5aea12ef
