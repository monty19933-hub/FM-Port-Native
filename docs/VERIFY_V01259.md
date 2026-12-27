# 0.12.59 — Controllers on every screen

Includes [0.12.58 cards for each win](VERIFY_V01258.md). The rules, the saves
and the engine did not change: 0.12.58 and 0.12.59 can load each other's saves.

## The gap

Until 0.12.58 only the duel table, TRADE, the rules and the memory card
screens read every button of a controller. Elsewhere Godot reported the
directions but not Cross or Circle, so a new game, the story, the profile menu
and all dialogs needed the keyboard.

## New

- Cross and Circle work on every screen and in every dialog, on each
  connected controller. See [all buttons](CONTROLLER.md).
- One push of the left stick is one step. Before, a slow push could move
  several rows. A held direction repeats like a held arrow key.
- Select opens the profile menu from the story, the autosaves from the
  profile menu and both saves from the main menu.
- The first card of Card Library is selected when it opens, and Circle leaves
  the library.
- Triangle shows a card in Build Deck as it does in a duel.

## Checks

- `controller_smoke` goes through the game with controller events only: new
  game, opening, map, shop, a story duel from the first card to the last, the
  cards won, all pages of the profile menu, OPTION, both save lists and the
  question before a save is replaced. It also ran in a window with Remastered.
- `two_player_smoke --pads` trades and duels with two controllers.
- `scripts/verify.sh` runs both, with all earlier checks.
- The events are simulated. No controller was connected.

See [packaged results](RESULTS_V01259.md).
