# 0.12.63 — Battles as they really end

Follows [0.12.62](VERIFY_V01262.md). The rules are the same, and saves of the
two versions work in both, also those made in the middle of a duel.

## Changed

3D battles were recorded for each card against one fixed opponent. All other
pairs were put together from two recordings: the camera of one, then the camera
of the other. That fitted the timing but not the picture: heads were cut off,
cameras jumped, and some endings were missing. Now every battle is worked out
step by step from both cards, with the rules measured in the original.

- **Camera.** It looks at the middle of each monster, keeps a distance that
  depends on its size, circles, shakes with a hit and goes over to the other
  side, all in whole numbers like the original.
- **Motion.** Each monster changes from one motion to the next at the moment
  the original does. Repeated strikes, counterattacks and falls follow from it.
- **Held defense.** A defender that is not beaten is surrounded by a shield. It
  was missing. Most monsters have a turning crystal with a color at each
  corner, spellcasters a disc of light. The camera then stays with the
  defender, which leaves first, and goes to the attacker, which leaves last.
  Before, both faded at once and far too early.
- **Tie.** The attacker dissolves first. The camera goes over to the defender,
  which dissolves in lights of its own. Before, both dissolved at once.
- **The end.** The arena darkens after the last monster has gone, for 26 ticks.
  Before, this covered its fading.
- **Attack effects** are moved to where the new camera sees them. How depends
  on the card: most stand in the arena, some reach for the opponent, some always
  turn their pieces to the camera, and some lie still on the screen. Every card
  was compared with the original to find out which. Flashes over the whole
  screen stay where they are; without that they became a moving rectangle.
- **Chance.** 29 monsters choose between two, three or four ways for the camera
  when they attack or strike back; one choice can be to leave it alone. Before,
  each always went the same way. The seed of the battle decides, so the
  same battle always looks the same.
- **Heavy effects.** The original shows a picture longer while it draws much.
  How long was known only against one very large and one glowing opponent. All
  621 attacks and 593 replies were timed again against an ordinary one.
- **Large joints.** A limb that is enlarged more than eight times is cut off as
  in the original's 16-bit numbers. This changes the poses of nine cards.

On the duel table, the computer waits 18 fields after it has chosen a monster of
its own to replace on a full field, like the original.

## Checks

The original ran in the private software renderer described in
[TWO_PLAYER.md](TWO_PLAYER.md). These are comparisons with that renderer.

| Compared | Result |
| --- | --- |
| 70 recorded battles, worked out again from the two cards | the attack begins on time in 68, the hit in 67, the reply in 66 and its hit in 63; half of the 21,841 camera steps lie within 5 units and 91 percent within 20, where a full turn of an axis is 4,096; two of the monsters had chosen another way in the recording |
| 621 attacks, each repeated 8 times with other seeds, and 48 times where they differed | 585 monsters always lead the camera the same way, 29 choose, 7 differ only by a few ticks or one unit |
| 103 films, one for each way of the 29, against the port on the same way | mean difference 1.1 to 1.2 steps of 31; none at all for two of them |
| 14 films of other pairs, both outcomes | the first strike in the same tick in 13, two ticks off in one; the end of the attack at most 4 ticks off when the attacker wins, at most 24 after a reply |
| A win, field by field | camera, monsters, victory and fades 97 to 99.9 percent equal; the lights of the dissolving monster are random in both |
| A held defense with the crystal | 99.2 to 99.7 percent of the pixels equal after the hit |
| A held defense with the disc | 93 to 98 percent equal; the rest is one step of brightness |
| A tie of 558 with itself | same order and timing |
| 621 attacks and 518 replies against an opponent of another height | keeping the flashes in place lowers the mean difference of the attacks from 1.77 to 1.65 steps of 31; choosing the rule for each card gives 1.37 for attacks, and 0.85 instead of 1.14 for replies |
| The 14 films again | 2.84 with the chosen rules, 3.32 and 3.18 with one rule for all, 2.70 with the best rule for each film. Their pictures had no part in the choice, but one of them showed that a near tie must not count as "still on the screen" |
| A computer that replaces its own monster, 4 films | in step from the first field to the last; before, 18 fields early from the replacement on |

A tick is two fields, a thirtieth of a second.

The full check of the project passed with clean logs: 12 engine tests, all
interface tests, seven ways through the whole story with 36 to 39 won duels
each, and a campaign with a card pack with 31. In real windows the clocks of the
battles kept time, and 538 pictures of Remastered matched the original ones.
New are a test of the battles, of the camera ways and of the flashes
(`battle_smoke`), and a duel in which the computer replaces its own monster.
The recorded campaign, played through the screens of the game, matched the
recording in all 9,220 saves up to the credits.

## Known differences

- How long the original slows down depends on both cards. The port knows it for
  each card against one ordinary opponent, so a heavy reply can end up to 24
  ticks earlier or later. Before a held defense the original can wait a few
  ticks longer.
- Effects are made of flat pieces that were recorded with one opponent. Where a
  piece reaches from one monster to the other, it can lie some pixels off
  against a much taller or smaller one. Large lights that fly from one to the
  other can be clearly elsewhere when the camera takes another way than in the
  recording (seen with 269, 439 and 584).
- 103 cards were too weak to strike back in the comparison. Their replies use the
  rule that fits weak cards best.
- Sparks and smoke of many effects start at random places in the original. The
  port shows those of the recording. The lights of a dissolving monster are
  random in both.
- The ways of the camera come up as often as in the original, but the same duel
  need not get the same one.
- The first 3D battle after the start of the game needs about a second to
  prepare. Later ones need a tenth to a quarter of a second.
- The duel table's own differences are in [DUEL_TABLE.md](DUEL_TABLE.md). An
  attack starts up to 17 fields sooner because nothing is read from a disc.
