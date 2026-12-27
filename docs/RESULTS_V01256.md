# 0.12.56 — packaged build results

Use this native development build. It adds the Remastered graphics
option and an autosave after every duel, corrects several 3D surfaces,
and draws 3D battles fast enough to keep their pace. See [what changed,
the comparisons and the remaining differences](VERIFY_V01256.md). Both
native helpers in the Mac package are byte-identical to 0.12.55: game
rules and save formats did not change.

## Real-time measurements

M5 Max, 960×720, Godot 4.6.3, Dummy audio. Clocks ran one at a time.

| Battle | Build | Graphics | Frames shown | Time | Expected |
| --- | --- | --- | ---: | ---: | ---: |
| 072 vs 017 | source | Original | 1,498/1,498 | 50.102 s | 50.086 s |
| 072 vs 017 | packaged | Original | 1,498/1,498 | 50.108 s | 50.086 s |
| 072 vs 017 | packaged | Remastered | 1,498/1,498 | 50.011 s | 50.086 s |
| 558 vs 009 | 0.12.55 source | Original | 1,742/1,742 | 88.106 s | 58.244 s |
| 558 vs 009 | source | Original | 1,742/1,742 | 58.241 s | 58.244 s |
| 558 vs 009 | packaged | Original | 1,742/1,742 | 58.274 s | 58.244 s |
| 558 vs 009 | packaged | Remastered | 1,742/1,742 | 58.261 s | 58.244 s |

072 vs 017 also requested all 78 sound cues in order in every run.
Cues are compared with the local schedule, not measured at the speakers.
The four card-view runs of the packaged build presented every tick
(228, 228, 191 and 191) in 3.850, 3.858, 3.225 and 3.225 seconds, with
cues at 29/74/134 and 29/96. The openings of the packaged 558 vs 009
runs were at most 0.1 frames ahead of real time.

## Verification

- `scripts/verify.sh` passed on the final game code, in two runs. The
  first covered 10 of 10 CTests, all headless checks, the earned ending,
  seven story routes and the self-test. The second, on its own, covered
  three clocks, the Remastered switch on eight screens and four picture
  comparisons.
- Exported Mac player: self-test, roster of 39 opponents / 994 actions,
  startup and reload, magic, music, autosaves, duel frames, all 621
  monsters, card impacts, the Studio campaign (31 wins) and all seven
  story routes passed with the packaged helpers.
- The exported game and Studio both opened in a window and closed again
  without errors.
- Both Mac bundles passed strict signature checks. Both package audits,
  the Windows helper checks and both ZIP integrity tests passed. The
  Windows build was not run on a Windows machine.
- The packages contain no texture pack, model files, saves or disc data.
  The 0.12.54 and 0.12.55 packages are unchanged.
- The bundle version shown by Finder is now 0.12.56. It had stayed at
  0.12.5 since that release.
- Checks now run with their own home folder. Before that,
  `hd_option_smoke` saved its Free Duel to the player's slot. The slot
  was restored from a backup, and the check now refuses to run there.
- `pack_campaign_smoke` expects a computer without a texture pack. With
  one installed, F4 selects Remastered and that test stops there;
  `scripts/verify.sh` hides the pack for this reason.

SHA-256 of the packages:

- Mac Universal: d1ed8f700a21ac95c2ddd203c7c23daa4dc98fc3421d2001a4610dc92255e299
- Windows x64: a504094e9346744f50f7c8f8c161373d09b69f1d951f6aa0942699709a34599d
- Game and Studio PCK on both platforms: 258d3925c5b3bbdb446f2dca95bfe8cdf048fc4b262c05775f716ac459aff1b9
