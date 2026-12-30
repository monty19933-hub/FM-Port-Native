# FM Port Native

FM Port Native is a preservation-first, noncommercial, from-the-ground-up PC
and macOS reimplementation of *Yu-Gi-Oh! Forbidden Memories*. The installed
game launches directly as a native Godot application. It does not launch
RetroArch, DuckStation, a PlayStation BIOS, or translated PlayStation code.

The repository contains no PlayStation BIOS, disc image, extracted game data,
translated retail code, card art, music, video, or other copyrighted game
assets. A user supplies their own supported disc once. `fm-import` validates it
and creates a private local content cache; the native engine then reads that
cache. The source BIN/CUE is never modified.

This is an unofficial fan project. It is not made, endorsed or supported by
Konami or any other rights holder. All names belong to their owners.

## Download and play

You need your own USA disc of the game (`SLUS_014.11`) as a BIN/CUE file. It is
not included and cannot be downloaded here.

1. Get the ZIP for your computer from the Releases page of this repository:
   `macOS-Universal` for Apple silicon and Intel Macs with macOS 13.3 or later,
   `Windows-x64` for Windows 10 and 11. Extract the whole ZIP.
   The 1.0 test version is the one marked Pre-release at the top; Latest is
   0.12.64.
2. Open **FM Port Native**. The apps are not signed with a paid developer
   certificate, so the system asks the first time. On a Mac open it once, then
   choose System Settings, Privacy & Security, Open Anyway. On Windows choose
   More info, Run anyway.
3. Choose your CUE file once. The import stays on your computer.
4. NEW GAME begins the campaign. Play with the keyboard, the mouse or a
   [controller](docs/CONTROLLER.md).

The Windows version is built on a Mac and has been checked file by file, but as
far as we know nobody has played it on Windows yet.
[Reports are welcome](docs/TESTING_V1.md).

## 1.0 test version 1

Every part of the game is there: the campaign from NEW GAME to the credits, Free
Duel, 2P DUEL, TRADE and Card Studio. Before it is called 1.0, people should try
it on Windows, with a real controller, and with their ears.
**[What to try and how to report it](docs/TESTING_V1.md).**

