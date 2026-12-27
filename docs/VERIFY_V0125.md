# Native 0.12.5 — local verification, 2026-12-13

See [controls and scope](NATIVE_V012.md) and [previous build](VERIFY_V0124.md).

| Check | Result |
| --- | --- |
| BIN unchanged, SHA-256 | 6e22494a45bf50fa2d239cd3819a57163a5f9b91e0365babc3e101509b5c3a7c |
| CUE unchanged, SHA-256 | 72467fb3a7ea6053a1925e33b7be716a95f4e99ebb7c66a767b1a551d8bd3dda |
| Mac Universal ZIP SHA-256 | 8f6944616ff3606e11c2d42d31248ebd5427cb04af9e0fa67403d65d95008746 |
| Windows x64 ZIP SHA-256 | 5fd362dc317309824cb3099c52428c6adf40cd843740860ebe71963e270a5103 |
| Packages | Native-only audit, both ZIP integrity checks, Mac signatures and Windows static audit passed. No physical Windows gameplay test. |
| FM_FULL_STORY=1 scripts/verify.sh | Passed including CTest, exact import, visual comparisons, world pans, 621 models, Studio and both campaign journeys. |
| Packaged Apple Silicon | App self-test passed. Roster: 39 opponents / 1171 actions. Ordinary story autoplay at seed 424242 reached end, revision 181, 30 wins, identical on reload. |
| Exported Mac PCK | Model check, 813 pages/labels, graphical Studio test, assisted 32 wins. Rescue: 38 wins / 76 moves / 94 scenes. Late: 36 / 72 / 91. Nine shop breaks each. |

## 001 vs 009

The attacker digest covers ticks 224–1551 (22 joints) and the defender
453–1253 (4 joints). Independent reference digests, compared in the
monster smoke test:

- 13be56991e409b85a14c6962e4c31b8d5f45612653cc5091fdcd6659a2df4dbb
- 4349faff8fb6c3a0ffbef8f62917c7da5911ae790c0d8c6952ade474738062e2

Across ticks 230, 238, 247, 263, 277, 300, 363, 413, 513, 713, 813, 913, 963, 1013, 1113, 1213, 1313, 1413, 1513, 1550,
mean exact RGB555 pixels against the better of the two captured display
banks increased from 65.66% to 66.52%. Mean minimum absolute error per
channel (0–31) fell from 1.918 to 1.781. For a native frame one tick
earlier these numbers are 79.39 → 80.91% and 1.082 → 0.673. Adjacent
frames are diagnostic only. Timing, lighting, blend and ordering still
differ even with correct joint transforms. See NATIVE_V011.md for the
firmware caveat. The 1576-frame private proof is an offline native
render with the same audio mix as 0.12.3. The campaign runs use a test
deck and skip clips; no claim of retail balance or a human playthrough.
