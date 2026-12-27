# 0.12.55 — packaged build results

Use this native development build. It includes the [3D fixes and
143-frame comparison](VERIFY_V01254.md), [particle and timing checks](VERIFY_V01253.md)
and [AI and story changes](VERIFY_V01252.md). [Previous test matrix](RESULTS_V01254.md)
covers all seven assisted story routes, both earned-inventory simulations,
the world map and all 10 passing CTests. The 0.12.55 change affects only
short 3D presentation backlogs. The two native helpers on each platform
were byte-identical to 0.12.54. Rerun details below.

## Real-time measurements

On the M5 Max, 960×720, Godot 4.6.3, Dummy audio, 072 vs 017:

- 0.12.54 exported PCK: 1,448 and 1,453 of 1,498 distinct model ticks.
- 0.12.55 development run: 1,498/1,498, 78/78 cues, 50.762 s.
- 0.12.55 exported PCK during concurrent tests and packaging:
  1,498/1,498, 78/78 cues, 52.363 s.

The target duration from the field clock is 50.086 s. These runs
preserved all scheduled images and sample requests but did not
achieve exact wall-clock duration. Cues are compared to the local
presentation schedule, not measured sound at the speakers.

The four card-view playback runs submitted cues exactly at 29/74/134
and 29/96 twice each. They presented 225/228, 226/228, 189/191 and
189/191 distinct ticks in 3.808, 3.816, 3.215 and 3.200 seconds.
The offline pixel comparisons cover all 838 fields of these controlled
strike/counter cases. They are separate from real-time delivery.

## Verification

- Both macOS bundles passed strict signature checks. Both native
  package audits, Windows helper checks and ZIP integrity tests passed.
  The Windows export was not run on a physical Windows machine.
- Mac executable self-test passed with 722 cards, 39 opponents,
  25,131 fusions, duel result, replay and save reload. Exported roster
  test passed for all 39 opponents / 994 actions.
- Exported PCK with the packaged helpers: startup/reload, magic, music,
  Studio campaign (31 wins), late rescue including the renewed offer
  and the secret passage (36 wins, 135 scenes), and 1,841 full-sequence
  plus 159 selected impact checks passed. The full development model
  test passed on 621 monsters, 421,287 faces and 136,452 joint transforms.
- Use a profile backup if you plan to return to a pre-v4 build.
  Existing mid-duel saves retain their previous rules. The new
  terrain decision logic starts with a new retail duel.

SHA-256 of the packages:

- Mac Universal: b036e3adf7f003474062f28f0ef6803d2cfa1ea03a808da3e5f179c11e1f2061
- Windows x64: b7e8cd3de161360cd8eb05cf256a133ba78afbb38bf6720fac2a80760542d9a8
- Game and Studio PCK on both platforms: f8dfa1cee97a2a54727578b6a8c84db57d788f018d17efe1448d1b4d70f69ad7
