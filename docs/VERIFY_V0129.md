# Native 0.12.9 — local verification, 2026-12-13

[Controls and remaining gaps](NATIVE_V012.md) · [Previous build](VERIFY_V0128.md)

| Check | Result |
| --- | --- |
| BIN unchanged, SHA-256 | 6e22494a45bf50fa2d239cd3819a57163a5f9b91e0365babc3e101509b5c3a7c |
| CUE unchanged, SHA-256 | 72467fb3a7ea6053a1925e33b7be716a95f4e99ebb7c66a767b1a551d8bd3dda |
| Mac Universal ZIP SHA-256 | 6224d1e12b5a1dcd328a65a7feac9640009e9b3f72fb7e00ed63b09b5edb67eb |
| Windows x64 ZIP SHA-256 | 930b6db944f5d4cb1e8e2a59400ca0438dd1bcf724b16ba8ab4a8c870421b269 |
| Packages | Native-only audit, ZIP integrity, Mac signatures and Windows static audit passed. Windows gameplay not tested. |
| FM_FULL_STORY=1 scripts/verify.sh | Passed, 84 frames, 621 models and 1009 pages/labels. |
| Mac app | Self-test passed. 39 opponents / 1111 actions. Autoplay seed 424242 reached end, revision 232, 30 wins, identical on reload. |
| Exported Mac PCK | Monster smoke, graphical Studio and assisted 32 wins. Rescue 38 wins / 76 moves / 98 scenes. Late via shop 36 / 76 / 105. Nine shop breaks each. |

The 001/009 controlled test compared 8,123 + 3,160 vertex light bytes
matched by unique UV tuples in eight attacker and four defender frames.
Independent calculated full-list digests, including hidden faces, are in
monster_smoke.gd. They are not image hashes from the original.

RGB555 check (all 76,800 pixels, better of the two VRAM buffers, native
tick one before snapshot): 99.0638% mean exact, up from 79.3902% on the
previous private render with the same alignment. Same tick: 80.0587%,
up from 65.6564%. Snapshot ticks: 230 238 247 263 277 300 363 413 513
713 813 913 963 1013 1113 1213 1313 1413 1513 1550. Not frame-exact.
The movie is an offline 1,576-frame render with track 42 and 21 disc cues
mixed separately. It is not a performance or live synchronization test.
Both UI routes use an assisted deck and skip clips. See NATIVE_V011.md
for the firmware caveat. Other matchups and AI behavior remain partial.
