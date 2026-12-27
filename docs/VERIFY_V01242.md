# 0.12.42 — Festival routes and earned-deck campaign checks

[Research setup and firmware limits](NATIVE_V011.md) · [Monster audio](VERIFY_V01241.md)

## Follow the invitation

In an isolated USA reference, leave Simon, enter the Duel Ground
and choose the third answer without playing. Repeat after talking
to the villagers in order. FB 80 at 1a2641 and 1a26ba dispatches
Go outside to 1a2cef. The invitation is identical to the route from
1a2c5f and rejoins it at 1a4082. Both now enter the festival, even
with zero wins. Keep the serialized graph fingerprint. Choosing the
second answer on the return trip plays 1a270d with Teana's normal
portrait, not the post-duel pose. After meeting Seto, the evening
exits remain separate. Recheck the saved city cursor and Jono's
two replies on returning.

Compare the 320×240 active region from column 14 of the local
reference at RGB555 precision. 60 settled frames: the repeat farewell,
32 procession pages (including invitation and the menu at phase 9),
12 Duel and 15 Pass. Sample the open eyes and the measured prompt
cell, not a timing comparison. Check the switch from music 15 to 52.
The actor origin is 104 rather than 120 at locations 35 and 36.
F7 05 38 01 overlays a 4-bit additive plane with neutral modulation:
1,661 corrected pixels on each of six pages.

## Ordinary inventory

Run fmcore_journey with the private cache. No packs, loaner, synthetic
deck, flags or currency. Exercise retail starter, Free Duels, earned
chips, Password, deck swaps, Heishin loss, tournament, palace, five
high mages, late rescue, labyrinth, ending and save restoration.
This is an automated player with game-state access, not a human balance
test, original AI comparison or a real-time playthrough.

| Seed | Wins | Retries | Free Duel wins | Purchases | Edits | Reloads | Final revision |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 424242 | 30 | 161 | 131/170 | 13 | 18 | 674 | 5533 |
| 116 | 30 | 151 | 127/170 | 13 | 18 | 644 | 5529 |

With FM_FULL_STORY=1, scripts/verify.sh also uses --ending to create
a new private fixture directory for seed 424242. Godot loads the
winning attempt at revision 5520 in a fresh copy. Replay the ten
player actions, skip animation clips, confirm result and epilogue,
seek to the end of credits (153 rows, 13 rigs), confirm to title,
reload and return to credits. Compare the final profile against the
standalone C++ journey, SHA-256
c43ccb699620dfc559f5773d692346efbe9c7a1dbd53146aa97452d0954f0c7e.
Neither fixture nor disc assets are shipped. The separate assisted
Studio journeys still use a deliberately overpowered card.

No claim of exact AI, RNG, campaign, animation, audio or Windows parity.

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

The first Studio smoke assertion expected 32 wins. The guest win
makes autoplay take the corrected festival exit before dueling Teana.
Check 31 distinct wins, both guest prizes among 32 rewards, the absence
of duel1 and the required path through the festival, Jono, Seto and
the ending. Re-ran successfully with those assertions. The earned
ending and pack tests ran against the exported PCK on Apple M5 Max
with dummy audio. The independent headless smoke also passed.

Original → Modern → Original, actual
Apple M5 Max rendered capture in the 31-win pack test (dummy audio):
the first and last PNGs share SHA-256
f0591723e6a72d12ab6628e364ba26618bc24e344ea680bfc3b01ca20d6dfcfe;
Modern is 147ae31e9ab66fde564781001727f73f7087e03f9ad00899fe86a3374f97d0ab.

ZIP SHA-256:

- Mac 975f88985bb61fb7ca68f88fa25a609269e6d773c20406b59b61dc82e6c821ce
- Windows 83be623dcbd499ddde9c4da4bb50dea2bfba1f05af42dac506e44253682d7a2c
