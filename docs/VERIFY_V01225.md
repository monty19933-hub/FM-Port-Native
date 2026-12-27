# 0.12.25 — World Tournament and rescue

Uses the private USA comparison setup and firmware caveat of
[0.12.20](VERIFY_V01220.md). No reference runtime or recording is needed
to play. Shortened reference duels with low opposing LP and a known
one-card finisher in disposable RAM. These are presentation and route
checks, not evidence for the opponent AI, starter decks or damage rules.

## Native dialogue

Compared against the corresponding 320×240 RGB555 reference buffers.
Match the arrow phase, selection bar intensity and settled eye state.
The new story_frames_smoke.gd checks SHA-256 over native RGB8 sequences.
The 244 checks (18,739,200 pixels) include:

- Opening duel wins and menus, Teana's farewell, Jono's win reaction,
  Seto's loss, both friends and the replay prompt.
- Tournament rounds 9–17 and the return to Egypt: all nine opponents,
  nine shop conversations, Shadi's shop and mind scenes, the blank cards,
  Bakura's two expressions, Isis and the Necklace, Kaiba and the Rod.
  In particular 1a78b5/1a78e6 are Shadi's loss path, not the shop.
- Early rescue at two High Mages, the first labyrinth victory, the 19
  Seto rematch pages and 13 post-win pages. The route uses the first
  Seto duel flag. The alternative greeting is checked separately.
  Trace the maze via right/right/left/right while the rescue is active.
  A separate post-win capture entered the Seto sequence at the maze exit
  then completed his duel. Jumping past that duel gives a false shop menu.
  The real return after 1acd6e is the city, cursor 4, world index 0.

WA 48/59/60/61, 47, 49, 52–55, 57, 63 and 62 include post-duel variants.
For a sprite layer the LE16 at +2 also selects the atlas bank. A cell
can select the third strip independently. Matching a palette alone
doesn't identify the right pose or even the right record.

## Sky

F7 05 07 82 at 1a81f7, WA 1c54000. Set (x,y) to (0,-96), hold for
30 presentation ticks, then move to (-140,0) in 130 steps, rounding
each axis to nearest. Place the character layer at (x,y+96) and add
the light bank at (x+192,y). The first confirm during motion completes
the pan; it does not submit a dialogue choice.

All 131 positions including endpoints matched, 10,060,800 pixels,
comparing the nominal field or its neighbor. Excludes the transition
flash. Sampled frames are not continuous confirmation of timing,
motion, music or the rest of the campaign. Other choices, alternative
outcomes and emulated firmware differences still need comparison.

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

- Mac 3c7c489daf7e326814be4285cd855d30fc2a5f0683f63c09ff3f6c001d653277
- Windows a53a047ce4c8f56d6b6d27abc4440b65ce3688f39f1ec81e581f944512e6c755
