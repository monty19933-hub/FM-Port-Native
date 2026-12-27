# Native 0.9.0 • Duels and Egypt opening

Start with the original menu's NEW GAME and six-character name editor. LOAD
resumes a scene at its first page, or a duel after the last accepted action.
There is one campaign slot. Cancel the replacement prompt to keep a previous
profile. Version 0.8 trial saves keep their own definition and are never
silently migrated. Free Duel, pack saves and Studio playtests remain separate.

- Run away from Simon to see the city. The location list substitutes for the
  original moving map. Enter the Duel Ground for Teana and three villagers,
  or return to the palace for Simon. After a Duel Ground win, leaving for the
  festival reaches the limit of this route.
- Keep listening four times for the palace invasion. Seto's question, the
  Puzzle scene, Run/Stay and Heishin's challenge are included. The engine
  still uses generic reward/retry handling. The scripted defeat, subsequent
  story and later chapters are not implemented. A checkpoint marked complete
  means the end of this build's route, never a full campaign clear.
- Use arrows and Enter/X to select and confirm. Confirm during dialogue to
  finish the current page, then again to advance. Escape returns to the hub.
  F2 opens Studio.

## Duel controls

Left/Right selects a card. I or S inspects it; Z or C backs out. Up marks
the first ingredient; select another and confirm a valid two-card fusion.
Down clears the mark. Confirm to lift a card. Left/Right turns it over;
confirm its placement, then use Up/Down to choose a guardian and confirm.
On the field, confirm an attacker, then a target if present. E ends the turn.
F1 toggles the previous desktop controls for commands, save and event history.
Use Fn with function keys where required. Controller equivalents include the
D-pad, accept, B for back, X for inspect, Y for end turn and Start for commands.
Physical gamepad acceptance remains pending.

## Evidence and limits

The native player samples the verified private USA WA_MRG.MRG pages and the
SLUS_014.11 text stream. No external runner, dumped frames, RAM snapshots,
disc images or BIOS are needed in the installed player. The renderer decodes
indexed sprites, RGB555 palettes, transparency and blend modes, and interpolates
textured triangles from measured vertex and lighting data. The UI submits
only legal action IDs to fmcore. Timing and selection alone cannot save a move.

The reference was the user's hash-locked USA image in a local software-rendered
Beetle PSX HW research run, not physical console output. The local BIOS SHA-1
10155d8d6e6e832d6ea66db9bc098321fb5e8ebf was not the expected reference hash.
Tests compare SHA-256 of RGB24, expanded from a selected 320x240 VRAM buffer
by bit replication, before desktop scaling. The capture uses two alternating
buffers at x=0 and x=320. Motion and highlights are phase-matched, not a test
of real-time pacing. No raw capture is in the tests.

The 32 zero-difference samples include 19 duel frames (three cursor positions,
two selection markers, four deal frames, two lift frames, two mid-flip frames,
both resting faces, three inspections and one guardian frame) and 13 story
frames. The measured placement and placed-field samples still differed by 1
and 2 pixels out of 76,800. All 722 library faces were exercised at 140x196;
pixel comparisons on individual cards do not establish every palette or type.

The normal-terrain hand and close views are not a general 3D camera.
Face-down is a preview, not yet persistent hidden information. Field positions
are automatic. Other terrains, distant field cards, target view, unsupported
card classes, multi-card effects, attack and summon sequences, dialogue
timing, map, scene transitions, cinematics, sound and full original rules,
starter decks, AI and rewards do not have retail parity.

## Recheck

Run scripts/verify.sh with FM_CUE and FM_CACHE set. The app tests use isolated
settings and saves. The headless flow checks the village loop, a saved unique
guardian choice, both Seto answers, repeat prompts, an illegal chapter skip,
and reloading the Heishin duel. The older trial is tested independently.
For private visual diagnostics only, set FM_DUEL_CAPTURE_DIR to an existing
private folder and run tests/duel_raster_smoke.gd with FM_IMPORT_CACHE set.
Never add the resulting images to a distribution.
