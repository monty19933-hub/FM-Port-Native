# 0.12.54 — Return strokes and translucent geometry

Includes [seeded particles, card timing and audio](VERIFY_V01253.md)
and [terrain AI and campaign changes](VERIFY_V01252.md). Comparisons
use the supplied USA image, an offline software renderer and the same
[firmware limitation](NATIVE_V011.md), not PS1 hardware. The native
player and Studio contain no emulator.

## Monster 072

Compare the 35 alternate return recordings from [0.12.47](VERIFY_V01247.md)
with 072 attacking. Each includes a maximum of 104 GT3 and 24 GT4
polygons on page 146, CLUT 15360. These are the same 128 faces as
model page 156, CLUT 40, not an independent particle emitter. When
bank 96 is queued, keep the projected translucent draw and suppress
the underlying opaque copy for this slot and draw only. Culling can
remove off-screen polygons. No change to the other 720 faces, the
opposing rig, the unmeasured renderer or the shared track data.

## Pose clock

From phase 12, read both skeletons at field 2t+2 (pointers F2C48,
F3A68, stride 80, matrix offset 36). Hash like [0.12.24](VERIFY_V01224.md).
Compare both sides independently. Avoid assuming that a pose sampled
partway through a held draw is a new complete pose. In 072/017 at
448 and 478, for instance, the previous complete pose matches the
display better than the transient jump of two ticks. In 558/119
the attacking model holds its pose from 584 through 654. Apply these
corrections only on the measured pair and interval. Camera, effect
and audio ticks and the game simulation do not change.

Added 29,393 joint comparisons over eight continuous spans, plus
135,680 RGB555 pixels from six new bands. The summon regression check
updated in .53 had just one changed frame of 19: 003 at 128, now
39 differing pixels instead of 49. No original image hash changed.

## Pixel comparison

Same protocol as [0.12.52](VERIFY_V01252.md): 143 complete 320×240
frames, every 16 ticks of the return, display field 2t+6, column 14.

| Pair | .53 differing pixels | .54 differing pixels |
| --- | ---: | ---: |
| 558/374 | 11,751 | 11,751 |
| 558/494 | 11,941 | 9,898 |
| 558/119 | 35,207 | 32,203 |
| 558/009 | 41,905 | 37,928 |
| 558/719 | 13,819 | 13,819 |
| 072/366 | 143,961 | 45,113 |
| 072/017 | 61,463 | 8,383 |
| 072/058 | 32,557 | 10,910 |
| Total | 352,604 | 170,005 |

The same sample was 357,935 in .51. This is an aggregate, not a
claim that every frame improved. Two shots of 558/119, ticks 608
and 624, differ in 65 and 93 more pixels respectively despite
matching the measured attacker joints. The spell and target still
need work, as do 009's beam, 366's backdrop lighting, 017's
interrupted motion and unmeasured matchups. No claim of exhaustive
gameplay equivalence, device audio latency or physical Windows acceptance.
