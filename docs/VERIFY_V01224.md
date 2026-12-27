# 0.12.24 — Independent skeleton timing

Same private USA comparison setup and reference firmware caveat as
[0.12.20](VERIFY_V01220.md). See also [0.12.21](VERIFY_V01221.md).
1,242 recordings, 1,241 distinct matchups; this isn't the full matrix.
No changes to live outcome selection, the two bespoke showcases, or saves.

## Clocks

From phase 12 to 27, read each actor's command +5+i*7. Take the
remaining duration, span and key indices at byte offsets 36..43 from
the command base plus 28*i. For moving bones, convert the endpoint
minus residual time (16 units per tick) into half ticks. Use a longest
moving track as reference, not necessarily the root. Other tracks can
resolve a transient 0x7000 key transition. Align to the last display
buffer change at 0x9afa2 and take the preceding pose. Do not advance
a skeleton just because a camera step has elapsed.

pose_keys.gd contains zlib-compressed LE16 differences per recording.
In attacker, defender order: for each positive-duration command, one
signed entry age then one absolute age per tick, all in half ticks.
Include initial defender idle. Stop sampling defeated actors 85 ticks
after phase 22 and hold the last pose. Skip 17 zero-duration commands.
Model geometry, keyframes and textures come from the private cache.
The worker threads read the decoded clocks without mutating them.

| Clip | Spans | Samples |
| --- | ---: | ---: |
| Idle | 5055 | 840554 |
| Attack | 1897 | 253583 |
| Hit | 1521 | 172612 |
| Defeat | 1296 | 273436 |
| Victory | 1212 | 104050 |

1,655,216 LE16 words including entry ages, card order attacker then
defender: 2b32901778317abc58d4fbb283ec0e7275178a04104faa3ab51c555e8489542a.

## Transform comparisons

19 reference runs: 003, defending 001, 001, 558, 009, defending 002–004,
017–020, 052, 024, 069, 004, 002, 012, 080. Compare world pose Q12
rotation/scale and XYZ translation as one 30-byte unit. Bones 0–3 for
009, 0–21 for 001, 0–16 for 558 and first node_count-3 for others.
Use the same timing for old and new poses: phase-12 field +3 + twice the
arena tick. End at the next clip, tick before the last sample, or
phase 22 plus 75 ticks for the loser. Includes the two dedicated pairs
sampled through the generic path for comparison only.

| Clip | Previous matches | New matches | Compared |
| --- | ---: | ---: | ---: |
| Idle | 108825 | 205012 | 210434 |
| Attack | 52459 | 67163 | 72191 |
| Hit | 14170 | 44493 | 45292 |
| Defeat | 19690 | 38796 | 39228 |
| Victory | 21067 | 28791 | 30641 |
| Total | 216211 | 384255 | 397786 |

monster_smoke.gd also checks 13 selected exact continuous spans against
reference digests: 27,225 transforms over 2,490 actor ticks. The larger
comparison still has errors, particularly multi-attack command restarts,
differently timed bones, hidden effect nodes and boundary poses.

## Frame probes

Advance the extended particle packet stream one tick relative to the
camera (opposite ordering buffer). Nearest RGB555 buffer in -4..+2 as
in 0.12.20; exclude tick 0 here since a standalone resolution render
does not include the negative lead-in ticks.

| Pair | Ticks | Different pixels out of 76,800 |
| --- | --- | --- |
| 003 vs 009 | 65, 302, 463, 569, 635, 766 | 161, 40, 7829, 6, 5, 12 |
| 558 vs 001 | 77, 291, 570, 661, 762, 838, 959 | 8190, 5154, 1947, 5636, 357, 195, 197 |

This is not complete pixel or playback parity. Lighting, particle types,
audio timing, arbitrary battles, AI, dialogue and campaign branches need
further comparison. No physical Windows acceptance is implied.

## Local build

FM_FULL_STORY=1 scripts/verify.sh passed. Both app signatures, ZIP
integrity, native-only scans and exported Mac self-test passed. Exported
bridge: 39 opponents / 1041 actions, ordinary seed 424242 autoplay
30 wins, revision 227, identical status after reload. Completed 0.12.16
profile read without writes. Exported PCK: 181 raster, 30 inventory,
512 chamber and 562 pan frames, 278 world steps, magic, 621 monsters,
27,225 pose transforms, 1142 story pages and labels, 32-win Studio campaign.
Assisted journeys (early / late): 38 / 36 wins, 82 / 78 moves, 41 / 39
preparations, 9 shops each, 114 / 112 scenes. Original BIN and CUE hashes
unchanged as recorded in VERIFY_V01221.md. Private offline preview:
3,184 frames 1280x960, 106.457s, H.264 and stereo AAC; separately mixed
41 local cues and track 42. Not a real-time audio sync test.

ZIP SHA-256:

- Mac c54d5505776f380f258125204489ec12a7c206a78861b0e20fbb4b0d8d2ed37b
- Windows f83468f0a5791af563174fb822b4f070a01c7cc1468df23118bed5c0d872a47e
