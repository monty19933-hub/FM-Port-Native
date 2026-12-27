# 2P DUEL and TRADE

Both original main-menu modes, included since 0.12.57. They use
the same private import as the rest of the game.

## Two saves

The PlayStation game reads player 1 from the memory card in slot 1 and
player 2 from slot 2. Here the slots are two save files. Slot 1 is your
ordinary campaign. If slot 2 is empty, the menu offers a new game for
player 2 or lets you choose somebody's `.fmprofile`. The chosen file is
copied; the file itself never changes.

F8 on the main menu shows both slots. There you can start, choose or
export player 2's save, or continue its story. After a restart the game
always uses slot 1 again.

- Two copies of one save cannot duel or trade, as on the original. Each
  new save has its own duelist code.
- A 2P DUEL changes neither save. Nobody wins a card. The results show the
  winner's grade without POW or TEC.
- A trade changes both saves or neither. A copy of each is kept first (F7
  lists those of the save in use).
- Applications before this version cannot load a save after a trade. Keep
  a backup if you use both.

## Buttons

Two controllers work as on the console: the first belongs to player 1. Both
players can also share the keyboard.

| Button | Player 1 | Player 2 |
| --- | --- | --- |
| Directions | arrow keys | I J K L |
| Cross | X or Enter | H |
| Circle | Z or Esc | G |
| Triangle | S | Y |
| Square | A | T |
| L1, R1 | Q, W | U, O |
| L2, R2 | 1, 2 | 7, 8 |
| Start | E or Space | P |
| Select | Tab | ] |

In a duel: Up marks a card, Down or Circle unmarks it, left and right turn
the raised card, Triangle shows a card, L1 or R1 switches a monster between
attack and defense, Start ends the turn and Select asks whether to leave.
On an enemy target Cross plays the card battle and Square the 3D one. Only
the player whose turn it is can play.

In Trade: Cross offers a card, Circle takes the last one back, Square
settles, Triangle shows the card, Start and Select change the order, left
and right change the columns, L1 and R1 turn a page and L2 and R2 jump 50
cards.

## How it was compared

The original ran from the supplied disc in a private, offline software
renderer with the [firmware limitation](NATIVE_V011.md) of the earlier
comparisons. These are reference comparisons, not validation on a console.
The same buttons were played in both, then pictures were compared at
320x240 in 15-bit color, field by field where something moves, together
with the sounds and the order of the steps.

- The table, hand, card view, star choice, crossing between the seats, the
  opening flight, attacks, results and the letters of the winner agree
  except for the differences below. `table_camera_smoke` checks 2,048 camera
  positions of the results page against the measured corners.
- Combinations: the light of each kind of burst comes from recorded shapes
  (`research/merge_effects.py`), its rays and sparks from random numbers like
  the original's (since 0.12.62).
- Spells and traps: recorded shapes for each effect
  (`research/spell_effects.py`). Both tools keep corners and colors, never
  picture data.
- Trade: 28 of 28 pages and situations.

## Rules found on the way

The two-player duel follows the disc's own routines. Some of what they
showed also applies to a duel against the computer, so new single-player
duels use it as well. They are also played on the same table
([buttons and differences](DUEL_TABLE.md)). A duel saved in the middle keeps the rules it began
with. Applications before this version cannot continue a new one.

- Nobody attacks in the very first turn of a duel.
- A monster on the field that receives a fitting equip card keeps its star
  and its position, and lies face up afterwards. If the card does not fit
  it is lost, and the player chooses the star again. An equip card that
  makes a fusion with the monster does so.
- Recovery stops at the life points a player began the duel with.
- Card 350 reveals the monsters of both sides, not only the opponent's.
- A fake trap ends the attack, although nobody is hurt.
- The first of the weakest matching traps answers an attack. If only fake
  or reversing traps match, the last of them does.

## Known differences

- Random sparks and rays use this engine's own stream, so single points of
  light sit elsewhere.
- The original slows down in some fields, by an amount that depends on its
  load. The port follows an average, within about 10 fields per scene.
- The pause before a spell card opens depends on the disc drive. The port
  uses one recorded value. Waiting for the memory card and for loading is
  shorter.

## Drawing

The table views, the turning card and the combinations are drawn ahead on
worker threads. A sound waits until its picture has been shown. On an M5
Max the longest frames took 22 ms in a combination and 20 ms in the card
view, and at most 16.5 ms everywhere else, in Original and Remastered.

## Tests

| Test | What it covers |
| --- | --- |
| `fmcore_versus` | Rules, order of turns, saves, trades, refused input |
| `two_player_smoke` | Slots, menus, rules page, a trade, leaving a duel |
| `versus_smoke` | Whole duels with the buttons of both players. Each random legal move must be asked for exactly once, and the table must match the engine. `--aim=rituals` and `--aim=traps` use decks made for them |
| `table_camera_smoke` | The integer camera |
| `turning_cards_smoke` | Corners of cards that turn over, for both players |
| `merge_light_smoke` | Rays, sparks and throw of a combination |
| `carried_cards_smoke` | Paths of set cards and flights, and who turns when |
| `hd_parity --group=versus` | 96 pictures of both modes, among them the end of a duel: Remastered list against the original pixels |
