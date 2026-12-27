# 0.12.23 — old grounds, shop exits and the chamber

USA SLUS_014.11, private cache. Local offline reference only; no changes
to the user's BIN/CUE or live profile. No ROM or recorded images in the
runtime. This is a native development build, not parity certification.

## Script and routing

- Both early companions at the old grounds lead into the follow-up
  underground challenge. Jono's line at 1a961e branches to 1aabc1;
  Teana's starts at 1a9627. Keep the other speaker on screen.
  The playable path and save/reload corridor cover the friend-win route.
- After the invitation is declined or the player leaves the group,
  the Hiding Card Shop returns to the city at cursor 4 (arrival 5).
  Cancel to leave for the wider map. Confirmed both exit paths with
  local reference captures; updated the journey controller too.
- Track the drawing independently of the map in the chamber (flag 60,
  1abb57/1abbd8; flag 54, 1ab5b2). Drawing visits before reading the
  map are 4 then 21; afterwards 22 then 6 for first and repeat.
  Reset drawing status on departure. Adjusted portrait insets for
  Sadin / Seto around 1ab638–1aba3b. Retain old checkpoint IDs.
- 33 additional exact RGB24 frames (5 invitation / decline and 28
  chamber dialogue), 181 total. Samples do not establish exact blink
  timing or the timing of every transition.

## Moving illustration

Reinstated the light sweep on WA 0x1818000 (F7 05 25 01), and fixed
the wall animation (F7 05 00 82) to run over 128 refreshes. Compared
four 128-frame sequences against alternating reference buffers. Initial
phases / buffer for the map, wall, drawing revisit and reread were
36/0, 102/1, 2/0, 87/0 respectively. Single fixed alignment per
sequence. Upper 154 rows only, excluding separately timed dialogue:
512 frames, 25,231,360 RGB555 pixels, no differences. Digests use
row-major LE32 in chamber_smoke.gd. This checks the cycle itself;
it does not establish exact live phase on entering each page.

## Local build

FM_FULL_STORY=1 scripts/verify.sh passed. Both app signatures, ZIP
integrity, native-only scans and exported Mac self-test passed. Exported
bridge: 39 opponents / 1041 actions, ordinary seed 424242 autoplay
30 wins, revision 227, identical status after reload. Completed 0.12.16
profile read without writes. Exported PCK: 181 raster, 30 inventory,
512 chamber and 562 pan frames, 278 world steps, magic, 621 monsters,
1142 story pages and labels, 32-win Studio campaign. Assisted journeys
(early / late): 38 / 36 wins, 82 / 78 moves, 41 / 39 preparations,
9 shops each, 114 / 112 scenes. Original BIN and CUE hashes unchanged
as recorded in VERIFY_V01221.md. No physical Windows test.

ZIP SHA-256:

- Mac 0f7f2b1569e67f34409020b414c5e8d81ecf574deee8fa183bb9d4dedd829f90
- Windows a4a7c68445dcaa74fa9ee1d8161ba6d583d8cb8b7c73fa7a6c1b0dbd59d66322
