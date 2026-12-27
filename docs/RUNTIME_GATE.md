# Native runtime gate

FM Port's player is complete only when it launches and plays independently of
a PlayStation emulator. DuckStation, PCSX-Redux, and RetroArch may be used by
developers to observe the original, but they are never a release backend.

## 0.2 vertical-slice gate

The first native milestone must pass this route on the exact supported USA
import:

1. Launch `FM Port Native` directly with no emulator and no BIOS configured.
2. Reuse a verified private cache, or select the CUE once and create that cache
   without changing either source file.
3. Reach the native title and Free Duel menus.
4. Display all 39 imported opponent names and imported card metadata/artwork.
5. Start a deterministic duel from imported retail deck weights.
6. Play cards, end turns, resolve deterministic opponent actions and battle,
   and reach a win/loss result.
7. Produce a deterministic rank/reward record, save it, quit/reload the state,
   and verify the replay/state checkpoints.
8. Run the same seed/action sequence twice with byte-identical bridge output.

This proves a native playable vertical slice. It does not prove retail parity.

## 0.3 campaign-foundation gate

The first campaign milestone additionally requires:

1. Create a named New Game profile backed by the exact imported content lock.
2. Present the current campaign node, its evidence status, and only the choices
   supplied by `fmcore`.
3. Enter a campaign duel, accept player actions, resolve the opponent, and
   persist the embedded replay after every accepted action.
4. Record the result and reward, satisfy data-driven unlock conditions, and
   advance to the next node.
5. Close and recreate the Godot application, choose Continue, and recover the
   exact profile, node, revision, rewards, and duel state.
6. Complete the current campaign definition twice with identical seed and
   choices and require byte-identical bridge output and save bytes.
7. Keep node and edge provenance explicit. Provisional structure must never be
   rendered or reported as retail-verified.

Passing this gate proves native campaign machinery and persistence. Until the
opening route, starter deck, story mutations, and original save bytes are
traced against the retail runtime, the included route remains an engineering
scaffold rather than the original campaign.

## Full parity gate

The native reimplementation may be called complete only after action-by-action
oracle comparison covers:

- the full campaign from a new game through credits;
- every campaign transition and all 39 Free Duel opponents;
- exact deck generation, RNG consumption, fusions, fields, guardian stars,
  equips, rituals, spells, traps, battle resolution, AI choices, ranks, drops,
  passwords, and shop behavior;
- original save bytes and compatible import/export where applicable;
- all FMV, XA, BGM, sound effects, animations, and representative 3D summons;
- macOS Universal 2 and physical Windows x64 controller/keyboard play and soak.

Static extraction, a successful package export, or matching screenshots cannot
substitute for the corresponding native gameplay proof.
