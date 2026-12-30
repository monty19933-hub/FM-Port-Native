# Native 1.0 test version 1 • Seven arenas

This is a playable development milestone, not a retail parity certification.
Keep the whole application folder together. The game and Studio run natively
from the same verified private USA import. Neither requires an emulator.

See [1.0 test version 1](VERIFY_V100_RC1.md) for the seven arenas, the pace of 3D
battles, lightning and flashes, and the remastered music, and
[what to try](TESTING_V1.md) before 1.0.
See [0.12.64 checks](VERIFY_V01264.md) for the lights of the 3D attacks.
See [0.12.63 checks](VERIFY_V01263.md) for the 3D battles.
See [0.12.62 checks](VERIFY_V01262.md) for the paths of cards on the duel table
and the light of combinations.
See [0.12.61 checks](VERIFY_V01261.md) for the timing of buttons and scenes,
the turning cards and the password page.
See [0.12.60 checks](VERIFY_V01260.md) for the opening, the movement of the
story and the menus, and the new mix of the music.
See [0.12.59 checks](VERIFY_V01259.md) for [controllers](CONTROLLER.md).
See [0.12.58 checks](VERIFY_V01258.md) for [cards for each win](SPOILS.md)
and the lock of Card Studio.
See [0.12.57 checks](VERIFY_V01257.md) for [2P Duel and Trade](TWO_PLAYER.md)
and the new table for [duels against the computer](DUEL_TABLE.md).
See [0.12.56 checks](VERIFY_V01256.md) for the Remastered option, autosaves,
the corrected two-sided faces, arena light and beam refraction, and the
faster rasterizer.
See [0.12.55 playback checks](VERIFY_V01255.md) for queued 3D animation and sound timing.
See [0.12.54 comparisons](VERIFY_V01254.md) for the 3D return and transparency fixes.
In Card Library, set 017, 058 or 366 as the rival, then select 072 and choose VS.
See [0.12.53 comparisons](VERIFY_V01253.md) for seeded hit effects,
3D shading, audio boundaries and the shared late-game door sequence.
New retail duels use terrain-aware set spell comparisons. In-progress
duels retain their prior rules, including their random stream.
Older applications cannot open a version-4 duel; keep a backup if
testing both versions.

## Playing

The application begins with the two signs and the opening movie from your
disc. Controller Start, Enter, Space, Escape, E or a click skips them;
`--no-opening` on the command line leaves them out. The title goes back to the movie when nobody
presses anything for about 50 seconds.

Start the unmodified-content journey through NEW GAME. LOAD asks first, as in
the original, and always reads the ordinary campaign. If your Mac uses
hardware function keys, hold Fn.

- OPTION chooses the graphics and the music; F4 and F9 switch them during play. All three keep the
  320x240 game coordinates, the timing and the centered 4:3 picture.
  Original (default) shows the exact pixels. Smoothed reconstructs edges in
  that finished picture, without new detail; before 0.12.56 it was called
  Modern. Remastered draws each frame again at window resolution with
  AI-upscaled card art, text, icons, scenery and monster skins. It needs a
  private texture pack made from your import; see the README. Monster models
  keep their original polygon counts and joint movement.
- F7: autosaves. After every campaign or Free Duel result, and before a new
  game replaces your campaign, the game keeps a copy of the campaign beside
  it. Choose one to go back. The campaign you leave is kept as well.
- F2: Card Studio. F3: audio. F5: Build Deck while at a story checkpoint.
  X/Enter confirms, arrows move, Z backs out during duels. S on an enemy
  target requests the 3D sequence. See NATIVE_V011.md for controls and audio.
  With an unspent monster selected on the field, D, Q, W or controller
  L1/R1 switches attack and defense. E, Space or controller Start ends the
  turn. [All buttons of a duel](DUEL_TABLE.md). A defending
  monster cannot attack. A defeated defender takes no LP damage; striking
  a stronger defense costs LP without destroying the attacker.
- To see the measured 3D battle without changing your save, press Escape
  at the title, open Card Library, then choose 558 vs 009 or 001 vs 009. X skips a segment,
  Z closes the viewer. F3 and F4 also work during playback. Double-click a
  monster for the single-card viewer; Up plays the entrance, X attacks.
- On the hand screen mark two to five cards in sequence with Up.
  Down removes a mark. X confirms the stack and X confirms the zone.
  To combine one or more hand cards with a monster already on the field,
  use Left/Right at the zone cursor to select it instead of the empty slot.
  For two unmatched monsters the second replaces the first. Z at
  guardian selection returns to the zone cursor before the move commits.
  X skips to the final guardian. A final spell without a guardian
  commits at zone confirmation. A failed step still consumes
  its materials. F1 or Tab lists every legal move.
- Card Shop: select Save to check the current autosave revision, Build Deck to
  swap playable cards between deck and trunk, Return to Title to exit, or
  Leave Shop to continue. The tournament now has nine shop breaks. Save the
  edited deck before leaving. Save checks revision, inventory counts and
  eligibility; it does not alter the original starter list or reward history.
  Loading old profiles with no equipment record uses their starter decks.
  Keep backups. Do not take edited saves into older builds.
- After escaping Simon, leave the Duel Ground with Teana for the
  procession. Both answers to Seto postpone your duel. Go back to the
  Duel Ground, choose whether to face Jono first, then face Seto.
  You can play again with friends or return to the palace for the night.
  The earlier palace and curfew choices can bypass these events.
