# 0.12.64 — Lights where they belong

Follows [0.12.63](VERIFY_V01263.md). The rules are the same, and saves of the
two versions work in both, also those made in the middle of a duel.

## Changed

The lights of an attack in a 3D battle are flat pieces. They had been recorded
once for each card, against one opponent and through one camera, with a single
depth for each piece. Since 0.12.63 every pair of monsters has a camera of its
own, and pieces with only one depth could not follow it well. Large lights that
fly from one monster to the other were sometimes clearly elsewhere.

- **True places.** The original played every recorded battle again with the same
  random numbers under three cameras. From the three pictures follows how
  far away each corner of each light is. 99 percent of the lights that can
  move now have such a place, a few of them worked out from the pieces next to
  them.
- **Following the opponent.** Two more runs, in which the effect was told that
  its target stands elsewhere, showed which lights go along with the opponent,
  how far, and since when. A ball that has left the attacker still flies to
  where the opponent was at that time, as in the original.
- **Large and small opponents.** 41 of the attacks and 39 of the replies spread
  their lights over the whole opponent. They now become wider, higher and
  deeper with it.
- **Outside the old picture.** What the recorded camera did not show was missing
  when another camera looked there. It is drawn now.
- **Glows and rays.** Glows of several pieces turn to the camera around one
  middle and stay whole. Domes, rings and rays stand in the arena with joined
  corners.
- **Right up to the camera.** Close to the glass the original enlarges nothing
  more than twice, and leaves out pieces that would become too large. The
  port does the same.

The two new files take 98 MB. Drawing a picture of a battle takes up to a sixth
longer than before.

## Checks

The original ran in the private software renderer described in
[TWO_PLAYER.md](TWO_PLAYER.md). These are comparisons with that renderer. The
battles in them are not the ones that were measured. Distances are in pixels of
the original 320 × 240 picture, from each light to the nearest of the same kind.

| Compared | 0.12.63 | 0.12.64 |
| --- | ---: | ---: |
| 221 attacks on another opponent, mean distance | 8.1 | 6.1 |
| the same, median of a card on average | 6.2 | 4.4 |
| the same, lights with nothing like them nearby | 22 % | 13 % |
| 115 replies to another opponent, mean distance | 6.8 | 4.2 |
| the same, median of a card on average | 5.4 | 2.9 |
| the same, lights with nothing like them nearby | 19 % | 11 % |
| 37 attacks on a second opponent, mean distance | 7.5 | 5.9 |
| 34 replies to a second opponent, mean distance | 9.2 | 7.2 |
| 71 films of an attack, mean difference in steps of 31 | 1.77 | 1.51 |
| 14 films of whole battles, mean difference in steps of 31 | 2.93 | 2.57 |

Of the 221 attacks 118 came clearly closer and 6 went further away; of the 115
replies 59 and 4. Of the 71 films 37 are clearly better, 3 worse. Of the 14
whole battles 12 are better and 2 worse, 183 against 427 and 189 against 360;
both end in explosions of random pieces.

`battle_smoke` now holds 122 lights of the original against the port: half lie
within 1.4 pixels, nine tenths within 11.4. Without the new places half of them
are more than 8 pixels off. The lights belong to 19 cards that were chosen
because the port comes close on them and the old way did not, so this guards
against mistakes and does not say how close all cards are. The test also reads
the places of all cards from the first to the last byte, and draws 640 pictures
in eight lanes at once, as the game does, against one lane alone.

The full check of the project passed with clean logs: 12 engine tests, all
interface tests, seven ways through the whole story with 36 to 39 won duels
each, and a campaign with a card pack with 31. The recorded campaign, played
through the screens of the game, matched the recording in all 9,220 saves up to
the credits. In real windows the clocks of the battles kept time, and 538
pictures of Remastered matched the original ones.

Four of the heaviest battles that use the new places (357 against 620, 380
against 427, 299 against 720 and 360 against 462) were timed in a window as
well. Each showed all of its 1,253 to 1,759 pictures and started all sounds in
order, no later than without the places. This was an M5 Max; a slower computer
may leave out pictures but keeps the time.

## Known differences

- Sparks, smoke and explosions of many effects start at random places in the
  original, and some glows pulse at random. The port shows those of one
  recording. How much of the distance that is left comes from this was not
  measured.
- Cards 459, 61, 147 and 242 came out less close than before in the comparison,
  459 because its glow pulses at random.
- About one light in a hundred has no measured place and is moved by its depth
  as before. Most of them belong to 9, 148, 366, 380 and 551.
- Pieces that bend the picture behind them, like glass, stay where they were in
  the recording.
- How long the original slows down depends on both cards. The port knows it for
  each card against one ordinary opponent, so a heavy reply can end up to 24
  ticks earlier or later. Before a held defense the original can wait a few
  ticks longer.
- 103 cards were too weak to strike back in the comparison of 0.12.63. Their
  replies use the rule that fits weak cards best.
- The ways of the camera come up as often as in the original, but the same duel
  need not get the same one.
- The first 3D battle after the start of the game needs about a second to
  prepare. Later ones need a tenth to a quarter of a second.
- The duel table's own differences are in [DUEL_TABLE.md](DUEL_TABLE.md). An
  attack starts up to 17 fields sooner because nothing is read from a disc.
