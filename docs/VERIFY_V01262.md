# 0.12.62 — Every card on its own path

Follows [0.12.61](VERIFY_V01261.md). Finished saves work in both directions
since 0.12.58. A duel that was begun with this version and saved in the
middle needs this version, because one rule changed.

## Changed

- **Replaced monsters.** On a full field the computer puts a card over one of
  its own monsters. The original asks for this as for a set card, but turns it
  on the way, so it lies face up. The port left it face down. New duels use
  rule set 3; older duels keep their rules to the end.
- **Light of a combination.** Rays and sparks take a random direction each
  time, as in the original. Until now one recorded direction was always used.
- **Throw of a combination.** How far the cards are thrown is random as well,
  and with it the length of the scene: 33 to 37 fields.
- **Turning cards.** Cards on the table turn over with the calculation of the
  camera instead of corners read off by hand. Three things were wrong before:
  - In the far row they leaned upward instead of downward when the turn ended
    while the camera was near them.
  - A spell that reveals cards tipped those in defense on the opponent's side
    the wrong way.
  - Near the player single edges were a pixel off, up to 1,099 of 76,800
    pixels in a picture.
- **Set cards.** A card from the back row takes the path of its own space to
  the middle. Until now only the fifth space was right; the others used its
  path, shifted. When its large picture fades, the first field no longer
  stretches it.
- **Set equip cards.**
  - The bars name the card and its monster at the moments the original does.
  - The cross-hairs return to the column in which they were last used. They
    share it with the choice of a target.
  - The scene was about 16 fields too long. Your own cards turn over while
    they fly. Only those of the computer, and both players' in 2P DUEL, turn
    on the spot first.
- **Several marked cards.** While you choose a space, the bar names the card
  the pointer was left on.
- **Flying cards** round their position like the original's.
- **Dark Hole and Dragon Capture Jar.** For the opponent's fifth space the way
  into the vortex had been continued from its neighbors. Now it is measured.
  Corners were up to 10 pixels off with Dark Hole and 5 with the jar.
- **Very wide triangles** are left out, as the console's graphics chip does.
  Before, only very high ones were.

`research/merge_effects.py` no longer stores rays and sparks, which shrinks
its file from 71 to 18 KB. It also fills the one field per scene that the
recording misses, which had been repaired by hand.

## Checks

The original ran in the private software renderer described in
[TWO_PLAYER.md](TWO_PLAYER.md). These are comparisons with that renderer.

| Compared with the original | Result |
| --- | --- |
| Rays and sparks of 4 combinations, from the same random number | 8,936 shapes, none wrong |
| The same for 4 recordings of equip cards | 2,522 shapes, none wrong; one ray in each is 540 lines high, and neither side draws it |
| Length of the throw, 6 random numbers from 0 to 255 | all right |
| Corners of turning cards near the camera, all that the films show | explained by one formula |
| Cards turned by a spell, 4 films, 285 positions | all corners right; 10 of 1,140 brightness values one step of 255 off |
| Far row, two films from the end of the turn on | no difference but two digits of the score panel and pictures exchanged for the test |
| Four duels with cards turning near the player | no difference left from turning cards |
| A computer that replaces its own monster, 4 films | same order, camera and figures; the original waits 18 fields longer after the choice of the space |
| Set cards rising from all five spaces | all corners right |
| A set equip card on a monster, from the button to the end | in step; differences only in random sparks and a picture exchanged for the test |
| Aiming at a monster and going back | no difference |
| Your own combinations: an equip card, a monster and two marked cards | in step; the throw differs by its random length |
| Cards on their way into the vortex, 25 paths | 20 were right, 2 are replaced, 3 do not appear in the new films |

The recorded campaign was generated again with rule set 3. All 9,220 moves and
the final save are the same as before. Only the rule number inside the saves
differs.

All of this ran on the final sources:

- `scripts/verify.sh` with the long story runs: 47 jobs and 12 engine tests, no
  error. No fingerprint of the port's own pictures had to be renewed.
- The graphical part: three clocks, the switch between Original and Remastered,
  and 444 Remastered pictures against the original ones.
- The recorded campaign, played through the screens of the game: all 9,220 saves
  on the way match the recording, up to the credits.

Tests added: `merge_light_smoke` (light, throw and length),
`turning_cards_smoke` (corners read from the original, both players) and
`carried_cards_smoke` (set cards, flights, and who turns when).

## Known differences

- The port reads files at once. An attack can start up to 17 fields sooner,
  the first password up to 16, and messages about the memory card are shorter.
- With several marked cards the original dims the others in the very field in
  which a button is pressed. The port does it one field later.
- The original slows down under load, so some effects last a few fields
  longer there.
- The random numbers follow the original's rule but start elsewhere, so a
  scene does not repeat a certain scene of the original.
- A few joins between scenes have no recorded connection and use a plain fade.
- 3D battles without a recording are reconstructed. In the Library room the
  camera can be one step off for some monsters.
- Left out on purpose: pauses for reading the disc, and the two messages about
  a duelist code after the name. OPTION opens the graphics choice of this port.