- After the tournament, visit the Old Duel Ground in Metropolis to meet
  Jono, or the Hiding Card Shop to talk to the underground duelists.
  Ask Sadin about the Forbidden Ruins at King's Valley, then enter the
  palace in Metropolis. Beat the guard and search Simon's room. If you
  fought the guard before asking Sadin, re-enter the palace after getting
  the clue. Take the papyrus back to Sadin, give him the map, and look at
  the map in the chamber. Giving Sadin the map opens the five shrine routes.
  Before this, Left twice from Metropolis reaches King's Valley via the
  Shrine of Glory; Right twice returns to Metropolis. In the wider world,
  use Left/Right to cycle locations and Up from Metropolis to reach the
  Vast Shrine. Select Metropolis to revisit the city; Z returns to the world.
  King's Valley can be revisited. Each shrine guard has a Proceed / Return
  choice before the high mage. For the Teana rescue, after two, three or
  four high mages visit the Hiding Card Shop in the upper right of the
  ruined city and take the second option (Dueling Grounds). After the labyrinth
  and Seto 2nd, return with Teana. Finish the remaining shrines before
  taking the passage to the guardians. At the Vast Shrine after rescue,
  you can ignore the chance and come back later. The labyrinth route after
  a win is Right, Right, Left, Right.
- If you collect all five items before rescuing Teana, the Vast Shrine
  stays guarded. Visit the Hiding Card Shop and enter the Dueling Grounds.
  Go through the labyrinth and answer Seto's offer. Ignoring it repeats the
  question. Go ahead to reach the guardians without the optional Seto duel.
  Directions and the decision to reconsider persist on reload. A wrong
  direction still returns to the Labyrinth Mage.
- After a victory the cards you won come first, at full size. X/Enter goes
  to the next card, Left/Right or the top corner arrows turn back and forth,
  Z goes to the results. Spoils, Combat and Special Arts follow as before.
  See [cards for each win](SPOILS.md) for the number and the odds.
  Campaign wins accrue star chips; old saves keep their prior rewards.
- After the epilogue, watch the native 3D credits. The final frame holds.
  Press Enter, X, Escape, Z or controller Start to leave for the title
  (or Studio for a custom journey). Loading a completed slot replays the ending
  without starting over or modifying that slot.
- To play custom content, use Studio → Decks & rivals → Add to pack,
  Save As, then Campaign. The automatic starter includes up to 40 pack
  monsters. Alternatively choose a named player deck. Run away from Simon
  and visit Town Plaza to challenge guest rivals. F2 returns to Studio.
  See CARD_STUDIO.md for slot locations and compatibility.

## Evidence and remaining differences

The new paths use local SLUS_014.11 dialogue, not copied strings. Shop
labels start at 0x1a0a74 and prompts at 0x1a6543 and following. The checks
at 0x1a97aa–0x1a9829 test the high-mage flags and choose Jono's branch.
0x1a9a4f sets the rescue flag. 0x1ac6c8 checks the late path; 0x1ad002
and 0x1ad13a point to the same accept / decline destinations. The five
guard choices start at 0x1ad4a2, 0x1ad950, 0x1ade06, 0x1ae26a and
0x1ae630. Game Over uses the 8-bit WA strips starting at 0x10ab800 and
the palette at 0x10c3800. Result layout and retries are native reconstructions.
The movie extent contains five consecutive 3,460-sector title segments;
do not substitute it for a verified ending sequence.

The ruined city and nine wider world views use WA 0x103e800. Each camera
table records measured face indices, ordering, projections and brightness;
the runtime fetches UVs, CLUTs and textures from the private archive.
Ending stairway and throne pans use the F7 05 nn 82 illustrations. The
78 full-frame comparisons include 14 stationary map frames, one moving
frame from each of the 18 directed links and three ending frames.
World paths have 15, 23, 27, 31 or (before opening the ruins) 47 intermediate projections. Input stays
locked until arrival; timing depends on CPU speed.
These are isolated comparison runs with chapter state set for research;
see the firmware caveat in NATIVE_V011.md.

Position changes are a separate replay action (opcode 5). New saves with
this action require this build or later. Teana's early play preference on
the supported disc uses the larger monster stat, breaking ties by hand order.
This does not establish that every position or target choice matches.

The route reaches Nitemare and the epilogue; this does not establish that
every route, map, event gate, scene, ending or credits sequence matches
the console. Location availability is not a complete event interpreter.
King's Valley, early city branches, repeated labyrinth encounters, shop
timing, loaners, results and some speaker assignments remain provisional.
Profile Free Duel and Password now share cards and chips with the campaign.
Combat includes all 722 cards, but special cases, AI, drop RNG and
starter distribution are not fully verified. Audio and 3D limitations
in NATIVE_V011.md still apply. Physical Windows playtesting is outstanding.

## 0.12.3 battle measurements

The opening sweep, three colored seals, 32 flames, reveal and camera turn
are now shared by Square battles. They use measured camera-space polygons
and the local SU textures. The 558 vs 009 attacker-loss sequence also has
the moving camera, background, ribbons, aura, beam and refraction through
impact and defeat. It uses per-tick camera observations from RAM 0xfe128,
transforms the local MODEL.MRG meshes, and reads local textures. These
data tables contain measurements only; there is no bundled video or art.
The timeline starts at the isolated arena checkpoint; observed track
starts are ticks 267, 378, 631, 696, 956, 1037 and 1194. The reconstructed
beam samples the same frame instead of feedback from the previous buffer.
Illumination, poses, some effect layers, depth ordering, final fade and
sound timing remain approximate. Do not infer other battles from this one.
The ordinary 2D battle remains available with X.

