# FM Port Native + FM Card Studio 0.12.64 development build

New in this build: the lights of the 3D attacks fly much closer to where the
original sends them, whoever the opponent is. `VERIFY_V01264.md` in
support/docs lists everything.

Since 0.12.63 every 3D battle is worked out from both cards by the original's
own rules. The camera follows both monsters, a defender that holds has its
shield, in a tie one falls after the other, and the arena darkens only at the
end.

Saves of 0.12.58 to 0.12.64 work in all seven versions, with one exception: a
duel that was begun in 0.12.62 or later and saved in the middle needs 0.12.62
or later.

Since 0.12.62 set cards, equip cards, combinations and cards that turn over move
on the duel table as they do in the original. The light of a combination
differs each time. A monster that the computer puts over its own on a full field
lies face up.

Since 0.12.61 buttons and scenes answer after the same delay as in the original,
on the duel table, in the menus, in Trade and on the password page. In LOAD,
SAVE, Free Duel and Trade only Cross or Square answer a question.

If you built the Remastered texture pack, run `scripts/build_hd_pack.sh` from the
source once more with `FM_HD_UPDATE=1`. It redraws the back of the cards, which
showed seams, and adds what an older pack does not have yet.

Since 0.12.60 the game moves like the original. It begins with the two
signs and the opening movie (Start skips them). In the story people walk in and
out, change their expression, blink and speak, and places fade into each other.
The menus slide, Build Deck, Library, Free Duel, password and the name page were
rebuilt after the original, and the music was mixed again. Leaving Build Deck
with forty cards now keeps them without a question.

Since 0.12.59 the whole game can be played with a controller. Cross or A
confirms, Circle or B goes back, and Select opens the profile menu from the
story. `CONTROLLER.md` in support/docs lists all buttons.

Since 0.12.58 NEW GAME asks how many cards each win brings, 1 to 15.
They are drawn from all of the opponent's prizes, whatever the grade; POW and
TEC are gone. After a win you turn through the cards themselves. Card Studio
stays locked until the campaign has been beaten on this computer. See
`SPOILS.md` and `CARD_STUDIO.md` in support/docs.

Make a copy of your saves before you play. Older saves continue with one card
for each win. Version 0.12.57 and older cannot continue a duel begun here.

Since 0.12.57 there are 2P DUEL and TRADE on the main menu, and duels against
the computer on the table of the original. You see the computer's hand, cursor
and every move, and the camera flies around the table between turns.

Some duel buttons changed there. Triangle or I shows a card. Start or E ends the
turn. L1/R1 or Q/W switches attack and defense. Esc goes back one step. F1
or Tab lists all moves and the ways to leave. See `DUEL_TABLE.md` and
`TWO_PLAYER.md` in support/docs (on macOS, under Contents/Resources).

Version 0.12.56 and older cannot load a save after a trade.

Since 0.12.56 there is an autosave after every duel (F7 lists them) and the
Remastered graphics option (OPTION or F4). Original stays the default.
Remastered needs a texture pack made on your computer from your own import.
It is private, so it is not part of this package. Once built it is found
automatically; until then F4 switches to the Smoothed picture.

Use X on a target for the two-card view or S / Square for a 3D battle.
New retail duels carry their random state across turns and reloads.
Existing mid-duel saves keep their original rules. Keep a backup before
playing with this version: older builds cannot replay new version-4 duels.

3D battles are drawn several times faster, so the long ones such as
558 vs 009 keep their speed. X can still skip the current segment.

In Card Library, set 017, 058 or 366 as the rival and choose 072
as the attacker. Check the shell and the arena light during the counter.
Use 558 vs 119 to see the target fade during the spell, and 558 vs 009
for the refraction around the beam.

Hits use the live duel seed for sparks and heavy rays. In new duels
the computer factors the current terrain into set spell comparisons.
Both routes to the dark guards include the illustrated secret door.

In King's Valley, give Sadin the map and look at the drawing. Try it
again, read the map and come back after leaving. X / Enter skips a
transition without answering a prompt. Loading begins at the saved page.

Try Defend vs 558 with 005, 042, 073, 264 or 374, or Attack vs 009
with 042, 073 or 223. Opponents now account for modified strength
when choosing the strongest and weakest monsters in play.

For the new first strikes, pick 004, 016, 019, 037 or 130 and Attack vs
009 in Card Library. Effects are drawn from your local monster archive.

Try Defend vs 558 with 037, 035 or 004 in Card Library for the new
counterattacks. Use S / Square when targeting in a duel. The desktop
seed screen and the original name entry now start the same story.
Old trial saves still load; use a separate slot for a fresh story.

