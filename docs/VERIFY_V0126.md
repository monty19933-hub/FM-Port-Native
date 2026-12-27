# Native 0.12.6 — local verification, 2026-12-13

[Controls and remaining gaps](NATIVE_V012.md) · [3D checks](VERIFY_V0125.md)

| Check | Result |
| --- | --- |
| BIN unchanged, SHA-256 | 6e22494a45bf50fa2d239cd3819a57163a5f9b91e0365babc3e101509b5c3a7c |
| CUE unchanged, SHA-256 | 72467fb3a7ea6053a1925e33b7be716a95f4e99ebb7c66a767b1a551d8bd3dda |
| Mac Universal ZIP SHA-256 | 1d986149db77ab0e746becab1e8b4183e3cede7fae4a53846956c44ce4294ce3 |
| Windows x64 ZIP SHA-256 | cec27fcbce2631ceba831b8b45ab362514209028f48026dd4465dcdd2cbaf637 |
| Packages | Native-only audit, ZIP integrity, Mac signatures and Windows static audit passed. No physical Windows gameplay test. |
| FM_FULL_STORY=1 scripts/verify.sh | Passed with 0.12.6 helpers, 78 frames, 621 models and 979 story pages/labels. |
| Mac app | Self-test passed. 39 opponents / 1171 actions. Autoplay seed 424242 reached end, revision 176, 30 wins, identical on reload. |
| Exported Mac PCK | 78 original frames, graphical Studio and assisted 32 wins. Rescue: 38 wins / 76 moves / 98 scenes. Late via shop: 36 / 76 / 105. Nine shop breaks each. |

The animated highlight requires holding phase while comparing display profiles.
The original test compared two moving frames and failed. The corrected harness
first checks for a change in CPU pixels with time, then freezes only the test
control. Original and restored PNG SHA-256 both start 0964861194be; Modern
starts 2880b12bff95. This check used the same exported Mac PCK.

The story journeys navigate with a powerful test deck and skip clips. They do
not prove retail balance, loss branches, every path, timings or full parity.
Reference checks were isolated scene comparisons; see NATIVE_V011.md for
the firmware caveat.
