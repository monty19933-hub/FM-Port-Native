# Native 0.12.10 — local verification, 2026-12-13

[Controls and remaining gaps](NATIVE_V012.md) · [Previous build](VERIFY_V0129.md)

| Check | Result |
| --- | --- |
| BIN unchanged, SHA-256 | 6e22494a45bf50fa2d239cd3819a57163a5f9b91e0365babc3e101509b5c3a7c |
| CUE unchanged, SHA-256 | 72467fb3a7ea6053a1925e33b7be716a95f4e99ebb7c66a767b1a551d8bd3dda |
| Mac Universal ZIP SHA-256 | 29cf60f50f7323bb7ba813726641384d7aea959a616366246f1ca9b5f832ba01 |
| Windows x64 ZIP SHA-256 | 3096fc0a3d81a24c47de6d6c30f688370d8dbbf61f073a73fd78d30ba3930b8c |
| Packages | ZIP checks, Mac signatures, native-only audit passed; Windows runtime not tested. |
| FM_FULL_STORY=1 scripts/verify.sh | Passed including 90 original frames; 6 later guard and passage additions tested separately and in export. |
| Mac app and helpers | Self-test passed, roster 39 opponents / 1057 actions. Seed 424242 autoplay reached end, revision 271, 30 wins; identical reload. |
| Mac exported PCK | 96 original frames, 621 rigs, 1054 pages/labels, graphical Studio 32 wins. Rescue 38 wins / 76 moves / 99 scenes; late 36 / 76 / 106. Both 9 shop breaks, assisted deck, skipped clips, ending and reload. |

558 vs 009: 24,150 transforms (17+4 joints for ticks 220–1369) checked
against isolated world-matrix digests. In 33 snapshots the mean exact
RGB555 pixel agreement over both better-matching VRAM buffers was 99.1404%
at native tick k−1 (previous 88.0395%); 91.0749% at k (previous 81.3446%).
Ticks: 230 240 250 263 270 284 310 334 366 390 430 520 575 600 631 670
703 750 793 825 896 926 965 1013 1060 1091 1138 1195 1240 1285 1320
1350 1364. The beam at 1091 still differs by 7,089 pixels at k−1.
The private preview is an offline render (1,370 frames, music 42 and
ten cues mixed separately). Not a live playback or synchronization test.

The 12 new original images are from isolated story checkpoints with
matching prompt animation. See NATIVE_V011.md for firmware limitations.
CPU tests compare 1,170 second-hand deck windows including 599 replayed
exchanges. These are selected observations, not full AI, rank, event or
campaign parity.