The renderer uses independent worker poses with a playback queue.
Slow machines can skip presentation ticks. Finishing, interrupting,
replaying and switching to the editor never resubmits a battle action.

## 0.12.3 additions

The second measured battle is the 001 attacker defeating 009. The first
36 ticks are shared. Dragon reveal starts at 224; the two summons, attack,
hit, defeat and victory begin at 271/468/727/892/1006/1337. Measurements
are from a controlled hand/field substitution in an isolated comparison
state, not a natural campaign encounter. The runtime reads the dragon
mesh, its wing and body tracks and the two beam palettes from MODEL.MRG.
SPU voice changes informed 21 cue points and pitches; retriggers, looping
and mixing remain approximate. About 99.45% to 99.96% of RGB555 pixels
matched at six sampled pre-reveal ticks. Post-reveal pose, depth, beam
brightness, target reaction, dissolve and timing differ substantially.
These two special cases do not validate all possible matchups.

Replay opcode 6 stores one-based hand positions in order, e.g. 1345.
A controlled 475 / 558 / 161 / 174 sequence showed miss → 456 → 174.
The merge presentation is a reconstruction, not a frame match. Campaign,
Free Duel and Studio use the same ordered rules. Save files containing
these actions require 0.12.3 or newer.

## 0.12.4 additions

The evening story uses text and speakers from the USA executable including
0x1a408d onwards, illustration cuts at 0x1a40f1 and 0x1a4267, and the
second and third wide WA plates at 0x1b01000 + n × 0x38800. 196 additional
page and label entries are decoded. Dynamic choices keep the existing
story-v2 identity. The portrait layer is behind the dialogue panel.

The hand and field strategy banks at WA 0xbbf000 / 0xbc0800 (0x1800 bytes
each) and 40 nine-byte settings records at SLUS 0x81ff0 are verified
individually. Native decisions use selected branches, probabilities,
visibility and search limits for all 39 retail opponents. These are
partial translations, not execution of PS1 code. A missing bank reverts
to the older policy. In particular the stream of random calls, stock
exchanges, target priority, full fields and magic are not yet equivalent.
Studio guest opponents retain their own policy. Automated journeys use
a separate deterministic test player that can now combine cards.
Field fusions use replay opcode 7: a zero-based field slot plus the ordered
one-based hand digits. Back up saves before testing, and don't open saves
that use these actions or new branches in older versions.

## 0.12.5 additions

The controlled 001 vs 009 sequence now has whole-animation checks against
both skeletons from the supplied game. See tests/monster_smoke.gd. The
hashes cover 32,420 world-space transforms, not just the starting frame.
The two captures start at 0x100088 / 0x140040, with 80 bytes per joint.
The rotation is nine row-major signed Q12 values (+36), followed by the
world translation (+56). The test serializes these as little-endian
components in tick, joint order. No capture is required at runtime.

Shared math includes fixed-point rotation and hierarchical composition,
key transitions and independent loop boundaries. Impact poses, light
changes and timing are measured for this encounter. Projection uses
H=300; the reference for that scale was the matching face UV and screen
coordinates in the drawing packets. Correct transforms do not mean equal
pixels. Lighting, depth sorting, frame presentation and effects still
differ; other pairs do not inherit this level of verification.

## 0.12.6 additions

SLUS 0x1a8822 and 0x1a8b49 check the clue, papyrus, prior audience and
opened chamber separately. New journeys can visit the four ruined city
stops or leave for the world, duel the guard before or after asking for
directions, and return to the chamber. Valley checkpoints 8–20 add
initial questions, repeats and a return to the map/drawing. The definition
fingerprint is unchanged. Pre-existing saves past the ruins retain the
earlier flow rather than assuming which questions were asked.

The Old Duel Ground encounter and Hiding Card Shop entrance are separate.
SLUS 0x1a97a7 onwards supplies the five-person loop, introductions, four
friendly duels, repeated visits, responses to mage wins and post-win
conversation. The cycle, greetings and results survive reload. Different
orders of visiting the refuge, missing the rescue, losses and late-game
gate timing are not exhaustively verified. Save a backup before testing;
new checkpoints require 0.12.6 or later.

References: the four new comparison frames cover the small Jono inset,
two-character menu, Sadin's first menu and lit wall. They test selected
arrow, highlight, blink and illumination phases, not animation timing.
The mural uses WA 0x1ac8800 and a second 4-bit mask at 0x1af8800 with
six additive rectangles. The animated highlight uses two Gouraud quads.

## 0.12.7 additions

The verified opponent settings at SLUS 0x81ff0 include a first-turn search
window of 5–20 cards including the initial hand. If the best monster is
undealt, the original exchanges it with slot 0. Replay opcode 8 is the
atomic CPU opening exchange and face-down play, with an absolute shuffled
deck index. The hand loses one card and the undealt stock receives the
displaced card. No extra draw, extra attack or random call. Studio guests
are not assigned this policy. Older replays remain readable, but slots
using this opcode require 0.12.7 or later.

The regression places #001 behind #475 at each position 5–20 (zero-based)
for all 39 opponents. A second check uses 30 varied arrangements and
compares a SHA-256 over the selected monster and post-exchange first
deck entry from 1170 snapshots. The observation is from the opponent's
first move with a clear board, not a natural deal. Exchanges involving
multiple materials on subsequent turns have different behavior and
are still under study. Full AI, guardian, shuffle and campaign parity
are not established.

