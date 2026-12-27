# 0.12.58 — Cards for each win

Includes [0.12.57 2P Duel, Trade and the duel table](VERIFY_V01257.md).
This version departs from the original on purpose: the number of prizes, the
way they are drawn and the pages after a duel are this port's own.

## New

- NEW GAME asks for [1 to 15 cards for each win](SPOILS.md). They come from
  the opponent's three tables together. The grade, POW and TEC have no part.
- The cards won are shown at full size, one after the other, before the
  results. The results page shows all of them small.
- [Card Studio](CARD_STUDIO.md) is locked until the campaign has been beaten.
- 2P DUEL keeps the grade of the winner without POW or TEC.

## Rules and saves

- Older saves continue with one card for each win. Their running duels end
  with the original's award.
- 0.12.57 and older cannot continue a duel begun here.
- The original award is still in the engine for those duels and for the
  comparison with the disc.

## Fault corrected

- In Remastered, the card faces kept for reuse were not released when the
  application closed. The system reclaimed them, but Godot logged errors.

## Checks

- `scripts/verify.sh` passed: 12 of 12 CTests and all headless checks with
  the earned ending, seven story routes and the self-test.
- `fmcore_spoils` compares 60,000 draws for each of the 39 opponents with the
  expected share of every card, plays duels with 1 to 15 cards and refuses
  saves with changed cards or numbers.
- `fmcore_journey` earns the ending twice with the new award and twice with
  the original's.
- `earned_route` replayed the earned story through the application: 9,220
  steps with 9 shops, 170 rematches and all 186 cards won. The replay was
  divided into seven parts. Each began with a save whose checksum was the one
  recorded for that step, and the totals were checked over all parts.
- 39 duels begun with the 0.12.57 helper were continued with both versions.
  Every one of 205 further moves gave the same state.
- `hd_parity` compared 182 pictures of the menus, the duel and 2P DUEL in
  both graphics modes. In the small row of card backs in NEW GAME, Remastered
  leaves out the row and column that the console doubles.

See [packaged results](RESULTS_V01258.md).
