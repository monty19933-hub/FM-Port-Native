# Native 0.12.13 — local verification, 2026-12-13

[Controls](NATIVE_V012.md) • [Previous checks](VERIFY_V01212.md)

A temporary in-memory scene selection in the offline USA reference run
entered the credits (see NATIVE_V011.md for firmware caveat). No retail
code or reference framebuffer is needed by the native player. This is a
controlled comparison, not proof of a normal playthrough of the original.

- 5,510 native frames compared to 5,510 reference RGB555 buffers. All
  423,168,000 pixels agreed. Sample completed draws at successive camera
  updates, alternating VRAM X=320 then 0, Y=0; use the settled last frame
  for the terminal hold. Alpha/mask bit ignored. 320 by 240 in row order.
- SHA-256 of concatenated zero-extended little-endian 32-bit pixels:
  37c21540b101d0cb15ff16832bdf6110d29c267f6d69af3dd9aa777995a0317b.
  FM_FULL_CREDITS=1 selects this check in monster_smoke.gd.
- Native song 51: 2,253 notes, 8,166,846 stereo frames at 44,100 Hz,
  no loop. The private preview uses an offline render with the final
  still held through the end of the song. Neither desktop frame pacing
  nor SPU/audio synchronization was compared to hardware.

The native player still uses a partial combat system, provisional routes
and AI, and only two measured 3D battle pairings. See NATIVE_V012.md.
Physical Windows testing remains outstanding.

## Release checks

- All eight CTests including supported disc import passed. Both disc
  hashes match VERIFY_V01212.md. Source full-story script passed. The
  final hold and input exit were retested in the exported game.
- Mac exported game: self-test passed, all 39 opponents / 1,057 actions,
  autoplay 30 wins / revision 271 / identical reload. Exported PCK passed
  the full credits digest, 96 other reference frames and 621 model checks.
  Assisted journeys used a test deck and skipped clips. Rescue: 38 wins,
  100 scenes. Late: 36 wins, 107 scenes. Both: 76 moves, nine shops,
  terminal hold and exit, completed slot replay with unchanged save hash.
  Graphical Studio test: 32 wins. Profile: 122 chips, 0–1 against 02.
- Both Mac signatures, native-only audits and ZIP integrity passed.
  Mac Universal SHA-256: 294247fbe7dce731479c9bfb0efe9adcdf14bb336aee26fc90b70f3d398e81bd.
  Windows x64 SHA-256: 011eea630ce1e97bfc84149f9ee38c4be0557363828dcb96dd1f68a2c16bf6ca.
