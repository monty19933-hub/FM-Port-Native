# Native 0.12.54 — local release checks

[3D comparisons](VERIFY_V01254.md) · [display and audio timing](VERIFY_V01253.md) · [AI, card effects and story evidence](VERIFY_V01252.md)

Development build, not complete 1:1 certification. Ran the packaged
macOS player self-test and Godot 4.6.3 against its exported game pack,
using the packaged helpers and isolated test saves. Original and Studio
profiles were not used as scratch files. No physical Windows PC, console
or speaker latency measurement. The offline reference renderer warns
that the local firmware is unsupported.

## Player

- CTest 10/10, including the supported-disc importer test, corridor,
  retail journey, replay and lifecycle tests. Re-read the BIN and CUE;
  SHA-256 remains unchanged. New terrain comparisons: 1,911 controlled
  positions, 75 previously different results corrected. This is a test
  of one kind of decision, not a comparison of every AI turn.
- Exported roster autoplay and replay/reload: 39 opponents, 994 actions.
  Native startup, 722 cards, magic chains, ritual, rewards, and reload
  passed. Studio authoring/fusions/save lock tests and the separate
  Studio story (31 wins) passed.
- Earned inventory from the C++ simulation: seeds 424242 and 116 each
  completed 30 wins, with 227 and 567 retries respectively. The exported
  client replayed the final 17 actions of the 424242 fixture. Profile hash
  83d2db3bedade1ae54b4a5e100d28f1ffb96b96c2c23a929e70d2a5afd510883.
- UI journeys used an assisted deck and animation skips. Wins / distinct
  scenes: rescue 38/134, late 36/135, guest 39/138, farewell 38/149,
  maze 38/153, map-first 38/178, drawing-first 38/182. The late branch
  includes a refusal, reload, reconsideration and passage to the guards.
- Original raster checks: 181 duel/story frames, 512 chamber light
  frames, 2,280 chamber fields. World travel passed 278 steps,
  46 zoom steps, 608 frame comparisons, 1,182 city frames, 239 Glory
  frames and 923 held travel frames, including cancel and input lock.
- Battle: 159 selected and 1,841 full-sequence card checks including
  two heavy strikes and two counters (838 displayed fields exactly
  matched offline). For five other sequences see the two-row caveat.
  Monster tests: 621 records, 421,287 faces, 136,452 joint transforms,
  864,320 counter pixels, 1,187 story pages and labels. Animation tests
  do not establish full visual equivalence across all pairs.

## Real-time presentation

Apple M5 Max, Godot OpenGL compatibility renderer, 960×720, dummy audio.
Music selection and 38 opponent commands passed. Also checked 2,717
timed entrance starts and 5,316 model samples. In battle_clock, both
counters submitted at 29/74/134 and both heavy strikes at 29/96.
The full runs presented 224/228, 227/228, 189/191 and 191/191 distinct
ticks in 3,807, 3,823, 3,192 and 3,199 ms respectively.

The full 072 vs 017 graphical 3D test, including both entrances and the
final cut, submitted 78/78 cues on the expected display tick in both runs.
With other tests running: 1,448/1,498 distinct ticks over 51,428 ms. With
only world travel running concurrently: 1,453/1,498 over 51,075 ms.
Frame pacing is still short of one image per animation tick.

Set FM_GRAPHICAL_CLOCKS=1 when running scripts/verify.sh with the
supported FM_CUE and FM_CACHE to include both real-time tests. These
tests compare player dispatch to the cue schedule. They do not verify
speaker latency, reverb or that every displayed tick was shown.
The checks above were run individually on the export; the updated
wrapper also passed bash syntax validation.

## Package checks

Both Mac bundles passed strict signature validation (ad hoc), both
ZIPs passed decompression checks, and both native package audits
passed. Windows helpers passed PE architecture and import checks.
Physical Windows runtime, keyboard/controller, fullscreen and listening
tests are still required. Retain a profile backup before starting new
version-4 duels; older builds cannot read them.

SHA-256:

- Mac ZIP: ce2ced771166185304711117cbc7ccc40774cebe24ebb22f09bc67af044ea0e1
- Windows ZIP: 884deed628cb8417b6b9779ac5937148c7cdee275b136dbd8864e2c778ea91c3
- Player and Studio PCK, both platforms: ec863f6574a5b704af4fe39d185223fb4676bad80a095b5a237fd629f96ccf7e
