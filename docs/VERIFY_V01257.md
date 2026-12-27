# 0.12.57 — 2P Duel, Trade and the original duel table

Includes [0.12.56 graphics, autosaves and battle surfaces](VERIFY_V01256.md).
Comparisons use the supplied USA image and an offline software renderer with
the [firmware limitation](NATIVE_V011.md). They are reference comparisons of
chosen scenes, not a fidelity percentage.

## New

- [2P DUEL and TRADE](TWO_PLAYER.md): two saves, two controllers or one
  keyboard, and the rules that the comparison showed.
- [Duels against the computer](DUEL_TABLE.md) in the story, Free Duel and
  Studio campaigns use the same table. Buttons, comparison and the known
  differences are listed there.

## Rules and saves

New duels against the computer use rule set 2 of `MatchConfig`. It corrects
the computer's choice of cards, combinations, spaces, positions, targets and
set cards where the disc decided differently in the situations compared. A
duel saved in the middle keeps its rules. 0.12.56 and older cannot continue
a new duel or load a save after a trade.

## The end of a duel

Both modes were compared again from the last blow to YOU LOSE and to the
winner's letters. The panels are lit at once, slide away in the original's
steps and their numbers follow one field behind. In the lost duel compared,
what is left are the random rays of the blow and up to about 270 pixels in
the trails of the letters.

A used card lying face down is now drawn with the console's dot pattern. In
the scene where this was noticed it had been one color step too bright. The
pictures of eight other single-player and seven two-player recordings did
not change.

## Faults corrected

- Skipping a scene with a Studio card's own picture could stop the
  application. The picture is now prepared before the drawing threads need it.
- A story duel set up its board again after every move.

## Checks

- `solo_smoke` plays duels with buttons and compares the table with the
  engine. All 39 opponents were played this way.
- `earned_route` replays the earned story through the application: 8,816
  steps with 9 shops and 170 rematches, on the new table.
- `hd_option_smoke` also switches the graphics while the opening flight runs.
- `hd_parity` compares 21 pictures of the end of a duel, 349 in all.

See [packaged results](RESULTS_V01257.md).
