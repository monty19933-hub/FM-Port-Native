# Native 0.12.15 — local verification, 2026-12-13

[Controls](NATIVE_V012.md) • [Previous checks](VERIFY_V01214.md)

SLUS 0x1ab3dc sets flag 0x53 at the opening of the Forbidden Ruins.
Two temporary reference states differing at that bit produced two different
world routes. Before opening, Metropolis ↔ Shrine of Glory ↔ King's Valley
and Metropolis ↔ Vast Shrine; afterwards the full ring of eight plus Vast
Shrine. The temple guards are locked in the core as well as the UI.
Older saves that entered shrine duels retain access. Palace guard before
or after Sadin, the room search, map handover and return visits are tested.

In the private USA reference environment (firmware caveat in NATIVE_V011.md)
the four long pans have 47 intermediate frames each, every two refreshes.
The measured projected positions, order and lighting refer to geometry,
UVs and textures from the local cache. All 188 native RGB555 frame buffers
compared equal to the original: 14,438,400 pixels. world_pan_smoke.gd
checks the four SHA-256 digests (one per directed sequence; 320×240,
row-major, zero-extended LE32). Also checks ten transitions, 278 steps,
input locking and cancellation. These are controlled map tests, not a
hardware timing comparison or a complete campaign comparison.

The first and repeat visits to the Hiding Card Shop have five more
matched snapshots. The scripted navigation tests after this change
passed 38 wins / 100 scenes and 36 wins / 109 scenes. Both used an
artificial deck with skipped clips; neither verifies unassisted difficulty.

Full monster row comparison: 5 destinations × 3 choices of insert × 6
positions × 39 CPU settings. All 3,510 matched the decision digest
(slot, set flag, material selectors and 20 post-exchange deck IDs).
850 included exchanges. Additional tests cover a successful incidental
fusion and malformed replay actions. In the wider set of 40 varied
deals × 39 settings, all 1,063 hand-plan decisions targeted the
first weakest slot. Correction from 0.12.17: the flag does not mean
single card; 979 were singles, 84 were multi-material hand plans.

Release checks: FM_FULL_STORY=1 passed the source suite through both
assisted ending routes. Exported macOS game self-test passed. Exported
PCK tests covered duel (101 frames), inventory (30), monster (621),
world pan, Studio profile (32 wins), early and late route reloads.
Bridge checks: 39 opponents / 1,057 actions, 30-win save/reload.
Both Universal apps passed signature verification. Windows x64 archive
checked statically only. ZIP SHA-256:

- macOS: 6ef4fb5468236c107e2361086c056563fe3551e4a00408cea0e0d33549889ada
- Windows: 83063fa60e4333ad3f76a9f2eb7b565c02c4096980d084bd2332c54cfd8e1438
