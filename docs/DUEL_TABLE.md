# Duels against the computer

Story duels, Free Duel and Studio campaigns use the same table as
[2P DUEL](TWO_PLAYER.md) since 0.12.57. The older presentation remains
only in the viewer of Card Library.

## Buttons

| Action | Keyboard | Controller |
| --- | --- | --- |
| Move | arrow keys | directions |
| Confirm | X or Enter | Cross |
| Back | Z, Esc or C | Circle |
| Mark and unmark cards to combine | Up, Down | Up, Down |
| Look at a card | S or I | Triangle |
| 3D battle, on an enemy target | A or S | Square or Triangle |
| Attack or defense position | Q, W or D | L1, R1 |
| End the turn | E or Space | Start |
| 3D model of the card in the hand | 3 | R2 |
| List of all legal moves | Tab or F1 | Select |

On an Xbox controller Cross is A, Circle B, Square X and Triangle Y. See
[all other screens](CONTROLLER.md).

The mouse works too: a click moves the cursor there, a second click on the
same card confirms, and the right button looks at a card or goes back.

Some buttons changed their meaning. Triangle used to switch the position and
now shows the card. Start used to open the list of moves and now ends the
turn. Both follow the original. Esc used to leave the duel and now goes back
one step; F1 has the ways out, and F2 opens Studio.

## What is new

- The camera flies around the table when the turn changes. The computer's
  hand, its cursor and each of its moves are shown one after another.
- Your turn follows the original from choosing a card to its guardian star
  and its space.
- The board stays in place during a story duel. It used to be set up again
  after every move.
- The glow of a stronger guardian star, the red light of a heavy direct hit
  and three strengths of blow.
- YOU WIN and YOU LOSE with the flight of their letters.
- Skipping a scene with a Studio card's own picture no longer stops the
  application.

## The computer's decisions

They were compared with the disc in chosen situations: what it plays and
combines, where, in which position, what it attacks, and when it uses a set
card. The corrections are rule set 2 of `MatchConfig`. Only new duels use
it. A duel saved in the middle keeps the rules it began with, and
applications before this version cannot continue a new one.

## How it was compared

The original ran from the supplied disc in the private software renderer
described in [TWO_PLAYER.md](TWO_PLAYER.md). The same situations were then
set up on this table. Pictures were compared at 320x240 in 15-bit color,
field by field, together with the sounds. Most scenes agree exactly.

These corrections came from it and apply to both modes:

- A used card turns dark before the camera moves on. A dark card back has
  the same grain as the original's.
- The pauses around choosing and placing a card, and the first fields of an
  attack.
- The path of falling cards, and the field in which they land.
- The color of the words GUARDIAN STAR over a target.
- After the last blow the panels are lit at once and slide away while the
  table appears.
- The camera (since 0.12.61). `table_eyes.gd` holds 226 positions as whole
  numbers, solved from the recorded corners of the squares. The game's own
  code turns them into 54,240 corners, and every one agrees. Face-up cards no
  longer sit half a pixel off in flight.
- Large cards turn in space, in small pieces like the original's, instead of
  being stretched between two edges (since 0.12.61).
- A button takes effect some fields after it is pressed, by an amount that
  depends on the button and the page (since 0.12.61).
- The pointer under the hand begins its eight pictures anew with every turn
  and goes on where it stopped when a card is taken. It appears one field
  before a player's hand is ready and leaves two fields before the cards sink
  (since 0.12.61).

## Known differences

- Random sparks and rays use this engine's own stream, so single points of
  light sit elsewhere.
- Waiting for the disc is shorter. An attack starts up to 17 fields sooner.
- The light of a combination takes a random direction in the original. The
  port always plays the one that was recorded.
- Not compared: a computer that replaces its own monster on a full field,
  and cards that turn over in the far row while the camera is near.

## Tests

`solo_smoke` plays duels with buttons. The table must ask for exactly the
chosen move, follow the computer from card to card and agree with the engine
at the end; any warning fails it. `-- --duels=12:3,30:4 --moves=40` picks
opponents, seeds and length. `earned_ending`, `earned_route` and
`story_journey` play the story on the same table.
