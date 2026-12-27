# fmcore

`fmcore` is the deterministic, asset-free C++20 foundation for a native
Yu-Gi-Oh! Forbidden Memories preservation project. It is deliberately usable
without Godot, an emulator, a PS1 image, or any copyrighted retail data.

This component is an early native vertical slice, not a complete game port. It
loads the private retail cache generated from the user's supported disc and can
complete a deterministic Free Duel from opponent selection through rank,
retail drop-pool reward, native save, quit/reload, and replay verification. It
also includes a data-driven native campaign state machine and a clearly labeled
five-node provisional New Game trial. It does not use a PS1 BIOS, RetroArch, or
any other emulator. Most retail duel rules and retail campaign parity still
require reverse engineering and oracle-backed differential tests.

## What is implemented

- Versioned public contracts for `CardDefinition`, `DuelistDefinition`,
  `FusionRule`, `RulesetDefinition`, `ModeDefinition`, `SaveProfile`, and
  `ReplayLog`.
- Namespaced IDs, including `retail:0001` and
  `mod:<pack>:<definition>` forms.
- Dependency-ordered content loading with exact dependency versions/hashes,
  missing dependency and cycle errors, duplicate definition rejection, and
  explicit two-part retail override gating:
  - the pack must declare `declares_retail_overrides`;
  - the host must set `LoadOptions::allow_retail_overrides`.
- A dependency-free Content Workshop manifest adapter with strict JSON/schema
  validation, canonical outer SHA-256 verification, per-asset SHA-256 metadata,
  and translation from manifest dependency hashes to compatibility hashes.
- A deterministic PS1-style LCG and the retail 40-card shuffle: 160 pairs of
  swaps and exactly 320 RNG calls per deck.
- A deterministic match API with draw-to-hand, one monster play per turn,
  selectable guardian stars, direct attacks, monster battles, the guardian
  bonus, life points, deck depletion, end-turn transitions, events, and stable
  state hashes.
- Replays containing the content lock, ruleset, seed, both starting decks,
  ordered actions, and a state checkpoint after every action. Verification
  stops at the first illegal action or divergent checkpoint.
- Saves containing every enabled pack ID, version, and canonical content hash.
  Loading is blocked—without modifying the save—when a pack is missing,
  changed, or unexpectedly enabled.
- A deterministic Draft Gauntlet: ten five-card offers, four unique choices
  per offer, a 40-card deck, five ordered encounters, and one three-card reward
  choice between wins. A reward replaces a chosen deck slot, preserving the
  40-card invariant.
- A redistributable original sample pack. Its featured card is
  `mod:fmcore-sample:asterion-wayfinder` (`Asterion Wayfinder`); all names and
  descriptions in the pack were authored for this scaffold and are not retail
  data.
- A dependency-free adapter for the private
  `catalog/native_content.json` (`fm.native-content.v1`) cache contract, with a
  compatibility fallback for the earlier split catalogs. Exact Native Mode is
  locked to the supported USA BIN hash, normalized gameplay payload hash,
  content-pack lock, and contract version.
- All 722 retail card definitions, all 39 opponent definitions, their 722-entry
  deck/drop weight tables, and all 25,131 fusion rules are loaded only from the
  user's private cache. Extracted retail data is never compiled into `fmcore`.
- Deterministic 40-card deck generation from retail opponent weights, native
  opponent selection, an interactive strength-based opponent AI, Free Duel
  rank/reward generation, and `FMCORE_FREE_DUEL 1` replay-backed saves.
- A versioned campaign graph with story, duel, reward, failure/retry, and
  completion phases; data-driven node/win/reward/flag conditions; deterministic
  duel attempts; content-locked `FMCORE_CAMPAIGN 1` saves; and embedded verified
  Free Duel replays.
- An explicit future-importer path for a traced retail New Game deck. Until the
  seven retail fragment pools are extracted and validated, the bridge uses a
  provisional 40-monster template and reports that provenance in every result.

## Public flow

```cpp
#include <fmcore/fmcore.hpp>

auto loaded = fmcore::load_content({fmcore::make_original_sample_pack()});
if (!loaded) {
    // Surface loaded.errors; never silently discard a content validation error.
}

auto draft = fmcore::create_draft_gauntlet(
    *loaded.value,
    "mod:fmcore-sample:draft-gauntlet",
    0x55555555U);

// Repeat ten times, using indices from draft.value->current_offer.
fmcore::choose_draft_cards(*loaded.value, *draft.value, {0, 1, 2, 3});

auto config = fmcore::draft_match_config(*loaded.value, *draft.value);
auto match = fmcore::create_match(*loaded.value, *config.value);
auto actions = fmcore::legal_actions(*match.value);
auto result = fmcore::apply_action(*match.value, actions.front());
auto deterministic_hash = fmcore::state_hash(*match.value);
```