New since 0.12.64: 3D battles take place in the original's seven arenas and keep
its pace much more closely, lightning, flashes and see-through monsters are no
longer missing, and the music can be [remastered](#remastered-music).
[What changed](docs/VERIFY_V100_RC1.md).

See [new controls, branches and remaining gaps](docs/NATIVE_V012.md).
The whole game can be played with a [controller](docs/CONTROLLER.md).
F2 opens Studio once the campaign has been beaten. F4 switches between the
Original picture and Remastered (or Smoothed, until you have built the
[texture pack](#remastered-graphics)). NEW GAME asks how many
[cards each win brings](docs/SPOILS.md), 1 to 15.
F9 switches between original and [remastered music](#remastered-music).
F7 lists the autosaves made after every duel. F5 edits the current deck
at a story checkpoint. F6 opens the regular profile menu from the story;
choose Campaign to resume. Studio campaigns use separate version-locked saves.

See [3D controls and comparison evidence](docs/NATIVE_V011.md)
and the comparison notes for [1.0 test version 1](docs/VERIFY_V100_RC1.md),
[0.12.64](docs/VERIFY_V01264.md),
[0.12.63](docs/VERIFY_V01263.md),
[0.12.62](docs/VERIFY_V01262.md),
[0.12.61](docs/VERIFY_V01261.md),
[0.12.60](docs/VERIFY_V01260.md),
[0.12.59](docs/VERIFY_V01259.md),
[0.12.58](docs/VERIFY_V01258.md),
[0.12.57](docs/VERIFY_V01257.md)
and [0.12.56](docs/VERIFY_V01256.md).
Try 072 vs 017, 058 or 366 in Card Library for the revised translucent counters,
and 558 vs 119 or 009 for the corrected target fade and beam refraction.
Try X for a card battle or Square for the 3D version. Start a new duel to see the terrain-aware set spell logic.
At King's Valley give Sadin the map and examine the drawing twice before reading the map. Return after leaving the chamber for a different scene.
Try Defend vs 558 with 005, 042, 073, 264 or 374 to see the corrected return animations.
Try Attack vs 009 with 004, 016, 019, 037 or 130 for revised impact effects.
Select a monster in Card Library, SET AS RIVAL, then select an attacker
and choose VS to preview a battle by printed ATK. Also try Attack vs 009 or
Defend vs 558. The two dedicated 558 vs 009 and 001 vs 009 showcases
have additional camera, effects, audio and joint calibration.
In a duel Triangle or I shows a card and Start or E ends the turn ([all buttons](docs/DUEL_TABLE.md)).
Open Card Library and double-click a monster or a ritual such as #675 to preview it.
In battle use S or controller Square on an enemy target for 3D; X keeps 2D.

Open **FM Port Native** to play or **FM Card Studio** to author a pack.
Studio stays locked until someone on this computer has beaten the campaign.
From then on F2 also opens it from the game. The two entry points share the same
native core and private disc cache. See [Card Studio](docs/CARD_STUDIO.md)
for the illustrated sample, pack format, test hands, deck builder, and saves.

| Area | Current claim |
| --- | --- |
| Exact USA disc | Locked to `SLUS_014.11`, raw `MODE2/2352` |
| Disc importer | C++20 `inspect`, `import`, and `verify` implementation passes the exact-disc integration test without modifying the source |
| Retail database | Exact cache contains 722 cards, 39 duelists, 25,131 fusions, 34 equip records, 722 thumbnails, and 722 full-art images |
| Native player | Launches directly into a Godot-rendered exact 320x240 retail title, then the vanilla five-action main menu; no emulator or BIOS is in the player path |
| New Game and Magic | Original seven starter pools from WA, explicit seed. Set/activate from the back row, play field changes, Dark Hole, Raigeki, LP spells and equipment. Rare interactions were not all compared with the disc. |
| Rituals and traps | 24 disc recipes, guardian choice, ten traps and back-row responses. All 722 cards selectable; rare effect cases were not all compared with the disc. |
| Native Free Duel | Deterministic C++ core owns a playable retail-data vertical slice, actions, opponent turn, result, reward, replay, and save/reload |
| Retail UI/card pass | Native 320x240 raster, printed card faces, seven terrain boards, animated hand, inspection and guardian UI. Selected frames verified against retail VRAM. |
| Monster viewer and battles | The private MODEL.MRG reader parses 621 slots. Every 3D battle is worked out from both cards by the original's rules, in the arena of the duel's terrain, with measured lights and pace. Random sparks and smoke differ; see the [known differences](docs/VERIFY_V100_RC1.md#known-differences). |
| Native campaign | Opening and ruined city, tournament, nine world destinations, optional rescue, shrines, labyrinth, final duels, epilogue and animated credits. An automatic player finishes it with the cards it wins. Not every order of optional visits was compared with the disc. |
| Audio | SD_SE.DAT effects and embedded monster sound banks. Local native SD_BGM.DAT sequencer with private recording fallback, and a remastered setting. Dynamics and reverb are close, not identical. |
| Duels against the computer | Story, Free Duel and Studio duels use the table of 2P Duel, with the computer's hand, cursor and moves shown as on the disc. See [buttons and differences](docs/DUEL_TABLE.md). |
| 2P Duel and Trade | Both original modes with two controllers or one keyboard, two saves, and tables, spells, traps, combinations and sounds compared with the disc. See the [guide](docs/TWO_PLAYER.md) for the differences that remain. |
| Controllers | Every screen of the game, with two controllers in 2P Duel and Trade. Checked with simulated events. See the [buttons](docs/CONTROLLER.md). |
| Prizes | One to fifteen cards for each win, chosen in New Game, from all of the opponent's prize cards. The original's POW and TEC no longer matter. See [cards for each win](docs/SPOILS.md). |
| Fusions | Mark two to five cards with Up, Down to unmark. Ordered steps, equipment stacks, spell and ritual results, guardian choice and replay. Occupied slots accept one to five hand cards. |
| Mods | Studio packs can add monsters, artwork, fusions, player decks and guest opponents to Free Duel and separate opt-in campaigns. No retail overrides. |
| Packages | Ad-hoc-signed Universal 2 for macOS and x64 for Windows, both with the native helpers. Not yet played on a real Windows computer |

The game is complete, but it is not proven identical to the original everywhere.
`NEW GAME` and `LOAD` enter the current native campaign
paths. LOAD opens the six-choice profile menu outside active duels and results. Free Duel uses your deck and awards cards and chips to this profile. New Game uses the disc-derived six-character name-entry screen when
the private v2 extension is installed. `2P DUEL` and `TRADE` are the original
two-player modes; player 2 has a save of their own ([guide](docs/TWO_PLAYER.md)).
`OPTION` opens native graphics controls. The modern native hub remains an
explicit developer/setup fallback. The computer's decisions, prizes and events
were compared with the disc in many single situations, not over whole duels and
every route.

Supported BIN SHA-256:

```text
6e22494a45bf50fa2d239cd3819a57163a5f9b91e0365babc3e101509b5c3a7c
```

## Build

Install CMake, Ninja, a C++20 compiler, Godot 4.6.3 and
[Git LFS](https://git-lfs.com). LFS holds the measured animation tables
(`app/controls/*.fmfx`, about 270 MB); run `git lfs pull` if they are missing.

```bash
./scripts/configure.sh
cmake --build build -j
ctest --test-dir build --output-on-failure
```

Run all available verification, including the supplied disc when present:

```bash
FM_CUE="/path/to/Yu-Gi-Oh! Forbidden Memories (USA).cue" \
FM_CACHE="/path/to/private/retail-cache-v1" \
./scripts/verify.sh
```

Set `FM_FULL_STORY=1` as well to replay the earned-deck finale in Godot and
run the five assisted campaign routes (including repeated wrong turns in the labyrinth). Add `FM_REPLAY_STORY=1` to replay
the long earned-deck route through the native UI and compare every saved
revision with the core. This writes private test profiles to an isolated
temporary directory.

Create or verify the independently versioned private retail-UI extension with:

```bash
fm-import upgrade-ui "/path/to/Yu-Gi-Oh! Forbidden Memories (USA).cue" \
  --cache "/path/to/private/retail-cache-v1"
fm-import verify-ui "/path/to/Yu-Gi-Oh! Forbidden Memories (USA).cue" \
  --cache "/path/to/private/retail-cache-v1"
fm-import upgrade-ui-v2 "/path/to/Yu-Gi-Oh! Forbidden Memories (USA).cue" \
  --cache "/path/to/private/retail-cache-v1"
fm-import verify-ui-v2 "/path/to/Yu-Gi-Oh! Forbidden Memories (USA).cue" \
  --cache "/path/to/private/retail-cache-v1"
```

For the locked source, the current UI extension verifies 11 files and nine
disc-decoded assets. Its deterministic manifest SHA-256 is
`f0a179f361ea1c4e17e3927ea1cbfd972c31a3aa45865ca3aac17aad8d3e8efe`.
The additive v2 extension contains four name-entry pages and its manifest
(five files), hash `41645f368f7682cbd903d386ea17600811fd1060d5c1db4b08487a96a831d6b7`.
It leaves v1 untouched. Fresh imports create both; existing installations can
upgrade through Data Setup with the original CUE selected.

Launch the native player from source with:

```bash
./scripts/run_app.sh
```

## Remastered graphics

Original is the default and always shows the retail 320x240 picture. The
Remastered option redraws the same frame at the window's resolution: card
art, names, text, icons, scenery and monster skins come from an AI-upscaled
texture pack, and boards, cards and models are drawn as sharp polygons.
Positions, timing, rules and saves are the same in both.

The pack is made from your own private cache, on your own computer. It
contains retail artwork, so like the cache it stays out of the source and
out of every package. Building it needs Python with torch, spandrel, numpy,
scipy and Pillow, and the two official Real-ESRGAN models
`RealESRGAN_x4plus.pth` and `RealESRGAN_x4plus_anime_6B.pth`:

```bash
FM_CACHE="/path/to/private/retail-cache-v1" \
FM_HD_PYTHON="/path/to/python3" \
FM_HD_MODELS="/path/to/upscale_models" \
bash scripts/build_hd_pack.sh
```

It lists the textures every screen uses, upscales them and installs the pack
beside the native saves as `hd-pack-v1`. Then choose OPTION, Remastered.
A texture that is not in the pack is shown from the original. After an update
with new pages, run the same command with `FM_HD_UPDATE=1`. It adds what your
pack does not have yet and redraws the few pictures a newer version makes
better: 15 textures were new in 0.12.60, the large card back no longer has
seams in packs made after it, and the 1.0 test version adds six battle arenas
and some lightning.

## Remastered music

OPTION, or F9 at any time, switches the music between
Original (the default) and Remastered. The song goes on at the same place.

Remastered plays the same notes with the same instruments from your own disc,
at the same length and loudness. It takes away the hiss of the packed
recordings, reads them more finely, spreads them a little wider, uses a smoother
echo and never clips. Your computer works it out the first time a song is
needed, in at most a few seconds; until then you hear the original. Nothing is
downloaded, no network composes anything, and no rendered music is in the
source or a package. Movies and sound effects stay as they are.

## Packages

Create the source-clean packages with:

```bash
./scripts/package.sh
```

See [docs/UI_FIDELITY_V07.md](docs/UI_FIDELITY_V07.md) for the original raster correction pass.
[docs/VERIFICATION_REPORT.md](docs/VERIFICATION_REPORT.md) preserves the earlier
milestone evidence; its old menu-crop measurements are superseded by v0.7.

The campaign evidence boundary and next exact-disc trace targets are recorded
in [research/USA_CAMPAIGN_V03_CONTRACT.md](research/USA_CAMPAIGN_V03_CONTRACT.md).
It intentionally contains no extracted dialogue, screenshots, audio, or pool
tables.

The exact title/dialogue trace boundary is recorded in
[research/USA_UI_TRACE_V05_CONTRACT.md](research/USA_UI_TRACE_V05_CONTRACT.md).
It ties the first native exact screens to disc-derived pages, palettes, and GPU
layout evidence while keeping all decoded retail data inside the user's private
cache. The source-exact menu-atlas and observed-layout boundary is recorded in
[research/USA_UI_MENU_V06_CONTRACT.md](research/USA_UI_MENU_V06_CONTRACT.md).
The earlier card evidence boundary remains in
[research/USA_UI_CARD_V04_CONTRACT.md](research/USA_UI_CARD_V04_CONTRACT.md): all
722 artworks and retail definitions are private-cache imports. The v0.9 duel
and story comparisons supersede the older frame and board findings only for
the tested views.

On first launch, choose the exact supported USA CUE if a verified cache is not
already present. No BIOS selection is required. Later launches open the native
title screen, continue to the vanilla main-menu topology, and use the private
cache automatically.

DuckStation/RetroArch scripts remain under the source tree only as optional
developer oracles for reverse-engineering and differential tests. They are not
called by the app and are not included in the native player package.

## Design boundaries

- Retail-faithful rules are the baseline; HD presentation, mods, and new modes
  are opt-in.
- The source BIN/CUE is read-only. Generated files use a private cache.
- Imported retail assets never enter Git or a release archive.
- Namespaced custom card IDs are not limited by the retail 722-card table.
- Presentation consumes deterministic core events and cannot change outcomes.
- Unsupported disc revisions can be inspected but cannot be imported as a
  supported gameplay source.

Technical architecture and provenance are documented under [docs](docs/).
