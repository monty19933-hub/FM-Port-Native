# Architecture

## Components

`fm-import` is a C++20 raw-disc reader. It resolves a CUE without modifying it,
validates the BIN, reads ISO9660 Form 1 data from 2352-byte sectors, retains raw
sector provenance for XA/STR Form 2 data, and emits a versioned private cache.

`fmcore` is a platform-neutral deterministic C++20 library. It owns content
validation, namespaced IDs, RNG, match state/actions/events, state hashes,
replays, saves, mode logic, and the data-driven campaign graph. Campaign nodes
and edges carry independent provenance so a traced observation cannot silently
promote adjacent provisional structure. The `fmcore-bridge` process exposes
the current versioned JSON boundary to Godot. It has no rendering or frame-time
dependency.

The Godot 4.6.3 application is the native game presentation and authoring
shell. It invokes the command-line importer when setup is needed, loads the
verified private retail cache through `fmcore-bridge`, and presents deterministic
gameplay events. It has no BIOS or emulator runtime dependency.

Retail presentation is downstream of deterministic state. `FMRetailCardView`
normalizes catalog and bridge card shapes and loads thumbnail/full art directly
from the verified private cache with nearest-neighbor filtering. The fixed 4:3
duel surface and command rail pass exact bridge action IDs back unchanged;
selection visuals, layout, animation, and redraw timing cannot alter gameplay.
Until the retail UI atlas, card frame/back, icons, and font are traced and added
to a future cache contract, those native-drawn layers remain explicitly
provisional.

`.fmpack` files use SHA-256 for the canonical outer manifest and dependency
locks. Licensed assets contribute their own SHA-256 to that manifest. After
parsing, `fmcore` incorporates the verified outer digest into its deterministic
pack-lock hash used by matches, saves, and replays. Both hashes are exposed:
the first identifies the portable manifest, while the second identifies the
fully loaded dependency/content set. Any manifest or licensed-asset change
therefore invalidates an exact save lock.

## Data flow

```text
user BIN/CUE (one-time import)
        |
        v
  fm-import (read only) ---> private cache + DiscManifest + ContentCatalog
                                     |
                                     +----> fmcore + enabled .fmpack set
                                                    |
                                                    v
                                      native Godot presentation
```

No imported bytes flow back into the repository. A cache records the source
hash, importer version, schema version, file extents/hashes, decoded counts,
and failures so stale or partial imports cannot look valid.

The current bridge is deliberately a process boundary rather than a Godot
extension ABI. This keeps the engine testable without Godot and gives macOS and
Windows the same serialization boundary while the gameplay implementation is
still changing quickly.

## Determinism contract

The core accepts a content-set hash, ruleset, explicit seed, starting decks and
ordered actions. `apply_action` returns events plus a new state hash. Campaign
saves additionally lock the campaign-definition hash, exact retail source and
payload hashes, current neutral node, revision, rewards, and the embedded duel
replay. Replaying the same inputs must produce identical hashes on macOS and
Windows. Animation, audio playback, interpolation and user-interface timing
are downstream only.

## Runtime-oracle boundary

DuckStation, PCSX-Redux, and the retained RetroArch research scripts are
developer-only observation tools. They can provide traces and reference video
for differential testing, but none is a backend for the shipped game. The
player executes the independently written `fmcore` implementation directly.
