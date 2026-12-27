# Mixed chains • 0.12.22

## Evidence and scope

Used local, offline reference saves after shuffling. Replaced only temporary
hand inputs, read the resulting field records at 0x1a7b70 and checked LP,
terrain or back row as relevant. Already staged hand textures in these
experiments do not constitute artwork or timing evidence. The comparison
used the local reference setup and firmware caveat in NATIVE_V011.md.
Neither reference runtime nor test snapshots ship in the player.

- 31 ordered hand probes plus individual baseline pairs. Examples:
  4+315+6 → 31, 4+6+315 → 31 with +500, 1+315+315+657+315 → 1 with
  +2500, 315+315+1 → 1 with +500. A monster survives an unrelated spell
  on either side. 4+658 → 409 and 62+318 → 63 before ordinary compatibility.
- 346+346 and 345+345+346 both deal 1000, 310+657 sets Forest. The
  engine consumes materials once and uses the ordinary special resolver
  for the final spell, equip miss, trap discard or ritual.
- Separate tests with 689 in the opposing back row. It subtracts twice
  the boosts since the last recipe, even across a failed monster pair:
  1+315+1 finishes at −1000, 1+657+2 at −2000, 4+315+6 at zero.
  Timing, trap disposal and scoring of discarded equips are not certified.
- Tests: components/fmcore/tests/retail_special.cpp checks 27 monster
  combinations including Reverse Trap probes, ten spell outcomes, an
  occupied full field and a successful 315+657 ritual. Exercise invalid
  guardians and indices, replay restoration and no extra plays.
- app/tests/magic_smoke.gd uses isolated slots and a real bridge. Seed
  49, Duel Master K: mark 2 then 5 to set Mountain. Seed 12: mark 5 then
  3 to equip Dancing Elf, choose Sun. Both reload with one new revision.

Mixed results are in the native player and replay path, not a claim of
identical CPU search, all 25,131 outcomes tested, exact animation frames,
human acceptance or a Windows hardware run.

## World map

All 18 directed travels after opening the shrine routes: 374 intermediate
frames, 28,723,200 RGB555 pixels. A discrepancy in six pixels on the Vast
Shrine spur traced to face 306 sampling V=113 in texture page 0x16.
The adjacent rectangles skip row 369. The 64-word strip at X=384 in the
reference states matched WA 0x1afa500; restore it before transfers. Rerun:
no pixel differences. Digest in world_pan_smoke.gd uses 320×240 row-major
LE32 after masking bit 15; direction and frame order are fixed. Reference
draw buffer alternates at a two-refresh cadence, with one start alignment
per direction. Combined with the four restricted pans, 562 compared frames
(43,161,600 pixels). This is a pixel check of motion, not a timing guarantee
or a claim about VRAM left behind by all possible prior scenes.

## Local checks

FM_FULL_STORY=1 scripts/verify.sh passed. Exported PCK: 148 duel frames,
30 inventory frames, 562 map frames + 278 travel steps, 621 monster records,
1136 story pages/labels, mixed-chain tests, 32-win Studio campaign.
Early / late assisted journeys: 38 / 36 wins, 78 moves each, 9 shops,
39 preparations, 102 / 111 scenes. The unmodified-content bridge
autoplay finished 30 wins at revision 227 and reloaded identically.
0.12.16 completed profile read without writes. 39 opponents / 1041
actions. Mac self-test and both app signatures passed; native-only audit,
ZIP checks and unchanged BIN/CUE hashes as in VERIFY_V01221.md.

ZIP SHA-256:

- Mac d56e92c1e59cc780b1e4f1e450f0514d46bb6172fdd425e4207b8baaebffea8a
- Windows 9b04841c69b9cece1e3fc6047590746d5716e1af610b554e0286c4eb53328963
