# 0.12.61 — When the original answers

Follows [0.12.60](VERIFY_V01260.md). The rules and the save format did not
change: 0.12.58 to 0.12.61 can load each other's saves.

## The gap

0.12.60 had the right pictures and the right movements, but a scene often
began one or two fields sooner or later than in the original. A recording and
the port were therefore laid side by side from the button press on. The goal
was one constant distance between them, through every scene.

## Changed

- Duel table: every button answers after the original's delay. Moves of the
  pointer and the camera, combinations, spells, attacks and the return to the
  table follow each other without gaps. The camera and the turning cards were
  rebuilt ([details](DUEL_TABLE.md)).
- Story: the pauses between fades, portraits and text. A portrait after an
  even fade, a white fade with text, and a change of room are now exact.
- Main menu: the page darkens 18 fields after its rows left, and NEW GAME
  leaves like the others.
- Messages: the box falls and leaves at the original's times. Its arrow has
  four pictures of nine fields and goes as soon as the message is answered.
- LOAD, SAVE, Free Duel and Trade accept the original's buttons only. Cross or
  Square answers a question and closes a message, Circle and START do not, and
  the second player has no say in loading. Circle also closes the instructions
  of Trade. On the keyboard X, Enter and Space confirm as before.
- Trade: pauses around the instructions, the card view and the exchange. The
  lists change when the box has gone.
- Duel table: the pointer under the hand appears, blinks and leaves in the
  original's fields, for both players and the computer.
- Password page: the card turns over, the text is typed letter by letter, and
  the star chips count down at the original's speed. The bar pulses half as
  fast as before. The four arrows have their own clocks; those at the sides
  stand still while they are hidden. Circle does nothing while a card is
  shown, and Square answers a card but not the first page.
- Turning cards everywhere: corners are rounded as on the console, and the
  pieces of a card are drawn in its order, so their seams match too.
- Remastered: turning cards are drawn from the new movement. The large card
  back no longer has seams. That needs two new pictures: run
  `scripts/build_hd_pack.sh` with `FM_HD_UPDATE=1`.

## Checks

All recordings are 320x240 pictures in 15-bit color.

| Compared with the original | Result |
| --- | --- |
| Camera of the duel table, 226 positions | 54,240 corners, none wrong |
| Duels against the computer, 30 recordings | constant distance, apart from the differences below |
| 2P duels, 14 recordings of combinations and battles | constant distance |
| Story, changes of scene, portrait and text | constant distance |
| LOAD and SAVE boxes | constant distance, no differing pixel |
| Card loader | constant distance, 6 pixels in the button symbols |
| Free Duel, message and arrow, 190 fields | no differing pixel |
| Trade, all pages and a full exchange | constant distance, at most 6 pixels, 24 while fading |
| Password page, 28 recordings, 23,626 fields | no differing pixel; see below |
| Turning card in the Library | corner order the same in all 7,424 squares |
| World map, fade into a place | same as in the city |

The pictures of a test duel, up to two scenes of each kind, were also requested
at the time they are due. In Original and Remastered at most two in a row were
late, at the start of a scene. While other programs kept the computer busy,
64 pictures of Dark Hole were late once, in Remastered.

`scripts/verify.sh` runs the tests of the project. The smoke tests now wait
until the table has answered a button. `table_camera_smoke` checks all 226
positions of the camera.

The Remastered switch test once crashed the game: the lanes that draw a clip
filled in the new camera table at the same moment. That table, the light along
the path of a 3D battle and the redrawn boards now have a lock. `lanes_smoke`
lets four lanes meet there 1,200 times. It fails without any one of the locks.

The optional replay (`FM_REPLAY_STORY=1`) plays a recorded campaign through the
screens of the game. All 9,220 saves on the way match the recording, up to the
credits. Its frame limit was raised, because the table takes longer to answer.

The rounding of turned cards also applies to 3D battles, where it changes a few
pixels per frame. Old and new pictures were compared with the closest field of
a recording of the original. Its random camera and sparks can sit elsewhere, so
frames that differed in more than 12,000 of 76,800 pixels were left out:

| Battle | Changed pixels | Now right | Right before |
| --- | --- | --- | --- |
| 558/009, 541 frames | 511 | 508 | 0 |
| 558/374, 43 frames | 123 | 123 | 0 |
| 558/494, 70 frames | 205 | 193 | 3 |
| 072/017, 21 frames | 70 | 68 | 0 |
| 072/058, 16 frames | 38 | 35 | 1 |
| 003/009, 22 frames | 42 | 37 | 2 |

`monster_smoke` keeps fingerprints of the port's own pictures. Nine of them
changed and were renewed for this reason. In eight of these frames, 22 of 22
changed pixels now match a recording. 072/366 at 416 has no differing pixel
left, 558/001 at 568 has 1 instead of 13. For 558/001 at 75 the closest
recording still differs in 8,732 pixels, so its one changed pixel is weak
evidence. In the ninth, 003/009 at 462, one pixel changed and is wrong as
before. The rows taken from the original match in all of them, before and after.

A tenth fingerprint covers 19 frames of the summons together. Seven of them
changed, by 22 pixels. Five of the seven have a closely matching recording
(558 at 251, 003 at 128 and 235, 102 at 255, 701 at 265), and 9 of 9 changed
pixels match it. For 001 at 250 and 253 no recording with the same camera was
found among 58 random starts, so those 13 pixels are not settled.

The password page was compared from the end of its fade on. One difference
remains: the first card that is looked up can turn 16 fields sooner, because
the original reads it from the disc. No card with a password costs 100,000 to
950,000 star chips, so that part of the countdown was not measured.

## Known differences

- The port reads files at once. An attack can start up to 17 fields sooner,
  the first password up to 16, and messages about the memory card are shorter.
- The original slows down under load, so some effects last a few fields
  longer there.
- Random sparks and rays sit elsewhere. The light of a combination has one
  fixed direction.
- A few joins between scenes have no recorded connection and use a plain fade.
- 3D battles without a recording are reconstructed. In the Library room the
  camera can be one step off for some monsters.
- Not compared: a computer that replaces its own monster on a full field, and
  cards that turn over in the far row while the camera is near.
- Left out on purpose: pauses for reading the disc, and the two messages about
  a duelist code after the name. OPTION opens the graphics choice of this port.