## 0.12.8 additions

The native music helper reads SD_BGM.DAT from the verified cache, without
a BIOS, captured state, external synth or network. A background worker
renders each requested sequence to a temporary WAV and removes it after
loading. At most three tracks remain in the in-memory cache. The earlier
music-v1 recordings remain untouched and serve as a fallback. F3 toggles
sound. For offline diagnostics use `fm-import music CACHE INDEX NEW.wav`
with a new private filename. It prints the sample count and loop limits.
Keep all WAV files local. The helper will not replace an existing file.

The bank directory is 57 eight-byte entries. The two one-byte sector
counts precede the little-endian starting sector. The second region
contains a track header, VAB program/tone and sample-length tables and
SEQ events. The mixer reads local ADPCM samples and applies velocity,
expression, volume, stereo pan, pitch bends, key ranges and envelope
rates. CC99 values 20 and 30 mark sequence loops. Tempo changes use
three big-endian bytes. Approximate: SPU envelopes, voice priorities,
resampling, effect send, reverb, track switches, levels and scene timing.
All 38 story opponent themes come from F8 0D commands. Some other scene
assignments and the common 3D track remain provisional.

F8 0D also carries the starting terrain. The 120 signed bytes at SLUS
0x811d4 are indexed by monster type and non-neutral field. Both players
use the same stat changes for hand, field, AI and combat. Studio types
matching a retail name (case insensitive) also work. Card inspection
uses printed stats. An active duel saved without a terrain field resumes
as neutral. New non-neutral replays include the terrain before actions,
and hash it at every checkpoint. Keep backups; do not open them in older
builds. Free Duel is still neutral. Field-magic cards, 3D terrain,
guardian stacking and every scene/AI interaction are not verified.
WA 0xbc8800 + 0x75800 × terrain contains both pages for each 2D board.
The additional six golden frames are tick 5 of the opening panel, with
terrain selected at the script command in isolated comparison states.

## 0.12.9 additions

The 001 vs 009 gallery and matching Square sequence now line up the
camera and skeleton with the preceding GPU list. Lighting normalizes a
joint basis against its largest absolute component, truncates to Q12,
then applies the light and color matrices. It switches between cached
and animated lighting as observed; fading monsters use subtractive mask
and additive texture passes. The camera-specific ground shadows are
untextured triangle geometry, not captures. The defeat flash uses
additive RGB8 strips, not texture modulation. All rigs share the new
lighting normalization and ordering-table depth. The other pairing
and generic choreography still need their own comparisons.

The script at each of the five guard entrances has three distinct
pre-duel branches. The local guard flag selects a rematch after retreat.
Otherwise any other cleared high mage selects the second introduction,
with the first introduction used by default. The high mage's own win
flag still opens the empty shrine. Defeat pages for the ten encounters
lead back to the existing result screen. This doesn't reproduce
original game-over/save semantics. Animated intermediate cards now use
field-adjusted values without changing the printed library catalog.

## 0.12.10 additions

The second gallery fight (558 vs 009) uses measured joint transitions,
hit timing, lights, shadows and two-pass fades. Both models and all
effects share ordering-table depth; live lens reads include the adjacent
font page and palette rows. Six sky/temple, conversation and passage
comparisons plus six door and guardian frames bring the frame tests
to 96. These 12 are stills, not playback timing checks.

USA SLUS 0x1ac341 branches to a first corridor before the other three
direction menus. Junction -1 is the new first prompt, 0 through 2 are
the existing turns, 3 ends the maze. maze_wins selects five win and
four rematch variants. Reloading an older position does not add a turn.
The passage decision at 0x1ad164 branches to the map on decline; the
offer at 0x1ad13a loops. The game now selects one of Seto's greetings
and plays additional defeat scenes including the palace guard and
the last eight encounters. The late route and game-over behavior are
still provisional. All previous limitations apply unless updated here.

CPU stock search now includes later turns. Replay action 9 holds up
to five one-based positions (5 bits each, most significant first) over
the current hand then up to 15 cards of stock; target -1 or a field
slot. A displaced card returns to the source position. The validation
compares 20 deck positions across 30 controlled deals × 39 opponents;
this is not proof that attacks, targets, AI rolls or drops match.
Do not load the new action or maze checkpoints in an older build.

## 0.12.11 additions

In the 558 vs 009 loss the newly measured final camera and winner animation
continue to tick 1741. The renderer submits both sides of the fading skull
and drops over-height light columns. See VERIFY_V01211.md for the checks.
The general battle path uses observed first-attack contact and summon
intervals for all 621 retail monsters against 009 and plays a victory
track for the sole survivor. Where the observed hit went straight to
defeat, that shortcut requires a confirmed attacker win. Matchups can vary:
other cameras, effects, return hits, playback speed and sound need separate
verification. All results come from the simulation, never these tables.

USA WA 0xe9aed0 supplies the rank thresholds; scoring and prize routing
are in the standalone core. The native tracked stats omit unsupported
card actions and do not establish exact rewards. The results page begins
at the angle of the last picture of the duel and turns on from there, with
the cards that were left on the table. TWO_PLAYER.md covers 2P DUEL and
TRADE, and the rules that new duels follow since then.
The new version of duel replay retains compatibility with version 1.
The late rescue branch now uses the Hiding Card Shop and Dueling Grounds
after the fifth high mage; the earlier and later routes are tested separately.

