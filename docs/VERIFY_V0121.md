# Native 0.12.1 — local verification, 2026-12-13

Development builds only. See [controls and known gaps](NATIVE_V012.md).

| Check | Result |
| --- | --- |
| BIN unchanged, SHA-256 | 6e22494a45bf50fa2d239cd3819a57163a5f9b91e0365babc3e101509b5c3a7c |
| CUE unchanged, SHA-256 | 72467fb3a7ea6053a1925e33b7be716a95f4e99ebb7c66a767b1a551d8bd3dda |
| Mac Universal ZIP SHA-256 | a5a02ec8428ba7caaf4066bae238fe07e203a48ac3e55838cea6ff10ead5fd2c |
| Windows x64 ZIP SHA-256 | 3a607ad9df1a604f2a5df3321baef7ea1c176f1f74dc44f2ff6da60b8e059063 |
| Packaging | Native-only audits, both ZIP integrity checks, ad-hoc signature checks on both Mac launchers, Windows static checks. No physical Windows runtime test. |
| Full scripts/verify.sh | 8 CTests including exact disc; private cache, 56 full-frame 2D comparisons, 621 models / 421287 faces, 617 story pages and labels, workshop, Studio campaign, cards, name, lifecycle and native self-test passed. |
| Mac app direct self-test | 722 cards, 39 opponents, 25131 fusions, duel replay and reload, short campaign lifecycle passed. |
| Bundled Mac bridge | Ordinary story-v2 automated route with retries/loaners finished at revision 206 with 30 distinct wins. Status after reload matched exactly. All 39 Free Duel opponents completed, 883 actions including replay checks. |
| Exported Mac PCK + bridge | Godot 4.6.3, Apple Silicon. Studio campaign, defense input and reload, custom rival and reward, deck swap, ordinary save protection, Original → Modern → Original screenshot comparison, 32 wins on assisted route. |
| Both story_journey.gd routes on that export | Rescue: 38 wins, 76 moves, 87 scenes. Late: 37 wins, 74 moves, 85 scenes. Both had 9 shop breaks. Replaying the epilogue did not change the completed save. |

Story journeys are automated UI progression tests with a deliberately overpowered
custom test deck. The tests advance clips, use isolated saves, and do not
constitute manual gameplay or proof of the original campaign, timing or AI.
For the original comparison setup and firmware caveat see NATIVE_V011.md.
