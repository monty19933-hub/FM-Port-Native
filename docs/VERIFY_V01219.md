# Native 0.12.19 — campaign preparation, results and tournament

[Controls](NATIVE_V012.md) · [Ritual and opponent tests](VERIFY_V01218.md)

### Reference and scope

USA SLUS_014.11, private offline reference with the firmware limitation
described in NATIVE_V011.md. For the Heishin branch, jump to the duel
instruction in temporary RAM and force a finishing hit on each side in
separate runs. These are branch and presentation tests, not evidence for
natural deals, rewards, encounter probabilities or human difficulty.

- Win: receive spoils, read two more pages, prepare again, fight again.
- Lose: three result panels, then the Puzzle sequence, not Game Over.
- The story client requests an inventory check, revision check, deck change
  and duel in one bridge command. Unowned copies, a short deck or an outdated
  revision are rejected. A save after winning is resumable before the rematch.
- The scripted route test swaps in the prize, saves, compares the reloaded
  match hash and passes turns to lose to Heishin. It uses an artificial
  high-power Studio deck, with animation skips. Autoplay is a separate test.

### Visual checks

44 new full RGB24 hashes in duel_raster_smoke.gd cover the two rematch
lines, Puzzle, dream, wake-up, stadium, tournament shop and first round.
The stadium uses a 120-tick pan and WA scenery, not a captured frame.
Only sampled positions are covered; some other samples differ during
partial lines and facial animation. The reference also informs new
post-defeat dialogue choices. Not every branch has been played.

The defeat panels in pack_campaign_smoke.gd use terrain 6 and a controlled
0 vs 7000 LP finish. All 76,800 RGB555 pixels matched on each of the three
original frames, 42 ticks apart. The one existing controlled S-POW win is
also checked. The moving table reads measured positions, UVs and lights
in 32 blocks of 64 samples. Field art, fonts and decoration come from
the private cache; the app does not read reference videos or save states.
Animation work is queued separately from input and gameplay.

The fixed loss fixture running on page zero matched the alternating
reference buffers across all 2,048 ticks: 157,286,400 of 157,286,400
RGB555 pixels. Set FM_FULL_RESULTS=1 for the full regression in
pack_campaign_smoke.gd (little-endian uint32 per RGB555 pixel).
This is offline rendering, not a guarantee of 60 fps.

The starting angle is a reference pose per result, not the exact live
camera phase. Surviving card shadows other than the measured front-left
pose, result timing, AI, special effects, rank counters, reward RNG,
campaign transitions and general 3D reactions still need parity work.
No Windows hardware test or human acceptance is implied.

### Local build

FM_FULL_STORY=1 scripts/verify.sh passed: 148 full frames; workshop,
inventory, spells, maps, sound, models, disc and engine tests. Early
rescue 38 wins / 102 scenes, late 36 wins / 111 scenes; each 78 actions,
39 preparations, 9 shops, assisted ending and save reload.

Both ZIPs passed integrity, native-only audit and both macOS signatures
verified. The exported Mac self-test passed. Exported bridge: 39 opponents,
1041 actions, ordinary 424242 autoplay 30 wins / revision 227, identical
status after reload; old 0.12.16 completed save read without byte changes.
Exported PCK: same two routes, 32-win Studio, 148 raster frames, 30 inventory
frames, magic, 278 world steps, 621 monsters and 1136 pages/labels passed.

SHA-256:

- Mac Universal ZIP a0164b439943322e940aaba55722a04c65009aaa60e954ee042e69ba9324a2c0
- Windows x64 ZIP c8393122ccb7a50401ab379566209b1fa712ac0a0154382c4fdc2e8506fff143
- Unchanged BIN 6e22494a45bf50fa2d239cd3819a57163a5f9b91e0365babc3e101509b5c3a7c
- Unchanged CUE 72467fb3a7ea6053a1925e33b7be716a95f4e99ebb7c66a767b1a551d8bd3dda
