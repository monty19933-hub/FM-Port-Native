# FM Card Studio • 0.12.0

Studio runs the same native game as FM Port Native. The editor, deck builder
and duel command panel are desktop controls, not previously hidden PS1 menus.
The game requires the exact supported private USA import, not an emulator.
Without that import you can still create standalone packs of original monsters.

## Opening Studio

Studio stays locked until the campaign has been beaten once on this
computer, so that its cards cannot spoil the story. The first ending opens
it for good: F2 in the game, the button on the desktop menu and the separate
FM Card Studio application. Until then all three only say so. A save that
reached the ending in an older version counts, too. A pack campaign does not.

To test Studio during development without finishing the campaign, start
either application with `-- --workshop`.

## First recipe

1. Open FM Card Studio, or press F2 in the game. The startup example adds an
   in-memory recipe for the illustrated Asterion Wayfinder if game data is ready.
   The supplied example archive itself stays unchanged.
2. Choose Fusions → Playtest. The first two hand cards are the materials.
   Press Up on both cards in order, then confirm with Enter/X. Choose
   the resulting guardian after placement. F1 toggles desktop commands.
   Arrow keys change focus, Escape goes back a step, and F2 returns to
   Studio. A test duel uses fixed seed 0x41535452 and opponent 01.
3. Choose New pack. Give the pack a lowercase namespace, e.g. star-atlas,
   and a version like 1.0.0. Change name, stats, level, type, attribute,
   guardian stars and description. A renamed monster retains its ID.
   Optional artwork must be a PNG up to 16 MiB and 4096 pixels per side.
   Include the creator and license. Use only artwork you have rights to share.
4. Add monsters under Cards. Under Fusions choose New fusion, then click
   each material and result to search by name or ID. Either material order
   is accepted. A recipe with identical materials requires two copies.
   Duplicated pairs, retail recipe conflicts, missing references and overrides
   are rejected. Remove or repair recipes before deleting their monsters.
5. Save As writes an editable ZIP-format .fmpack. Open reads definitions and
   verifies artwork hashes in memory; game assets are never pulled into a
   pack by selecting a retail ID. Keep backups when changing a published pack.
   Treat packs as local project files: open only those from trusted sources.

## Decks, rivals and optional campaigns

In Decks & rivals, double-click to add or remove cards. Give the list a name.
Fill to 40 cycles the current selection. Select Player deck, Rival · Standard,
or Rival · Fusions. Add to pack creates an independent snapshot; select
an existing entry and Update to replace its contents. Save As persists the
pack. A rival awards the first card in its list, and others from its deck if
the journey has more than one card for each win. The fusion strategy scores
legal two-card results against individual summons. The serialized duelist
record uses ai_level 0 for player presets, 1 for standard and 2 for fusions.

Open Campaign, select a starting deck and start a new journey. Take the
escape choice with Simon and visit Town Plaza for guest duels.
After the tournament enter Metropolis and visit Old Card Shop (not
Hiding Card Shop). The original two pages lead to the pack rival list.
Choose Return to city to leave, or duel a rival and return to this shop.
Winning against the same opponent twice gives another prize without
counting a second unique opponent. A new journey also asks for the number of
cards for each win, 1 to 15. The rival's first card always comes first; any
further cards are drawn from the rival's whole deck. This list only appears in a pack
campaign with rivals. F2 returns
to Studio. Campaign → Continue resumes the current pack. Each canonical
SHA-256 has a separate user://workshop/campaigns/<hash>.fmstory and a
matching .fmpack snapshot. Campaign → Saved packs… opens that directory.
Open the original snapshot in Studio to restore an earlier content version.
Regular NEW GAME and LOAD never opt in.

## Free Duel

Select Decks & rivals in Studio. Choose a retail or pack opponent, a seed and up to
40 cards. This includes retail spells, equipment, rituals and traps for player
and rival decks. Double-click a list item to add or remove it. Custom monsters
start in the deck (up to 40); unfilled slots use the native weighted monster
pool. Here the player's hand is shuffled normally, not seeded with test cards.
An unnamed working deck is saved with the duel. Named entries travel with the pack.
Type, level, attribute and description are presentation metadata in this
version. Custom spell and trap effects are not supported.

The duel autosaves after each accepted action. To resume, reopen the same
pack, select Decks & rivals → Resume duel. Each canonical pack SHA-256 gets its
own user://workshop/duels/<hash>.fmtest. Changing even a credit or image
creates a different identity. The previous save remains available with the
original pack. Starting another duel with the same pack asks before replacing
that slot. The Playtest button uses disposable scratch sessions, separate
from both pack Free Duel and the unmodified campaign/Free Duel save paths.

## Evidence and limits

- The native registry indexes all 25,131 imported pairs. The F1 menu
  still offers successful two-monster shortcuts. On the normal board, mark
  two to five monsters in order. Down unmarks the selected card. If a pair
  has no recipe, its second card replaces the first for the next step.
  The chain costs one play; only the final monster gets a guardian choice.
  Mixed chains also support spells, equipment and field combinations;
  exact animation and special interactions remain under study.
  Regular campaign and Free Duel keep the original content locks and AI policy.
- The native bridge's workshop-duel validate/new/free/load/action commands
  use the existing replay, save-lock and legality paths. Studio supports a
  single standalone pack with no dependencies or retail overrides.
- On 2026-12-13 the ten private 320×240 RGB comparisons against stored
  2026-10-26 GPU dumps matched, including the additional 17:52:20 selected-B
  and 17:52:34 END states with a six-letter name. Six frames are renderer
  viewport readbacks; four are the exact software-composited name rasters.
  See app/tests/retail_frame_capture.gd and scripts/compare_gpu_frame.py.
  This is not evidence for timing, the duel UI, card chrome or campaign parity.
- The Studio smoke test covers authoring, pack readback, conflict handling,
  card and recipe playtests, guardian selection, artwork, replay-based reload,
  refusal of missing/changed content and pack Free Duel resume.
  Physical Windows testing, retail story progression, complete battle rules,
  original audiovisual playback and 3D summons remain open work.