After the tournament the first map opens at Shrine of Glory. Left goes
to King's Valley, right to Metropolis. In the palace try Don't enter,
then come back and challenge the guard. For the papyrus, ask Sadin
about the Forbidden Ruins. Keep an eye on defensive spells and traps
when your strongest monster outmatches the CPU's next summon.

In Card Library, double-click 003, 102 or 701 for the native summoning
sequence. Try ATTACK vs 009 to see both monsters. These entrances now
follow the size of the monster, with individual camera paths, rotating
seals, rising flames, spark bursts and revised sound cues.

In Card Library select a monster, press SET AS RIVAL, then choose any
attacker and press VS. The preview compares printed ATK. Try 001 vs 002,
001 vs 001 or 003 vs 001. X skips and Z exits. During a real duel,
S or Square on the target plays 3D using the accepted outcome, including
surviving guards and mutual defeats. Most combinations use reconstructed
cuts. F4 switches between original pixels and the upscaled picture.

In a duel, try setting a card face down. Most opponents may hesitate;
some can read it. Against revealed monsters, the CPU now considers attack
positions first, then defense. The live random sequence is still provisional.
The change also applies in the campaign. Studio opponents keep their own policy.

After answering Seto at the procession, visit the Shrine on the city
map before returning for the night. The five speakers appear once.
On a later world map, leaving a cleared shrine keeps it selected.

Story: duel Teana and the villagers, watch the festival, and follow
the nine tournament rounds. Bakura changes expression at the Ring;
the return to Egypt pans up to the sky before Simon speaks. A rescue
before the fifth High Mage now ends at the Hiding Card Shop marker.
Press Z there to leave the city. At the final chamber, use Up/Down
and X or click to answer the two Item prompts. Refusing repeats the
demand. X/Enter during the seal skips to DarkNite's first exchange.

Battle timing: try #003 attacking, #001 defending, or #009 attacking
in Card Library. The surveyed endings now use independent timing for
each skeleton, including the hit loop, the interrupted pose at defeat
and the return to idle. Other pairings still have a simpler presentation.

At the Old Duel Ground, duel either friend to keep talking to the others.
Go Outside returns to the ruined city at the Hiding Card Shop. Press Z to
leave the city. In the Forbidden Ruins, inspect the map to unlock Return.
This build distinguishes first and repeated visits to the wall drawing.
Keep newer story checkpoints in 0.12.23 or later.

Mark two to five cards in order with Up. Down unmarks a card. X confirms
the selection and then the zone. Try a monster and an equip in either
order, or two Ookazis. A final spell takes effect on zone confirmation.
Mixed chains require 0.12.22 or later to reload. Keep separate backups.

Card Library → select any monster → ATTACK vs 009 or DEFEND vs 558.
X skips to the next part of a preview, Z exits. The library never starts a
game or touches your save. In a duel select an enemy monster and press S
or Square instead of X to watch the 3D version. The native engine decides
the result before the movie starts. Rendering is still in development.

Before campaign encounters, the Chest and Deck screen now appears.
Press Z to continue without changing anything. If you win the palace
invasion duel, Heishin challenges you again. Losing this encounter is
how the story advances. Use Left/Right to page through the results.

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

In Build Deck use Left for Chest and Right for Deck. Arrows scroll,
Tab cycles ordering, I inspects, X moves one copy, Z opens the exit
prompt. Keep exactly 40 playable cards and confirm Save. F1 opens the
desktop editor before any edits. On Mac you may need Fn+F1.

Finish the story to see the native 3D ending. LOAD → Campaign replays it
on a completed profile. Enter, Z, Escape or controller Start exits it.

LOAD now opens the profile menu at story checkpoints and after completion.
Choose Campaign to continue, Free Duel to earn cards and chips with your
own deck, or Password to redeem an eight-digit code. Enter digits or use
the arrows. X confirms, Z cancels. Each code can be redeemed once.
No emulator or BIOS needed.
Back up existing profiles; new saves may not load in older builds.

Keep both launchers and their support files together after unzipping.
Open **FM Port Native** to play. Press Escape at the title for Imported Data,
Free Duel or the card library. **FM Card Studio** is locked until you have
beaten the campaign. Afterwards open it separately or use F2 in the game.
If your Mac uses F2 for brightness, use Fn+F2.
F4 or OPTION changes the graphics. F5 edits your deck during story.
F6 returns to the regular profile menu from a story checkpoint.
See support/docs/NATIVE_V012.md for new routes and display settings.

