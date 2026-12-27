# 0.12.31 — Set spell selection and type-removal rules

[Private reference setup and caveats](VERIFY_V01220.md). Measure the
decision, not a full match, in isolated copies immediately before the
USA WA field script at 0xbc0800. Vary rival, LP, random state, both
monster rows, sets, stances and ±0/500/1000 stat changes. Fill the
12-byte working records at 0x1ab00c, run one field, read 0xeae92.
Record slots 6..10, zero for no self-targeting set spell. No save
states or game data in the tests. The test synthesizes the same inputs
and compares the SHA-256 of each native result stream to its reference.

| Input generator | Checks | Matching |
| --- | ---: | ---: |
| Mixed sets, seed 314 | 1560 | 1560 |
| Mixed sets, seed 324 | 1872 | 1872 |
| Stop Defense, seed 325 | 1170 | 1170 |
| Ten individual spells × 195, seed 316 | 1950 | 1950 |
| Total | 6552 | 6552 |

The first item in script order wins, not necessarily the leftmost.
WA 0x874 selects the strongest working slot but then reads printed
stats. Stop Defense also tests the printed finishing margin. Rival
setting +7 controls back-row caution; +8 is for blind attacks. This
test does not establish whole-turn RNG alignment, hand play, equipment
and ritual choice, active terrain or active lock equivalence. Six
native turn tests exercise set → activate → end, effects and replay.

## Replay compatibility

The seven removal spells now compare retail monster-type and Workshop
monster_type tags case-insensitively. Old unmarked retail replays keep
the original native case-sensitive effect check. The typed_removal marker
in the new replay header is bound to the initial state hash. Test all
seven from hand and set position, both rule generations, serialization
and replay. Flipping the rule must break checkpoint validation.

## Build checks

FM_FULL_STORY=1 scripts/verify.sh passed. Both app signatures, ZIP
integrity, native-only scans and exported Mac self-test passed. Exported
bridge: 39 opponents / 1041 actions, ordinary seed 424242 autoplay
30 wins, revision 231, identical status after reload. Completed 0.12.16
profile read without writes. Exported PCK: 181 raster, 30 inventory,
512 chamber and 608 pan frames, 278 world steps and 46 zoom steps, magic, 621 monsters,
34,224 pair and 5,178 guard keys, 107,537 entrance and 85,340 battle transforms, 1170 story pages and labels, 299 scene frames,
131 sky positions and 32-win Studio campaign. Assisted journeys (early /
late): 38 / 36 wins, 82 / 78 moves, 41 / 39 preparations, 9 shops each,
126 / 125 scenes. Additional assisted guest route: 39 wins, 84 moves, 9 shops, 42 preparations, 130 scenes. Original BIN and CUE hashes unchanged as recorded in
VERIFY_V01221.md. Windows package inspected, not run on a physical PC.

ZIP SHA-256:

- Mac bf963f5be4e62b4e8c340e2f6bf4beb1e29ba1b01e4158abe8c96b598d481175
- Windows a9aa4c10161fd4d3935fa18eb9f100dfac081b7b550e6e085ee5abd341ffe29d
