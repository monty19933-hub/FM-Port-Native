# Reverse-engineering workbench

This directory contains source-clean specifications and trace helpers only. It
must never contain disc files, BIOS files, RAM/VRAM dumps, captured code,
screenshots copied from the game, audio, models, or extracted retail assets.
Private captures belong under `user-data/traces/` or another Git-ignored path.

## Reproducible trace route

1. Confirm the BIN SHA-256 is the supported USA hash.
2. Launch PCSX-Redux with the interpreter, debugger, and GDB server enabled:

   ```text
   PCSX-Redux -interpreter -debugger -gdb -iso /path/game.cue \
     -dofile /path/to/research/pcsx-redux/fm_trace.lua
   ```

3. Record the exact in-game route and establish one checkpoint before the
   target asset/state is requested.
4. Add the smallest possible execution or RAM-write watch through `FMTrace`.
   Log addresses, sizes, PCs, LBAs, and hashes—not copied game bytes.
5. Connect Ghidra 10.3.3+ to `localhost:3333`, map the loaded `SLUS_014.11`
   module, name only evidence-backed functions, and export address/symbol notes.
6. Repeat the same route twice and require the same read/decode boundary before
   promoting a hypothesis into a format specification.
7. Validate a decoder by reproducing runtime-visible output from the user's
   local cache. Keep the retail runtime as oracle.

Each metadata-only JSON Lines record validates against
`schemas/trace-event.schema.json`; a completed route can wrap those records in
`schemas/trace-session.schema.json`. JSONL keeps earlier evidence readable if a
trace is interrupted. The helper intentionally has no default breakpoints: an
unexplained wide RAM watch can make the interpreter unusably slow and produce
misleading evidence.

## Lights of the 3D battles

`arena_places.py` packs where the lights of the attacks stand in the arena.
It reads private measurements, whose layout it describes, and needs Python 3.14
with NumPy. The measurements come from the private harness and stay under
`user-data/`.

Two more tools change what `arena_counter.py` recorded, and need the same:

- `arena_bodies.py` takes out the faces of monsters that the recording mistook
  for lights. `--check` takes both files apart and puts them together again.
- `arena_shards.py` puts in what the recording left out: plain triangles, such as
  spikes and rocks, sparks, which are lines without length, and solid dots. It
  also gives the dots that were recorded their places. It starts from the
  tracks as the two tools above left them, never from its own output. After it
  come `--flashes`, which adds the flashes over the whole screen, `--unlit` with
  the lightning, `--strips`, which joins torn beams, `--glows`, which completes
  round glows and steadies them, and last `--nearest`, which notes what ends in
  front of the camera. Each reads the folder the one before wrote.

## Pace of the 3D battles

`battle_loads.py` makes the table of how long the original takes over each step
of an attack. It reads private logs of the disc in the harness and what
`battle_loads.gd` finds for the same battles in the port, with the rule of
`app/controls/battle_loads.gd`. When the rule or the recorded lights change,
both have to run again. The file describes the order.

## The arenas and the way into a battle

What the port reads from `SU.MRG` for a 3D battle, and the rules it follows.
Everything here was checked against pictures of the private harness; the code
is in `app/controls/arena_stage.gd`, `arena_flight.gd` and `arena_finish.gd`.

- There is one arena for each terrain, 0x29200 bytes long. In the order of the
  terrains they begin at 0x7E000, 0x1A0000, 0xF2000, 0x166000, 0x44000, 0x12C000
  and 0xB8000. Each holds a tree of rigid parts, the movements of some of them,
  their faces, 0x20000 bytes of textures from 0x9000 on, and its colors.
- Faces are drawn by the mean depth of their corners. Turning parts are lit anew
  in each step; the size of a part does not change its light.
- Five arenas have a picture that turns behind them, 1280 or 2560 tenths of a
  pixel around. The sea's surface runs through five cells and back, ten fields
  each, from a random one on.
- After the button the cards settle and stand for 10 fields. Then the picture
  goes dark from its edges to the middle in bands of eight rows, one level a
  field, each band one field after the one outside it, 45 fields in all. The
  music fades from three fields before the first band on.
- The arena appears 83 steps before the attacker's entrance and the camera
  circles down to it; in the darkness it takes 13 steps longer.
- Each arena takes its own time to draw. Against the coliseum that is 9, 13, 22,
  12, 9 and 18 lines of the screen less for each step.

## Format status

| Format/system | Status | Promotion gate |
| --- | --- | --- |
| `MODEL.MRG` | extent known, inner format unresolved | repeatable CD to RAM to GPU trace and two decoded summons |
| `SU.MRG` | unresolved | repeatable consumer and record boundaries |
| `SD_SE.DAT` | unresolved | SPU transfer/voice correlation and lossless round trip |
| story/campaign state | partially observable only | named state transitions across a full route |
| PS1 save | raw 128 KiB transport proven; FM payload unresolved | byte-level mutation map and retail round trip |
| battle animation | unresolved | command timeline correlated with model/GPU state |
