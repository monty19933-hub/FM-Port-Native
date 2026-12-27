# USA campaign opening research and v0.3 contract

Status: evidence report, 2026-07-18. This document deliberately contains no
retail dialogue, screenshots, audio, art, executable bytes, pool weights, or
other extracted game data.

## Result

The native campaign must remain **provisional** at the story-graph boundary.
The supplied USA disc was observed booting to its title and main menu, but this
research pass did not complete a controlled trace through the first story
scene. Community source code gives strong, independently useful findings for
the RNG, starter-deck algorithm, duelist identifiers, Free Duel state, and one
memory-card field. It does not establish exact opening nodes, required story
duels, story flags, or their memory-card serialization.

One part is ready to implement as an algorithm once its retail inputs are
extracted from the user's disc: new-game deck construction. The seven weight
pools are not ready for `native_content` because the inspected research tool
loads them from an embedded SQLite database and provides no disc offsets or
decoder. Copying that database would violate this project's import-only data
boundary. Keep `native_content.v1` unchanged; promote the deck contract in a
future cache version only after a CD/RAM trace locates the inputs in the exact
USA image.

## Evidence vocabulary

| Status | Meaning |
| --- | --- |
| `exact_disc_observed` | Repeated or directly observed against the supplied supported image in this workspace. |
| `community_code_finding` | Behavior expressed in inspectable primary research source code at a pinned commit. |
| `community_runtime_observation` | A researcher documents an automated or instrumented retail-game run, but this pass has not reproduced its full trace. |
| `route_convention_only` | A speedrun/tool route names an order but does not prove the game's complete graph or whether an encounter is required. |
| `unresolved` | No evidence sufficient for native parity. |

No node, edge, save field, or reward rule may be promoted by inheritance. Each
item carries its own status.

## Exact supplied-image observations

The private cache manifest identifies profile `usa-slus-01411-v1`, source BIN
SHA-256
`6e22494a45bf50fa2d239cd3819a57163a5f9b91e0365babc3e101509b5c3a7c`,
`MODE2/2352`, 220,184 sectors, and extracted `SLUS_014.11` SHA-256
`84a54ed74f3d0edd6d81380839f7e4ef5bfb21ecea18be9a062bd6bfa5a45c88`.
The cache reports complete extraction. These values were read from the private
cache and independently re-hashed; no source files were changed.

An isolated Beetle PSX HW oracle run, using the exact CUE/BIN and a temporary
memory card, directly observed:

- PlayStation boot, the retail intro, title screen, and main menu;
- the main-menu actions `NEW GAME`, `LOAD`, `2P DUEL`, `TRADE`, and `OPTION`;
- `NEW GAME` as the initially selected action.

The run did not reach a controlled post-selection checkpoint, so this report
does **not** mark a name-entry screen, Simon scene, map location, dialogue
choice, or first duel as exact-disc observed. The title/menu boundary is useful
for a smoke test, not campaign parity.

## New-game deck generation

### Algorithm established by primary research code

