# 0.12.33 — Shrine encounters and the final chamber

## Disc evidence and scope

Offline comparisons used the private USA cache and isolated reference
states (see the firmware caveat in NATIVE_V011.md). The probes selected
story addresses in volatile RAM to skip duels and load the actor and
background for an exchange. Those comparisons test rendering a given
scene, **not** the outcome of the preceding duel or all possible paths
to it. No emulator, captures or decoded art are included in the game.

- 147 shrine frame comparisons include each first, warned, repeated,
  and empty visit, both loss branches, Proceed/Return, the High Mage,
  the Item and Seto in all five last-shrine locations. Secmeton's
  fifth page is at 0x1ad5a9. F8 0E 60 73 selects the Item cue;
  F8 0E 80 71 replaces it on Seto's arrival. Checks assert music IDs,
  not waveforms.
- 99 more comparisons cover the two guardians, the later battles
  and the first four epilogue pages; another 18 check the six losses.
  These are single settled Original frames at selected blink, prompt
  and background phases. ID 37's 49-piece body includes UV bit 13
  mirrored quads. Dither the source before blending translucent edges.
- The FB tables at 0x1af437 and 0x1af67d are local branches. Both first
  answers enter 0x1af43d. Refusal enters 0x1af683 then jumps back to
  0x1af65c. The accepted response enters 0x1af6aa. The input test
  selects both first answers, refuses by click and keyboard, accepts,
  and checks a single handoff to the next duel without a save mutation.
- Timed seal: from the outgoing invocation after four Cross fields,
  compare 959 consecutive GPU draw buffers (320×240 RGB555 packed as
  little-endian uint32; SHA-256
  5952a824c76afd51d6b250c8625cb5cbbe218cecfff78c053ad9f78997aeef38).
  This includes the letter fade, blink, black, F7 05 34 01 lighting,
  white hold and DarkNite fade-in. The test also skips it. This is one
  alignment, not a guarantee of console timing, live frame rate, exact
  audio, or pixel equality for every possible preceding blink.

The UI uses the same cache and profile version. Other transitions,
the complete story interpreter, 3D combat cameras, RNG, AI, sound
reproduction and Windows hardware checks remain unfinished.

## Build checks

FM_FULL_STORY=1 scripts/verify.sh passed. Both app signatures, ZIP
integrity, native-only scans and exported Mac self-test passed. Exported
bridge: 39 opponents / 1041 actions, ordinary seed 424242 autoplay
30 wins, revision 231, identical status after reload. Completed 0.12.16
profile read without writes. Exported PCK: 181 raster, 30 inventory,
512 chamber and 608 pan frames, 278 world steps and 46 zoom steps, magic, 621 monsters,
97,697 pair and 5,178 guard keys, 107,537 entrance and 101,872 battle transforms, 1174 story pages and labels, 563 scene frames,
131 sky positions, 959 seal frames and 32-win Studio campaign. Assisted journeys (early /
late): 38 / 36 wins, 82 / 78 moves, 41 / 39 preparations, 9 shops each,
126 / 125 scenes. Additional assisted guest route: 39 wins, 84 moves, 9 shops, 42 preparations, 130 scenes. Original BIN and CUE hashes unchanged as recorded in
VERIFY_V01221.md. Windows package inspected, not run on a physical PC.

ZIP SHA-256:

- Mac 11068f6b795b2aa43f70c56f085373665aa39af2c5cef4553b9fba760793f515
- Windows 559b81153d2e6ccbe98374058f25af94d38c45932ce0fc27b38263ccdfd2f2f0
