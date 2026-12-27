# Native 0.12.7 — local verification, 2026-12-13

[Controls and remaining gaps](NATIVE_V012.md) · [Previous build](VERIFY_V0126.md)

| Check | Result |
| --- | --- |
| BIN unchanged, SHA-256 | 6e22494a45bf50fa2d239cd3819a57163a5f9b91e0365babc3e101509b5c3a7c |
| CUE unchanged, SHA-256 | 72467fb3a7ea6053a1925e33b7be716a95f4e99ebb7c66a767b1a551d8bd3dda |
| Mac Universal ZIP SHA-256 | 1633583998551c5084f86d35f2221f65c890305b2de903e18fa656b9997934c5 |
| Windows x64 ZIP SHA-256 | 6becab9cf596afb8c41400da179881ce6de3b2bebc846592e60f1fdca29dc2bb |
| Packages | Native-only audit, ZIP integrity, Mac signatures and Windows static audit passed. Windows gameplay not tested. |
| FM_FULL_STORY=1 scripts/verify.sh | Passed with 0.12.7 helpers, 78 frames, 621 models and 979 story pages/labels. |
| Mac app | Self-test passed. 39 opponents / 1111 actions. Autoplay seed 424242 reached end, revision 222, 30 wins, identical on reload. |
| Exported Mac PCK | Graphical Studio and assisted 32 wins. Rescue: 38 wins / 76 moves / 98 scenes. Late via shop: 36 / 76 / 105. Nine shop breaks each. |

The first-turn exchanges are tested against the 39 original profiles.
624 boundary observations and 1170 varied openings (446 exchanges) matched
the controlled comparison. For the latter, serialize the played card then
the first deck entry as two LE16 values, arrangement first, opponent second.
SHA-256: e190d37d10e3eb4b4a3e8f9b2c8a11ce49cb3c0b679ae799c2b25d3233b5371d.

This is a clear-board regression, not an AI parity claim. The UI journeys
use a test deck and skip clips. See NATIVE_V011.md for the firmware caveat.