At pinned commit
[`d75d8bf`](https://github.com/GenericMadScientist/FM-Manip-Tool/tree/d75d8bf978f5b9a9cbea5cb3092d81c6edce05d2),
FM-Manip-Tool defines a 32-bit overflow LCG with multiplier `1103515245` and
increment `12345`, seven starter groups, 722 card IDs, 2,048 probability slots,
and a maximum copy count of three
([constants](https://github.com/GenericMadScientist/FM-Manip-Tool/blob/d75d8bf978f5b9a9cbea5cb3092d81c6edce05d2/include/constants.hpp)).
Its pool selector returns slot `(seed >> 16) % 2048`
([pool interface](https://github.com/GenericMadScientist/FM-Manip-Tool/blob/d75d8bf978f5b9a9cbea5cb3092d81c6edce05d2/include/pools.hpp)),
and its pool constructor expands per-card weights in ascending card-ID order
into that slot array
([pool implementation](https://github.com/GenericMadScientist/FM-Manip-Tool/blob/d75d8bf978f5b9a9cbea5cb3092d81c6edce05d2/src/pools.cpp)).

For every card candidate, the implementation:

1. advances the LCG once;
2. selects from the current fragment's 2,048-slot pool;
3. advances the LCG by the selected numeric card ID;
4. appends the card unless the same card already occurs three times in the
   current fragment.

The ID-dependent advance occurs even when a fourth copy is rejected. Seven
fragments are generated in order and concatenated
([starter-deck implementation](https://github.com/GenericMadScientist/FM-Manip-Tool/blob/d75d8bf978f5b9a9cbea5cb3092d81c6edce05d2/src/starterdecks.cpp)).
The fragment-local duplicate rule must not silently be rewritten as a general
deck-wide rule.

The same tool calls the boot seed `0x55555555`
([seed functions](https://github.com/GenericMadScientist/FM-Manip-Tool/blob/d75d8bf978f5b9a9cbea5cb3092d81c6edce05d2/src/seedfuns.cpp)).
YGOFM-gamedata independently implements the same LCG and boot seed at pinned
commit
[`bd91b5b`](https://github.com/sg4e/YGOFM-gamedata/blob/bd91b5b0568059ec38555a3994c30a5068dc3dda/src/main/java/moe/maika/ygofm/gamedata/RNG.java).
Neither source proves that a new deck begins directly at the boot seed: menu,
clock, animation, or input-time RNG consumption may move the live state before
deck construction. Native Mode may accept an explicit seed for deterministic
play, but that must be labeled native behavior until the retail seed handoff is
traced.

### Aggregate dataset findings, not importable content

FM-Manip-Tool's embedded SQLite database reports fragment sizes
`[16, 16, 4, 1, 1, 1, 1]`, totaling 40. Each of its seven pools totals 2,048
weight slots. It reports respectively 42, 84, 97, 86, 2, 6, and 28 nonzero
card IDs; the groups are disjoint and their union contains 345 IDs. These are
aggregate checks only. The code loads `StarterPools` and `StarterGroups` from
SQLite rather than extracting them from the disc
([database loader](https://github.com/GenericMadScientist/FM-Manip-Tool/blob/d75d8bf978f5b9a9cbea5cb3092d81c6edce05d2/src/fmdata.cpp)).
No inspected source ties those records to a stable `SLUS_014.11`, `WA_MRG.MRG`,
or `SU.MRG` offset.

An independent automation project at pinned commit
[`6d519a7`](https://github.com/GuiRitter/YuGiOhForbiddenMemoriesNewGameCardList/blob/6d519a7378ec75044c743c882a1239cb73e00e8d/README.md)
repeated New Game, avoided Simon Muran, opened Shop/Build Deck, and read the
resulting deck from memory. It observed 345 distinct eligible cards after two
24-hour runs. This corroborates the aggregate union and demonstrates a route
that reaches Build Deck without completing a Simon duel. It does not reveal
the seven retail pool locations or the exact opening story graph.

### Importer promotion gate

Do not add pool weights to `native_content.v1`. A future versioned
`new_game_deck` cache object may be emitted only when all of the following pass:

1. Watch the 40-card deck destination during two controlled New Game runs on
   the exact USA image.
2. Trace the producer back to the seven source tables and record their runtime
   addresses, consuming PCs, file/LBA origin, encoding, and bounds.
3. Re-extract those tables only from the user's supported disc/cache.
4. Reproduce both observed decks from recorded pre-generation RNG states,
   including rejected fourth-copy attempts and final RNG state.
5. Validate fragment sizes, 2,048 totals, disjointness, 345-ID union, and
   source-image immutability.
6. Put the result behind a new cache/catalog schema with source hashes; never
   migrate by importing the community SQLite tables.

## Campaign opening and progression evidence

### What can be said

- A documented automated retail route starts New Game, avoids Simon Muran,
  reaches Shop, and opens Build Deck. This is
  `community_runtime_observation`, and supports only the facts that a Simon
  duel is avoidable on that route and deck management becomes reachable
  afterward. It does not name the exact intervening location or choices.
- The LiveSplit autosplitter at pinned commit
  [`c291e71`](https://github.com/UnderscorePoY/YGOFM_Autosplitters/blob/c291e713330252e1f3cf9542bcd563e1a8df7a32/forbidden_memories_15_cards_speedrun-compliant-v4.asl)
  maps IDs 1 through 39 to Simon Muran through Duel Master K. Its Any% split
  configuration starts with a Heishin 1 defeat, then Rex Raptor, Weevil
  Underwood, Mai Valentine, Bandit Keith, Shadi, Yami Bakura, Pegasus, Isis,
  Kaiba, Mage Soldier, and the Egypt-2/final sequence. This is
  `route_convention_only`: a split list is not proof of every story edge,
  optional encounter, or failure transition.
- MultiworldGG's FM world at pinned commit
  [`857c51a`](https://github.com/MultiworldGG/MultiworldGG/blob/857c51ae4fd4199cab7449bda9f98430b488dec6/worlds/fm/options.py)
  explicitly describes its campaign-like Free Duel unlock progression as
  "roughly" matching campaign mode. It starts its modeled group with Simon,
  Duel Master K, Teana, Jono, and three Villagers; then Seto 1; then the World
  Tournament duelists one by one; then Mage Soldier/Jono 2/Teana 2; then mage
  groups, Labyrinth Mage, Seto 2, remaining Egypt 2, and Final 6. This is useful
  corroboration for broad duelist ordering, not a retail story definition.

### What remains unresolved

The following must not be encoded as retail-verified in v0.3:

- player-name entry and its ordering relative to deck generation;
- the first actionable story node and its retail location identifier;
- the exact Simon prompt, accept/decline/cancel paths, and post-duel paths;
- whether Teana, Jono, or Villager duels are story-optional, Free Duel-only at
  that time, or have additional unlock consequences;
- the first required duel and the precise transition triggered by winning or
  losing it;
- story flags for locations, dialogue, time period, tournament progress, or
  campaign completion;
- campaign reward timing, rank-to-card selection timing, starchip changes, and
  whether a reward is committed before or after the next story transition;
- retry, loss, reset, and save/reload edges at each opening duel.

No retail dialogue or invented paraphrase is needed to trace these structures.
Use neutral node/choice IDs and store presentation text separately.

## Known runtime and memory-card fields

All RAM addresses below use BizHawk's zero-based `MainRAM` domain. They are not
CPU virtual addresses and are not automatically memory-card offsets.

MultiworldGG documents the Free Duel unlock state as five bytes beginning at
`0x1D06F4`; the fifth byte covers Seto 2 through Nitemare, and Duel Master K has
no flag and is always available
([duelist source](https://github.com/MultiworldGG/MultiworldGG/blob/857c51ae4fd4199cab7449bda9f98430b488dec6/worlds/fm/duelists.py)).
The same source places four bytes per duelist beginning at `0x1D0720` for
wins/losses. Its comment says losses then wins, while its client decoder treats
the first little-endian 16-bit value as wins and the second as losses
([client decoder](https://github.com/MultiworldGG/MultiworldGG/blob/857c51ae4fd4199cab7449bda9f98430b488dec6/worlds/fm/client.py)).
That ordering is therefore unresolved pending a one-win/one-loss differential
trace. The comments also mention `0x1D0258` and `0x1D02B8` incrementing at duel
end but explicitly mark their meanings as hypotheses.

The client further identifies:

- `0x1D0250`: 722 chest counts, excluding cards in the deck, refreshed after
  leaving Build Deck;
- `0x1D07E0`: four-byte starchip value;
- `0x09B361`: current opponent/duelist ID;
- `0x09B26C`: screen ID (`0x06C6` is its Free Duel screen check);
- `0x09B238`: a duel-state byte used as `0xFF` for an active ready duel and
  observed as `0x01` after a loss;
- `0x010384`: the in-RAM USA identifier `BASLUS-01411-YUGIOH`.

These fields support instrumentation. They do not by themselves identify story
state or save serialization.

FM-Librarian at pinned commit
[`87d1586`](https://github.com/sg4e/FM-Librarian/tree/87d1586ddd9faf15425fd016d5780078376ff7d6)
documents one retail save field: the 91-byte Library bitmap at RAM CPU address
`0x801D063C` maps, when the FM save occupies memory-card block `n` (numbered
from 1), to raw-card offset `0x2000 * n + 0x0CBC`; for block 1 that is `0x2CBC`
([SRAM documentation](https://github.com/sg4e/FM-Librarian/blob/87d1586ddd9faf15425fd016d5780078376ff7d6/SRAM%20documentation.txt),
[reader](https://github.com/sg4e/FM-Librarian/blob/87d1586ddd9faf15425fd016d5780078376ff7d6/librarian.c)).
Bytes reverse within each 32-bit word between RAM and memory card. The bitmap
contains 722 obtained-card flags, with the high bit before card 1 ignored. The
Library screen must be opened before saving or the field may be stale.

This is the only inspected field with a documented RAM-to-memory-card mapping.
The campaign/story bytes, deck/chest layout on card, starchips on card,
win/loss layout on card, player name, redundant copies, save counter, integrity
checks, and checksums remain `unresolved`. Raw 128 KiB memory-card transport is
not equivalent to a decoded FM save.

## Implementable v0.3 data contract

The next native milestone should use a versioned research contract that can
represent uncertainty without converting it into gameplay truth:

```text
RetailCampaignResearchV3 {
  schema: "fm.retail-campaign-research.v3"
  source_profile
  source_bin_sha256
  slus_sha256
  entry_points[]
  nodes[]
  edges[]
  deck_generation
  runtime_fields[]
  save_fields[]
  unresolved[]
}

EntryPoint {
  id
  action                 // e.g. neutral "menu.new_game"
  evidence_status
  evidence_refs[]
}

CampaignNode {
  id
  kind                   // menu, story_boundary, choice, duel, reward, hub
  location_id?           // absent until traced; never infer from display text
  opponent_id?
  presentation_key?      // no retail dialogue in the research contract
  evidence_status
  evidence_refs[]
}

CampaignEdge {
  id
  from_node_id
  to_node_id
  trigger                 // choose, decline, duel_win, duel_loss, save_reload
  required?               // nullable while unresolved
  progress_mutations[]    // typed flag/unlock/counter writes only after trace
  reward_policy_id?
  evidence_status
  evidence_refs[]
}

NewGameDeckDefinition {
  rng_profile
  seed_source_status      // retail handoff currently unresolved
  fragments[] {
    count
    pool_ref              // must resolve to user-disc-derived cache content
    max_copies_within_fragment
  }
  candidate_steps         // advance, select, advance-by-card-id, accept/reject
  final_state_required
  evidence_status
  source_hashes[]
}

RetailStateField {
  domain                  // BizHawk MainRAM, CPU virtual, raw memory card
  offset
  size
  encoding
  lifecycle               // when producer/consumer refreshes it
  evidence_status
  evidence_refs[]
}
```

For the current milestone, only `menu.new_game` is
`exact_disc_observed`. A neutral `opening.simon_encounter` and
`hub.build_deck_reachable` may be kept as research placeholders with
`community_runtime_observation`, but must not be used to claim retail campaign
parity. No required-duel edge should ship as retail verified.

Native saves should continue to record the content hash, explicit native seed,
current neutral node ID, completed neutral node IDs, deterministic duel replay,
and revision. They must not export to PS1 format or label internal flags as
retail story flags until the memory-card mapping is controlled and round-trip
verified.

## Trace plan to unlock v0.3 retail opening

Use the existing PCSX-Redux/Ghidra workbench against the exact USA image and a
fresh private memory card:

1. Capture metadata-only checkpoints at title, immediately before and after
   New Game confirm, before/after name acceptance if present, before/after the
   40-card deck write, and at the first controllable scene.
2. At the Simon interaction, trace each available input path independently.
   Record node/edge IDs, opponent ID, destination screen/location state, and
   changed RAM ranges; do not copy dialogue.
3. Repeat the skip path and every offered duel path twice. Trace win and loss
   separately, including reward and next-location transitions.
4. Diff fresh saves made at the earliest save opportunity, then after exactly
   one controlled story transition. Reload each on the retail runtime before
   naming a byte.
5. Repeat for the first actually required duel. A speedrun split or walkthrough
   order is not its promotion gate.
6. Add oracle tests that replay each captured edge and compare RNG state, deck,
   chest, starchips, unlock bytes, win/loss fields, opponent ID, and state hash.

Until those traces pass, the honest v0.3 deliverable is a deterministic native
campaign lifecycle with visibly provisional route structure plus a fully
specified-but-input-blocked retail starter-deck generator. That boundary keeps
the app playable without misrepresenting research gaps as reverse-engineered
facts.
