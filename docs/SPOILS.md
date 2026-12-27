# Cards for each win

The original gives one card for a won duel and chooses it from one of three
tables, by how the duel was won: one for S and A with POW, one for S and A
with TEC and one for everything else. This port deliberately leaves that out.

## The choice

NEW GAME asks how many cards each win brings, from 1 to 15. Left and Right
change the number by one, Up and Down by five, X decides and Z goes back to
the name. The number belongs to the save and cannot be changed later. It
counts for the story and for Free Duel. Player 2 is asked as well, and so are
new pack campaigns in Card Studio.

## The draw

Each card is drawn on its own, so the same card can come more than once:

1. One of the opponent's three original tables, each equally likely.
2. A card from this table with the original's odds.

POW, TEC and the grade have no part in it. A card that was only in the POW
table is as rare as a third of its old chance there, but can come from any
win. The three tables are read from your disc.

A guest from Card Studio has no tables. The first card is the first card of
its deck as before, any others are drawn from the whole deck.

Star chips are the original's: one to five by the grade, once for each win
and not for each card. The grade itself is no longer shown after a duel
against the computer.

## The results

Every different card is shown at full size with its text. It arrives face
down and turns over. Copies are shown once with their number. The results page
then has all of them next to each other in place of DUEL SKILL, POW or TEC and
the grade. The two pages of statistics and the page of a lost duel are the
original's, except that the latter no longer has the empty DUEL SKILL and
SPOILS labels.

## Saves

- Saves from before this choice continue with one card for each win. A duel
  that was already running ends with the original's rule.
- Older versions cannot continue a duel that was begun with the new rule.
- The cards are part of the saved duel. They are drawn again from the
  recorded moves when it is loaded and have to agree.

## Checks

- `fmcore_spoils` draws 60,000 cards for each of the 39 opponents and compares
  every card with its expected share, plays duels with 1 to 15 cards, reloads
  them, and refuses saves in which the cards or their number were changed.
- `fmcore_corridor` still compares the original's rule with the disc.
- `spoils_smoke` answers the question in New Game, wins duels, turns through
  the cards with the keys and checks that Card Studio is locked and opens.
- `hd_parity` compares the new pages in both graphics modes.
