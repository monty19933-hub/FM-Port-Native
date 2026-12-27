# Native 0.12.4 — local verification, 2026-12-13

Development builds. [Controls and remaining gaps](NATIVE_V012.md).
[Battle comparison setup and known differences](VERIFY_V0123.md).

| Check | Result |
| --- | --- |
| BIN unchanged, SHA-256 | 6e22494a45bf50fa2d239cd3819a57163a5f9b91e0365babc3e101509b5c3a7c |
| CUE unchanged, SHA-256 | 72467fb3a7ea6053a1925e33b7be716a95f4e99ebb7c66a767b1a551d8bd3dda |
| Mac Universal ZIP SHA-256 | b051b066e74226722fe72da34e60fe2e8e96829059b28188ff05a305f16a7209 |
| Windows x64 ZIP SHA-256 | 77cbc44dc023973951bf139b7374d6d4567ad407ee8c758134d72d42648d16d8 |
| Native-only packaging | Both ZIP integrity checks, Mac signatures and Windows static audit passed. No physical Windows gameplay test. |
| FM_FULL_STORY=1 scripts/verify.sh | Passed including all eight CTests, exact import, UI, 74 frames, 90 world steps, 621 models / 421287 faces, 813 story pages and labels, Studio and both campaign journeys. |
| Packaged Apple Silicon | Direct app self-test passed. Bundled bridge completed all 39 opponents / 1171 actions. Ordinary story-v2 autoplay at seed 424242 reached end, revision 181, 30 distinct wins, identical status on reload. |
| Exported Mac PCK and bridge | Godot 4.6.3: both battle viewers, toggle display twice, test guest, reward and deck, ordinary save protection, assisted Studio journey (32 wins). Rescue: 38 wins / 76 moves / 94 scenes. Late: 36 / 72 / 91. Nine shop breaks each. |
| Field combinations | Five occupied zones, replacement in last slot, malformed orders, opcode 7 replay. Graphical Studio test: user-defined recipe, cancel, choose empty zone, reselect occupied zone, guardian, replacement and reload. |

## What these checks establish

Campaign journeys use an overpowered test deck and advance clips. Autoplay
can use retries and loaners. They check the route and persistence, not balance,
all dialogue, original outcomes or human playability. The two paths include
the added festival choices. Curfew, both replies to Seto, skip-Jono, play
again, villagers and retirement also have independent checks.

The CPU regression checks compare attack/defend decisions for 67 controlled
hands (including a repeated card), and the first material/order of 39
second-hand decisions against isolated observations. The latter uses
009 in play, opposing 558 set in defense, hand 558/161/174/009/475, the
remaining deck filled with 475, and a 36 roll. Uncontrolled stock can change
the decision: some CPUs exchanged cards from the draw pile in the reference.
This is not a complete translation of the two decision banks or proof of
natural RNG alignment. See NATIVE_V011.md for the reference firmware caveat.

No changes to the 3D pose renderer in this checkpoint. The previous 22.42%
exact-pixel match at dragon tick 913 is for that exact tick and the better of
the two captured framebuffers. The previous native tick matched 72367 /
76800 pixels in the alternate buffer. At tick 963 those figures were 36931
at the same tick vs 76226 one earlier. Adjacent-frame comparisons are a
timing diagnostic, not evidence of frame-perfect rendering.