Verification: run scripts/verify.sh with FM_CUE and FM_CACHE set. With the
private cache, fmcore_corridor tests both branches, shrine retreats and
reloads; tests/pack_campaign_smoke.gd exercises the editor, story, reward,
equipment and unchanged ordinary save. Run the latter with a graphical
display and isolated settings to compare Original → Modern → Original.
Set FM_FULL_STORY=1 for both story_journey.gd routes. These simulated
journeys use a powerful test deck and skip clips. They are progression
checks through the native UI, not manual clears or balance tests.
All captures must remain private.

## 0.12.12 additions

LOAD now offers Campaign, Free Duel, Build Deck, Library, Password and
Save outside an active story duel or result. Campaign resumes the same
story position. Free Duel contains Build Deck, opponents from completed
duel nodes and Duel Master K, who mirrors your 40 cards. Arrows move,
X selects, Z returns. Use F1 / Return to Free Duel to leave a match.
Quitting the application during a match preserves it for LOAD. Wins grant
cards and chips to the ordinary campaign, not to a different slot. The
separate developer hub still allows unrestricted test duels. Password
takes eight digits (leading zeros count); X previews and confirms, Z
cancels, arrows edit a digit or move the cursor. New cards enter the
trunk. Monsters and supported Magic and Equip cards can enter the deck. Save verifies the autosave.
Back up first; new purchases or matches are not readable in older builds.

The bridge accepts retail-campaign exchange|challenge|rematch|leave
CACHE SAVE REVISION [password|opponent-id|action-id]. The last operation
takes no additional argument. New purchase and rematch records are
optional at the end of the profile; win/loss counters use campaign flags.
Counters cover profile Free Duels, not previous story encounters. Exact
unlock conditions beyond the initial grid, motion between captured frames,
input timing, deck and library presentation and save dialogs are provisional.
See VERIFY_V01212.md for evidence and remaining limits.

## 0.12.13 ending

The ending runs natively after the last story page. The closing overlay
at SU.MRG 0x263800 points to 153 rows (including spacers) at 0x265538.
Thirty page states share headings and blend 8×12 font quads over additive
wireframe models from MODEL.MRG. The player uses measured camera, stage,
motion-clock and color data. It does not play a recorded video. The final
group changes one letter's palette. Command 0x7330 selects song 51.
Normal saves and Studio saves can replay their epilogue and credits.
The final hold is skippable on desktop.

For monster_smoke.gd the default digest covers 75 frames; set
FM_FULL_CREDITS=1 for all 5,510. The sample order is the 320×240 Original
framebuffer, RGB555 packed into little-endian 32-bit words. The comparison
is against reference VRAM, not the Modern shader, desktop frame pacing
or the final sound mix. See VERIFY_V01213.md.

## 0.12.14 shop and inventory

Story Card Shop and tournament breaks use the sliding menu. SAVE asks twice in
the yellow box of the main menu and then checks the existing autosave and
revision, not an emulated memory card. NO leaves that checkpoint untouched.
RETURN TO TITLE defaults to NO; YES returns to the profile menu or Studio for a
separate pack. This menu and all questions of the story end at their first and
last row.

Build Deck opens on the right. Move a card into the Chest with X/Enter.
Go left, press Tab to sort by name and hide empty numbered slots, and
select an owned monster to move it back. Right returns to Deck. I or
controller Square/Triangle inspects the current card. Up/Down scroll, Page Up/
Down and the shoulder buttons jump eight. Tab or controller Start changes
order. Use Shift+Tab or controller Back to reverse it. L2/R2 jump fifty.
A deck holds at most three copies of a card. Z, Escape or right click leaves.
Forty cards are kept without a question, as in the original. With fewer the page
asks: go on editing, or leave with the last complete deck. F1 opens the desktop editor if
there are no pending changes. Mouse: click the arrow, order icons or
rows, double-click to transfer, scroll wheel to navigate.

The sheet and icons are in WA at 0xb58000 and 0xb50000. Shop menu text
starts at SLUS 0x1a0a74; short-deck prompt at 0x1a08aa. The last Deck
order uses a local shuffle, not the original random stream. Sorting never
reorders saved slots. Cursor animation, special sort keys, transition
timing and all controller combinations are not verified. Non-monsters
can be inspected, but still cannot enter a playable deck. See VERIFY_V01214.md.

## 0.12.15 — map, shop and full-field decisions

New journeys must open the Forbidden Ruins with Sadin before the five
shrines appear. Earlier saves already through the first shrine fight
keep the full map. F9 5E at 0x1a9713 records the first shop greeting.
The two destination choices are now a checkpoint. F9 5A records Jono's
invitation separately, so coming through the shop need not skip it.

Single monster plays by a retail CPU with five occupied slots use replay
opcode 10 (one-based hand/stock position, zero-based field index). On a
miss the replacement is set; a recipe yields a face-up fusion instead.
This does not implement magic or guarantee search/attack parity on mixed
fields. Do not load saves with these actions or the new shop checkpoint
in older builds. See VERIFY_V01215.md for the controlled cases.

## 0.12.16 — individual summon and first attack cameras

Card Library → double click a monster → Up starts the summon. Left or
Right rotates the free model viewer. During a duel select the enemy target
and use Square (S) to request the full 3D sequence. X retains the 2D route.
No save migration or reimport required. These are presentation changes.

