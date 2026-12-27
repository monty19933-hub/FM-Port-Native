# Native 0.12.18 — local verification

Superseded: use 0.12.19. A destruction event without detail caused a
script error in the 0.12.18 monster presentation test.

[Controls](NATIVE_V012.md) • [Previous build](VERIFY_V01217.md)

## Mixed deals and CPU plays

Measured USA 800245a0 against private temporary saves, using the software
reference and firmware caveat in NATIVE_V011.md. Two 160-swap shuffles
surround the opponent's weighted deal. Select by low eleven bits of rand15;
reject fourth copies. The New Game per-ID RNG rule does *not* apply here.

Teana, f8a08c46 → 6745e39d, 1347 opponent draws, 1987 calls total.
fmcore_corridor compares digests for the player's shuffled slot numbers,
opponent IDs before and after shuffle, and checks replay and save reload.
Replay carries an optional opponent_rolls field. Old sessions retain their
decks; templates, mirrors and custom opponents use separate paths.

Controlled CPU test for back-row selection: 2 original opponent settings
(15, 37) × 20 positions × 2 special cards (337 and 686) = 80 decisions.
fmcore_special checks the digest covering location, hand selectors and
20 post-swap IDs. Not evidence for every branch or natural roll probability.

## Card behavior

24 five-word recipes from WA_MRG.MRG 0xb97800, 250 bytes including terminator,
SHA-256 d0acf46889871e0d47713af58efcfeccbac1f8207e592186a0d30e5fe66609cb.
Tested all recipes against the private disc table via back-row activation,
including repeated materials, chosen secondary guardian and replay. Also
tested a failed hand ritual. Attack traps 681–686: smallest sufficient
threshold (8001f118), inclusive. Regression cases cover the six thresholds,
four remaining traps, reveal/lock, curses, recovery and monster removal.
These test native semantics, not a differential proof of all effects.

## Ceremony

Ritual 675: material 1 × 3, result 380. Native render reuses a 450-tick
particle timeline with the local WA texture and palette data. No captured
video in the app. Direct RGB555 comparison, 76800 pixels per frame:

| View | Different pixels |
| --- | ---: |
| Initial face | 0 |
| Spiral 224 | 209 |
| Spiral 295 | 434 |
| Flash 339 | 222 |

Measured SPU voices 20–23 from confirmation (four frames held, then tick
index). The three start changes were 4, 104 and 361. Recovered sounds from
SD_SE.DAT at 67f0, 36200 and 2bfa0 with pitches 1024, 1149 and 724.
The private 587-frame preview adds a 52-tick face hold, then 85 ticks of
guardian selection. Offline native music track 42 plus those three cues;
not a real-time throughput or mixer fidelity test.

Still approximate: ray rasterization, zoom and board layers, other ritual
variants, spell-specific effects, special equip behavior, trap edge cases,
AI use and activation, branch timing, ranking, drops and sound mix.
The editor supports imported special cards in decks, not authoring custom
special effects. Mixed hand chains are not yet enabled.
