# 0.12.28 — Evening in the city

Uses the private USA comparison setup and firmware caveat of
[0.12.20](VERIFY_V01220.md). Isolated snapshots, including the
accelerated duel finish of [0.12.25](VERIFY_V01225.md). Nothing from
the comparison runtime or recordings is required by the native game.

## Town Plaza and Duel Ground

- Both replies to Seto's challenge return to the city with Town Plaza
  selected. SLUS offset 1a403e is the active festival, 1a3fdb its
  aftermath. Guest battles remain exclusive to Studio campaigns.
- After winning, both characters remain in shot through 1a37ed.
  Choosing Play keeps Jono's other pose even at 1a3d4a. Talking instead
  takes the 1a38e3 farewell to Teana's first reaction. Re-entering
  takes 1a37ff, 1a399e and the heading-home branch. The same exit
  text at 1a38cb does not lead to Teana.
- 1a3ca3 and 1a3d3c lead back to Jono at 1a3857. After the second
  villager loses, he departs before the menu; on the next circuit the
  older man replaces him, including the other exit at 1a3d42.
  WA 47, 59 and 60 provide the three rematch loss poses.
- Serialized checkpoints distinguish the two return conversations.
  Exercise after-Seto, quick-game, post-Jono, older man, vacancy and
  repeat visits with a reload before every transition. Reject overlapping
  evening flags. No campaign definition or content hash change.

55 additional 320×240 RGB555 comparisons (4,224,000 pixels) matched.
Includes both changed plaza visits, the shared farewell, all three
rematch reactions, repeat and exit states, menus and alternate actors.
story_frames_smoke.gd now checks 299 settled frames plus the sky pan.
Matched presentation phases; this does not prove transition duration,
blink cadence, audio, every branch or full-speed gameplay. The assisted
journeys visit the plaza twice after the procession, take different
Seto and rematch replies, loop the evening cast and exit with Teana.

## Build checks

FM_FULL_STORY=1 scripts/verify.sh passed. Both app signatures, ZIP
integrity, native-only scans and exported Mac self-test passed. Exported
bridge: 39 opponents / 1041 actions, ordinary seed 424242 autoplay
30 wins, revision 227, identical status after reload. Completed 0.12.16
profile read without writes. Exported PCK: 181 raster, 30 inventory,
512 chamber and 562 pan frames, 278 world steps, magic, 621 monsters,
34,224 pair and 5,178 guard keys, 27,225 pose transforms, 1170 story pages and labels, 299 scene frames,
131 sky positions and 32-win Studio campaign. Assisted journeys (early /
late): 38 / 36 wins, 82 / 78 moves, 41 / 39 preparations, 9 shops each,
126 / 125 scenes. Original BIN and CUE hashes unchanged as recorded in
VERIFY_V01221.md. Windows package inspected, not run on a physical PC.

ZIP SHA-256:

- Mac 704f9e7e7d7cf2122d22f98809a4b6fecf11e0f8d65194d71406e57d237d6029
- Windows a722a85b35a202feb3b80c106bd2d73fc64c400135d7c56c99586a3de8dae5e3
