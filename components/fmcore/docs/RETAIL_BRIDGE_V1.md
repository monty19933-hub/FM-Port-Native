# Native retail bridge contract v1

This contract is the process boundary between the Godot presentation and the
native C++ `fmcore` simulation. All successful commands write exactly one
compact JSON document to stdout and return zero. Validation, I/O, content-lock,
or gameplay errors write one JSON document with `ok:false` and return nonzero.
No command launches an emulator or reads a PS1 BIOS.

## Private cache input

The preferred input is `<cache>/catalog/native_content.json` with schema
`fm.native-content.v1`, contract/cache version 1. The loader requires the
supported USA source BIN SHA-256, profile `usa-slus-01411-v1`, and normalized
payload SHA-256 before enabling exact retail Native Mode. It consumes cards,
duelists, deck/drop weight tables, fusion rules, and cache-relative artwork
paths. Absolute or parent-traversing artwork paths fail closed.

The earlier `catalog/{summary,cards,duelists,fusions}.json` set remains a
compatibility fallback. New imports should always emit the normalized file.

## Catalog

```text
fmcore-bridge retail-catalog <cache-dir>
```

The `fmcore.retail-catalog.v1` result contains:

- `engine_version`, `cache_contract`, `profile`, source/payload hashes, and the
  resulting deterministic `content_hash`;
- `counts.cards`, `counts.opponents`, and `counts.fusions`;
- `default_player_template`;
- explicit `mechanics.implemented`, `mechanics.simplified`, and
  `mechanics.unavailable` arrays;
- 39 `opponents[]` entries with stable ID, retail number, name, and native AI
  level;
- 722 `cards[]` entries with stable ID, name/description, kind/type, stats,
  guardian stars, password/cost, and cache-relative thumbnail/full-art paths.

## Session lifecycle

```text
fmcore-bridge retail-duel new <cache> <opponent-id> <seed> <session-file> [player-template-id]
fmcore-bridge retail-duel status <cache> <session-file>
fmcore-bridge retail-duel load <cache> <session-file>
fmcore-bridge retail-duel save <cache> <session-file> <destination-file>
fmcore-bridge retail-duel action <cache> <session-file> <action-id>
fmcore-bridge retail-duel autoplay <cache> <opponent-id> <seed> <session-file> [player-template-id]
```

`status` and `load` are equivalent verified reads. `save` validates and copies
the logical session through a newly serialized, reloaded destination. `new`,
`action`, and `autoplay` persist through a temporary file plus replacement.
Every session/destination path must remain outside the immutable retail cache.

All commands emit `fmcore.retail-duel.v1` with the following stable fields.
Future v1 additions must be additive.

```json
{
  "schema": "fmcore.retail-duel.v1",
  "ok": true,
  "engine_version": "0.3.0",
  "session_version": 1,
  "session_file": "/outside/cache/profile.fmsave",
  "reloaded": true,
  "opponent_id": "retail:duelist:01",
  "opponent_name": "...",
  "player_template_id": "retail:duelist:39",
  "player_template_name": "...",
  "seed": 305419896,
  "cache_contract": "fm.native-content.v1",
  "profile": "usa-slus-01411-v1",
  "source_bin_sha256": "...",
  "payload_sha256": "...",
  "content_hash": "fnv1a64:...",
  "state_hash": "fnv1a64:...",
  "state": {
    "turn": 1,
    "active_player": 0,
    "winner": null,
    "players": [
      {
        "index": 0,
        "life_points": 8000,
        "deck_remaining": 35,
        "hand_count": 5,
        "hand": [],
        "field": []
      },
      {
        "index": 1,
        "life_points": 8000,
        "deck_remaining": 35,
        "hand_count": 5,
        "field": []
      }
    ]
  },
  "starting_decks": [[], []],
  "legal_actions": [],
  "events": [],
  "opponent_actions": [],
  "result": null,
  "replay": {"actions": 0, "checkpoints": 1, "verified": true},
  "save": {"path": "/outside/cache/profile.fmsave", "reloaded": true}
}
```

Only the player's hand is exposed. Field entries contain `slot`, `guardian`,
`has_attacked`, and a nested `card` view. A completed `result` contains
`winner`, `rank`, `reward_card_id`, `reward_name`, `rewards`, `turns`, and
`actions`. `rewards` lists every card won, with repeats. The first of them is
also `reward_card_id`.

New duels have a number of cards for a win, 1 to 15, stored as `drops` after
the replay in the session together with the cards. Each card takes two draws:
`rand15()%3` selects one of the opponent's three drop pools, `rand15()` a card
from it. The rank is not used. Duels without a `drops` line keep the original
award described next. See `docs/SPOILS.md` of the project.

For a controlled retail victory, `RetailFreeDuelResult::draw_prize` uses the
opponent's drop pools and a caller-owned PS1 random state immediately before
the result draw. It returns the one-based card number. A loss costs no draw.
In v1/v2 sessions the pre-draw state is still derived from the seed and action
count. Existing saves verify with that rule, including when animations were
skipped. Studio guests keep their separate signature-card prize.

## Actions and AI

The caller submits only an ID emitted in `legal_actions[]`:

```text
play:<hand-index>:<guardian-star>
attack:<field-index>:<target-index>
end
```

Direct attacks use target `-1`. After `end`, the bridge applies the ordered
deterministic opponent actions through its own legal-action API until the
player's next turn or the duel result. Those actions and all resulting events
are returned for presentation; animations cannot change simulation state.

## Determinism and lock failures

New retail duels, including nested campaign sessions, use
`FMCORE_FREE_DUEL 4`. The session carries the original LCG from the deal
through AI decisions, regular card battle effects and the reward draw.
The bridge reports `duel_rng_state` and `duel_rng_calls` separately from
the legacy generic match hash; attack events include `battle_seed`.
The loader recomputes the stream from the action log and verifies AI
choices. Neither the renderer nor the wall clock advances this stream.
Versions 2 through 4 use the WA result table. Version 4 uses the
terrain-adjusted card definition (without equipment) after selecting a
spell target by live stats. Version 3 replays keep the earlier neutral
lookup while sharing the live LCG behavior. Existing version 2 duels and
guest opponents retain the earlier AI and reward random sequence.
Version 1 retains its historical grading. All versions embed the content
locks, starting decks, seed, ordered
actions, and every state checkpoint through `FMCORE_REPLAY 1`. On load the
bridge rebuilds the match from the starting configuration, reapplies every
action, and checks every hash. It also recomputes recorded statistics and the
final rank/reward. A changed normalized payload, content definition, pack lock,
checkpoint, result, or statistic blocks load without overwriting the save.

## Vertical-slice mechanics boundary

This v1 path is genuinely playable but not yet retail-parity complete. It uses
retail opponent/deck/drop data, PS1 RNG/shuffle, guardian bonuses, monster
summons, attacks, LP/deck-out, deterministic AI, ranks, rewards, saves, and
replays. Until the corresponding traced mechanics land, deck weights are
renormalized over monsters and the native AI/rank thresholds are intentionally
simplified. Fusion input, defense position, terrain, equipment, rituals,
spells, and traps remain unavailable and are reported by the catalog rather
than silently approximated.
