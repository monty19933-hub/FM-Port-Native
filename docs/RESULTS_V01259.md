# 0.12.59 — packaged build results

Use this native development build. Every screen of the game can be played with
a controller. See [what changed](VERIFY_V01259.md) and
[all buttons](CONTROLLER.md). `fm-import` and `fmcore-bridge` are
byte-identical to 0.12.58, so saves work in both versions.

## Real-time measurements

M5 Max, 960×720, Godot 4.6.3, Dummy audio. Clocks ran one at a time while
other programs kept the computer busy.

| Battle | Build | Graphics | Frames shown | Time | Expected |
| --- | --- | --- | ---: | ---: | ---: |
| 072 vs 017 | packaged | Original | 1,498/1,498 | 50.126 s | 50.086 s |
| 072 vs 017 | packaged | Remastered | 1,498/1,498 | 50.094 s | 50.086 s |
| 558 vs 009 | packaged | Original | 1,742/1,742 | 58.245 s | 58.244 s |
| 558 vs 009 | packaged | Remastered | 1,742/1,742 | 58.262 s | 58.244 s |

072 vs 017 requested all 78 sound cues in order in both runs.

## Verification

- `scripts/verify.sh` passed: 12 of 12 CTests and all headless checks with
  the earned ending, seven story routes and the self-test.
- Exported Mac player, headless and in a window, with controller events only:
  new game, opening, map, card shop, a story duel of 22 moves, the cards won,
  Free Duel, password, deck, library, saves, autosaves and options. Headless
  with two controllers: TRADE and 2P DUEL.
- Exported Mac player, with the packaged helpers: self-test, 39 opponents /
  1,059 actions, startup and reload, name entry, cards for each win, magic,
  music, autosaves, duel frames, all 621 monsters, card impacts, Studio and
  its campaign, all seven story routes, 2P menus and trades, three 2P duels,
  six duels against the computer, the Remastered switch on eight screens, and
  182 pictures of the menus, the duel and the table in Remastered.
- The game and Studio were opened in a window from the extracted Mac ZIP.
- Both Mac bundles passed strict signature checks. Both package audits, the
  Windows helper checks and both ZIP integrity tests passed. The Windows
  build was not run on a Windows machine.
- The packages contain no texture pack, model files, saves or disc data.
  The 0.12.54 to 0.12.58 packages are unchanged.
- No controller was connected. All controller events were simulated.
- The long replay of the earned story was not repeated, because rules and
  engine did not change. It last passed with 0.12.58.
- `two_player_smoke` passes, but Godot reports 36 script resources in use
  when it exits, one more than in 0.12.58: the new controller script.

SHA-256 of the packages:

- Mac Universal: dc8bbd0ad32a126a3f012cae4b157622c1d3058ec2acb4801aabc7adf9367f7b
- Windows x64: 0a4c7f08bd24b9af60c5db5d88178995067172608286ce402d036636e27aa0f7
- Game and Studio PCK on both platforms: 2fbe0b6cf9811ad7edb0915756515c108dc8a9c777819e6ba6956d3742c67233