Choose NEW GAME on the original menu. After your name, choose how many cards
each won duel brings, 1 to 15. This cannot be changed later. The cards come
from all of the opponent's prizes, no matter how you won. X turns to the next
card you won, Left/Right go back and forth, Z goes to the results.
See support/docs/SPOILS.md.

In the story run away for the city and Duel Ground, or keep listening four times for the palace invasion. LOAD resumes the last
scene or committed duel action. Replacing a profile requires confirmation.

New ordinary games draw 37 monsters, one board clear, one field card
and one Equip from the seven verified USA tables. Your existing deck
is kept. Studio campaigns still honor the selected custom deck.


Magic and Equip start face up. X/Enter lifts, X confirms use. Choose an
allied monster for equipment. To set instead, flip with Left/Right before
confirming, pick a back-row slot and press X. Z from hand goes to your
monsters, then Down opens your back row (Z goes directly there if there
are no monsters). X on a set card activates it; Z returns to the hand.
E or Start ends the turn. F1 lists every legal move.

In duels, use Left/Right to select, I or S to inspect, X/Enter to confirm and
Z or Esc to back out. Up marks each of two to five monsters; Down unmarks. Confirm twice.
Left/Right flips the lifted card. At the zone cursor, use Left/Right to
select an occupied zone for a field fusion, or leave it on the empty zone.
A miss replaces the previous monster. Confirm, then choose the guardian
with Up/Down. On the field, select an attacker, then a target where applicable.
D, Q/W or controller L1/R1 changes the selected monster's position before it
attacks. E, Space or controller Start ends the turn. F1 (Fn+F1 on some Macs),
Tab or controller Select toggles desktop commands and save controls. Face-down monster plays persist until combat.

At an enemy target press S, A or controller Square/Triangle for a 3D battle. X/Enter
uses the short 2D battle. In hand, press 3 or controller R2 for
a 3D preview. Left/Right rotates, Up summons, X attacks, Down plays a hit,
and Z returns. Cards without a decoded model keep the 2D presentation.
You can also open Card Library and double-click a monster or use View 3D Monster.
The library offers measured 558 vs 009 and 001 vs 009 sequences, including
the victory. Other pairings use per-monster contact timings with approximate
choreography. Left/Right switches the three results pages after winning.
X skips a segment and Z exits. The viewer never changes campaign progress.

In Studio, try **Fusions → Playtest**. Mark both cards with Up,
then confirm, or open the desktop commands with F1. Return to Studio
to change the recipe. **Save As** writes a standalone editable `.fmpack`.
**Decks & rivals** saves named decks and opponents, and starts Free Duel.
**Campaign** starts or resumes a separate journey with this exact pack.
Escape the palace, then go to Town Plaza to challenge guest opponents.
See `support/docs/CARD_STUDIO.md` (on macOS, under Contents/Resources).

This package is a direct-launch native Godot game plus FM Port's own C++20
importer and deterministic gameplay core. It contains no PlayStation BIOS,
BIN/CUE, extracted cache, retail artwork/audio/video, RetroArch, Beetle PSX HW,
DuckStation, or translated PlayStation executable.

On first launch, choose a legally obtained exact supported USA CUE. The app
validates it and creates a private cache outside the app bundle. If that cache
already exists, the game proceeds directly to the native title/menu. A BIOS or
external runner is never requested.

The native campaign lifecycle remains available: create a
profile, make data-driven story choices, enter deterministic campaign duels,
receive rewards, advance, save automatically, close the game, and Continue at
the same revision. New profiles can reach the final duel and epilogue.
After the tournament, visit the Old Duel Ground to meet Jono. The hidden
shop also leads to underground duels. To find the papyrus ask Sadin about
the Forbidden Ruins at King's Valley, beat the palace guard and search
Simon's room. If you already beat him, re-enter the palace after the clue.
Return to King's Valley with the papyrus and give Sadin the map to open
the five mage shrines. Before then, go left twice from Metropolis to
reach King's Valley, or right twice to return.
Use Left/Right on the world map and Up at Metropolis for the Vast Shrine.
Enter Metropolis to revisit the city; Z returns to the world. After two to
five high mages, enter the Dueling Grounds via the Hiding Card Shop. The
Vast Shrine stays guarded if you haven't rescued Teana. The labyrinth
directions are Right, Right, Left, Right. This is a provisional
route, not a completed reproduction of the story. LOAD keeps the original
profile's route. Back up an older slot before starting over.
New shop checkpoints and CPU plays onto full monster rows need 0.12.15
or later. Keep backups if switching builds.