Presentation code should consume `Event` values and must never change match
state based on animation time, frame rate, or audio completion.

The source-clean Godot shell uses the optional `fmcore-bridge` executable as a
small process boundary. `fmcore-bridge draft-preview <seed>` emits one
versioned JSON result containing all ten offers and selections, the 40-card
deck, the initial and final match hashes, the applied action, deterministic
gameplay events, replay verification, and save round-trip status. The UI may
animate those returned events, but it cannot mutate the C++ result.

`fmcore-bridge validate-manifest <manifest.json>` validates the Workshop JSON,
runs the mapped pack through `load_content()`, and emits
`fmcore.manifest-validation.v1` JSON. A successful result reports the pack ID,
version, canonical outer SHA-256, `fnv1a64:` pack-lock hash, and definition
counts. The host remains responsible for opening `.fmpack` ZIPs and passing
their `manifest.json` bytes to this boundary.

### Native retail bridge

The native Godot presentation calls these stable JSON v1 commands:

```sh
fmcore-bridge retail-catalog <private-cache-dir>
fmcore-bridge retail-duel new <cache> <opponent-id> <seed> <session-file> [player-template-id]
fmcore-bridge retail-duel status <cache> <session-file>
fmcore-bridge retail-duel load <cache> <session-file>
fmcore-bridge retail-duel save <cache> <session-file> <destination-file>
fmcore-bridge retail-duel action <cache> <session-file> <action-id>
fmcore-bridge retail-duel autoplay <cache> <opponent-id> <seed> <session-file> [player-template-id]
fmcore-bridge retail-campaign new <cache> <profile-name> <seed> <save-file>
fmcore-bridge retail-campaign status <cache> <save-file>
fmcore-bridge retail-campaign choose <cache> <save-file> <choice-id>
fmcore-bridge retail-campaign action <cache> <save-file> <action-id>
fmcore-bridge retail-campaign autoplay <cache> <save-file>
```

`retail-catalog` emits `fmcore.retail-catalog.v1`, including 39 opponent
choices, 722 card views, artwork paths relative to the private cache, exact
content identity, and explicit implemented/simplified/unavailable mechanic
lists. Duel commands emit `fmcore.retail-duel.v1`, including both deterministic
starting decks, visible player hand, both fields, life points, legal action IDs,
ordered events, state hash, AI actions, replay status, and eventually the
winner, rank, and reward. Legal IDs have these forms:

- `play:<hand-index>:<guardian-star>`
- `attack:<field-index>:<target-index>` (`-1` is a direct attack)
- `end`

The bridge writes a verified session after creation and every accepted action.
Opponent AI is drained automatically after the player ends a turn. Every
`status` or `action` invocation reloads the session, validates its cache/content
locks, reconstructs the match solely from the replay, and checks every state
checkpoint. Session paths inside the immutable cache are rejected.

Campaign commands emit `fmcore.retail-campaign.v1`. They expose provenance for
the campaign, current node, and each transition edge independently, plus the
current phase, unlocked choices, progression, rewards, and an embedded
`fmcore.retail-duel.v1` object during duels. See
[`docs/CAMPAIGN_V1.md`](docs/CAMPAIGN_V1.md) for the process contract and the
strict boundary between this playable engineering trial and retail story
parity.

## Content and compatibility rules

`compute_pack_hash()` creates a canonical `fnv1a64:` digest from gameplay
definitions and, when supplied, verified source-manifest provenance. This
digest is for deterministic compatibility locks, not for security or publisher
identity. Programmatic packs can leave `ContentPack::source_manifest_hash`
empty. Workshop manifests set it to their verified SHA-256 over canonical JSON
with the top-level `content_hash` field omitted, so any correctly re-signed
manifest change also changes pack locks, saves, and replay identity.

Each Workshop `asset_licenses` entry requires `path`, `license`, `author`, and a
lowercase 64-hex `sha256`. The manifest adapter validates the declaration; the
ZIP host is responsible for hashing the corresponding asset bytes before use.
Dependency objects lock the dependency's outer manifest SHA-256;
`load_workshop_manifests()` verifies those locks, resolves dependency order,
substitutes each dependency's resulting pack-lock hash, and then calls
`load_content()`. Remote distribution would still require a signature scheme.

