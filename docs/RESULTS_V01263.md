# 0.12.63 — packaged build results

Use this native development build. See [what changed](VERIFY_V01263.md).
`fm-import` and `fmcore-bridge` are byte-identical to 0.12.62 on the Mac, so
the rules and saves are the same. Saves work in both versions, also those made
in the middle of a duel.

## Real-time measurements

M5 Max, 960×720, Godot 4.6.3, Dummy audio. Clocks ran one at a time.

| Battle | Build | Graphics | Frames shown | Time | Expected |
| --- | --- | --- | ---: | ---: | ---: |
| 072 vs 017 | packaged | Original | 1,524/1,524 | 50.968 s | 50.955 s |
| 072 vs 017 | packaged | Remastered | 1,524/1,524 | 50.965 s | 50.955 s |
| 558 vs 009 | packaged | Original | 1,742/1,742 | 58.262 s | 58.244 s |
| 558 vs 009 | packaged | Remastered | 1,742/1,742 | 58.261 s | 58.244 s |

072 vs 017 requested all 78 sound cues in order in both runs.
In a first attempt the test window was not kept in front of others and macOS
drew only part of the pictures (1,044 and 1,720 of 1,742 for 558 vs 009), though
the battles kept their time. The table shows a second run with the window in
front.

## Verification

- `scripts/verify.sh` passed: 12 of 12 CTests and all headless checks with
  the earned ending, seven story routes and the self-test. Its window part
  passed as well: three clocks, the Remastered switch on eight screens and
  538 pictures in 7 groups. Only documents changed after that.
- The long replay of the earned story through the screens passed: 9,220 saves,
  each identical to the recording, up to the credits.
- Exported Mac player, with the packaged helpers: self-test, 39 opponents /
  1,059 actions, startup and reload, opening, menus, story scenes, deck, name
  page, cards for each win, magic, music, autosaves, duel frames, all 621
  monsters, card impacts, Studio and its campaign, all seven story routes, 2P
  menus and trades, three 2P duels, seven duels against the computer, and 181
  pictures in Remastered. New: 70 recorded battles worked out again, shields,
  ties, camera ways and flashes, and a duel in which the computer replaces its
  own monster.
- With controller events only: the start, the menus, a duel that is won and the
  options, headless and in a window.
- The game and Studio were opened from the extracted Mac ZIP. The game showed
  both signs, the movie and the title, and left no temporary file behind.
- Both Mac bundles passed strict signature checks. Both package audits, the
  Windows helper checks and both ZIP integrity tests passed. The Windows
  build was not run on a Windows machine.
- The packages contain no texture pack, model files, saves or disc data.
- No controller was connected. All controller events were simulated.
- `two_player_smoke` passes, but Godot reports 41 script and shader resources
  in use when it exits, as in 0.12.60 to 0.12.62.

SHA-256 of the packages:

- Mac Universal: fb58a75950f736cb4aa9307b6a86e34c22e9a5d5271b8334bc2c22afa01260b8
- Windows x64: 32733e090145576d685ace2d08e461ae7c1fee009e674989cfb9e191bc242fef
- Game and Studio PCK on both platforms: 7f09acbe4d13c6e5f95a07dc933ce658df3fbc33b273afe61f355ddc2765d365
