# 0.12.60 — packaged build results

Use this native development build. See [what changed](VERIFY_V01260.md).
`fmcore-bridge` is byte-identical to 0.12.59, so saves work in both versions.
`fm-import` is new: it mixes the music again and unpacks the opening movie.

## Real-time measurements

M5 Max, 960×720, Godot 4.6.3, Dummy audio. Clocks ran one at a time.

| Battle | Build | Graphics | Frames shown | Time | Expected |
| --- | --- | --- | ---: | ---: | ---: |
| 072 vs 017 | packaged | Original | 1,498/1,498 | 50.102 s | 50.086 s |
| 072 vs 017 | packaged | Remastered | 1,498/1,498 | 50.117 s | 50.086 s |
| 558 vs 009 | packaged | Original | 1,742/1,742 | 58.257 s | 58.244 s |
| 558 vs 009 | packaged | Remastered | 1,742/1,742 | 58.263 s | 58.244 s |

072 vs 017 requested all 78 sound cues in order in both runs.

## Verification

- `scripts/verify.sh` passed: 12 of 12 CTests and all headless checks with
  the earned ending, seven story routes and the self-test. Its window part
  passed as well: three clocks, the Remastered switch on eight screens and 442
  pictures in seven groups.
- Two tests were corrected on the way. The rescue route looked at the last
  page of the epilogue after the credits had removed it. The Remastered switch
  compared the name page while it was still dark. The game did not change.
- Exported Mac player, with the packaged helpers: self-test, 39 opponents /
  1,059 actions, startup and reload, opening, menus, story scenes, deck, name
  page, cards for each win, magic, music, autosaves, duel frames, all 621
  monsters, card impacts, Studio and its campaign, all seven story routes, 2P
  menus and trades, three 2P duels, six duels against the computer, and 182
  pictures in Remastered.
- The whole game with controller events only, headless and in a window.
- The game and Studio were opened from the extracted Mac ZIP. The game showed
  both signs, the movie and the title, and left no temporary file behind.
- Both Mac bundles passed strict signature checks. Both package audits, the
  Windows helper checks and both ZIP integrity tests passed. The Windows
  build was not run on a Windows machine.
- The packages contain no texture pack, model files, saves or disc data.
  The 0.12.54 to 0.12.59 packages are unchanged.
- No controller was connected. All controller events were simulated.
- The long replay of the earned story through the screens was not repeated.
  The rules engine did not change. It last passed with 0.12.58.
- `two_player_smoke` passes, but Godot reports 41 script and shader resources
  in use when it exits, five more than in 0.12.59: the new scripts.

SHA-256 of the packages:

- Mac Universal: a946df28451262386f52fc69378a2ab47905872691f614601215120e7be32185
- Windows x64: 51045219e2339dd6cb9ba75b385cee0121a40c48c2ff237ced7abdb6d60aaf54
- Game and Studio PCK on both platforms: 8b8eb44401dfae3df46acfc8100442d83aec5bf14920290c17740f4706a75a79
