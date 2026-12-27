# Native 0.11.1 — model playback and campaign checkpoints

This is a development build, not a 1:1 release. Both launchers are native.
Keep the original USA image, imported cache, saves and music private. The
data importer, BIOS policy and music setup are unchanged from NATIVE_V010.md.
Back up old profiles before resuming. Face-down actions and labyrinth progress
are understood by this version; do not take a new save back to an old build.

## Playing

- Escape at the title → Card Library. Double-click a monster, or choose
  View 3D Monster. In a duel, press 3 or the right shoulder button on a hand
  card. Left/right rotates, up summons, X/Enter attacks, down plays a hit,
  Z or controller B closes. A preview does not submit a game action.
- For an actual battle, choose the attacker, then press S, I, or the west
  controller button (Square / Xbox X) on an enemy target. X/Enter retains
  the 2D clash. X/Z skips one clip. Direct damage and unsupported cards
  retain 2D playback. The bridge commits a move once, before playback.
- In the ruined city, the palace advances the story. Other stops return to
  the map. At the refuge choose Decline to reach King's Valley. Give Map
  opens the Forbidden Ruins; inspect the map and drawing, then Return.
  Leaving the valley also leads to the shrine selector in this build.
  Each high mage win leads to an item scene on Continue. Visiting a cleared
  shrine shows its empty location without changing your save. Defeat
  all five high mages to open the last path. After the Labyrinth
  Mage, each direction is saved. A wrong turn starts another mage duel.
  Desktop retries and optional loaner decks are still available.
- F3 toggles sound. The private preview video is a montage, not a recording
  of a full playthrough. No video, original audio or disc assets ship here.

## Measurements vs reconstruction

The USA MODEL.MRG importer in the runtime verifies the complete archive before
reading a record. It indexes 621 monster slots in catalog order, skipping
non-monster types. Tested live correspondences include 558 → record 507 and
9 → record 8. Model records are 0x8a000 bytes. The first section uses word
pointers, local bones, rigid and connecting meshes, and keyframe directories.
Surface data starts at 0x30000, palettes at 0x48000, the first effect bank
at 0x49000, audio at 0x70800, and cue entries at 0x89800. No embedded code
is executed. Missing/unverified model or stage files disable 3D.

All 421,287 faces parse and all eight animation slots were sampled at their
midpoints for finite transforms. This does not certify every model's topology,
mapping or motion. Five tracks are used in play. A Pot the Trick summon check
matched 1,154 vertex observations via non-ambiguous UVs at tick 17. A camera
fit to those same points using native bones had median residual 0.58 px and
90th percentile 2.13 px. That is an in-sample fit, not a framebuffer match.
The stage uses two measured views, SU.MRG textures, an animated summoning
seal and dynamic framing. Lighting, interpolation, depth ordering, cuts and
timing remain estimates. Two individual effects (Shadow Specter aura and Pot
the Trick ribbons) use disc effect banks with measured geometry and estimated
motion. Command blocks at RAM 0x10e510 and 0x143a38 in the sampled battle
count down one pose tick per two video frames. The attack and reaction overlap;
the defender counterattacks on a solo attacker loss. This is generalized
from one encounter. The beam, light pillars and defeat sparks use shared
SU.MRG quadrant textures with reconstructed timing. Other monster-specific
effects, moving camera paths, and terrain variations remain unverified.
The comparison core reported a firmware SHA-1 mismatch for the available
BIOS; its observations are not proof of physical-console behavior. Missing audio
bank references are skipped, not replaced with unrelated samples. A sweep of
summon/attack/hit cue entries resolved 6,218 of 7,160 non-high-bit references;
most pitches remain provisional.

The second city is a separate 1,337-face WA model at 0x103e800, with 61
texture/palette transfers and a fitted opening camera. The shrine selector
uses original location pictures and names rather than a verified overworld.
The script index reads text from SLUS, and the portrait reader interprets
packed actor layers in WA. Timed blinking and speech use actor animation
records with estimated triggers. The F7 05 nn 01 command selects a layered
illustration by decimal-coded index, including all five item awards.
The high mage completion records stand in for item ownership. Other
speaker/scenery assignments are provisional. Missing branches include
optional rescue paths, map and item gates,
the tournament hub, full card shop functionality, ending movies and credits.
The underlying story-v2 route is still provisional, not the retail event VM.
Valley choices use a saved subscene on the temples node (1–7; absent
outside the route). Give Map, map/drawing and return menus come from
0x1a910d, 0x1ab58c, 0x1abb26 and 0x1abdb3. Their place in the itinerary
is provisional, not a traced requirement. The labyrinth uses the
two-way script destinations at 0x1ac5fa, 0x1ac630
and 0x1ac688. The repeated mage sequence is shortened.

Face-down single plays have a distinct set: action and replay opcode 4.
Previously recorded actions retain their original wire and state hashes.
The opponent sets monsters and reveals them on attack. The UI conceals
opposing face-down stats and art, not the local debug bridge or save file.
Opponent scoring holds against known equal/stronger targets and may attack
unknown ones, based on a controlled PSX opening-hand comparison. This rule
is generalized from one opponent, not a reconstruction of all AI policies.
Deck generation, AI fusions, spells/traps, defense mode, ranks and rewards
are not proven equivalent. A completed assisted route is not a retail clear.

Run scripts/verify.sh with FM_CUE and FM_CACHE set to private paths. The
39 original pixel goldens cover earlier 2D scenes, not the new 3D cameras.
Additional tests exercise preview, Square, single completion, model parsing,
later script pages, branch gating, wrong turns, saves, replays and AI choices.
Physical Windows, controller, audio and full original comparison remain gates.
