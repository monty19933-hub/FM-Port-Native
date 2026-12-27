# 0.12.62 — packaged build results

Use this native development build. See [what changed](VERIFY_V01262.md).
`fm-import` is byte-identical to 0.12.61 on the Mac. `fmcore-bridge` is not:
it holds rule set 3. Finished saves work in both versions. A duel begun in
0.12.62 and saved in the middle needs 0.12.62.

## Real-time measurements

M5 Max, 960×720, Godot 4.6.3, Dummy audio. Clocks ran one at a time.

| Battle | Build | Graphics | Frames shown | Time | Expected |
| --- | --- | --- | ---: | ---: | ---: |
| 072 vs 017 | packaged | Original | 1,498/1,498 | 50.095 s | 50.086 s |
| 072 vs 017 | packaged | Remastered | 1,498/1,498 | 50.101 s | 50.086 s |
| 558 vs 009 | packaged | Original | 1,742/1,742 | 58.270 s | 58.244 s |
| 558 vs 009 | packaged | Remastered | 1,742/1,742 | 58.257 s | 58.244 s |

072 vs 017 requested all 78 sound cues in order in both runs.
Two of four short battles, 228 and 191 frames long, skipped one frame each.
The test allows that.

## Verification

- `scripts/verify.sh` passed: 12 of 12 CTests and all headless checks with
  the earned ending, seven story routes and the self-test. Its window part
  passed as well: three clocks, the Remastered switch on eight screens and
  444 pictures in 7 groups. Only the version number and documents changed
  after that.
- The long replay of the earned story through the screens passed: 9,220 saves,
  each identical to the recording, up to the credits.
- Exported Mac player, with the packaged helpers: self-test, 39 opponents /
  1,059 actions, startup and reload, opening, menus, story scenes, deck, name
  page, cards for each win, magic, music, autosaves, duel frames, all 621
  monsters, card impacts, Studio and its campaign, all seven story routes, 2P
  menus and trades, three 2P duels, six duels against the computer, and 181
  pictures in Remastered. New: the light of combinations, turning cards, and
  the paths of cards.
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
  in use when it exits, as in 0.12.60 and 0.12.61.

SHA-256 of the packages:

- Mac Universal: b199a280dedee9f5b75c40b6de89d08e973287d05d18a0200016ee9cc711b093
- Windows x64: 73000c1e6ef9ba864af4bf919a4c7927faf5f7943cd3b4e9752ad22b21b84e3f
- Game and Studio PCK on both platforms: 20a55f2c71bc4950ca9a256c8bdbc64c9973a1557848ec7cf639d4edd54cfbf6
