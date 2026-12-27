# 0.12.30 — Battle handoffs, Metropolis and guest encounters

[Private reference setup and caveats](VERIFY_V01220.md). No snapshots,
video or extracted art are included in the package.

## Battle transforms

[Same 19 runs and fixed sampling rule](VERIFY_V01224.md). At an idle
restart, complete the outgoing clip for one more tick. At attack,
victory or defeat entry position zero use the next idle tick. For
defeat starting at age one immediately after a hit, start interpolation
one tick earlier on the outgoing command. No change to showcase tracks.

| Segment | Compared | 0.12.29 exact | Now exact |
| --- | ---: | ---: | ---: |
| Idle | 210434 | 205620 | 206056 |
| Attack | 72191 | 67359 | 67758 |
| Hit | 45292 | 44500 | 44500 |
| Defeat | 39228 | 38796 | 39228 |
| Victory | 30641 | 29813 | 29987 |
| Total | 397786 | 386088 | 387529 |

No previously matching matrices lost. Regression suite: 23 selected
spans, 85,340 transforms. Multi-hit transitions and effect nodes still
differ. Not a pixel, camera, audio or full-roster equivalence claim.

## Metropolis

Read the zoom packet stream at WA + 0x103e800 on demand. Each packet
opens with its byte size and five signed pairs of inner and outer XY
coordinates relative to (160,144). Mirror the subtractive edge shading
around the moving map mesh. Keep the old label until arrival and block
input during the transition. Enter the city on the Old Card Shop.

Check both directions after four fields of confirm/cancel: sample
refresh 2*t+2 in alternating horizontal buffers starting left. All
23 frames each way match the original 320x240 RGB555 viewport, or
3,532,800 pixels. Timing on slower machines is not established.

## Opt-in guests

Besides the Plaza, the post-tournament Old Card Shop can now host
Studio rivals. The ordinary route and locks remain in place. Exercise
decline, return, battle, restored deck and cursor, ending and reload.
Guest journey checks use an assisted deck; these are not natural-play
balance or exact opponent strategy checks.

## Build checks

FM_FULL_STORY=1 scripts/verify.sh passed. Both app signatures, ZIP
integrity, native-only scans and exported Mac self-test passed. Exported
bridge: 39 opponents / 1041 actions, ordinary seed 424242 autoplay
30 wins, revision 227, identical status after reload. Completed 0.12.16
profile read without writes. Exported PCK: 181 raster, 30 inventory,
512 chamber and 608 pan frames, 278 world steps and 46 zoom steps, magic, 621 monsters,
34,224 pair and 5,178 guard keys, 107,537 entrance and 85,340 battle transforms, 1170 story pages and labels, 299 scene frames,
131 sky positions and 32-win Studio campaign. Assisted journeys (early /
late): 38 / 36 wins, 82 / 78 moves, 41 / 39 preparations, 9 shops each,
126 / 125 scenes. Additional assisted guest route: 39 wins, 84 moves, 9 shops, 42 preparations, 130 scenes. Original BIN and CUE hashes unchanged as recorded in
VERIFY_V01221.md. Windows package inspected, not run on a physical PC.

ZIP SHA-256:

- Mac ba919af359e56550643776bf7ea55fc403846bd24f673355c5f6c0902839d757
- Windows d8d12a253111f3eb3976b28810c39d440a7ea3440b6fb2308e874ccd01bd9770
