# Native 0.12.21 — Dissolve and ritual playback

[Gallery controls](NATIVE_V012.md) · [Reference pairs](VERIFY_V01220.md)

Same private, controlled disc reference and non-matching reference firmware
caveat as before. The native app does not need a BIOS or emulator.

## Defeat effect

The USA effect at 0x8006f1xx initializes 32 shafts, 32 glows, and 64
moving sparks. Observe entry into phase 22, seed before initialization,
X/Z of effect center, and successive effect counters through phase 23.
The renderer simulates these particles locally. It never feeds visual RNG
back into a game or touches a profile. Held states use a one-bit tick mask.

- 1,242 role recordings; 139,995 sampled ticks, 95–139 ticks per effect.
  SHA-256 of decoded seed, signed center X/Z and state counters in card
  order: af0e1586e9402f67399edc81cb6fcc2e08a4333107db2a010c74edaa29e5e16b.
- The six comparison runs (003, defending 001, 009, 001, 002, 558)
  cover 96 simulated states each. The test compares 205,440 values
  (positions, shaft sizes, intensities, velocities and texture selectors)
  against 1dea81c995e1d115c3a4c3bc004ef6e2fc9d502cc9ccf4dac387d2f550ca1648.
- RGB555 nearest-buffer comparisons using the same alignment window as
  0.12.20: 003 vs 009 tick 463 improved from 62,628 differences to 7,967;
  558 vs 001 tick 661 from 38,320 to 7,790 and tick 762 from 10,814 to
  357, each out of 76,800 pixels. Not all frames or matchups verified.
- The specialized greyscale tile and shaft path matched all pixels of
  the generic triangle implementation in 11 sampled frames. Slower scenes
  still use worker lookahead and may drop frames. The local 3,184 frame
  video is an offline render with 41 sound cues and music mixed separately.

## Opponent ritual

The player can still cancel before committing a ritual. After an opponent
performs one, the presentation consumes the accepted source, sacrifices
and resulting card as one ceremony, then resumes the pending event stream.
magic_smoke covers skip, normal completion and immediately attacking with
the result using a synthetic event stream. This is not an observed CPU
strategy or verification of the exact opponent camera.

Hit timing, light ordering, particles, double defeats, arbitrary pairings,
audio, AI, story branches, rewards and interface details remain in progress.
No human playthrough or physical Windows test is implied.

## Local build

FM_FULL_STORY=1 scripts/verify.sh passed. Both ZIPs passed integrity and
native-only checks, both macOS signatures verified, and the exported Mac
app passed self-test. Exported bridge: 39 opponents, 1041 actions, ordinary
seed 424242 autoplay 30 wins / revision 227 and identical reload; completed
0.12.16 save read without byte changes. Exported PCK: early 38 wins / 78
actions / 39 preparations / 9 shops / 102 scenes, late 36 / 78 / 39 / 9 / 111
(assisted); 32-win Studio run, 148 raster frames, 30 inventory frames, magic
including opponent ritual, 278 world steps, 621 monsters, 1136 pages/labels.
Unchanged BIN SHA-256 6e22494a45bf50fa2d239cd3819a57163a5f9b91e0365babc3e101509b5c3a7c
and CUE 72467fb3a7ea6053a1925e33b7be716a95f4e99ebb7c66a767b1a551d8bd3dda.

ZIP SHA-256:

- Mac cb0311fee1ab16669ad9a7e5070dad4686ae24e96987a51442ec9008787deff8
- Windows 46c8e7c242c45a5ccf120df68e5f767b761dfe1a3e84bdc9b3a12cee7aba1adc
