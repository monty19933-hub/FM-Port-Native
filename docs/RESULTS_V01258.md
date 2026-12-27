# 0.12.58 — packaged build results

Use this native development build. NEW GAME asks how many cards each win
brings, the cards won are shown one after the other, and Card Studio stays
locked until the campaign has been beaten. See [what changed](VERIFY_V01258.md)
and [cards for each win](SPOILS.md). `fm-import` in the Mac package is
byte-identical to 0.12.57; `fmcore-bridge` is new.

## Real-time measurements

M5 Max, 960×720, Godot 4.6.3, Dummy audio. Clocks ran one at a time while
other programs kept the computer busy.

| Battle | Build | Graphics | Frames shown | Time | Expected |
| --- | --- | --- | ---: | ---: | ---: |
| 072 vs 017 | packaged | Original | 1,498/1,498 | 50.096 s | 50.086 s |
| 072 vs 017 | packaged | Remastered | 1,498/1,498 | 50.114 s | 50.086 s |
| 558 vs 009 | packaged | Original | 1,742/1,742 | 58.263 s | 58.244 s |
| 558 vs 009 | packaged | Remastered | 1,742/1,742 | 58.267 s | 58.244 s |

072 vs 017 requested all 78 sound cues in order in both runs.

## Verification

- `scripts/verify.sh` passed before the version number changed: 12 of 12
  CTests and all headless checks with the earned ending, seven story routes
  and the self-test.
- The earned story was replayed through the application before the version
  number changed: 9,220 steps in seven parts.
- Exported Mac player, with the packaged helpers: self-test, 39 opponents /
  1,059 actions, the question in NEW GAME, the cards won and the lock of Card
  Studio, name entry, startup and reload, magic, music, autosaves, duel
  frames, all 621 monsters, card impacts, Studio and its campaign (31 wins of
  three cards), all seven story routes, 2P menus and trades, three 2P duels,
  six duels against the computer, the Remastered switch on eight screens, and
  96 pictures of the table in Remastered.
- After these tests one sentence in `VERIFY_V01258.md` was corrected and the
  packages were built again. A comparison of all files found that sentence
  and the Mac signatures as the only differences.
- 39 duels were begun with the 0.12.57 helper and continued with both
  versions. Every one of 205 further moves gave the same state.
- The exported game and Studio were opened in a window. Studio showed that it
  is locked without a beaten campaign, and opened with a save at the ending.
- Both Mac bundles passed strict signature checks. Both package audits, the
  Windows helper checks and both ZIP integrity tests passed. The Windows
  build was not run on a Windows machine.
- The packages contain no texture pack, model files, saves or disc data.
  The 0.12.54 to 0.12.57 packages are unchanged.
- `two_player_smoke` passes, but Godot reports 35 script resources in use
  when it exits. These are the 34 of 0.12.57 and the script of the new pages.
- Closing the application while a sound plays logs two leaked audio objects,
  as in 0.12.56 and 0.12.57.

SHA-256 of the packages:

- Mac Universal: 540a36803595006f053845849cd32771c3a1a7075c742f7d7dfb8b5c39f638eb
- Windows x64: 1e85b3cdba6df5d2f1795be4e49b29d2b53fcb34b7090ba5f06b143df2f0ba2e
- Game and Studio PCK on both platforms: 4d86eb30fbdd4efe0d75a7d4264105109305e2e386bb0759260a1406d2933435
