# 0.12.32 — Repeated attacks and counterattack coverage

[Private USA setup and limitations](VERIFY_V01220.md). As in
[0.12.27](VERIFY_V01227.md), measure both participants, not just
a camera through the attack. No change to combat results or saves.

## Both attacking roles

586 defenders returned a strike against 558. Repeat the remaining 35
with 072 attacking: 32 defender wins and three ties. All 621 now
have a reverse-side attack span and an attacker reaction ending in
defeat. Also record 16 pairs chosen for repeated attacks. The resulting
77 pair tracks have 97,697 camera and lighting keys, 111,699 actor clock
words and outcomes 14 attacker wins / 53 defender wins / 10 ties.
Only select a dedicated pair if its result agrees with the engine.

The generic cut reads the attacker's clock rather than extending the
last pose across a repeating attack. The counter uses the defender's
reverse-side clock relative to the turn. Keep intermediate idle, hit,
repeated defeat and guard events rather than collapsing them into one
reaction. Repeated commands also schedule their respective sound cues.
Exercise seventeen direct and composed outcomes with seeks. Not all
pairs were played. The cuts, effects, sound and timing of unmeasured
matchups remain reconstructions.

## Repeated-hit recovery

[Same fixed comparison](VERIFY_V01224.md), generic renderer. During
rapid hits reuse the first interpolation origin through brief gaps.
For longer interrupted hit recovery, blend from the previous hit before
returning to regular idle. Hit matches increased 44,500 → 44,920 and
idle 206,056 → 206,210. Total 387,529 → 388,103 / 397,786, no newly
different transforms. The fixed comparison still includes intermediate
states during multi-field draws and inactive effect channels. No changes
of sampling to discount them. 29 regression spans now check 101,872
exact transforms.

## Build checks

FM_FULL_STORY=1 scripts/verify.sh passed. Both app signatures, ZIP
integrity, native-only scans and exported Mac self-test passed. Exported
bridge: 39 opponents / 1041 actions, ordinary seed 424242 autoplay
30 wins, revision 231, identical status after reload. Completed 0.12.16
profile read without writes. Exported PCK: 181 raster, 30 inventory,
512 chamber and 608 pan frames, 278 world steps and 46 zoom steps, magic, 621 monsters,
97,697 pair and 5,178 guard keys, 107,537 entrance and 101,872 battle transforms, 1170 story pages and labels, 299 scene frames,
131 sky positions and 32-win Studio campaign. Assisted journeys (early /
late): 38 / 36 wins, 82 / 78 moves, 41 / 39 preparations, 9 shops each,
126 / 125 scenes. Additional assisted guest route: 39 wins, 84 moves, 9 shops, 42 preparations, 130 scenes. Original BIN and CUE hashes unchanged as recorded in
VERIFY_V01221.md. Windows package inspected, not run on a physical PC.

ZIP SHA-256:

- Mac 7a09dc5994c4d85084a9d6af912c85af5697e4c30d70fbab31811c0bbb7cbb89
- Windows 33a0223a4a716950bd4b348ed105ef9e189dbdb82da5c8c9fcda7a256d0c14da
