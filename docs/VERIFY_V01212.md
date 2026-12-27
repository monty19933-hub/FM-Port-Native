# Native 0.12.12 — local verification, 2026-12-13

[Controls and limitations](NATIVE_V012.md) · [Previous build](VERIFY_V01211.md)

| Check | Result |
| --- | --- |
| USA BIN unchanged SHA-256 | 6e22494a45bf50fa2d239cd3819a57163a5f9b91e0365babc3e101509b5c3a7c |
| CUE unchanged SHA-256 | 72467fb3a7ea6053a1925e33b7be716a95f4e99ebb7c66a767b1a551d8bd3dda |
| Mac Universal ZIP SHA-256 | 7a0e67b8339e142ee1d55de4208d3092b334acd83448160973c227d136c8d248 |
| Windows x64 ZIP SHA-256 | b7d7ac834ce3ca3aca2153c87e01f4ae27788c724bfb9b8a7d206617ec9ee637 |
| Packages | Native-only audit, both ZIP integrity checks and Mac signatures passed. Windows runtime not tested. |
| FM_FULL_STORY=1 scripts/verify.sh | Passed. Exported Mac self-test passed. All 39 opponents, 1057 actions. Autoplay 424242 finished at revision 271, 30 wins, identical reload. |
| Mac exported PCK | 96 original frames, 621 rigs, 1051 pages/labels, graphical Studio 32 wins. Rescue 38 wins / 76 moves / 99 scenes; late 36 / 76 / 106. Both 9 shops, ending and reload, assisted test deck, clips skipped. |

The six native profile highlights, initial Password entry, and six roster
stills (new roster, last slot, full prompt, full grid at 0, 6 and 16) each
matched the 320×240 RGB555 reference bank. Full grid used a temporary
unlock fixture. First profile Duel Master K: two shuffled decks in original
RAM 0x177fe8 had identical multisets. Not proof of all roster gates,
record caps, menus, pointer animation or exact in-game purchases.

Graphical profile run with exported Mac bridge: completed a campaign, spent
10 Star Chips, blocked stale/duplicate transactions, verified the purchase
in the trunk, challenged opponent 02, reloaded after first action and
recorded 0 wins, 1 loss with 122 chips remaining. Core test exercises a win
and reload after each move, single payout, locks and invalid profile data.
No user saves used. See VERIFY_V01211.md for 3D and other limitations.
