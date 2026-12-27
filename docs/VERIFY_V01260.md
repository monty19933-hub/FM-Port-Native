# 0.12.60 — The way the original moves

Includes [0.12.59 controllers](VERIFY_V01259.md). The rules and the save format
did not change: 0.12.58 to 0.12.60 can load each other's saves.

## The gap

Until 0.12.59 most pictures were right, but many changes between them were
not. Scenes were cut hard, menus appeared at once, and several pages were
simplified. This version compares the changes themselves, field by field.

## New

- The two signs and the opening movie play before the title. Start, Enter,
  Space, Escape, E or a click skips them. The title returns to the movie after
  about 50 seconds without input.
- Story: people walk in and out, change their expression, blink and speak from
  the first scene. Portraits fold in and out. Places fade into each other, with
  the white fade where time passes and the slow fade of the maps. The pointer
  and arrows of the city leave as soon as a place is chosen.
- Questions and shop menus end at their first and last row, and the bar pulses
  at the original speed. The shop menu slides, and SAVE uses the yellow box.
- Main menu: sliding entries with trails and page fades. LOAD and SAVE ask first.
- Name page: gliding cursor, flying letters and the YES/NO question.
- Build Deck: new motions, key repeat and sounds. Forty cards are kept without a
  question. At most three copies of a card fit in a deck. Square moves a card,
  L2/R2 jump fifty rows.
- Library: the magnifier over 722 cells, the flying card and the 3D room.
- Free Duel shows the deck before the duel. The password page was redrawn.
- Music and effects were mixed again after the original's sound hardware, and
  each menu page has its own piece.
- Remastered: 15 more textures. `FM_HD_UPDATE=1` adds them to an existing pack.

## Checks

- Recordings of the original compared with the story, differing fields: walk
  out, new picture, walk in and typing 0; change of pose 0 of 100; white fade
  with its text 0 of 140; folding portrait 0 of 38; even fade with unfolding
  portrait 0 of 149; question 0 of 17; answer, pose and text 4 of 120, with
  about 100 differing pixels each.
- `story_stage_smoke` runs every scene: 305 scenes, 1,272 page turns and 123
  hand-overs from one scene to the next.
- `menu_smoke` and `opening_smoke` are new as well. `scripts/verify.sh` runs
  all three with the earlier checks.

## Known differences

- After an even fade with a portrait the text starts one field early.
- A few joins between scenes have no recorded connection and use a plain fade.
  The fade into a place of the world map is assumed to equal the city's.
- Duel table: an attack can start up to 17 fields sooner, a face-up card can be
  half a pixel off in flight, and the pointer blinks one field off.
- 3D battles without a recording are reconstructed. In the Library room the
  camera can be one step off for some monsters.
- The way into 2P DUEL, TRADE and OPTION was not compared field by field.
- Left out on purpose: pauses for reading the disc, and the two messages about
  a duelist code after the name. OPTION opens the graphics choice of this port.

See [packaged results](RESULTS_V01260.md).
