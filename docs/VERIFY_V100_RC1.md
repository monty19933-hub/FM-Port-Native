# 1.0 test version 1 — Seven arenas

Version 1.0.0-rc.1. Follows [0.12.64](VERIFY_V01264.md). The rules are the same,
and saves of the two versions work in both. What is left to try before 1.0 is in
[TESTING_V1.md](TESTING_V1.md).

## Changed

**The places.** The original has an arena for each terrain: the coliseum, a
forest, a wasteland, a mountain, a meadow, the sea and the darkness. The port
showed every 3D battle in the coliseum. Now a battle takes place where the
duel does, with the sky or landscape that turns behind it, the waves and the
parts that move.

**The way into a battle.** After the button the cards settle, and the picture
goes dark from its edges to the middle while the music fades. The arena then
appears from above, and the camera circles down to the attacker for 2.7
seconds. All of that was missing. Only the black seconds in which the original
reads from the disc are still left out. The song of the battle is ready when
the arena appears.

**The pace.** The original slows down when a battle asks too much of it: each
step then stays on the screen for three to six fields instead of two. Until now
the port knew for each card how much it slows down against one ordinary
opponent; against others a counterattack could end more than a second early or
late.

- The port now works out how long the original would take over each step of the
  battle at hand, and stays as long. There is one measured time for the
  processor and one for the graphics chip, for the attack and the counterattack
  of all 621 monsters, and one for each arena. The port adds what the other
  opponent and the other camera change.
- 103 cards had been too weak to strike back in the earlier comparison and used
  a common rule. All of them have been measured now.

**The camera.** It follows the original's own steps at the start of an attack,
in shakes, in hard cuts and on the paths that 29 cards choose at random. Cards
119 and 364 hold their pose, and 179 and 364 hold their opponent, as long as in
the original.

**What is drawn.**

- See-through monsters: 41 monsters have parts like veils, water and flames that
  let the arena show through. They were drawn solid.
- Missing lights: plain triangles such as the red pillars of 152, the spikes of
  58 and the beam of 387; sparks of 94 cards; solid dots of 20 cards.
- The see-through dots of 68 cards stayed where they had been on the recorded
  picture. They now stand in the arena like other lights.
- 417 glitters, and 142 carries a flame in both hands.
- The flames around 009 burn for as long as it is there, and the torches of the
  coliseum flicker in the original's rhythm.
- Small patterns that repeat on a monster's body are drawn as a pattern and no
  longer smeared.
- The lightning of 30 cards, Blue-Eyes White Dragon among them, was missing in
  attacks and counterattacks, and so were the flying discs of some.
- White or colored flashes over the whole screen were missing in 25 scenes.
- An arena that an attack darkens stays dark until the effect lets the light
  back, also when the attack is already over. The port switched it on at once.
- Many beams and trails were torn at their seams, and round glows lacked a
  quarter or lost the opponent on their way. Those that were found are mended.
- Lights end in front of the camera where the original leaves them out, and
  round glows are closer to the original in what they cover.

**Remastered music.** OPTION, or F9 at any time, switches between Original (the
default) and Remastered. See [the README](../README.md#remastered-music).

**Remastered graphics.** The six new arenas and some lightning need new pages in
the private texture pack: run `scripts/build_hd_pack.sh` once more with `FM_HD_UPDATE=1`. Without
them these are shown from the original's textures.

## Checks

The original ran in the private software renderer described in
[TWO_PLAYER.md](TWO_PLAYER.md). These are comparisons with that renderer.

**Time.** For 40 battles that were not used for the table, the time was compared
with the original. One tick is 1/30 of a second.

| Off by | 0.12.64 | Now |
| --- | ---: | ---: |
| 40 attacks, on average | 1.5 | 0.9 |
| 31 counterattacks, on average | 5.9 | 1.7 |
| the worst counterattack | 40 | 11 |
| counterattacks off by more than 5 ticks | 12 | 4 |

The worst attack is 272 against 484, 15 ticks off; it was 12 before.

**Pictures.** Pictures of whole battles were laid over those of the original.
"Clearly different" is a pixel with a color more than 3 of 31 steps off. The
battles were drawn at random; cards that choose their camera at random are not
counted.

| | 60 battles, 270 pictures | 24 battles, 85 pictures just after an attack or at the end |
| --- | ---: | ---: |
| Clearly different, on average | 10.9 → 8.1 % | 22.4 → 12.3 % |
| Clearly different, median | 3.2 → 0.4 % | 17.2 → 10.0 % |
| Better / same / worse | 90 / 163 / 17 | 33 / 42 / 10 |

The worse ones that were looked at differ in smoke, sparks, explosions and
flames, which start at random places in the original, or by a pixel in the
camera.

**Lights.** `battle_smoke` holds 122 lights of the original against the port.
Half lie within 1.4 pixels and nine tenths within 6.1 (0.12.64: 11.4). Their
moments were counted in ticks of the port before the new pace, so the test now
looks for each within five ticks; that the steps are the right ones was checked
in the original for the 46 lights that could be found there again: the port
shows them at most two steps apart. The time has a test of its own.

**The recorded tracks.** The fingerprint of all tracks changed with the lightning.
Of 621 attacks and 621 counterattacks, 591 and 594 are the same to the byte as
before it, and in the others packets were only added.

**Remastered music.** All 57 songs have the length and the loops of the originals.
49 originals clipped somewhere, no remastered one does. The loudness follows
the original's (correlation 0.97 in the middle, 0.80 at worst). A song takes 0.2
to 2.3 seconds to work out. This was measured, not judged by ear.

**Darkened arenas.** The light of the arena was compared step by step in 20 battles
with cards that change it: 18 stay within 4 of 168 levels of the original up to
the end, the other two, both replies of 717, within 6.

**The project's check.** `scripts/verify.sh` passed with clean logs: 12 engine tests,
all interface tests, seven ways through the whole story, a campaign with a card
pack, and the long replay of the recorded campaign through the screens. In real
windows three battles kept their clocks, the Remastered switch worked on eight
screens, and 585 Remastered pictures matched the original ones.

Six more runs of heavy battles with lightning (203, 259 and 717 against 2, and
126 against 190; the first two in both looks) showed all of their 1,206 to 1,758
pictures and ended within 0.03 seconds of the expected time, on an M5 Max with
other work on the computer. A battle was ready 73 to 168 milliseconds after the
cards were known.

Three checks were changed, not only added to: the fingerprint and the moments of
the lights described above, and the start of the battle clock, which took the
first picture of the new way into the arena, some 80 ticks before zero, for a
step back in time.


## Known differences

- Sparks, smoke, explosions, light clouds and the reaction of a monster that is
  hit begin at random in the original. The port shows one recorded way.
- Each bolt of lightning has the shape it had in the recording.
- A counterattack can still end up to 11 ticks early or late, an attack up to 15.
  Battles that end in a tie were compared only twice.
- In bright pictures of some cards, such as 386, parts of an effect still lie
  differently.
- The end of a win of 19 against 364 lasts 85 steps instead of 88.
- The few seconds of black in which the original reads from the disc before a
  battle are left out on purpose.
- Remastered music leaves movies and sound effects as they are.
- The Windows build was only built and checked on a Mac.
- The duel table's own differences are in [DUEL_TABLE.md](DUEL_TABLE.md).
