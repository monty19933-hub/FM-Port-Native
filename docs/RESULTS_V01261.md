# 0.12.61 — packaged build results

Use this native development build. See [what changed](VERIFY_V01261.md).
`fmcore-bridge` and `fm-import` are byte-identical to 0.12.60 on the Mac, so
saves work in both versions.

## Real-time measurements

M5 Max, 960×720, Godot 4.6.3, Dummy audio. Clocks ran one at a time, beside
the story replay on another core.

| Battle | Build | Graphics | Frames shown | Time | Expected |
| --- | --- | --- | ---: | ---: | ---: |
| 072 vs 017 | packaged | Original | 1,498/1,498 | 50.094 s | 50.086 s |
| 072 vs 017 | packaged | Remastered | 1,498/1,498 | 50.094 s | 50.086 s |
| 558 vs 009 | packaged | Original | 1,742/1,742 | 58.258 s | 58.244 s |
| 558 vs 009 | packaged | Remastered | 1,742/1,742 | 58.253 s | 58.244 s |

072 vs 017 requested all 78 sound cues in order in both runs.

## Verification

- `scripts/verify.sh` passed: 12 of 12 CTests and all headless checks with
  the earned ending, seven story routes and the self-test. Its window part
  passed as well: three clocks, the Remastered switch on eight screens and
  444 pictures in 7 groups. An earlier run of that
  part missed 13 of 1,742 frames of one battle while other programs loaded the
  computer; it was repeated when they had finished.
- The long replay of the earned story through the screens passed: 9,220 saves,
  each identical to the recording, up to the credits.
- A first package was thrown away. The Remastered switch test crashed it once:
  drawing lanes filled in the new camera table at the same moment. It has a
  lock now, like two older places, and `lanes_smoke` guards all three. The
  switch test then passed six times in a row from the package.
- Exported Mac player, with the packaged helpers: self-test, 39 opponents /
  1,059 actions, startup and reload, opening, menus, story scenes, deck, name
  page, cards for each win, magic, music, autosaves, duel frames, all 621
  monsters, card impacts, Studio and its campaign, all seven story routes, 2P
  menus and trades, three 2P duels, six duels against the computer, and 181
  pictures in Remastered.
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
  in use when it exits, as in 0.12.60.

SHA-256 of the packages:

- Mac Universal: 77efd2069eb22bb69e2cf074656d2b56863128ea6c148d73c577c42828b85d6e
- Windows x64: 53e3881dde337fef397f28951f5fc8645e9cf00c4a24f727d7c3be7b1eebdf1a
- Game and Studio PCK on both platforms: dd74f07f484118bd7a1886df07996f476ed375d408835e3bc83e26ccb8d3b54e
