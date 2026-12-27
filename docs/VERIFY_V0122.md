# Native 0.12.2 — local verification, 2026-12-13

Development builds only. See [controls and known gaps](NATIVE_V012.md).

| Check | Result |
| --- | --- |
| BIN unchanged, SHA-256 | 6e22494a45bf50fa2d239cd3819a57163a5f9b91e0365babc3e101509b5c3a7c |
| CUE unchanged, SHA-256 | 72467fb3a7ea6053a1925e33b7be716a95f4e99ebb7c66a767b1a551d8bd3dda |
| Mac Universal ZIP SHA-256 | 9dd678e09d4d811759f781bf4a3e032ba6f8b2a48ace1c252e8bb0cfc4c8cff4 |
| Windows x64 ZIP SHA-256 | a1f489b1804a5ccac3d194f552c10ba0254fc4958a0fd115776df9dc1dc35db5 |
| Packaging | Native-only audits, both ZIP integrity checks, ad-hoc signature checks on both Mac launchers, Windows static checks. No physical Windows runtime test. |
| Full scripts/verify.sh | 8 CTests including exact disc; private cache, 56 full-frame 2D comparisons, 621 models / 421287 faces, 617 story pages and labels, workshop, Studio campaign, cards, name, lifecycle and native self-test passed. |
| Mac app direct self-test | 722 cards, 39 opponents, 25131 fusions, duel replay and reload, short campaign lifecycle passed. |
| Bundled Mac bridge | Ordinary story-v2 automated route with retries/loaners finished at revision 206 with 30 distinct wins. Status after reload matched exactly. All 39 Free Duel opponents completed, 883 actions including replay checks. |
| Exported Mac PCK + bridge | Godot 4.6.3, Apple Silicon. Studio campaign, 3D battle viewer / skip / exit, defense input and reload, custom rival and reward, deck swap, ordinary save protection, Original → Modern → Original screenshot comparison, 32 wins on assisted route. |
| Both story_journey.gd routes on that export | Rescue: 38 wins, 76 moves, 87 scenes. Late: 37 wins, 74 moves, 85 scenes. Both had 9 shop breaks. Replaying the epilogue did not change the completed save. |

Story journeys are automated UI progression tests with a deliberately overpowered
custom test deck. The tests advance clips, use isolated saves, and do not
constitute manual gameplay or proof of the original campaign, timing or AI.
For the original comparison setup and firmware caveat see NATIVE_V011.md.

## Battle checks

- At entrance ticks 0/30/70/90/110/130/160/210, exact RGB555 pixels out of
  76800 were 76570/76793/76419/76781/76357/76358/76357/76778 against
  the reference buffer. Ticks 90 and 110 used the adjacent buffer update.
  These are samples from the opening, not whole-sequence accuracy. The
  reveal, lighting and subsequent 3D shots still have visible differences.
- On one local Apple Silicon run at 960×720 the live viewer displayed
  1364 of 1370 ticks, median interval 33 ms and 95th percentile 41 ms.
  Separate private preview: 1370 independently rendered frames with
  offline local sample/music mix, 960×720 H.264/AAC, 45.806 seconds.
  Not a screen recording or proof of real-time audio sync.
- Exported PCK display round trip: both Original PNGs SHA-256
  d8746162e4940b237c2475808da79100d843066e8ef312213f65218e10f97014;
  Modern 7f10afacc69c6b9937fa27d81a7c1bb707f0fb190312389b36063343a6cecf56.