Run away, then press Down on the palace and X for the Duel Ground. After
meeting Teana, go outside for the procession and return for Seto's duel.
Go back to the palace to retire for the night. Defeat at the first Heishin advances
the story. Other losses allow a normal retry or an optional loaner deck.
Some opponents can now play from deeper in their shuffled deck on their
first turn. Saves containing these openings need version 0.12.7 or later.
X or Z skips one battle clip. F3 toggles audio. Effects and sequence music
come from your verified disc import. Music is rendered locally on demand.
New campaign battles use the original starting terrain, which affects both
sides. Mid-battle saves on non-neutral fields require 0.12.8 or later.

This build preserves the traced retail rendering introduced in v0.5. The
title is rebuilt on an exact 320x240 logical canvas from disc-derived
private-cache pages, palettes, GPU rectangles, UVs, draw order, and subtractive
blend evidence. A native story-dialogue proof screen uses the
traced retail frame, bitmap font, and prompt sprite with project-authored
diagnostic text; original dialogue is not bundled.

After Push Start, the native game now presents the vanilla five-action topology
in retail order: `NEW GAME`, `LOAD`, `2P DUEL`, `TRADE`, `OPTION`, initially
selecting `NEW GAME`. Label pixels come from the source-exact `SU.MRG` atlas
decoded into the user's private cache. `NEW GAME` opens the traced six-slot
name editor, including the original prompt, character grid, caret behavior,
and END action. Canceling the native overwrite confirmation preserves an
existing campaign. `LOAD` routes to the native campaign save. `2P DUEL`
and `TRADE` read player 2 from a second save; F8 shows both. Player 1 uses
the arrow keys, X, Z, S, A, Q/W, Space and Tab, player 2 uses I J K L, H, G,
Y, T, U/O, P and ]. Two controllers work as well. Older builds cannot load
a save after a trade, or continue a duel begun in this one. `OPTION` opens native graphics controls.

The settled title/menu geometry now follows GPU packets from the exact disc.
The full `320x240` game framebuffer is presented with a centered 4:3 fit, with
no screenshot-derived horizontal compression or eight-row masks. Native
composition reproduces the PS1's five-bit color, subtractive blending, dither,
and wrapped atlas fragments before scaling the completed frame. Controller
Start is supported, and the title transition consumes a press once. The
124-frame title-prompt pulse follows the original GPU trace. Settled title,
all five menu selections, the name prompt, blank editor, full name and END have
zero differing pixels against their captured retail VRAM references at raw
resolution. Transition animation, input repeat cadence, and sound timing
remain separate parity work.

The Card Library still uses all 722 exact imported artworks and their exact
retail names, stats, and descriptions from the user's private cache. Its
printed faces and the normal-terrain duel screen use private disc texture
pages. Selected frames have pixel checks, not the entire game or all 722 cards.

The package includes source-clean campaign, UI-cache, screen-layout, UI/card,
and v0.7 raster/name-entry research contracts documenting which observations are
traced and which still require exact-disc runtime evidence. They contain no
extracted retail screenshots, dialogue, or assets. `fm-import upgrade-ui`
generates the 11-file/nine-asset private presentation extension from the
supported disc, and `fm-import verify-ui` verifies it before disc-backed
screens are enabled. The locked UI manifest SHA-256 is
`f0a179f361ea1c4e17e3927ea1cbfd972c31a3aa45865ca3aac17aad8d3e8efe`.
`fm-import upgrade-ui-v2` creates the separate five-file/four-asset name-entry
extension; `fm-import verify-ui-v2` validates its locked manifest SHA-256
`41645f368f7682cbd903d386ea17600811fd1060d5c1db4b08487a96a831d6b7`.
New imports create both versions, without changing the version-1 cache contract.

The included Asterion Wayfinder `.fmpack` is an independently authored example
with original artwork and a manifest-level `CC-BY-4.0` attribution. It contains
no retail card definition or extracted asset.

The macOS app is an ad-hoc-signed Universal 2 development build for macOS
13.3+. Its C++ helpers explicitly target macOS 13.3. It is not notarized. The
Windows package includes both native x64 helper executables with their C++
runtime linked statically; the user does not need to build them. PE and import
validation pass during packaging, while physical Windows 10/11 x64 runtime
testing remains a release gate. Windows paths and profile names use UTF-8 at
the native bridge boundary, and save replacement preserves the previous file
if the operating-system replacement fails.

Before either archive is created, the packaging pipeline audits both directory
trees and fails if it finds disc images, BIOS files, memory cards, raw XA/STR
sectors, extracted/private-cache paths, or unexpected symbolic links.