The default angle now uses a per-card camera and lighting survey for
both sides, animated poses from MODEL and a stage projected directly from
SU. For new pairings the camera switches reference tracks over the pan.
The two complete measured pairs still use their richer effects timelines
when the result agrees. Other pairs switch to the existing generic reaction,
counter and finishing shots after first contact. Generic animation effects,
including projectiles and some lights, remain incomplete.
See [verification and limits](VERIFY_V01216.md).

## 0.12.17 — New Game and Magic

New ordinary games draw 37 monsters, one board clear, one field card
and one Equip from the seven verified USA tables. Your existing deck
is kept. Studio campaigns still honor the selected custom deck.
Keep a backup: new special-card saves require 0.12.17 or later.

Magic and Equip start face up. X/Enter lifts, X confirms use. Choose an
allied monster for equipment. To set instead, flip with Left/Right before
confirming, pick a back-row slot and press X. Z from hand goes to your
monsters, then Down opens your back row (Z goes directly there if there
are no monsters). X on a set card activates it; Z returns to the hand.
E or Back ends the turn. F1 offers explicit actions. Do not use Up to
combine these cards in a chain yet.

The new game seed is the generator entry state, not wall-clock PS1 menu
input. Native replay adds CPU full-field hand plans (11), cast (12),
place (13) and activate (14). IDs 330–347 and 34 Equip records are
enabled. Other magic, traps and rituals, exact effects, special equip
rules, CPU use of Magic and combinations are incomplete. See
[verification and limits](VERIFY_V01217.md).

## 0.12.18 — Rituals, traps and opponent decks

