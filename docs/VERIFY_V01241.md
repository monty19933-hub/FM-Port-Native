# 0.12.41 — Monster sounds and motion cues

[USA setup and firmware caveat](VERIFY_V01220.md). Includes the
[prior campaign work](VERIFY_V01240.md). No runtime or captured game data
in the player. The preview stays outside the checkout.

## Model sample directory

For each of 621 records in MODEL.MRG, read the 32 keys from 70008
(ffff unused) and 8-byte records at 701a0 (byte zero unused iff key
is absent). Byte 0 is volume; in the sampled SPU register traces the
left and right settings were both volume × 128 − 1. +6 is a LE16
offset in 16-byte units relative to 70800. Stop before the motion
commands at 89800. Scan blocks to 07 77 at bytes 1–2, allowing an
earlier end flag for decoding. Compared with counting terminators,
1,575 of 5,316 slots in 528 model records address a different sample
or restore a missing one. 5,179 of the 15,944 recognized nonempty
motion references would be affected; those counts include commands
not reached during playback. Ignore references to empty slots.

Probe all 49 unique (fine, note) pairs from +4, +5 by restoring an
isolated 558 vs 001 attack checkpoint, changing the active copy at
1e62d4 while preserving the sound address, and reading voice 21 at
field 35. Rounded 1024 × 2^((note − 36 + fine/128)/12) gives 48 of
49. (70,43) measures 1583 not 1584. Check SHA-256 of 621 × 32 triples
of LE32 [begin, end exclusive, pitch] against an independent scan,
including zero triples for empty slots. Also check real PCM aliases,
holes, high slots and playback rates in monster_smoke.gd.

## Sound clocks

Track voice starts, addresses, pitch, left and right sweep registers
and current-address wraps for channels 20–23. The ten flame starts
are nine model ticks apart. Thirty-two pillar sounds each restart a
single voice at half the seal level. The first pulse is at effect step
one, the last at 63. Use the individual light clock including held
frames, not a fixed global interval. The dedicated dragon showcase has
a different hold pattern. Check each dedicated timeline with 7-tick
jumps. The 558 vs 009 and 001 vs 009 sequences contain 9 and 41 model
events respectively in addition to the seal, flames and pillar sounds.

From attack start 003 vs 009: first fields 106, 644, 852 and 1304
for addresses 30cc0, 348a0, 26810 and ef10. Native ticks 53, 322, 426
and 652. All 32 pillar starts match the measured two-field times.
For 558 vs 001 the 33 model events include the initial defender idle,
the return hit, and idle wraps during the slowdown. Dividing fields by
two and rounding down, native ticks 130, 133, 551 differ from observed
133, 134, 550. First/last pillar ticks 641/715 and all intervening
pulses match. No claim of exact reverb, envelopes, synchronization,
unsampled animation matchups, device playback or campaign parity.

Local offline preview: same 3194 native frames as 0.12.39, collect
133 sound starts through the exported player code. Trim restarted
pulses, apply relative gain and mix over native track 42. H.264
960×720, 106.792 s; AAC 106.796 s, decoded peak −5.7 dB. This is not
a recording of the device mixer.

## Build checks

All nine native CTests passed, including fmimport.supported-disc and fmcore_corridor. Both app signatures, ZIP
integrity, native-only scans and exported Mac self-test passed. Exported
bridge: 39 opponents / 1034 actions, loaner-enabled seed 424242 autoplay
30 wins, revision 231, identical status after reload. Completed 0.12.16
profile read without writes. Exported PCK: 181 raster, 30 inventory,
1,182 palace/city frames, 923 additional held travel frames, 512 chamber and 608 pan frames, 278 world steps and 46 zoom steps, magic, 621 monsters,
2,341 shadow samples, 219,494 defender camera records, 13 battle frames and 488,640 matching reference pixels in selected bands,
97,697 pair and 5,178 guard keys, 107,537 entrance and 101,872 battle transforms, 1181 story pages and labels, 572 scene frames,
7,990 timed dialogue fields, 2,669 opening fields, 131 sky positions, 959 seal frames and 32-win Studio campaign. Assisted journeys (early /
late): 38 / 36 wins, 82 / 78 moves, 41 / 39 preparations, 9 shops each,
126 / 125 scenes. Additional assisted guest route: 39 wins, 84 moves, 9 shops, 42 preparations, 130 scenes. Additional --farewell early rescue (decline before unlocking, reload, revisit, give papyrus and complete): 38 wins, 82 moves, 9 shops, 41 preparations, 134 scenes, including the opening Shrine, council reload, guard revisit and Sea Shrine return. Original BIN and CUE hashes unchanged as recorded in
VERIFY_V01221.md. Windows package inspected, not run on a physical PC.

Original → Modern → Original, actual
Apple M5 Max rendered capture in the 32-win pack test (dummy audio):
the first and last PNGs share SHA-256
f0591723e6a72d12ab6628e364ba26618bc24e344ea680bfc3b01ca20d6dfcfe;
Modern is 147ae31e9ab66fde564781001727f73f7087e03f9ad00899fe86a3374f97d0ab.

ZIP SHA-256:

- Mac 955eda2c12c01041a22018459b7aa7d6668954610f505a5668f30c17695988be
- Windows 7a6a07aaf7a0bb3066e993d97279f3aa6e227f5e0a6a23e9cf09cc5f9f93c9dd
