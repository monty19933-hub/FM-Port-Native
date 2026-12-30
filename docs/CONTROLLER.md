# Playing with a controller

Since 0.12.59 the whole game can be played with a controller, from the title
to the credits. Connect it before or during play; nothing has to be set up.
The names below are those of the PlayStation. On an Xbox controller Cross is
A, Circle is B, Square is X and Triangle is Y. Select is the small button on
the left (View, Back, Share or Create) and Start the one on the right.

## Everywhere

| Button | Action |
| --- | --- |
| Directions or left stick | Move. Held, they repeat in lists. |
| Cross | Confirm, next page |
| Circle | Back, no |

## On each screen

| Screen | Button | Action |
| --- | --- | --- |
| Opening signs and movie | Start | Skip |
| Title and main menu | Start | Confirm |
| Main menu | Select | Both players' saves (F8) |
| Name | Start | Jump to END |
| Name | Circle | One letter back |
| Cards for each win | Left, right / up, down | One card / five cards |
| Profile menu | Select | Autosaves (F7) |
| Story, map and card shop | Select | Profile menu: deck, Free Duel, library, password, save (F6) |
| Build Deck | Left, right | Deck or chest |
| Build Deck | Cross or Square | Move the card to the other side |
| Build Deck | Triangle | Look at the card |
| Build Deck | L1, R1 / L2, R2 | Eight rows / fifty rows |
| Build Deck | Start, Select | Change the order |
| Cards won and results | Left, right | Turn the pages |
| Cards won | Circle | Straight to the results |
| Library | Cross | The card, then the room of its monster |
| Library | Circle | Back |

The graphics and the music are under OPTION on the main menu. Duels have their own list of
[buttons](DUEL_TABLE.md). In [2P DUEL and TRADE](TWO_PLAYER.md) the first
controller belongs to player 1 and the second one to player 2. Everywhere
else every connected controller works.

## Still needs a mouse or the keyboard

- Choosing files: the import of your disc and saves from another computer.
- Card Studio, which is a desktop editor.
- The desktop menu (Esc), sound on and off (F3).

## How it was checked

`app/tests/controller_smoke.gd` plays with nothing but the events a controller
sends: a new game with name and number of cards, the opening, the map, the
card shop, a whole story duel, the cards won, Free Duel, password, deck,
library, options, autosaves and saves. `two_player_smoke.gd -- --pads` does the
same for TRADE and 2P DUEL with two controllers. The events are simulated. No
controller was connected to the computer this version was made on, so the
button layout of a certain model could still differ. Godot knows the layout of
common Xbox, PlayStation and Nintendo controllers.
