# 0.12.37 — Palace and city movement

[Private USA reference setup and firmware caveat](VERIFY_V01220.md).
A map tick lasts two fields. Capture RGB555 without bit 15 from the
alternating buffers and extend each word to LE32 for the test hashes.
The game reads WA images locally. No gameplay RNG or save format changes.

In world_pan_smoke.gd, check the entire frame:

- 156 fields immediately after escaping Simon's second line, beginning
  after four Cross fields. Text vanishes before darkening the room in
  opposing 8-pixel bands. Track RAM 0x1ea800: 12 to field 152, silence
  until 212, then 10. Assertions cover the selector, not the waveform.
- 266 map frames (reveal and a full simultaneous cycle of both animations).
  The arrow atlas advances every four fields, the puzzle every six.
  The latter reverses column order on alternate rows.
- 18 directional links (ten in the first city, eight in the ruins),
  40 frames per link including the destination. Movement takes six map
  frames. The marker continues turning while the arrows are hidden.
  Static map comparisons now supply their capture phase in the test only.
- 40 frames holding Right from the Duel Ground to the Card Shop via
  the Plaza. The intermediate stop briefly changes the label but does
  not show arrows. Confirm is locked during movement.

These checks do not establish every held or simultaneous input, latency,
dynamic blinks, sound effects, all building transitions, physical hardware
pacing or 1:1 campaign parity. Skipping the outgoing palace shot and
direct mouse selection are conveniences. Reopening the map checkpoint
does not replay the palace shot.

## Build checks

FM_FULL_STORY=1 logs contain all UI pass markers through the self-test. Both app signatures, ZIP
integrity, native-only scans and exported Mac self-test passed. Exported
bridge: 39 opponents / 1041 actions, ordinary seed 424242 autoplay
30 wins, revision 231, identical status after reload. Completed 0.12.16
profile read without writes. Exported PCK: 181 raster, 30 inventory,
1,182 palace/city frames, 512 chamber and 608 pan frames, 278 world steps and 46 zoom steps, magic, 621 monsters,
97,697 pair and 5,178 guard keys, 107,537 entrance and 101,872 battle transforms, 1174 story pages and labels, 563 scene frames,
6,790 timed dialogue fields, 2,669 opening fields, 131 sky positions, 959 seal frames and 32-win Studio campaign. Assisted journeys (early /
late): 38 / 36 wins, 82 / 78 moves, 41 / 39 preparations, 9 shops each,
126 / 125 scenes. Additional assisted guest route: 39 wins, 84 moves, 9 shops, 42 preparations, 130 scenes. Original BIN and CUE hashes unchanged as recorded in
VERIFY_V01221.md. Windows package inspected, not run on a physical PC.

ZIP SHA-256:

- Mac 39a35ea4a2bd3ae1250dd32d90c32b6a6ded1a7a681a75caa7fa22e761775e66
- Windows e07e35b62a1cdb8f561cfb11e83b988c5b3354e90d23ab04508c8b4650b9af17
