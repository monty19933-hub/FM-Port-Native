# Native 0.12.14 — local verification, 2026-12-13

[Controls](NATIVE_V012.md) • [Ending](VERIFY_V01213.md)

inventory_smoke.gd checks 30 320×240 RGB555 frames. Reference captures
from a private USA run: nine Hiding Card Shop menu / confirmation states,
14 deck, chest, scrolling and inspection states, six sorted views and one
incomplete-deck warning. All pixels agreed in those controlled frames.
The observed list contains non-monsters strictly for the raster test, not
a playable native deck. The tests do not validate all navigation timing,
extended flags, cards, magic, AI or the entire campaign. See the firmware
caveat in NATIVE_V011.md. Physical Windows testing is pending.

The full-story verification script passed. Exported Mac self-test,
39 opponents / 1,057 actions, 96 other reference frames, 621 model
checks and 30 wins / revision 271 / identical reload all passed.
Assisted journeys with a test deck and skipped scenes: early and late
rescue routes (38 and 36 wins; 100 and 107 scenes; nine shops each).
Graphical Studio: 32 wins, 122 chips after a loss to 02. Disc hashes
unchanged. Both app signatures, native-only audits and ZIP integrity passed.
Mac Universal SHA-256: 5ff3b0d8856e4c6736e1acb04cf73b4908ff05e111499c40056daf95d1cf20d5.
Windows x64 SHA-256: 81e0dcf16c0f6c93fd6803afdeb209180064948d4cb16ded30ce335bfe12e664.
