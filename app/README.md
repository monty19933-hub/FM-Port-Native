# FM Native desktop player

The Godot 4.6.3 application is the presentation layer for the independently
written C++20 `fmcore` game engine. It launches as a native title/menu and reads
retail definitions and artwork only from the private cache created from a
user-owned original USA disc.

When the independently versioned retail-UI cache verifies, the normal launch
uses a disc-derived exact 320x240 title renderer and continues to the vanilla
five-action main menu. The menu labels come from the source-exact `SU.MRG`
atlas in the user's private cache. Their current placement, title dimming,
draw order, selection animation, and sound timing remain observed or
provisional until a retail GPU trace promotes those facts. A native proof
screen also renders the traced retail story-dialogue frame, bitmap font, and
prompt sprite with project-authored text. Missing or altered UI pages fail
closed to the native setup/development hub; retail assets are never embedded
in the app.

The normal player experience provides:

- first-run CUE import or selection of an existing private cache;
- New Game and persistent Continue for a versioned native campaign profile;
- bridge-driven campaign locations, choices, duels, rewards, and progression,
  with traced and provisional content labeled explicitly;
- all 722 retail cards and locally extracted artwork;
- all 39 Free Duel opponents;
- native deck/session information;
- a playable deterministic Free Duel board driven by `fmcore-bridge`;
- an exact 320x240 retail title assembled from verified private-cache pages
  and traced GPU layout evidence;
- the vanilla `NEW GAME`, `LOAD`, `2P DUEL`, `TRADE`, `OPTION` menu topology,
  initially selecting `NEW GAME`, using the disc-exact main-menu label atlas;
- `2P DUEL` and `TRADE` with a second save, see `docs/TWO_PLAYER.md`;
- `OPTION` for the graphics; the modern hub is available only as a
  developer/setup fallback rather than masquerading as a retail action;
- a traced retail story-dialogue frame, bitmap font, and prompt proof using
  source-clean diagnostic text;
- a fixed 4:3 provisional duel surface with source-derived hand/field art,
  LP/deck HUD, selected-card information, and exact bridge action IDs;
- native full-card faces for the 722-card library, assembled at runtime around
  exact artwork and definitions from the verified private cache; their
  surrounding card frame remains provisional pending a retail GPU trace;
- native actions, opponent AI, rank, reward, replay verification, and save/load.

## Run

```bash
./scripts/run_app.sh
```

`FM_IMPORT_CACHE`, `FM_IMPORT_BIN`, and `FMCORE_BRIDGE_BIN` can override local
development discovery. Player settings and native duel sessions live in the
platform's Godot user-data directory.

The importer manages the private UI extension independently:

```bash
fm-import upgrade-ui "/path/to/Yu-Gi-Oh! Forbidden Memories (USA).cue" \
  --cache "/path/to/private/retail-cache-v1"
fm-import verify-ui "/path/to/Yu-Gi-Oh! Forbidden Memories (USA).cue" \
  --cache "/path/to/private/retail-cache-v1"
```

## Native verification

```bash
/Applications/Godot.app/Contents/MacOS/Godot \
  --headless --path app --script res://tests/headless_smoke.gd

/Applications/Godot.app/Contents/MacOS/Godot \
  --headless --path app -- --self-test
```

The self-test requires the exact private retail cache and performs a complete
native autoplay lifecycle through `fmcore`: create, play, finish, rank, reward,
replay verification, save, and reload. It also creates, completes, reloads, and
removes an isolated native campaign profile.

The headless smoke always validates the source-clean title and import setup. If
the exact cache and bridge are available, it additionally exercises the card
library, the five-action retail menu and its initial selection, all opponents,
interactive action/reload, the 40-card deck screen, and the complete duel
lifecycle. Setting `FM_IMPORT_CACHE` makes that retail branch strict instead
of optional.

Capture the native title deterministically with:

```bash
/Applications/Godot.app/Contents/MacOS/Godot \
  --path app -- --capture-title=/tmp/fm-native-title.png

/Applications/Godot.app/Contents/MacOS/Godot \
  --path app -- --capture-menu=/tmp/fm-native-menu.png

# Capture any settled vanilla menu state (0=NEW GAME through 4=OPTION).
/Applications/Godot.app/Contents/MacOS/Godot \
  --path app -- --capture-menu=/tmp/fm-native-menu-option.png --capture-menu-index=4

/Applications/Godot.app/Contents/MacOS/Godot \
  --path app -- --capture-retail-ui=/tmp/fm-native-retail-ui.png

/Applications/Godot.app/Contents/MacOS/Godot \
  --path app -- --capture-duel=/tmp/fm-native-duel.png

/Applications/Godot.app/Contents/MacOS/Godot \
  --path app -- --capture-campaign=/tmp/fm-native-campaign.png

/Applications/Godot.app/Contents/MacOS/Godot \
  --path app -- --capture-card=/tmp/fm-native-card.png
```
