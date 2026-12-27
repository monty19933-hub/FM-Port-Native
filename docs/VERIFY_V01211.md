# Native 0.12.11 — local verification, 2026-12-13

[Controls and limitations](NATIVE_V012.md) · [Previous build](VERIFY_V01210.md)

| Check | Result |
| --- | --- |
| USA BIN unchanged SHA-256 | 6e22494a45bf50fa2d239cd3819a57163a5f9b91e0365babc3e101509b5c3a7c |
| CUE unchanged SHA-256 | 72467fb3a7ea6053a1925e33b7be716a95f4e99ebb7c66a767b1a551d8bd3dda |
| Mac Universal ZIP SHA-256 | 2fd2cea01413bbaa7837a2a87709b7675d1f58839b2e165790620aa8cd6762b6 |
| Windows x64 ZIP SHA-256 | ee8671a61bbd5eed9c19dba1db7245a125f1a98b0c9533a6ec13aa1806f64721 |
| Packages | Native-only audit, both ZIP integrity checks and Mac signatures passed. Windows runtime not tested. |
| FM_FULL_STORY=1 scripts/verify.sh | Passed. Exported Mac self-test passed. All 39 opponents, 1057 actions. Autoplay 424242 finished at revision 271, 30 wins, identical reload. |
| Mac exported PCK | 96 original frames, 621 monster records, 1051 story pages/labels, graphical Studio 32 wins. Early rescue 38 wins / 76 moves / 99 scenes, late 36 / 76 / 106. Both 9 shops, ending and reload, assisted test deck, clips skipped. |

558 vs 009: 24,150 earlier joint transforms plus 1,488 for the winner
at ticks 1370 through 1741. Exact RGB555 matches in the new ending segment
average 99.6013% at ticks 1370 1382 1400 1450 1485 1521 1550 1583 1615 1651
1680 1710 1722 1739 (closest VRAM bank per frame). Worst difference here:
2284 pixels at 1370. Private offline render: 1742 native frames, 58.244 s,
music 42 and 11 cues mixed separately. Not a synchronization or speed test.
The first-contact sweep changed the attacker in isolated runs against 009.
421 entered hit and 200 entered defeat. In a separate set of 20 probes with
other defenders, first-contact intervals differed by at most one vblank.
Summon pauses vary more. No claim of full camera, audio or animation parity.

USA WA grading table and 130 isolated checks (80 threshold / 50 mixed)
of score, grade, side and chip payout: SHA-256
0ad14402a1422d075102fd25dda72f98c74fc7d6f6399a7ce4ddc0f00400277e.
Spoils page matched 76800 RGB555 pixels in one controlled S-POW win;
only this table pose was compared, not the full result rotation.
See NATIVE_V011.md for firmware limitations. Other campaigns, card types,
prize RNG, AI, credits, save format and hardware acceptance remain open.
