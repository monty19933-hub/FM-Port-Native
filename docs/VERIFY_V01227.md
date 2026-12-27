# 0.12.27 — Two-monster battles

Private USA setup and firmware caveat as in [0.12.20](VERIFY_V01220.md).
All motion uses each user's verified MODEL.MRG and SU.MRG. No PS1
runtime, disc images, snapshots, audio files or renders in these builds.

## Changes

The library lets the user select both retail monsters. The VS button
compares printed ATK; it is not a duel simulator. Live 3D on S/Square
takes its outcome exclusively from the already accepted events. Match
the two cards AND the result. E.g. 003 vs 002 in this survey was a
defender win while printed ATK suggests otherwise. The generic renderer
uses the real attack, hit, counter, defeat, guard and victory tracks.
It adapts the duration of camera phases from the single-variable survey.
A mutual defeat now plays the return strike and has no victory.
A successful defense has no defeat, victory or vanishing cue.

## Reference checks

Change both deck IDs in an isolated targeted state. For guards also
set 0800 in the target's high flags. Sample every second field from
phase 6 minus 48 ticks through phase 12 and the corresponding end.
See [pose clocks](VERIFY_V01224.md). Particle origins and timing in
these additional pairs are reconstructed, not surveyed.

The monster test checks the two decoded blocks in ascending pair order
(ending camera and lights before opening; pose clocks separately).
The test also seeks across interrupted playback and checks Square,
submission count, stopping workers, and audio suppression on guards.

- 26 extra pairs (9 attacker wins, 13 returns, 4 mutual). 34,224 camera
  keys, SHA-256 38d03b615be7ac967a76b5ea8144e19ff163ec4ac709f073d5d22b72c22e7deb.
  38,978 pose words, 5671322e500855c77eb509fdadf7858b46aa9ed7d7949c6237ebace5cc3ab7a5.
- 6 holds: 002 vs 001, 003 vs 001 and 002, 027 vs 001, 558 vs 001 and 558.
  Phase 30 → 31 → 32 → 33 → 40, command 8 (zero-based clip 7).
  5,178 camera keys, c50a3e0963fdaefccfbe9d4448387d0b31054fbdfa822ee1a62a5d51038427a1.
  5,454 pose words, 6c56acbc6b8b497d90329071608f9ee63939fdba8094cc15b076572af97fcbc8.

These are timing and command tests, not pixel-perfect rendered frames.
No exhaustive matchup claim. Camera transitions, repeated hits, particle
projection, lighting, audio and game behavior still need work.

Private offline preview: 5,155 frames (001 vs 002, 001 vs 001, 003 vs
001), 1280×960 nearest, 172.358s H.264 stereo AAC, separately mixed track
42 and 106 local sound cues. Not a real-time audio sync test. SHA-256
a7fc5cb82834d193c56d080c2241f46abe534fe0ce4ee59e2feb5ed77e72133f.

## Build checks

FM_FULL_STORY=1 scripts/verify.sh passed. Both app signatures, ZIP
integrity, native-only scans and exported Mac self-test passed. Exported
bridge: 39 opponents / 1041 actions, ordinary seed 424242 autoplay
30 wins, revision 227, identical status after reload. Completed 0.12.16
profile read without writes. Exported PCK: 181 raster, 30 inventory,
512 chamber and 562 pan frames, 278 world steps, magic, 621 monsters,
34,224 pair and 5,178 guard keys, 27,225 pose transforms, 1156 story pages and labels, 244 scene frames,
131 sky positions and 32-win Studio campaign. Assisted journeys (early /
late): 38 / 36 wins, 82 / 78 moves, 41 / 39 preparations, 9 shops each,
115 / 113 scenes. Original BIN and CUE hashes unchanged as recorded in
VERIFY_V01221.md. Windows package inspected, not run on a physical PC.

ZIP SHA-256:

- Mac 8971c01aa9c18db3897038c119f2f5e2c84f09a0e92e6908df280420c729df2c
- Windows 4a529260208ce7a0cd732525b74a41b13cc8cc15936d0f2a1feab2698dc5f6b5
