# Native 0.12.55 — 3D pacing

Includes the [transparency and pose corrections](VERIFY_V01254.md),
[card battles](VERIFY_V01253.md) and [campaign, AI and lighting changes](VERIFY_V01252.md).
No further changes to the rules, assets, save format or cue schedules
since .54. Windows x64 still needs physical testing.

In 072 vs 017 the Mac export of .54 issued all 78 sound requests at the
correct local animation tick. The renderer presented 1,448 or 1,453 of
1,498 distinct scheduled animation ticks in two runs. A short queue
backlog was being discarded by the next refresh, even on a display
running faster than the animation.

For queued models only, advance to the next image on short overruns
and keep the spare time on the presentation clock. When starting a
segment, tolerate up to eight ticks of startup cost before catching up;
once moving, use four. Long gaps still skip forward, respecting each
upcoming cue. No waiting for a worker on the main thread, no extra
game action and no change to X skip. On a slow machine the number
of distinct displayed ticks can still drop.

Run scripts/verify.sh with FM_CUE, FM_CACHE and FM_GRAPHICAL_CLOCKS=1
on an interactive desktop. The extra checks use dummy audio at 960×720.
battle_clock requires 29/74/134 for two counters and 29/96 for two
heavy hits. arena_clock tracks the displayed tick through the summon,
pan, hit and final cut; check every submitted sample against the
scheduled list and reject duplicates, reversals and missing samples.
This tests dispatch and rendering, not the delay to the speakers or
whether the original game's entire schedule has been decoded. The
script reports distinct frames separately from cue correctness.
