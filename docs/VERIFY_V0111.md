# Native 0.11.1 — local verification, 2026-12-13

The builds in dist launch natively. No emulator or BIOS is part of the
game. These checks are for a development milestone, not release acceptance.
See [controls and known differences](NATIVE_V011.md).

| Check | Result |
| --- | --- |
| SHA-256 of source BIN before/after | 6e22494a45bf50fa2d239cd3819a57163a5f9b91e0365babc3e101509b5c3a7c |
| SHA-256 of source CUE | 72467fb3a7ea6053a1925e33b7be716a95f4e99ebb7c66a767b1a551d8bd3dda |
| Mac Universal ZIP SHA-256 | e69dd904a4d32417dd64426f151e40a34bdcc5312c06e30b87706bd75e15ce46 |
| Windows x64 ZIP SHA-256 | f872546e4bd8c31b54bf190bac639b9da4e3398aa63e949e3f69198762bea473 |
| App packaging | Both archives tested, both Mac application signatures verified; Mac player arm64 and x86_64, Windows PE x64. Windows runtime untested. |
| Full verification | 8 CTest cases incl. disc, private UI cache v2, 39 prior 2D goldens, workshop, name, cards, native lifecycle passed. After adding valley checkpoints, reran 7 non-disc CTest cases, model/UI and headless campaign tests. |
| Model test | 621 records and 421,287 faces; finite midpoint poses, 3D preview and return, win/loss/tie and skip, hidden target comparison; 516 later script pages and labels including menu and branch variants. |
| Packaged native self-test | Exact cache, retail counts, duel replay and reload, two-duel trial and reload passed. |
| Packaged story-v2 | Seed 424242, automated route with loaner retries: native ending at revision 210, 31 distinct wins, reload matched. Not a manual campaign playthrough. |
| Exported Mac data + bundled bridge | Godot 4.6.3 on Apple Silicon: reloaded all seven valley subscenes, map and drawing branches, item award and cleared shrine. Six-clip real Free Duel test: same committed state after skip and reload. An intermittent exit-only ObjectDB warning did not recur on two repeated battle runs. |
| Packaged Mac roster | Seed 305419896, default player template, all 39 opponents completed, 869 actions, replay and state-hash reload checks passed. Four wins, 35 losses; no balance or retail AI equivalence implied. |

Run the existing scripts/verify.sh with FM_CUE and FM_CACHE set. For the
separate roster check use
`bash scripts/verify_retail_roster.sh <fmcore-bridge> <cache-dir>`. It
reports its own temporary directory and keeps its isolated test sessions
for inspection. Replaying native actions does not establish console parity.

The private 44.3 s preview uses 1,329 rendered frames at 30 fps and a separate
mix of locally sourced music and effects. It is not a live recording, timing
benchmark, or proof of complete in-game audio. Comparison observations used
an isolated PSX core which flagged the locally available firmware hash.
Recheck with verified firmware or physical console footage before treating
frame counts and decisions as authoritative.
