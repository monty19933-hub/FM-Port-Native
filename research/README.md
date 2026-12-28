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

## Format status

| Format/system | Status | Promotion gate |
| --- | --- | --- |
| `MODEL.MRG` | extent known, inner format unresolved | repeatable CD to RAM to GPU trace and two decoded summons |
| `SU.MRG` | unresolved | repeatable consumer and record boundaries |
| `SD_SE.DAT` | unresolved | SPU transfer/voice correlation and lossless round trip |
| story/campaign state | partially observable only | named state transitions across a full route |
| PS1 save | raw 128 KiB transport proven; FM payload unresolved | byte-level mutation map and retail round trip |
| battle animation | unresolved | command timeline correlated with model/GPU state |
