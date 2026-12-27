# Native 0.12.3 — local verification, 2026-12-13

Development builds only. See [controls and known gaps](NATIVE_V012.md).

| Check | Result |
| --- | --- |
| BIN unchanged, SHA-256 | 6e22494a45bf50fa2d239cd3819a57163a5f9b91e0365babc3e101509b5c3a7c |
| CUE unchanged, SHA-256 | 72467fb3a7ea6053a1925e33b7be716a95f4e99ebb7c66a767b1a551d8bd3dda |
| Mac Universal ZIP SHA-256 | 1636b6d17ae4ae9293300b0a93f0a52c6dbcdf70062e01daa8e096ade2e757d5 |
| Windows x64 ZIP SHA-256 | 923604923f6e25c2dbc1473e511cd29c79f686f8d8883fa4409de2877322790d |
| Packaging | Native-only audits, both ZIP integrity checks, ad-hoc signature checks on both Mac launchers, Windows static checks. No physical Windows runtime test. |
| Full scripts/verify.sh | 8 CTests including exact disc; private cache, 74 full-frame 2D comparisons, 621 models / 421287 faces, 617 story pages and labels, workshop, Studio campaign, cards, name, lifecycle and native self-test passed. |
| Mac app direct self-test | 722 cards, 39 opponents, 25131 fusions, duel replay and reload, short campaign lifecycle passed. |
| Bundled Mac bridge | Ordinary story-v2 automated route with retries/loaners finished at revision 206 with 30 distinct wins. Status after reload matched exactly. All 39 Free Duel opponents completed, 883 actions including replay checks. |
| Exported Mac PCK + bridge | Godot 4.6.3, Apple Silicon. Studio campaign, both 3D battle viewers / skip / exit, defense input and reload, custom rival and reward, deck swap, ordinary save protection, Original → Modern → Original screenshot comparison, 32 wins on assisted route. |
| Both story_journey.gd routes on that export | Rescue: 38 wins, 76 moves, 87 scenes. Late: 37 wins, 74 moves, 85 scenes. Both had 9 shop breaks. Replaying the epilogue did not change the completed save. |

Story journeys are automated UI progression tests with a deliberately overpowered
custom test deck. The tests advance clips, use isolated saves, and do not
constitute manual gameplay or proof of the original campaign, timing or AI.
For the original comparison setup and firmware caveat see NATIVE_V011.md.

## Battle checks

- Controlled 001 vs 009 native battle at 960×720, 1567 distinct ticks of
  1576 in 52.528 s; median interval 33 ms, p95 41 ms, max 195 ms.
  The private offline render includes 1576 frames and a separate 21-cue
  and music mix. H.264/AAC 960×720, 52.694 s. Not a live recording.
- Six pre-reveal samples matched 99.45–99.96% of the reference RGB555
  pixels using the better of the adjacent buffers. Post-reveal comparisons
  ranged from 22.42% (tick 913) to 97.52% (513). Lighting, poses,
  depth ordering and the beam need further work.
- World travel ran through all 90 steps of six moves; this was slower
  than the target, about 0.7 s per 15-step move. The raster suite
  checks one intermediate frame on all 18 links.
- The original smoke check counted 12 sounds. After adding the thirteenth
  cue, the test checks each required name and verifies nonempty audio.
- Exported PCK display round trip: both Original PNGs SHA-256
  d8746162e4940b237c2475808da79100d843066e8ef312213f65218e10f97014;
  Modern 7f10afacc69c6b9937fa27d81a7c1bb707f0fb190312389b36063343a6cecf56.