Pack hashes exclude the `ContentPack::content_hash` field itself. Set that field
to an empty string to let `load_content()` compute it, or set it to the return
value of `compute_pack_hash()` to make mismatches explicit. A non-empty
`source_manifest_hash` must be a lowercase 64-hex SHA-256. Definition order does
not affect the canonical digest. Independent packs are loaded by ID;
dependencies always precede consumers.

Retail IDs may only originate in a `retail_base` pack. A mod can replace an
already-loaded retail definition only when both override gates are enabled;
override packs should declare the owning retail pack as a dependency so the
target is loaded first and compatibility is locked. New cards should always use
a `mod:` ID, so Native Mode has no 722-card ceiling.

The current save and replay encodings are deterministic text wire formats,
`FMCORE_SAVE 1`, `FMCORE_REPLAY 1`, `FMCORE_FREE_DUEL 1`, and
`FMCORE_CAMPAIGN 1`. Strings are hex encoded and parsers apply bounded
collection sizes. The bridge uses a temporary file plus replacement for Free
Duel and campaign sessions. The formats are intentionally versioned;
unsupported schemas and changed cache or campaign-definition locks fail closed.

## Build and test

```sh
cmake -S components/fmcore -B components/fmcore/build \
  -DFMCORE_BUILD_TESTS=ON -DFMCORE_BUILD_EXAMPLE=ON \
  -DFMCORE_RETAIL_TEST_CACHE="/path/to/private/retail-cache-v1"
cmake --build components/fmcore/build --parallel
ctest --test-dir components/fmcore/build --output-on-failure
```

The library has no third-party runtime dependencies. It builds as a static
library named `fmcore`, exports the CMake alias `fmcore::fmcore`, and installs
its single public include tree. Baseline tests use no network, disc image, or
BIOS and generate a miniature `fm.native-content.v1` fixture at runtime. When
`FMCORE_RETAIL_TEST_CACHE` is supplied, an additional CLI lifecycle test gates
the exact 722/39/25,131 cache, interactive action persistence, deterministic
duel-to-reward completion, replay verification, and disk reload. It also gates
New Game, independently evidenced campaign choices, an embedded duel action,
two rewards, completion, continue/reload, and byte-identical same-input saves.

## Honest limitations

The sample ruleset reports the implemented and unimplemented mechanics through
`RulesetDefinition`. In particular, this milestone does **not** implement:

- fusion resolution (all retail rule data loads, but the duel action does
  not consume it yet);
- equipment, rituals, spells, traps, terrain, defense position, or field magic;
- exact retail AI behavior, exact deck duplicate constraints, and the retail
  rank formula. The current playable AI/ranks are deterministic native
  vertical-slice implementations;
- native spell/trap play. Until it lands, deck weights are deliberately
  renormalized over monster cards so a five-card hand cannot deadlock;
- retail story order/dialogue/flags, the shop, memory-card conversion, audio,
  FMV, animation, or 3D presentation. The current campaign is a five-node
  engineering trial and does not claim to reproduce retail story content;
- the retail New Game seven-fragment starting-deck algorithm. The API accepts a
  future importer-provided traced deck, while the bridge currently exposes a
  clearly marked provisional monster-only fallback;
- exact retail battle quirks beyond the specifically implemented foundation;
- `.fmpack` ZIP import/export or artwork processing;
- online play or modern TCG rules.

The Draft Gauntlet encounter state machine still accepts a trusted win/loss
result from its host. Native Free Duel is distinct: its deterministic opponent
AI and match result run inside `fmcore`. `retail_compatible` is a save
classification flag only; PS1 `.mcd` conversion belongs in a separately tested
memory-card component.

Every new retail mechanic should be added behind captured original-game traces
and differential tests covering RNG state, ordered zones, life points, actions,
and state hashes after each transition. Until those tests exist, the original
runtime remains the behavioral oracle.

## Data and licensing boundary

Do not commit card names, descriptions, artwork, audio, models, videos, decks,
drops, or other content extracted from the retail disc. `fm-import` constructs
the private local cache from a user-supplied supported disc. Saves and replays
identify its normalized gameplay payload and resulting pack by hash without
embedding retail definitions or images.

The retail RNG and shuffle algorithm is implemented from the MIT-licensed
[YGOFM-gamedata](https://github.com/sg4e/YGOFM-gamedata) research project. See
`THIRD_PARTY_NOTICES.md` for attribution and its license text. `fmcore` itself
is MIT licensed; game assets and trademarks are not covered by that license.