Open Card Library, select a Ritual (try #675) and double-click to watch
the summon. This is a preview; no inventory or profile is touched. In a
duel, have all three materials on your field before using the Ritual. If
they are missing it is used up without summoning. X or Z skips the
ceremony. Choose a guardian before committing; Z there cancels.

Flip traps face down before placing in the back row to respond to a
qualifying action. Playing one face up discards it. Studio → Decks &
rivals now includes the imported spells, equipment, traps and rituals.
Custom definitions and Fusion recipes still use monsters only.

Story and profile opponents now draw a mixed deck from their original
weights. Mirror and guest decks stay separate. Keep backups: saves using
these rolls or stock action 15 need 0.12.18 or newer.
See [verification and limits](VERIFY_V01218.md).

## 0.12.19 — Battle preparation, Heishin and the tournament opening

Before a normal story duel you can swap cards with the Chest, including
new spoils. X transfers one copy. Keep exactly 40. Z continues with the
unchanged deck or asks whether to save edits. F5 still works at story
checkpoints. Pre-duel edits and the match start commit in one operation.

Win against Heishin during the invasion and he will insist on another
game. To advance the story, lose to him. Cycle the three results panels
with Left/Right. Continue through the Puzzle, the dream, the shop and the
stadium to the first tournament pairing. This build also tolerates monster
destruction events without a detail field. See [checks](VERIFY_V01219.md).

## 0.12.20 — 3D battle endings

In Card Library select any of the 621 retail monsters. ATTACK vs 009
and DEFEND vs 558 are native demonstrations of two fixed matchups,
not simulations with your own deck. X advances by clip, Z leaves.
Try 003 attacking (beam), 001 defending (counterattack), and 009
attacking (mutual defeat). The two detailed showcases remain available.

During a duel, S or Square on an enemy target requests a 3D battle.
The engine resolves the play first. Only when both IDs and the observed
casualties agree with the recorded pairing can the full measured ending
be used. Other combinations retain the general first-contact renderer
and approximate follow-up. See [coverage and limitations](VERIFY_V01220.md).

## 0.12.21 — Monster defeat effects and opponent rituals

The two-sided library matchups now simulate the original mirrored light
clusters, shafts and final spark burst, including frame holds. Their seed
is local to presentation and unaffected by seeking. Samples 002, 003,
004, 009 also retain 009’s glowing halo into the fade. X skips a clip.
The original two battle showcases still have their own lighting tracks.

Successful rituals by an opponent now play the ceremony after the action
has been resolved. X or Z skips to the next event, without a guardian
prompt or a duplicate move. See [verification](VERIFY_V01221.md).

## 0.12.22 — Mixed fusion chains

Up marks a card, Down unmarks it. Order matters. A recipe takes priority
over an ordinary equip. A mismatched spell and monster keep the monster.
Successful equipment stacks, including a 1000 point Megamorph. A new
monster from a recipe or replacement loses the previous visible bonus.

Press X to select a zone, then X to confirm. A spell result with no
guardian commits on that second input, before the animation. A successful
ritual waits for the guardian and can be cancelled. X or Z skips the
current segment. Keep backups: older builds cannot interpret mixed-chain
replays. See [verification](VERIFY_V01222.md).

## 0.12.23 — Returning to Egypt

The two duels offered on meeting Jono again now lead to the underground
post-win conversations. Decline or Go Outside returns to the Hiding Card
Shop cursor, not the world map. Z leaves Metropolis. In the ruins Sadin
and Seto alternate on the map and in the chamber. Inspect the drawing
before or after looking at the map. The drawing has a different repeat
message. Look at the map to make Return available. Keep these checkpoints
on 0.12.23 or later. See [verification](VERIFY_V01223.md).

## 0.12.24 — Battle motion

The two Card Library battle directions now follow separate clocks for
attacker and defender. The impact can reverse by a half step, pause,
resume or be interrupted several times. Defeat can start from a partial
hit. Idle loops, return strikes and victory recoveries follow the same
recorded display timing. Extended particle effects have been realigned.
The two dedicated showcases remain separate. No change to duel outcomes
or saves. See [verification and limits](VERIFY_V01224.md).

## 0.12.25 — World Tournament and rescue

The opening Duel Ground and tournament use new portrait, expression
and speaker matches, including Bakura and the Millennium Ring. Watch
Shadi's mind-world conversation, the necklace cut, and the three-layer
pan to the sky after the final. Press X to finish the pan before
revealing the text. After an early rescue the city cursor returns to
the Hiding Card Shop. See [frame comparisons](VERIFY_V01225.md).

## 0.12.26 — Opponent field decisions

Most CPU duelists now roll against their own willingness to strike each
unknown target. Six have the information to evaluate a set card directly.
Revealed threats in attack are dealt with before defenders. Direct attacks
use the strongest available monster; some monsters keep attack position
when holding back. This also works during the campaign. See the
[decision probes and RNG limits](VERIFY_V01226.md).

## 0.12.39 — World travel, Sadin and finishing attacks

Hold a direction to continue across the world map, or reverse it during
a pan to go back at the next stop. Release to stop. Confirm must be
pressed again to enter. Leaving King's Valley with the papyrus now
shows Sadin's farewell first. A checkpoint on this line before you
hand over the map requires 0.12.39 or later. Do not downgrade saves.

Watch the opponent's target at low LP. A finishing attack on a weak
monster can take priority over a stronger threat. This uses the original
AI's printed attack check, not a guarantee the attack will win.
See [measurements and remaining gaps](VERIFY_V01239.md).

## 0.12.40 — Shrine council

Visit the Shrine after either response to Seto at the procession. The
five speakers are there once, even if you visited the guard earlier.
Leaving the final page records the meeting. Reloading during the scene
replays the meeting from the beginning. An older profile without this
flag is treated as not having seen the council. Keep the newer build
when using those saves.

Leaving a cleared shrine in the wider world keeps its marker selected,
without saving a new checkpoint. Buildings now select their own music,
including both shops, the festival and the palace ruins.
See [comparisons and limitations](VERIFY_V01240.md).

## 0.12.44 — Shrine of Glory, palace search and defensive AI

After the tournament, return at the Shrine of Glory. Go left for
King’s Valley or right for Metropolis. Old checkpoints keep their
existing cursor. Visit the ruined palace; Don't enter returns straight
to its marker. After hearing Sadin’s clue and defeating the guard,
try both answers to Search. Reloading a discovery replays the “!”
before the papyrus. The Old Duel Ground reunion now uses Jono's
original stage position.

A CPU with monsters already in play may use removal or set a trap
against a known threat that no single monster in its hand or search
window can match. Applies in campaign and Free Duel. Studio rivals
keep their own policy. See [measurements](VERIFY_V01244.md).

## 0.12.49 — King’s Valley and the Forbidden Ruins

Give Sadin the map. Try the drawing first and again after the map,
then leave and revisit the chamber. On the first drawing, watch
Sadin’s portrait fold in. On the map, he steps out of view. On later
visits he stays outside. Confirm once to skip a transition. The game
keeps the saved choice, not the animation clock. No change to the
profile or pack format. [Tests and limits](VERIFY_V01248.md).

## 0.12.47 — Battle effects and opponent reactions

Try Defend vs 558 with 005, 042, 073, 264 or 374. Both strikes and
returns keep a separate effects clock, including the holds during
busy frames. Some attacks now drop the arena out of view. For the
same effects from the other side try Attack vs 009 with 042, 073 or
223. The AI now chooses which occupied monster to evaluate using
modified strength, keeping the first on a tie. Action and save formats
are unchanged. [Comparison and limitations](VERIFY_V01247.md).

## 0.12.46 — Strike timing and effects

Try Attack vs 009 with 004, 016, 019, 037 and 130. Watch the light
pass behind the monster and the effects continue through the recoil.
S / Square on a target uses the same renderer in a duel. The prize draw
now has a reference check for all ten grades. Existing saves and replay
seeds are unchanged. [Measurements and open gaps](VERIFY_V01246.md).

## 0.12.45 — 3D counterattacks and campaign replay

Card Library → monster 037 → Defend vs 558. Try 035 for line effects
or 004 for the impact flash. The renderer now sorts counter effects
with the monsters, using the defender's textures from the private import.
Unmeasured pairings still combine motion from separate battles.

Both New Game screens begin the palace prologue. Press F6 at an ordinary
story checkpoint for your profile menu, then choose Free Duel, Password
or Build Deck. Campaign resumes from the last saved story decision, not
an exact frame within a speech. This shortcut doesn't change the Studio
slot. F2 opens Studio; F4 cycles the graphics choices.

See [measurements and open gaps](VERIFY_V01245.md).

## 0.12.43 — Monster entrances

Try 003, 102 and 701 as attackers against 009. Each opening sweep
now follows the attacking monster. The native renderer projects
the moving seals, fire and particle bursts, including depth ordering
during the reveal. The audio timeline follows both monsters during
the pan. The two dedicated showcases keep their own timelines.
See [tests and limitations](VERIFY_V01243.md).

## 0.12.42 — Festival routes and earned-deck checks

Try Go outside with Teana before playing any duels. Or talk to all
three villagers, return to Teana and choose Go outside. Both lead to
the festival. Cycling around again now plays the missing goodbye.
The festival uses the original character positions and brazier overlay.
Two native campaign tests finish with retail inventory only, including
password purchases, Free Duel rewards, retries and deck edits. See
[verification and limits](VERIFY_V01242.md).

## 0.12.41 — Monster voices

Model sound slots now use their own sample addresses, pitches and relative
levels. Rings of fire and pillars of light retrigger the same channel.
Both dedicated battles use corrected sound slots and repeated cues.
Other measured encounters follow the pose clock through hits and idle
loops, including the slowdown during defeat. Try 003 attacking 009
and 558 attacking 001 from Card Library. The visuals and outcomes are
unchanged. See [checks and limits](VERIFY_V01241.md).

## 0.12.38 — Battle lighting, shadows and camera returns

In Card Library choose #001, then Defend vs 558. Check the camera
turn after the second summon, the wing shadows during the hit, and
the torches behind the counterattack. Defenders against #558 now use
the measured return trip. Lighting is sampled later in the same drawing
buffer and the moving shadows track the geometry-bearing joints. This
applies to the general 3D renderer; the two showcase players are
separate. See [measurements and remaining gaps](VERIFY_V01238.md).

## 0.12.37 — Palace and city movement

The escape from Simon now includes the palace fade and a moving city
reveal. The marker spins continuously as it follows the cursor paths.
Hold Left or Right to cross the Plaza. A press during the outgoing fade
skips it. See [tests and limitations](VERIFY_V01237.md).

## 0.12.36 — The opening sequence

New Game opens with the distant torch, close-up and moving wall.
Press X at each prompt. The last line continues into the title and
then Simon without another press. X skips to the end of a line,
the final fade or past the title. See [tests and limitations](VERIFY_V01236.md).

## 0.12.35 — Animated dialogue

Dialogue animates from the disc font. The speaking character’s
mouth follows the speech shapes of the incoming letters. While the
text appears, X completes the current line; press again to advance.
Uninterrupted exchanges on the same background fade out before the
next line begins. See [tests and limitations](VERIFY_V01235.md).

## 0.12.34 — Opponent openings and spell responses

Opponents now use the visible opposing monster row when choosing
their opening play. If you leave no visible monster they can open
with a set trap or a fusion, including a deck exchange. Against a
visible monster a rival without a monster in range can cast an
immediate response. The new replay action requires this build or
later. Old saves and previously recorded decisions remain readable.
See [tests and limitations](VERIFY_V01234.md).

## 0.12.33 — Shrine encounters and the final chamber

The five shrine routes now restore Secmeton's last line, the left-side
origins for the guardians and mages, and the Item and return music.
In the final chamber use Up/Down and X, or click, at both Item prompts.
Refusing the demand repeats it. Press X/Enter during the glowing seal
to skip its long white hold. Skipping never consumes the first line.
The visual changes apply to ordinary and Studio campaigns; they do
not modify save data. See [tests and limitations](VERIFY_V01233.md).

## 0.12.32 — Counterattacks and repeated strikes

Try 017 vs 001, 019 vs 052, or 052 vs 052 in Card Library.
The live battle director can now draw on a counterattack recording
for each of the 621 monsters. Its reconstructed path also uses attack
clocks and individual reactions across repeated strikes. In addition,
77 two-variable pair tracks now have dedicated cameras and actor clocks
if their outcome agrees with the current battle. The profile and duel
rules are unchanged. See [tests and limitations](VERIFY_V01232.md).

## 0.12.31 — Opponent spells and monster types

Retail rivals decide whether to use set cards before attacking. This
includes damage and recovery spells, removals, fields, debuffs, revealing
and attack locks. They can decline to use a spell even when its effect
would help. Face-down knowledge and risk tolerance vary by rival.

New duels fix seven type-specific removal effects for imported and Studio
monsters. A saved duel already underway uses its old effect rule through
its final turn. New-format replays and active duel saves need this build
or newer. See [tests and limitations](VERIFY_V01231.md).

## 0.12.30 — Metropolis and battle transitions

Press X at Metropolis to zoom in, Z from the city map to zoom out.
The destination cursor starts on Old Card Shop. In a Studio campaign
with rivals, visit that shop after the tournament for a second chance
to duel them without restarting the story. These duels are optional.
The 3D renderer carries the last pose across attack, idle, victory and
defeat boundaries. See [measurements](VERIFY_V01230.md).

## 0.12.29 — Monster entrances

The two sides now enter the arena at their own idle phases, including
models whose root never moves. Short animation loops, unscaled channels
and fixed joints use the layout in MODEL.MRG. Try #154 and #240 in the
Card Library as both attacker and defender. See [pose checks](VERIFY_V01229.md).

## 0.12.28 — Returning to the Duel Ground

Visit Town Plaza before the procession, between the procession and
Seto, and after winning against Seto. Each has its own text. In a
Studio campaign the guest list follows the local dialogue. After Seto,
choose Play or return from the map for different conversations. Follow
Talk to someone else around the room to speak to Jono again.
See [evening checks](VERIFY_V01228.md).

## 0.12.27 — Any two retail monsters

Select a monster in Card Library and choose SET AS RIVAL. Pick the
attacker and press VS. This compares printed attacks without guardian
stars, fields, bonuses or saves. The earlier two survey buttons still
play their measured outcomes. Try 001 vs 002, 001 vs 001, or 003 vs 001.
X skips and Z closes. In a duel use S on a target to request 3D.
Only a matching result can use a measured ending. Other pairings use
reconstructed timing, camera cuts and the two local skeletons. Successful
defenses use clip 7. See [matchup checks](VERIFY_V01227.md).
