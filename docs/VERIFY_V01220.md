# Native 0.12.20 — Two-sided battle playback

[Controls](NATIVE_V012.md) · [Campaign checks](VERIFY_V01219.md)

## Scope

Controlled offline USA disc reference, same firmware limitation as in
NATIVE_V011.md. Change only the card number on one side of a temporary
pre-attack state. Observe each of 621 MODEL.MRG monsters attacking 009
and defending against 558. These 1,242 recordings represent 1,241 pairs
(558 vs 009 twice), not a full matchup matrix. The outcomes observed
are 587 attacker wins, 625 defender wins and 30 double defeats. They
are not an engine test, and never determine a live result.

From phase 12 through entry into phase 27, sample the camera and light
registers every second video field plus clip changes for both skeletons.
Clamp the last light channel to 168. SHA-256 of decoded interleaved
camera and lighting across 999,111 samples in ascending card order,
attack before defense:
961ce2f9f18856507d64343fe7331d23cca63dce1a758abd27297fc095a405dd.
monster_smoke checks decoding, track indices, selection and seeking;
pack_campaign_smoke exercises the library and all three outcomes.
The game renders on demand from private assets. No emulator, save
state, video, sound sample or original texture is part of this survey
in the packages.

## Visual evidence

Offline native render: 003 vs 009 and 558 vs 001. 3,184 frames,
106.46 seconds at 53693175 / 1795238 fps, RGB output presented at
1280x960 nearest; private preview with track 42 and 41 local sound
cues mixed separately. This does not verify real-time frame pacing or
in-game audio sync. RGB555 comparison before scaling/encoding, closest
of the two VRAM buffers within -4 to +2 ticks of estimated alignment:

| Pair | Reference ticks | Different pixels of 76,800 |
| --- | --- | --- |
| 003 vs 009 | 0, 65, 302, 463, 569, 635, 766 | 18, 40629, 16912, 62628, 6, 5, 2068 |
| 558 vs 001 | 0, 77, 291, 570, 661, 762, 838, 959 | 56869, 26413, 5154, 1947, 38320, 10814, 195, 21720 |

Some alignments, impacts and fades are far off. Extended effects are
sampled only for 002, 003, 004, 009 attacking and 001–004 defending.
The two earlier detailed showcases remain separate. General combinations,
hit holds, particles, transparency, dissolution, sound timing, AI and
campaign parity still need work. No physical Windows test is implied.

## Local build

FM_FULL_STORY=1 scripts/verify.sh passed. Exported Mac app self-test,
both macOS bundle signatures, archive checks, native-only package audit
and roster (39 opponents / 1041 actions) passed. Exported 424242 autoplay
reached 30 wins, revision 227, with identical status after reload. Read a
completed 0.12.16 profile without changing its bytes. The exported PCK
passed 148 duel/story rasters, 30 inventory frames, spells, 278 map steps,
621 models, 1136 pages/labels, all three gallery outcomes, Studio (32 wins)
and both assisted journeys (38 / 36 wins; 102 / 111 scenes).

SHA-256:

- Mac Universal ZIP ecbde44dae2f35fe804d72e13d79ac2501ed5d0d528d7b32906bab01071141a4
- Windows x64 ZIP 08495942fb771595a73b80a2c3e4d1edd6627ee823c29b3ce2d821a49bceb6ec
- Unchanged BIN 6e22494a45bf50fa2d239cd3819a57163a5f9b91e0365babc3e101509b5c3a7c
- Unchanged CUE 72467fb3a7ea6053a1925e33b7be716a95f4e99ebb7c66a767b1a551d8bd3dda
