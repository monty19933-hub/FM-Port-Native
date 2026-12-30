# 1.0 test version 1 — packaged build results

Version 1.0.0-rc.1. See [what changed](VERIFY_V100_RC1.md) and
[what to try](TESTING_V1.md). `fmcore-bridge` is byte-identical to 0.12.64 on the
Mac, so the rules and saves are the same. Saves work in both versions, also those
made in the middle of a duel.

## Real-time measurements

M5 Max, 960×720, Godot 4.6.3, Dummy audio, the packaged Mac build with its
window in front. Clocks ran one at a time, with other work on the computer.

| Battle | Graphics | Frames shown | Time | Expected |
| --- | --- | ---: | ---: | ---: |
| 072 vs 017 | Original | 1,607/1,607 | 53.756 s | 53.730 s |
| 072 vs 017 | Remastered | 1,607/1,607 | 53.753 s | 53.730 s |
| 558 vs 009 | Original | 1,742/1,742 | 58.272 s | 58.244 s |
| 558 vs 009 | Remastered | 1,742/1,742 | 58.249 s | 58.244 s |
| 126 vs 190 | Original | 1,758/1,758 | 58.802 s | 58.779 s |
| 203 vs 002 | Original | 1,402/1,402 | 46.899 s | 46.876 s |
| 259 vs 002 | Original | 1,636/1,636 | 54.718 s | 54.700 s |
| 717 vs 002 | Original | 1,206/1,206 | 40.324 s | 40.323 s |

All sound cues of 072 vs 017 were requested in order. The last four battles are
among the heaviest, with the new lightning.

## Verification

- `scripts/verify.sh` passed on an exact copy of the sources of this build: 12 of
  12 CTests and all headless checks with the earned ending, seven story routes
  and the self-test. Its window part passed the day before, with the same
  application: three clocks, the Remastered switch on eight screens and 585
  pictures in 7 groups.
- The long replay of the earned story through the screens passed: 9,220 saves,
  each identical to the recording, up to the credits.
- Exported Mac player, with the packaged helpers: self-test, 39 opponents /
  1,059 actions, startup and reload, opening, menus, all 305 story scenes, deck,
  name page, cards for each win, magic, music, autosaves, duel frames, all 621
  monsters, card impacts, Studio and its campaign, all seven story routes, 2P
  menus and trades, three 2P duels, seven duels against the computer, the pace
  and the lights of 3D battles, and 181 pictures in Remastered.
- With controller events only: the start, the menus, a duel that is won and the
  options, headless and in a window.
- The game and Studio were opened from the extracted Mac ZIP. The game showed
  both signs, the movie and the title, and left no temporary file behind.
- Both Mac bundles passed strict signature checks. Both package audits, the
  Windows helper checks and both ZIP integrity tests passed. The Windows
  build was not run on a Windows machine.
- The packages contain no texture pack, model files, saves or disc data.
- Both ZIPs are 116 MB smaller than those of 0.12.64: see-through parts of
  monsters are drawn live, so their recorded copies are gone.
- No controller was connected. All controller events were simulated. Nobody has
  listened to the remastered music for this check.
- `two_player_smoke` passes, but Godot reports script and shader resources in use
  when it exits, as in 0.12.60 to 0.12.64.

SHA-256 of the packages:

- Mac Universal: ce4737233c633c88c9cde99d02828578830fa457360b8b2e7fa8bcdcb131c6db
- Windows x64: 0462f381d47ee8eeb8579e4d4e3bd7764aeec62a94c2dab5e505f47c106652a2
- Game and Studio PCK on both platforms: 9170d8ca4c41e7e0067081e3a2a1470ae9ad000dcc42fc82c55507681e935201
