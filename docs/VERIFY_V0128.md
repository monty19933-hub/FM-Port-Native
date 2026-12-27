# Native 0.12.8 — local verification, 2026-12-13

[Controls and remaining gaps](NATIVE_V012.md) · [Previous build](VERIFY_V0127.md)

| Check | Result |
| --- | --- |
| BIN unchanged, SHA-256 | 6e22494a45bf50fa2d239cd3819a57163a5f9b91e0365babc3e101509b5c3a7c |
| CUE unchanged, SHA-256 | 72467fb3a7ea6053a1925e33b7be716a95f4e99ebb7c66a767b1a551d8bd3dda |
| Mac Universal ZIP SHA-256 | 4688ce33a324b7ff00bc6fb93ec60bfdac46245a42283d5bf8d9632fb1b4fdbb |
| Windows x64 ZIP SHA-256 | 2105aabc74978847f56ee757ec37f8f8f3d28204ba731f495b811cee507d5efc |
| Packages | Native-only audit, ZIP integrity, Mac signatures and Windows static audit passed. Windows gameplay not tested. |
| FM_FULL_STORY=1 scripts/verify.sh | Passed with 0.12.8 helpers, 84 frames, 621 models and 979 pages/labels. |
| Mac app | Self-test passed. 39 opponents / 1111 actions. Autoplay seed 424242 reached end, revision 232, 30 wins, identical on reload. |
| Exported Mac PCK | Graphical Studio and assisted 32 wins. Rescue 38 wins / 76 moves / 98 scenes. Late via shop 36 / 76 / 105. Nine shop breaks each. Music test (dummy output) and 84 raster checks passed. |

The CLI rendered all 57 sequences: 58,485 note starts, 122,719,746 stereo
frames, 50 loops and seven one-shots. Short spectral comparisons against
seven controlled reference recordings are not waveform or listening tests.
The six new frames check the terrain-specific backgrounds; they do not
certify all possible modifiers or camera positions. UI routes use an
assisted deck and skip clips. See NATIVE_V011.md for the firmware caveat.
