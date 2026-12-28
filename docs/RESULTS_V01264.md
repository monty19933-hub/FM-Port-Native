# 0.12.64 — packaged build results

Use this native development build. See [what changed](VERIFY_V01264.md).
`fm-import` and `fmcore-bridge` are byte-identical to 0.12.63 on the Mac, so
the rules and saves are the same. Saves work in both versions, also those made
in the middle of a duel.

## Real-time measurements

M5 Max, 960×720, Godot 4.6.3, Dummy audio, the packaged Mac build with its
window in front. Clocks ran one at a time, with other work on the computer.

| Battle | Graphics | Frames shown | Time | Expected |
| --- | --- | ---: | ---: | ---: |
| 072 vs 017 | Original | 1,524/1,524 | 50.961 s | 50.955 s |
| 072 vs 017 | Remastered | 1,524/1,524 | 50.953 s | 50.955 s |
| 558 vs 009 | Original | 1,742/1,742 | 58.265 s | 58.244 s |
| 558 vs 009 | Remastered | 1,742/1,742 | 58.262 s | 58.244 s |
| 299 vs 720 | Original | 1,759/1,759 | 58.832 s | 58.813 s |
| 357 vs 620 | Original | 1,291/1,291 | 43.191 s | 43.165 s |

All sound cues of 072 vs 017, 357 vs 620 and 299 vs 720 were requested in
order. The last two are among the heaviest battles that use the new places.

## Verification

- `scripts/verify.sh` passed: 12 of 12 CTests and all headless checks with
  the earned ending, seven story routes and the self-test. Its window part
  passed as well: three clocks, the Remastered switch on eight screens and
  538 pictures in 7 groups. After that only documents and the name and comments
  of one check changed, and that check was run again.
- The long replay of the earned story through the screens passed: 9,220 saves,
  each identical to the recording, up to the credits.
- Exported Mac player, with the packaged helpers: self-test, 39 opponents /
  1,059 actions, startup and reload, opening, menus, story scenes, deck, name
  page, cards for each win, magic, music, autosaves, duel frames, all 621
  monsters, card impacts, Studio and its campaign, all seven story routes, 2P
  menus and trades, three 2P duels, seven duels against the computer, and
  181 pictures in Remastered. New: the places of all attack lights, 122 of
  them against the original, and 640 battle pictures drawn in eight lanes at
  once against one lane alone.
- The check of all story scenes was stopped by its time limit of 7 minutes in a
  first run, when the computer was overloaded by other work. It passed in a
  second run with more time.
- With controller events only: the start, the menus, a duel that is won and the
  options, headless and in a window.
- The game and Studio were opened from the extracted Mac ZIP. The game showed
  both signs, the movie and the title, and left no temporary file behind.
- Both Mac bundles passed strict signature checks. Both package audits, the
  Windows helper checks and both ZIP integrity tests passed. The Windows
  build was not run on a Windows machine.
- The packages contain no texture pack, model files, saves or disc data.
- Both ZIPs are 196 MB larger than those of 0.12.63. The new places take 98 MB,
  and the game and Studio each contain them.
- No controller was connected. All controller events were simulated.
- `two_player_smoke` passes, but Godot reports 41 script and shader resources
  in use when it exits, as in 0.12.60 to 0.12.63.

SHA-256 of the packages:

- Mac Universal: 397445fd9b3f44d7c8ff21256597fdb9fc66717e2548f5babc563e92f35b1960
- Windows x64: b73284e6b99db553e7ee7dcd62c2067ecd8f5261e6b807a083bbc540d5e35a13
- Game and Studio PCK on both platforms: d2b75c5f637f6b00c47c0ff16c925a9e99b0d5f94edb907ba047a36987dbff5c
