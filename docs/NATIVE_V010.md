# Native 0.10.0 • What to play and what is measured

NEW GAME creates a story-v2 profile. LOAD deliberately preserves v0.9 opening
and older trial saves, including their chapter boundaries. There is one slot:
do not confirm replacement of progress you want to keep. For a separate
development slot set FM_NATIVE_CAMPAIGN_FILE to a new absolute path outside
the cache. The importer and public archives contain no original assets.

## Story

Run away from Simon. The marker starts on the palace. Down → Duel Ground,
Right → Town Plaza, Right → Card Shop, Up → Shrine, Left → palace. Use arrows
or D-pad and X/Enter, or click a destination. The selected destination is
remembered on return. Shop, plaza and shrine have introductory scenes only;
shop functions and the later world/temple map are not reconstructed.
Win at the Duel Ground and go outside for the festival. Alternatively keep
listening four times. Both routes reach the invasion. The first Heishin loss
advances without a win or reward. Shatter the puzzle to proceed.

The provisional route includes nine tournament opponents, a return to Egypt,
the five mage pairs in selectable order, and the final sequence through
Nitemare. Defeat each high mage to unlock the labyrinth. Later choices,
rewards and retries still use desktop controls; some pages have disc text
but no scenery. The script is incomplete. Labyrinth traversal, ending movie,
credits, later map models, AI, pools, item gates, spells and full campaign
event order are not verified as original behavior.

The starter deck remains a temporary monster-only pool. Normal Retry keeps
it. The optional loaner rolls a deck from the current opponent's pool for
one attempt, saved with the attempt number and validated again on load.
This is not a retail feature. Test autoplay uses the assist after a loss.
On seed 424242 the automated route reached the final checkpoint with 31
distinct wins. That checks reachability, not unassisted balance or parity.

## Battle and sound

After confirming a guardian, the native renderer plays the player card's
launch and landing. Card attacks play a clash and destruction effects. X/Z
skips the current clip without resubmitting a move. The core saves first.
Projection data is sampled from the USA normal field, not a 3D model decoder.
The other slots, timing, camera, direct hits, burn and particle compositing
are approximations. No separate 3D monster cut-ins or full AI summon sequence.

F3 toggles sound. Ten cues use verified SD_SE.DAT PS-ADPCM and measured
pitches, not a full SPU implementation. Music is optional and **not** created
by fm-import. Local reference recordings use 44.1 kHz stereo signed 16-bit
PCM WAV files in a music-v1 directory beside retail-cache-v1. The seven
basenames are menu, palace, ground, city, invasion, heishin and duel.
On Mac the default parent is ~/Library/Application Support/FM Port; on
Windows it is %LOCALAPPDATA%/FM Port. Move only your own private recordings
between your machines. No recording, BIOS, emulator or savestate is packaged.
Loop points are crossfaded estimates; assignment, mixing and later tracks are
not a reproduction of the original sequence driver.

## Evidence

The 39 SHA-256 goldens in tests/duel_raster_smoke.gd compare 320×240 RGB24
against unpacked reference VRAM: 32 earlier samples plus all five city
selections and the two-card and survivor battle frames. The city rebuilds
60 texture and palette transfers (WA 0x10010ec) with 849 measured draw faces.
Measured poses and GPU coordinates are not rendered frames. Capture timing
is tested separately from deterministic match and profile state. The oracle
was used only for isolated research, not as part of the installed player.
