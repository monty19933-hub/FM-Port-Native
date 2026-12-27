# 0.12.36 — The opening sequence

[Reference setup and firmware caveat](VERIFY_V01220.md). Native player
only. The opening now uses WA 0x1423800, 0x144c000, 0x1ac8800, 0xfd3800
and 0xfe3800. The in-story title is a different page and palette from
the menu; there is no copyright strip, menu prompt or title input here.
The background and its light layer scroll independently. The transition
to the next illustration darkens a buffered copy behind the dialogue
frame. The title iris uses thirty 8-pixel bands in opposing directions.

Compare from the first opening fade, profile A, to Simon's first
line. The six windows comprise 258, 216, 216, 216, 216 and 1,547
fields, the last including 203 fields of Simon. Use the first output
after a four-field Cross press as the new shot's t=0. Alternate display
buffers, compare the entire RGB555 raster (bit 15 masked), extend to
LE32 and hash in chronological order. Test: story_frames_smoke.gd.

During the final exchange the normal Cross trace showed music selector
RAM 0x1ea800 = 1 until t=200, silence until 274, 2 until 1173, silence
until 1285, then 12. The moving-wall wait affects the music start.
Late input after the wall stops also showed up to three additional
fields of variation during loading. Exact disc latency, intro sound
effects, audio reproduction and wall-clock frame pacing are not proven.
X to skip is a native convenience. No changes to the campaign format.

## Build checks

FM_FULL_STORY=1 scripts/verify.sh passed. Both app signatures, ZIP
integrity, native-only scans and exported Mac self-test passed. Exported
bridge: 39 opponents / 1041 actions, ordinary seed 424242 autoplay
30 wins, revision 231, identical status after reload. Completed 0.12.16
profile read without writes. Exported PCK: 181 raster, 30 inventory,
512 chamber and 608 pan frames, 278 world steps and 46 zoom steps, magic, 621 monsters,
97,697 pair and 5,178 guard keys, 107,537 entrance and 101,872 battle transforms, 1174 story pages and labels, 563 scene frames,
6,790 timed dialogue fields, 2,669 opening fields, 131 sky positions, 959 seal frames and 32-win Studio campaign. Assisted journeys (early /
late): 38 / 36 wins, 82 / 78 moves, 41 / 39 preparations, 9 shops each,
126 / 125 scenes. Additional assisted guest route: 39 wins, 84 moves, 9 shops, 42 preparations, 130 scenes. Original BIN and CUE hashes unchanged as recorded in
VERIFY_V01221.md. Windows package inspected, not run on a physical PC.

ZIP SHA-256:

- Mac fc658c65eb559f4d3eb4e2400d904d20a5acfff19b0e21271dbdb5ac60fd4274
- Windows 0abab2aa3eb4e000a20f971374d6852cadead272fe534f76c70dbb570770462f

All 2,669 opening frames exact with the tested input timing. Private preview also decoded as 2,669 frames with a native score render.
