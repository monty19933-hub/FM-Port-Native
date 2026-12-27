# 0.12.57 — packaged build results

Use this native development build. It adds 2P DUEL and TRADE, and plays
duels against the computer on the original's table. See [what changed and
the remaining differences](VERIFY_V01257.md). `fm-import` in the Mac package
is byte-identical to 0.12.56; `fmcore-bridge` is new.

## Real-time measurements

M5 Max, 960×720, Godot 4.6.3, Dummy audio. Clocks ran one at a time.

| Battle | Build | Graphics | Frames shown | Time | Expected |
| --- | --- | --- | ---: | ---: | ---: |
| 072 vs 017 | source | Original | 1,498/1,498 | 50.107 s | 50.086 s |
| 072 vs 017 | packaged | Original | 1,498/1,498 | 50.092 s | 50.086 s |
| 072 vs 017 | packaged | Remastered | 1,498/1,498 | 50.096 s | 50.086 s |
| 558 vs 009 | source | Original | 1,742/1,742 | 58.258 s | 58.244 s |
| 558 vs 009 | packaged | Original | 1,742/1,742 | 58.257 s | 58.244 s |
| 558 vs 009 | packaged | Remastered | 1,742/1,742 | 58.257 s | 58.244 s |

072 vs 017 requested all 78 sound cues in order in every run.

## Verification

- `scripts/verify.sh` passed in two runs: 11 of 11 CTests and all headless
  checks with the earned ending, seven story routes and the self-test; then
  three clocks, the Remastered switch on eight screens and six picture
  comparisons (349 pictures).
- The earned story was replayed through the application before the version
  number changed: 8,816 steps.
- Exported Mac player, with the packaged helpers: self-test, 39 opponents /
  1,059 actions, startup and reload, magic, music, autosaves, duel frames,
  all 621 monsters, card impacts, the Studio campaign (31 wins), all seven
  story routes, 2P menus and trades, three 2P duels, six duels against the
  computer, and 96 pictures of the table in Remastered.
- 39 duels were begun with the 0.12.56 helper and continued with both
  versions. Every one of 223 further moves gave the same state.
- The exported game and Studio both opened in a window and closed again.
- Both Mac bundles passed strict signature checks. Both package audits, the
  Windows helper checks and both ZIP integrity tests passed. The Windows
  build was not run on a Windows machine.
- The packages contain no texture pack, model files, saves or disc data.
  The 0.12.54, 0.12.55 and 0.12.56 packages are unchanged.
- A variable called `near` in `fmcore_bridge.cpp` did not compile with the
  Windows headers and was renamed. The Mac machine code stayed the same.
- `two_player_smoke` passes, but Godot reports 34 script resources in use
  when it exits, from source as well. Starting and closing the application
  without that script leaves none.

SHA-256 of the packages:

- Mac Universal: c0ba9818697010edfaa6d55444b00d53f7b82154c91e5df7d399563b2e38eec6
- Windows x64: faa0f07962dc6995bb89644c8d96147e1ada020b97361e4fd2d7004f5224954c
- Game and Studio PCK on both platforms: 52e769d2b57fc874fdb0c1531d5cea23c18a49b2815fe6dc71dc1c2e52fa5dc5
